import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var coordinator: AppFlowCoordinator?
    @State private var isPhotoPickerPresented = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var path: [ZuvanoRoute] = []

    var body: some View {
        Group {
            if let coordinator {
                @Bindable var coordinator = coordinator
                NavigationStack(path: $path) {
                    rootContent(coordinator: coordinator)
                        .animation(flowTransitionAnimation, value: coordinator.flow)
                        .navigationDestination(for: ZuvanoRoute.self) { route in
                            destination(for: route, coordinator: coordinator)
                        }
                }
                .tint(ZuvanoColors.accent)
                .onChange(of: coordinator.flow) { _, _ in
                    path.removeAll()
                }
                .onOpenURL { url in
                    coordinator.handleHandoffURL(url)
                }
                .photosPicker(
                    isPresented: $isPhotoPickerPresented,
                    selection: $selectedPhotoItem,
                    matching: .images,
                    photoLibrary: .shared()
                )
                .fullScreenCover(isPresented: Binding(
                    get: { coordinator.showPermissionPreAlert },
                    set: { if !$0 { coordinator.cancelPermissionPreAlert() } }
                )) {
                    PermissionAccessView(
                        needsCalendar: coordinator.pendingPermissionActionKinds.contains(.calendarEvent),
                        needsReminders: coordinator.pendingPermissionActionKinds.contains(.reminder),
                        onContinue: { Task { await coordinator.continueAfterPermissionPreAlert() } },
                        onCancel: { coordinator.cancelPermissionPreAlert() }
                    )
                }
                .alert(
                    coordinator.alertTitle,
                    isPresented: Binding(
                        get: { coordinator.alertMessage != nil },
                        set: { isPresented in
                            if !isPresented { coordinator.dismissAlert() }
                        }
                    ),
                    actions: {
                        Button("OK", role: .cancel) { coordinator.dismissAlert() }
                    },
                    message: {
                        Text(coordinator.alertMessage ?? "")
                    }
                )
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .zuvanoContentBackground()
            }
        }
        .onAppear {
            if coordinator == nil {
                coordinator = AppFlowCoordinator(modelContainer: modelContext.container)
            }
            Task { await coordinator?.recoverOnLaunch() }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task { await handlePhotoSelection(newItem) }
        }
    }

    // MARK: Flow content

    @ViewBuilder
    private func rootContent(coordinator: AppFlowCoordinator) -> some View {
        switch coordinator.flow {
        case .home:
            HomeView(
                onPaste: { coordinator.handlePastedText($0) },
                onChoosePhoto: { isPhotoPickerPresented = true },
                onEnterText: { coordinator.showHomeTextEntry() },
                recentItems: coordinator.recentStore.items
            )
        case .homeTextEntry:
            ManualTextEntryView(
                isSubmitting: coordinator.isWorking,
                onSubmit: { coordinator.submitHomeText($0) },
                onCancel: { coordinator.cancelHomeTextEntry() }
            )
        case .processing:
            if let intake = coordinator.activeIntake {
                ProcessingView(intake: intake, isCelebrating: coordinator.isCelebrating) {
                    Task { await coordinator.discardActiveIntake() }
                }
            } else {
                processingPlaceholder
            }
        case .actionReview:
            if let intake = coordinator.activeIntake {
                ActionReviewView(
                    intake: intake,
                    drafts: coordinator.drafts,
                    deniedPermissionKinds: coordinator.deniedPermissionKinds,
                    canFinish: coordinator.canFinishReview,
                    onSkip: { id in Task { await coordinator.skipDraft(id: id) } },
                    onRestore: { id in Task { await coordinator.restoreDraft(id: id) } },
                    onCreateAllReady: { Task { await coordinator.createAllReady() } },
                    onOpenSettings: { coordinator.openSystemSettings() },
                    onDone: { Task { await coordinator.finishReview() } },
                    onDiscard: { Task { await coordinator.discardActiveIntake() } }
                )
                .accessibilityAnnouncement(coordinator.lastExecutionAnnouncement)
            } else {
                processingPlaceholder
            }
        case .pipelineFailure:
            if let intake = coordinator.activeIntake {
                PipelineFailureView(
                    intake: intake,
                    onRetry: { Task { await coordinator.retryFromFailure() } },
                    onEnterText: { coordinator.showManualTextEntry() },
                    onDiscard: { Task { await coordinator.discardActiveIntake() } }
                )
            } else {
                processingPlaceholder
            }
        case .manualTextEntry:
            ManualTextEntryView(
                isSubmitting: coordinator.isWorking,
                onSubmit: { text in Task { await coordinator.submitManualText(text) } },
                onCancel: { coordinator.flow = .pipelineFailure }
            )
        }
    }

    // MARK: Routes

    @ViewBuilder
    private func destination(for route: ZuvanoRoute, coordinator: AppFlowCoordinator) -> some View {
        switch route {
        case .settings:
            SettingsView(onOpenSystemSettings: { coordinator.openSystemSettings() })
        case .recents:
            RecentActionItemsView(store: coordinator.recentStore)
        case .recentDetail(let item):
            RecentActionDetailView(item: item)
        case .actionDetail(let id):
            if let draft = coordinator.drafts.first(where: { $0.id == id }) {
                ActionDetailView(
                    draft: draft,
                    hasSourceText: coordinator.activeIntake?.extractedText != nil,
                    onCreate: { Task { await coordinator.createDraft(id: id) } },
                    onRetry: { Task { await coordinator.retryExecution(id: id) } }
                )
            }
        case .editDraft(let id):
            if let draft = coordinator.drafts.first(where: { $0.id == id }) {
                EditDraftView(
                    draft: draft,
                    hasSourceText: coordinator.activeIntake?.extractedText != nil,
                    onSave: { updated in Task { await coordinator.updateDraft(updated) } }
                )
            }
        case .sourceText:
            if let text = coordinator.activeIntake?.extractedText {
                SourceTextView(extractedText: text)
            }
        }
    }

    private var processingPlaceholder: some View {
        ProcessingView(
            intake: IntakeSnapshot(
                id: UUID(),
                sourceType: .text,
                extractedText: nil,
                temporaryImageRef: nil,
                processingState: .extracting,
                failedStage: nil,
                failureReason: nil,
                createdAt: .now,
                updatedAt: .now
            ),
            onCancel: {}
        )
    }

    private func handlePhotoSelection(_ item: PhotosPickerItem) async {
        guard let coordinator else { return }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                selectedPhotoItem = nil
                coordinator.showPhotoImportError()
                return
            }
            selectedPhotoItem = nil
            await coordinator.startIntake(from: .pickedImage(data))
        } catch {
            selectedPhotoItem = nil
            coordinator.showPhotoImportError()
        }
    }

    private var flowTransitionAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.25)
    }
}

private extension View {
    @ViewBuilder
    func accessibilityAnnouncement(_ message: String?) -> some View {
        if let message {
            self.onChange(of: message) { _, newValue in
                UIAccessibility.post(notification: .announcement, argument: newValue)
            }
        } else {
            self
        }
    }
}
