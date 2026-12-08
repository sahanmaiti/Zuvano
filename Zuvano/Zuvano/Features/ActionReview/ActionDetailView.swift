import CoreLocation
import MapKit
import SwiftUI

struct ActionDetailView: View {
    let draft: ActionDraftSnapshot
    let hasSourceText: Bool
    let destinationName: String?
    let onCreate: () -> Void
    let onRetry: () -> Void
    let onAddAgain: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedTab = 0
    @State private var resolvedPlacemark: ResolvedPlacemark?
    @State private var geocodeTask: Task<Void, Never>?
    @State private var isLookingUpLocation = false
    @State private var locationLookupFailed = false
    @State private var showAddAgainConfirmation = false

    private var validationConcern: DraftValidationConcern {
        DraftValidator.validationConcern(for: draft)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: ZuvanoSpacing.section) {
                    header

                    ZuvanoSegmentedControl(selection: $selectedTab, titles: ["Event", "Details"])

                    if selectedTab == 0 {
                        eventCard
                    } else {
                        detailsCard
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }

            if let failureMessage {
                Text(failureMessage)
                    .font(.footnote)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 8)
            }

            bottomBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() })
        }
        .onDisappear { geocodeTask?.cancel() }
        .confirmationDialog(
            "Only add again if it's missing",
            isPresented: $showAddAgainConfirmation,
            titleVisibility: .visible
        ) {
            Button("Add Again", action: onAddAgain)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The last save was interrupted and may have finished. Open \(destinationApp) and look for “\(draft.title)” first, or you could get a duplicate.")
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            ZuvanoIconTile(
                systemImage: ZuvanoDraftVisual.symbol(for: draft),
                tint: ZuvanoDraftVisual.tint(for: draft),
                size: 64,
                cornerRadius: ZuvanoRadius.largeTile
            )
            Text(draft.title.isEmpty ? "Untitled" : draft.title)
                .font(.title.bold())
                .foregroundStyle(ZuvanoColors.primaryText)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    // MARK: Event tab

    private var eventCard: some View {
        VStack(spacing: 0) {
            if let dateText = dateText {
                row(label: "Date", value: dateText)
                Divider().padding(.leading, 16)
            }
            if let timeText = timeText {
                row(label: "Time", value: timeText)
                Divider().padding(.leading, 16)
            }
            if draft.confidence == .low {
                row(label: "Check", value: "Zuvano isn't sure this is for you")
                Divider().padding(.leading, 16)
            } else if draft.ambiguous || draft.when?.ambiguous == true {
                row(label: "Timing", value: "Approximate. Check before adding")
                Divider().padding(.leading, 16)
            }
            if let location = draft.location, !location.isEmpty {
                row(label: "Location", value: location)
                if let placemark = resolvedPlacemark {
                    locationMap(placemark)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 14)
                } else {
                    locationLookupButton
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                }
                Divider().padding(.leading, 16)
            }
            row(label: "Notes", value: draft.notes?.isEmpty == false ? draft.notes! : "—")
            Divider().padding(.leading, 16)
            row(label: "Adds to", value: destinationName ?? (draft.actionKind == .calendarEvent ? "Default calendar" : "Default list"))
        }
        .zuvanoCard(padding: 4)
    }

    /// Looking up a place sends the location text to Apple Maps, so it only happens on request.
    private var locationLookupButton: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button(action: lookUpLocation) {
                HStack(spacing: 8) {
                    if isLookingUpLocation {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "map")
                    }
                    Text(isLookingUpLocation ? "Looking Up…" : "Show on Map")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ZuvanoColors.accent)
                .frame(minHeight: ZuvanoSpacing.minimumTouchTarget)
            }
            .buttonStyle(.plain)
            .disabled(isLookingUpLocation)
            .accessibilityHint("Looks up this place with Apple Maps.")

            Text(locationLookupFailed ? "Couldn't find this place on the map." : "Uses Apple Maps to look up this place.")
                .font(.caption)
                .foregroundStyle(ZuvanoColors.tertiaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func locationMap(_ placemark: ResolvedPlacemark) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Map(
                initialPosition: .region(
                    MKCoordinateRegion(
                        center: placemark.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                    )
                ),
                interactionModes: []
            ) {
                Marker(draft.location ?? "", coordinate: placemark.coordinate)
                    .tint(ZuvanoColors.calendarTint)
            }
            .frame(height: 130)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            if let subtitle = placemark.subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .padding(.top, 6)
            }
        }
        .padding(.top, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Map of \(draft.location ?? "this place")")
    }

    // MARK: Details tab

    private var detailsCard: some View {
        VStack(spacing: 0) {
            row(label: "Type", value: draft.actionKind == .calendarEvent ? "Calendar Event" : "Reminder")
            Divider().padding(.leading, 16)
            if let person = draft.person, !person.isEmpty {
                row(label: "Person", value: person)
                Divider().padding(.leading, 16)
            }
            if !draft.sourcePhrase.isEmpty {
                row(label: "From", value: "“\(draft.sourcePhrase)”")
                if hasSourceText { Divider().padding(.leading, 16) }
            }
            if hasSourceText {
                NavigationLink(value: ZuvanoRoute.sourceText) {
                    HStack {
                        Text("View Source Text")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(ZuvanoColors.accent)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(ZuvanoColors.tertiaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
            }
        }
        .zuvanoCard(padding: 4)
    }

    @ViewBuilder
    private func row(label: String, value: String) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    rowLabel(label)
                    rowValue(value, alignment: .leading)
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    rowLabel(label)
                    Spacer(minLength: 16)
                    rowValue(value, alignment: .trailing)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    private func rowLabel(_ label: String) -> some View {
        Text(label)
            .font(.body)
            .foregroundStyle(ZuvanoColors.secondaryText)
    }

    private func rowValue(_ value: String, alignment: TextAlignment) -> some View {
        Text(value)
            .font(.body.weight(.medium))
            .foregroundStyle(ZuvanoColors.primaryText)
            .multilineTextAlignment(alignment)
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    editButton
                    primaryAction
                }
            } else {
                HStack(spacing: 12) {
                    if DraftExecutionEligibility.isEditable(draft) {
                        editButton
                            .frame(maxWidth: 140)
                    }
                    primaryAction
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var editButton: some View {
        if DraftExecutionEligibility.isEditable(draft) {
            NavigationLink(value: ZuvanoRoute.editDraft(draft.id)) {
                Text("Edit")
            }
            .buttonStyle(ZuvanoSecondaryButtonStyle())
        }
    }

    @ViewBuilder
    private var primaryAction: some View {
        if isExecuted {
            Label("Added to \(destinationApp)", systemImage: "checkmark.circle.fill")
                .font(.headline)
                .foregroundStyle(ZuvanoColors.success)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 54)
        } else if isExecuting {
            Button(action: {}) {
                HStack(spacing: 8) {
                    ProgressView().tint(Color(.systemBackground))
                    Text("Adding…")
                }
            }
            .buttonStyle(ZuvanoPrimaryButtonStyle())
            .disabled(true)
        } else if DraftExecutionEligibility.requiresCheckingDestination(draft) {
            Button("Add Again") { showAddAgainConfirmation = true }
                .buttonStyle(ZuvanoSecondaryButtonStyle())
                .accessibilityHint("The save may have finished before it was interrupted. Check \(destinationApp) before adding again.")
        } else if isFailed {
            Button("Try Again", action: onRetry)
                .buttonStyle(ZuvanoPrimaryButtonStyle())
        } else {
            Button(addTitle, action: onCreate)
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: canAdd))
                .disabled(!canAdd)
                .accessibilityHint(
                    canAdd
                        ? "Adds this item to \(destinationApp)."
                        : (DraftValidator.validationFootnote(for: draft) ?? "")
                )
        }
    }

    private var canAdd: Bool {
        DraftExecutionEligibility.isAddable(draft)
    }

    private var addTitle: String {
        draft.actionKind == .calendarEvent ? "Add to Calendar" : "Add Reminder"
    }

    private var destinationApp: String {
        draft.actionKind == .calendarEvent ? "Calendar" : "Reminders"
    }

    private var failureMessage: String? {
        if DraftExecutionEligibility.isAwaitingExecution(draft) {
            return "Not added yet. If \(destinationApp) access is off, allow Full Access in Settings, then tap \(addTitle)."
        }
        guard isFailed else { return nil }
        switch draft.executionError {
        case .permissionDenied:
            return "\(destinationApp) access is off. Allow Full Access in Settings, then try again."
        case .noWritableCalendar:
            return "Your default calendar can't be changed. Choose a different default calendar in Settings, then try again."
        case .noWritableReminderList:
            return "Your default Reminders list can't be changed. Choose a different default list in Settings, then try again."
        case .interrupted:
            return "The last save was interrupted. It may already be in \(destinationApp)."
        case .persistenceFailed:
            return "It was added to \(destinationApp), but Zuvano couldn't record that. Try again to finish without adding it twice."
        default:
            return "Couldn't add this to \(destinationApp)."
        }
    }

    private var isExecuted: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executed
    }

    private var isExecuting: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executing
    }

    private var isFailed: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .failed
    }

    private var dateText: String? {
        guard let start = draft.when?.startDate else { return nil }
        return ZuvanoDateFormatting.fullDayText(for: start)
    }

    private var timeText: String? {
        guard let when = draft.when, let start = when.startDate, !when.allDay else { return nil }
        return ZuvanoDateFormatting.timeRange(start: start, end: when.endDate)
    }

    private func lookUpLocation() {
        guard resolvedPlacemark == nil,
              let location = draft.location,
              !location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let request = MKGeocodingRequest(addressString: location) else {
            locationLookupFailed = true
            return
        }
        geocodeTask?.cancel()
        isLookingUpLocation = true
        locationLookupFailed = false
        geocodeTask = Task {
            defer { isLookingUpLocation = false }
            guard let mapItems = try? await request.mapItems,
                  let mapItem = mapItems.first else {
                if !Task.isCancelled { locationLookupFailed = true }
                return
            }
            if Task.isCancelled { return }
            resolvedPlacemark = ResolvedPlacemark(
                coordinate: mapItem.location.coordinate,
                subtitle: nil
            )
        }
    }
}

struct ResolvedPlacemark: Equatable {
    var coordinate: CLLocationCoordinate2D
    var subtitle: String?

    static func == (lhs: ResolvedPlacemark, rhs: ResolvedPlacemark) -> Bool {
        lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
            && lhs.subtitle == rhs.subtitle
    }
}
