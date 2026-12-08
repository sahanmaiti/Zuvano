import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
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
                .onChange(of: path) { _, newPath in
                    coordinator.allowsShareImport = newPath.isEmpty
                    guard newPath.isEmpty else { return }
                    Task { await coordinator.drainPendingHandoffs() }
                }
                .onOpenURL { url in
                    coordinator.handleHandoffURL(url)
                }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    Task { await coordinator.handleSceneActivation() }
                }
                .onChange(of: coordinator.executionAnnouncementSequence) { _, _ in
                    guard let message = coordinator.lastExecutionAnnouncement else { return }
                    UIAccessibility.post(notification: .announcement, argument: message)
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
                        onContinue: { Task { await coordinator.continueAfterPermissionPreAlert() } }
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
                processingPlaceholder(coordinator: coordinator)
            }
        case .actionReview:
            if let intake = coordinator.activeIntake {
                ActionReviewView(
                    intake: intake,
                    drafts: coordinator.drafts,
                    deniedPermissionKinds: coordinator.deniedPermissionKinds,
                    destinationNames: coordinator.destinationNames,
                    canFinish: coordinator.canFinishReview,
                    isIncluded: { coordinator.isIncludedInBatch($0) },
                    onToggle: { id in Task { await coordinator.toggleInclusion(id: id) } },
                    onCreateAllReady: { Task { await coordinator.createAllReady() } },
                    onOpenSettings: { coordinator.openSystemSettings() },
                    onDone: { Task { await coordinator.finishReview() } },
                    onDiscard: { Task { await coordinator.discardActiveIntake() } }
                )
            } else {
                processingPlaceholder(coordinator: coordinator)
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
                processingPlaceholder(coordinator: coordinator)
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
        case .privacyPolicy:
            PrivacyPolicyView()
        case .recents:
            RecentActionItemsView(store: coordinator.recentStore)
        case .recentDetail(let item):
            RecentActionDetailView(item: item)
        case .actionDetail(let id):
            if let draft = coordinator.drafts.first(where: { $0.id == id }) {
                ActionDetailView(
                    draft: draft,
                    hasSourceText: coordinator.activeIntake?.extractedText != nil,
                    destinationName: coordinator.destinationNames[draft.actionKind],
                    onCreate: { Task { await coordinator.createDraft(id: id) } },
                    onRetry: { Task { await coordinator.retryExecution(id: id) } },
                    onAddAgain: { Task { await coordinator.addAgainAfterCheckingDestination(id: id) } }
                )
            }
        case .editDraft(let id):
            if let draft = coordinator.drafts.first(where: { $0.id == id }) {
                EditDraftView(
                    draft: draft,
                    hasSourceText: coordinator.activeIntake?.extractedText != nil,
                    onSave: { updated in Task { await coordinator.saveEdits(updated) } }
                )
            }
        case .sourceText:
            if let text = coordinator.activeIntake?.extractedText {
                SourceTextView(extractedText: text)
            }
        }
    }

    private func processingPlaceholder(coordinator: AppFlowCoordinator) -> some View {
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
            onCancel: { Task { await coordinator.discardActiveIntake() } }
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

