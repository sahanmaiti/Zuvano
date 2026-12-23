import CoreLocation
import MapKit
import SwiftUI

/// One found item (Figma `43:3968` event, `43:4057` details, `43:4140` reminder; map `43:4272`–`43:4451`;
/// adding `43:4540`; unknown outcome `43:4719`).
struct ActionDetailView: View {
    let draft: ActionDraftSnapshot
    let hasSourceText: Bool
    let onCreate: () -> Void
    let onRetry: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab = 0
    @State private var mapLookup: MapLookup = .idle
    @State private var geocodeTask: Task<Void, Never>?

    var body: some View {
        Group {
            if DraftExecutionEligibility.requiresCheckingDestination(draft) {
                checkDestination
            } else {
                detail
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .onDisappear {
            geocodeTask?.cancel()
            if case .loading = mapLookup {
                mapLookup = .idle
            }
        }
    }

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 14) {
                    ZuvanoKindBadge(kind: draft.actionKind, size: 38)
                    Text(draft.title.isEmpty ? "Untitled" : draft.title)
                        .zuvanoTextStyle(.title)
                        .foregroundStyle(ZuvanoColors.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.top, 12)

                ZuvanoSegmentedControl(selection: $selectedTab, titles: [isEvent ? "Event" : "Reminder", "Details"])
                    .padding(.top, 20)

                ZStack(alignment: .top) {
                    if selectedTab == 0 {
                        scheduleTab.transition(ZuvanoMotion.replacement)
                    } else {
                        detailsTab.transition(ZuvanoMotion.replacement)
                    }
                }
                .animation(reduceMotion ? nil : ZuvanoMotion.emphasis, value: selectedTab)
                .padding(.top, 20)

                // At accessibility sizes a pinned footer would cover most of the screen.
                if typeSize.isAccessibilitySize {
                    bottomBar.padding(.horizontal, -20).padding(.top, 24)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(title: isEvent ? "Calendar event" : "Reminder", onBack: { dismiss() })
                .background(ZuvanoColors.paper)
        }
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { bottomBar }
        }
    }

    // MARK: Event / Reminder tab

    private var scheduleTab: some View {
        VStack(spacing: 12) {
            ZuvanoGroupedCard {
                if let start = draft.when?.startDate {
                    field("calendar", isEvent ? "Date" : "Due", ZuvanoDateFormatting.dayText(for: start))
                    field("clock", "Time", timeText(start: start))
                } else {
                    field("calendar", isEvent ? "Date" : "Due", isEvent ? "Not set" : "No due date")
                }
                if let location {
                    field("mappin.and.ellipse", "Location", location)
                }
                if let notes = draft.notes, !notes.isEmpty {
                    field("text.alignleft", "Notes", notes)
                }
            }

            if isFailed {
                ZuvanoNoticeCard(
                    systemImage: "exclamationmark.triangle",
                    text: "The \(isEvent ? "event" : "reminder") couldn’t be added. "
                        + (draft.executionError == .permissionDenied ? "Check \(destinationName) access and try again." : "Try again in a moment."),
                    isWarning: true
                )
            }

            if location != nil, isEvent {
                mapCard
                    .animation(reduceMotion ? nil : ZuvanoMotion.content, value: mapLookup)
            }
        }
    }

    private func field(_ icon: String, _ title: String, _ value: String) -> some View {
        ZuvanoRow(systemImage: icon, title: title, value: value, minHeight: 44)
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
    }

    private func timeText(start: Date) -> String {
        guard let when = draft.when, !when.allDay else { return "All day" }
        let range = ZuvanoDateFormatting.timeRange(start: start, end: when.endDate)
        return draft.ambiguous || when.ambiguous ? "About \(range)" : range
    }

    private var location: String? {
        guard let location = draft.location?.trimmingCharacters(in: .whitespacesAndNewlines), !location.isEmpty else { return nil }
        return location
    }

    // MARK: Map

