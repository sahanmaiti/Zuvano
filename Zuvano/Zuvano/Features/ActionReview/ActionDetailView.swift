import CoreLocation
import MapKit
import SwiftUI

struct ActionDetailView: View {
    let draft: ActionDraftSnapshot
    let hasSourceText: Bool
    let onCreate: () -> Void
    let onRetry: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab = 0
    @State private var mapLookup: MapLookup = .idle
    @State private var geocodeTask: Task<Void, Never>?

    private var validationConcern: DraftValidationConcern {
        DraftValidator.validationConcern(for: draft)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: ZuvanoSpacing.section) {
                    header

                    ZuvanoSegmentedControl(selection: $selectedTab, titles: ["Event", "Details"])

                    ZStack(alignment: .top) {
                        if selectedTab == 0 {
                            eventCard.transition(ZuvanoMotion.replacement)
                        } else {
                            detailsCard.transition(ZuvanoMotion.replacement)
                        }
                    }
                    .animation(reduceMotion ? nil : ZuvanoMotion.emphasis, value: selectedTab)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }

            bottomBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() })
        }
        .onDisappear {
            geocodeTask?.cancel()
            if case .loading = mapLookup {
                mapLookup = .idle
            }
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
            if let location = draft.location, !location.isEmpty {
                row(label: "Location", value: location)
                locationLookup
                Divider().padding(.leading, 16)
            }
            row(label: "Notes", value: draft.notes?.isEmpty == false ? draft.notes! : "—")
        }
        .zuvanoCard(padding: 4)
    }

    @ViewBuilder
    private var locationLookup: some View {
        switch mapLookup {
        case .idle:
            mapRequestButton(title: "Show map", action: requestMapLookup)
            mapDisclosure("Sends this address to Apple Maps.")
        case .loading:
            HStack(spacing: 8) {
                ProgressView()
                Text("Looking up this place with Apple Maps.")
                    .font(.caption)
                    .foregroundStyle(ZuvanoColors.secondaryText)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
            .accessibilityElement(children: .combine)
        case .failed:
            mapRequestButton(title: "Try again", action: requestMapLookup)
            mapDisclosure("Apple Maps couldn't find that place. You can still save without a map.")
        case .resolved(let placemark):
            locationMap(placemark)
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
        }
    }

    private func mapRequestButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ZuvanoColors.accent)
                Spacer()
                Image(systemName: "map")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ZuvanoColors.tertiaryText)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Sends this address to Apple Maps. Saving does not require a map.")
    }

    private func mapDisclosure(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(ZuvanoColors.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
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
        .accessibilityHidden(true)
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
            if draft.ambiguous || draft.when?.ambiguous == true {
                row(label: "Timing", value: "Approximate — check before adding")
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

    private func row(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.body)
                .foregroundStyle(ZuvanoColors.secondaryText)
            Spacer(minLength: 16)
            Text(value)
                .font(.body.weight(.medium))
                .foregroundStyle(ZuvanoColors.primaryText)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if !isExecuted {
                NavigationLink(value: ZuvanoRoute.editDraft(draft.id)) {
                    Text("Edit")
                }
                .buttonStyle(ZuvanoSecondaryButtonStyle())
                .frame(maxWidth: 140)
            }

            primaryAction
                .transition(.opacity)
        }
        .animation(reduceMotion ? nil : ZuvanoMotion.content, value: draft.executionState)
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var primaryAction: some View {
        if isExecuted {
            Label {
                Text("Added to \(destinationName)")
                    .foregroundStyle(ZuvanoColors.primaryText)
            } icon: {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(ZuvanoColors.success)
            }
                .transition(ZuvanoMotion.checkmark(reduced: reduceMotion)
                    .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.completion))
                .font(.headline)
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
            Label("Check \(destinationName)", systemImage: "exclamationmark.circle")
                .font(.headline)
                .foregroundStyle(ZuvanoColors.secondaryText)
                .frame(maxWidth: .infinity, minHeight: 54)
                .accessibilityHint("The save may have completed before it was interrupted.")
        } else if isFailed {
            Button("Try Again", action: onRetry)
                .buttonStyle(ZuvanoPrimaryButtonStyle())
        } else {
            Button(addTitle, action: onCreate)
                .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: DraftValidator.canCreate(draft)))
                .disabled(!DraftValidator.canCreate(draft))
                .accessibilityHint(
                    DraftValidator.canCreate(draft)
                        ? "Adds this item to \(destinationName)."
                        : (DraftValidator.validationFootnote(for: draft) ?? "")
                )
        }
    }

    private var addTitle: String {
        draft.actionKind == .calendarEvent ? "Add to Calendar" : "Add Reminder"
    }

    private var destinationName: String {
        draft.actionKind == .calendarEvent ? "Calendar" : "Reminders"
    }

    private var isExecuted: Bool {
        draft.confirmationState == .confirmed && draft.executionState == .executed && draft.nativeIdentifier != nil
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
