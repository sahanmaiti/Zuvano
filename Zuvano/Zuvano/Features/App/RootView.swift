import PhotosUI
import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var coordinator: AppFlowCoordinator?
    @State private var isPhotoPickerPresented = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var pickedPhoto: PickedPhoto?
    @State private var showCancelConfirmation = false
    @State private var path: [ZuvanoRoute] = []
    @AppStorage(TourView.seenKey) private var tourSeen = false
    @State private var showTour = false
    @State private var tourStartsWithPractice = false
    @State private var tourExit: TourView.Exit?

    var body: some View {
        Group {
            if let coordinator {
                NavigationStack(path: $path) {
                    ZStack {
                        rootContent(coordinator: coordinator)
                            .id(coordinator.flow)
                            .transition(coordinator.flow == .processing ? .identity : ZuvanoMotion.replacement)
                    }
                    .zuvanoContentBackground()
                    .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.screen, value: coordinator.flow)
                    .navigationDestination(for: ZuvanoRoute.self) { route in
                        destination(for: route, coordinator: coordinator)
                    }
                }
                .tint(ZuvanoColors.accent)
                .transition(.opacity)
                .zuvanoFeedback(coordinator.feedback)
                .onChange(of: coordinator.feedback) { _, event in
                    if scenePhase == .active, let message = event?.announcement {
                        AccessibilityNotification.Announcement(message).post()
                    }
                }
                .onChange(of: coordinator.flow) { _, _ in
                    showCancelConfirmation = false
                    pickedPhoto = nil
                    path.removeAll()
                }
                .onOpenURL { url in
                    // Shares skip the Tour; it stays unseen for the next launch.
                    showTour = false
                    coordinator.handleHandoffURL(url)
                }
                .onChange(of: scenePhase) { _, phase in
                    // The share extension can't reliably open Zuvano, so pick up its handoff on return.
                    guard phase == .active else { return }
                    Task {
                        await coordinator.importPendingHandoffs()
                        // Like a share opened by URL, an imported one skips the Tour.
                        if coordinator.flow != .home { showTour = false }
                    }
                }
                .alert(
                    "New share waiting",
                    isPresented: Binding(
                        get: { coordinator.waitingShareToken != nil },
                        set: { if !$0 { coordinator.deferWaitingShare() } }
                    ),
                    actions: {
                        Button("Review it now") { showTour = false; coordinator.reviewWaitingShare() }
                        Button("Later", role: .cancel) { coordinator.deferWaitingShare() }
                    },
                    message: {
                        Text("Reviewing it will replace the plans you have open.")
                    }
                )
                .fullScreenCover(isPresented: $showTour, onDismiss: { finishTour(coordinator: coordinator) }) {
                    TourView(startsWithPractice: tourStartsWithPractice) { exit in
                        tourSeen = true
                        tourExit = exit
                        showTour = false
                    }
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
                        drafts: coordinator.drafts.filter { coordinator.pendingCreateDraftIDs.contains($0.id) },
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
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .zuvanoContentBackground()
            }
        }
        .onAppear {
            if coordinator == nil {
                let initial = AppFlowCoordinator(modelContainer: modelContext.container)
                withAnimation(reduceMotion ? nil : ZuvanoMotion.content) {
                    coordinator = initial
                }
            }
            Task {
                await coordinator?.recoverOnLaunch()
                // First launch only, and only when recovery left the app on Home.
                if !tourSeen, coordinator?.flow == .home { openTour(practice: false) }
            }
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
            // Shown in place of Home rather than as a cover, so the photo picker is the only modal.
            if let pickedPhoto {
                PhotoPreviewView(
                    photo: pickedPhoto,
                    isLoadingAnother: selectedPhotoItem != nil,
                    onFindPlans: { confirmPickedPhoto(coordinator: coordinator) },
                    onChooseAnother: { isPhotoPickerPresented = true },
                    onCancel: { setPickedPhoto(nil) }
                )
                .id(pickedPhoto.id)
                .transition(ZuvanoMotion.replacement)
            } else {
                HomeView(
                    onPaste: { coordinator.handlePastedText($0) },
                    onChoosePhoto: { isPhotoPickerPresented = true },
                    onEnterText: { coordinator.showHomeTextEntry() },
                    onTryExample: { openTour(practice: true) },
                    recentItems: coordinator.recentStore.items,
                    loadingPhoto: selectedPhotoItem != nil,
                    savedSummary: coordinator.lastSavedSummary
                )
                .transition(ZuvanoMotion.replacement)
            }
        case .homeTextEntry:
            ManualTextEntryView(
                isSubmitting: coordinator.isWorking,
                onSubmit: { coordinator.submitHomeText($0) },
                onCancel: { coordinator.cancelHomeTextEntry() }
            )
        case .processing:
            Group {
                // Stay through `readyForReview`: the last progress update lands before the flow moves to review.
                if let intake = coordinator.activeIntake,
                   intake.processingState.isInProgress || intake.processingState == .readyForReview {
                    ProcessingView(intake: intake, isWorking: coordinator.isWorking) {
                        showCancelConfirmation = true
                    }
                } else {
                    processingPlaceholder
                        .safeAreaInset(edge: .top, alignment: .leading) {
                            Button("Cancel") { showCancelConfirmation = true }
                                .frame(minHeight: 44)
                                .padding(.horizontal, 20)
                        }
                }
            }
            .discardConversationConfirmation(
                isPresented: $showCancelConfirmation,
                title: "Stop processing?",
                message: "Discard this conversation and return to Home? Nothing has been added.",
                cancelTitle: "Keep processing",
                onDiscard: { Task { await coordinator.discardActiveIntake() } }
            )
        case .actionReview:
            if let intake = coordinator.activeIntake {
                ActionReviewView(
                    intake: intake,
                    drafts: coordinator.drafts,
                    deniedPermissionKinds: coordinator.deniedPermissionKinds,
                    canFinish: coordinator.canFinishReview,
                    dismissedFailureIDs: coordinator.dismissedFailedDraftIDs,
                    onSkip: { id in Task { await coordinator.skipDraft(id: id) } },
                    onRestore: { id in Task { await coordinator.restoreDraft(id: id) } },
                    onUpdateDraft: { draft in Task { await coordinator.updateDraft(draft) } },
                    onCreateAllReady: { Task { await coordinator.createAllReady() } },
                    onResume: { id in Task { await coordinator.createDraft(id: id) } },
                    onRetry: { id in Task { await coordinator.retryExecution(id: id) } },
                    onDismissFailure: { id in coordinator.dismissFailedDraft(id: id) },
                    onOpenSettings: { coordinator.openSystemSettings() },
                    onDone: { Task { await coordinator.finishReview() } },
                    onEnterText: {
                        Task {
                            await coordinator.finishReview()
                            if coordinator.flow == .home { coordinator.showHomeTextEntry() }
                        }
                    },
                    onDiscard: { Task { await coordinator.discardActiveIntake() } }
                )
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
                isTranscribing: true,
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
            SettingsView(onViewIntroduction: { openTour(practice: false) })
        case .settingsPrivacy:
            SettingsPrivacyView()
        case .settingsAccess:
            SettingsAccessView(onOpenSystemSettings: { coordinator.openSystemSettings() })
        case .settingsAbout:
            SettingsAboutView()
        case .shareGuide:
            ShareGuideView(onTryExample: { openTour(practice: true) })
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
                SourceTextView(extractedText: text, drafts: coordinator.drafts)
            }
        }
    }

    private var processingPlaceholder: some View {
        ProgressView("Preparing…")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .zuvanoContentBackground()
            .toolbar(.hidden, for: .navigationBar)
    }

    /// The only path from a picked photo to processing. Clearing first makes repeat taps no-ops.
    private func openTour(practice: Bool) {
        tourStartsWithPractice = practice
        showTour = true
    }

    /// Runs after the cover closes, so the photo picker or text entry never presents under it.
    private func finishTour(coordinator: AppFlowCoordinator) {
        guard let exit = tourExit else { return }
        tourExit = nil
        path.removeAll()
        switch exit {
        case .home: break
        case .paste(let text): coordinator.handlePastedText(text)
        case .photo: isPhotoPickerPresented = true
        case .typeText: coordinator.showHomeTextEntry()
        }
    }

    private func confirmPickedPhoto(coordinator: AppFlowCoordinator) {
        guard let photo = pickedPhoto, selectedPhotoItem == nil else { return }
        pickedPhoto = nil
        Task { await coordinator.startIntake(from: .pickedImage(photo.data)) }
    }

    private func setPickedPhoto(_ photo: PickedPhoto?) {
        withAnimation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.screen) { pickedPhoto = photo }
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
            // A share handoff may have started processing while the photo loaded.
            guard coordinator.flow == .home else { return }
            setPickedPhoto(PickedPhoto(data: data))
        } catch {
            selectedPhotoItem = nil
            coordinator.showPhotoImportError()
        }
    }
}