    /// The address goes to Apple Maps only after "Show map" (privacy rule); saving never needs it.
    @ViewBuilder
    private var mapCard: some View {
        switch mapLookup {
        case .idle:
            mapPrompt(icon: "map", title: "Show map",
                      detail: "This sends the address to Apple Maps. You can save without a map.",
                      action: requestMapLookup)
        case .loading:
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ProgressView().tint(ZuvanoColors.link)
                    Text("Looking up this place…")
                        .zuvanoTextStyle(.link)
                        .foregroundStyle(ZuvanoColors.link)
                }
                Text("Checking the address with Apple Maps.")
                    .zuvanoTextStyle(.small)
                    .foregroundStyle(ZuvanoColors.body)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .zuvanoOutlinedCard()
            .accessibilityElement(children: .combine)
        case .failed:
            mapPrompt(icon: "map", title: "Try again",
                      detail: "Apple Maps couldn’t find this place. You can still add the \(isEvent ? "event" : "reminder").",
                      action: requestMapLookup)
        case .resolved(let placemark):
            locationMap(placemark)
        }
    }

    private func mapPrompt(icon: String, title: String, detail: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: action) {
                Label(title, systemImage: icon)
                    .zuvanoTextStyle(.link)
                    .foregroundStyle(ZuvanoColors.link)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Sends this address to Apple Maps. Saving does not require a map.")
            Text(detail)
                .zuvanoTextStyle(.small)
                .foregroundStyle(ZuvanoColors.body)
                .padding(.top, -8)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .padding(.top, 4)
        .zuvanoOutlinedCard()
    }

    private func locationMap(_ placemark: ResolvedPlacemark) -> some View {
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
                .tint(ZuvanoColors.event)
        }
        .frame(height: 140)
        .clipShape(RoundedRectangle(cornerRadius: ZuvanoRadius.card, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel("Map of \(draft.location ?? "the location")")
    }

    // MARK: Details tab

    private var detailsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZuvanoGroupedCard {
                if let person = draft.person, !person.isEmpty {
                    field("person", "Person", person)
                }
                field("clock", "Timing", draft.ambiguous || draft.when?.ambiguous == true ? "Approximate" : "Exact")
            }

            if !draft.sourcePhrase.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("From the message")
                        .zuvanoTextStyle(.caption)
                        .foregroundStyle(ZuvanoColors.body)
                    Text("“\(draft.sourcePhrase)”")
                        .zuvanoTextStyle(.detail)
                        .foregroundStyle(ZuvanoColors.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
                .zuvanoOutlinedCard()
            }

            if hasSourceText {
                NavigationLink("View original message", value: ZuvanoRoute.sourceText)
                    .buttonStyle(ZuvanoTextButtonStyle())
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.top, 8)
            }
        }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        let stacked = typeSize.isAccessibilitySize
        // At accessibility sizes the two buttons stack, the main action first.
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            if stacked { primaryAction.transition(.opacity) }
            if !isExecuted && !isExecuting {
                NavigationLink("Edit", value: ZuvanoRoute.editDraft(draft.id))
                    .buttonStyle(ZuvanoSecondaryButtonStyle())
                    .frame(maxWidth: stacked ? .infinity : 96)
            }
            if !stacked { primaryAction.transition(.opacity) }
        }
        .animation(reduceMotion ? nil : ZuvanoMotion.content, value: draft.executionState)
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(ZuvanoColors.paper)
    }

    @ViewBuilder
    private var primaryAction: some View {
        if isExecuted {
            VStack(spacing: 4) {
                Label {
                    Text("Added to \(destinationName)")
                        .zuvanoTextStyle(.button)
                        .foregroundStyle(ZuvanoColors.ink)
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(ZuvanoColors.green)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                Button("Done") { dismiss() }
                    .buttonStyle(ZuvanoPrimaryButtonStyle())
                    .accessibilityHint("Returns to your plans.")
            }
            .transition(ZuvanoMotion.checkmark(reduced: reduceMotion)
                .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.completion))
        } else if isExecuting {
            Button("Adding…") {}
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: false))
                .disabled(true)
        } else if isFailed {
            Button("Try again", action: onRetry)
                .buttonStyle(ZuvanoPrimaryButtonStyle())
        } else {
            let canCreate = DraftValidator.canCreate(draft)
            Button("Add to \(destinationName)", action: onCreate)
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: canCreate))
                .disabled(!canCreate)
                .accessibilityHint(canCreate ? "Adds this item to \(destinationName)." : (DraftValidator.validationFootnote(for: draft) ?? ""))
        }
    }

    // MARK: Unknown outcome

    /// The write was interrupted with no native ID: never offer a retry, only a check (Figma `43:4719`).
    private var checkDestination: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(ZuvanoColors.sand)
                        .frame(width: 60, height: 60)
                        .overlay(
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 26, weight: .medium))
                                .foregroundStyle(ZuvanoColors.warningInk)
                        )
                        .accessibilityHidden(true)
                        .padding(.top, 36)
                    Text("Check \(destinationName)")
                        .zuvanoTextStyle(.section)
                        .foregroundStyle(ZuvanoColors.ink)
                        .multilineTextAlignment(.center)
                        .padding(.top, 40)
                        .accessibilityAddTraits(.isHeader)
                    Text("The save was interrupted. The \(isEvent ? "event" : "reminder") may already be in \(destinationName).")
                        .zuvanoTextStyle(.detail)
                        .foregroundStyle(ZuvanoColors.body)
                        .multilineTextAlignment(.center)
                        .padding(.top, 16)
                    HStack(spacing: 14) {
                        ZuvanoKindBadge(kind: draft.actionKind, size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(draft.title.isEmpty ? "Untitled" : draft.title)
                                .zuvanoTextStyle(.button)
                                .foregroundStyle(ZuvanoColors.ink)
                            if let when = ZuvanoDateFormatting.whenLine(for: draft) {
                                Text(when).zuvanoTextStyle(.small).foregroundStyle(ZuvanoColors.body)
                            }
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundStyle(ZuvanoColors.warningInk)
                            .accessibilityHidden(true)
                    }
                    .padding(16)
                    .zuvanoOutlinedCard()
                    .accessibilityElement(children: .combine)
                    .padding(.top, 40)
                    ZuvanoNoticeCard(text: "Check \(destinationName) before adding the same \(isEvent ? "event" : "reminder") again.")
                        .padding(.top, 16)
                }
                .padding(.horizontal, 20)
            }
            Button("Done") { dismiss() }
                .buttonStyle(ZuvanoPrimaryButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
        }
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() }, backSystemImage: "xmark")
        }
    }

    // MARK: State

    private var isEvent: Bool { draft.actionKind == .calendarEvent }

    private var destinationName: String { isEvent ? "Calendar" : "Reminders" }

    private var isExecuted: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executed && draft.nativeIdentifier != nil
    }

    private var isExecuting: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executing
    }

    private var isFailed: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .failed
    }

    private func requestMapLookup() {
        switch mapLookup {
        case .loading, .resolved:
            return
        case .idle, .failed:
            break
        }
        guard let location = draft.location?.trimmingCharacters(in: .whitespacesAndNewlines),
              !location.isEmpty,
              let request = MKGeocodingRequest(addressString: location) else {
            mapLookup = .failed
            return
        }
        geocodeTask?.cancel()
        mapLookup = .loading
        geocodeTask = Task {
            let mapItems = try? await request.mapItems
            if Task.isCancelled { return }
            if let mapItem = mapItems?.first {
                mapLookup = .resolved(
                    ResolvedPlacemark(coordinate: mapItem.location.coordinate, subtitle: nil)
                )
            } else {
                mapLookup = .failed
            }
        }
    }
}

private enum MapLookup: Equatable {
    case idle
    case loading
    case failed
    case resolved(ResolvedPlacemark)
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
