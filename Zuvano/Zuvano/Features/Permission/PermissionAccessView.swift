import SwiftUI

/// Shown before the iOS prompts, only for the kinds being saved (Figma `6:259` both, `67:7878` Calendar only,
/// `67:7940` Reminders only). iOS owns the actual prompts; Continue hands over to them. iOS never asks twice,
/// so access that was already refused points to Settings instead.
struct PermissionAccessView: View {
    let needsCalendar: Bool
    let needsReminders: Bool
    let refusedKinds: Set<PermissionKind>
    /// The drafts waiting on this access, so the screen can say what is being saved.
    let drafts: [ActionDraftSnapshot]
    let onContinue: () -> Void
    let onOpenSettings: () -> Void
    let onCancel: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private var both: Bool { needsCalendar && needsReminders }
    /// Nothing here can be saved until access is turned on in Settings.
    private var allRefused: Bool { !refusedKinds.isEmpty && refusedKinds.count == (both ? 2 : 1) }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    if needsCalendar { ZuvanoKindBadge(kind: .calendarEvent, size: 68) }
                    if needsReminders { ZuvanoKindBadge(kind: .reminder, size: 68) }
                }
                .padding(.top, 72)
                .zuvanoEntrance()

                Text(title)
                    .zuvanoTextStyle(.heading)
                    .foregroundStyle(ZuvanoColors.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 36)
                Text(message)
                    .zuvanoTextStyle(.copy)
                    .foregroundStyle(ZuvanoColors.body)
                    .multilineTextAlignment(.center)
                    .padding(.top, 14)

                itemsCard
                    .padding(.top, 40)
                    .zuvanoEntrance(followsHeader: true)

                if typeSize.isAccessibilitySize { footer.padding(.horizontal, -20).padding(.top, 32) }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: onCancel, backSystemImage: "xmark")
                .background(ZuvanoColors.paper)
        }
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { footer }
        }
    }

    private var title: String {
        both ? "Save your plans" : needsCalendar ? "Add to Calendar?" : "Add to Reminders?"
    }

    private var message: String {
        if both { return "Zuvano needs access to add your plans to Calendar and Reminders." }
        let what = needsCalendar ? "Calendar" : "Reminders"
        let item = kindDrafts(needsCalendar ? .calendarEvent : .reminder).count == 1
            ? (needsCalendar ? "your event" : "your reminder")
            : (needsCalendar ? "your events" : "your reminders")
        return "Zuvano needs \(what) access to add \(item)."
    }

    // MARK: Items

    @ViewBuilder
    private var itemsCard: some View {
        if both {
            // One row per destination, naming what goes there.
            ZuvanoGroupedCard {
                destinationRow(.calendarEvent)
                destinationRow(.reminder)
            }
        } else {
            let items = kindDrafts(needsCalendar ? .calendarEvent : .reminder)
            ZuvanoGroupedCard {
                ForEach(items) { draft in
                    HStack(spacing: 14) {
                        ZuvanoKindBadge(kind: draft.actionKind)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(draft.title.isEmpty ? "Untitled" : draft.title)
                                .zuvanoTextStyle(.button)
                                .foregroundStyle(ZuvanoColors.ink)
                            if let when = ZuvanoDateFormatting.whenLine(for: draft) {
                                Text(when).zuvanoTextStyle(.small).foregroundStyle(ZuvanoColors.body)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(16)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func destinationRow(_ kind: ActionKind) -> some View {
        let isEvent = kind == .calendarEvent
        let titles = kindDrafts(kind).map { $0.title.isEmpty ? "Untitled" : $0.title }
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: isEvent ? "calendar" : "bell")
                .font(.system(size: 17))
                .foregroundStyle(isEvent ? ZuvanoColors.event : ZuvanoColors.link)
                .frame(width: 19)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(isEvent ? "Calendar" : "Reminders")
                    .zuvanoTextStyle(.medium)
                    .foregroundStyle(ZuvanoColors.ink)
                if !titles.isEmpty {
                    Text(titles.formatted(.list(type: .and)))
                        .zuvanoTextStyle(.small)
                        .foregroundStyle(ZuvanoColors.body)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .accessibilityElement(children: .combine)
    }

    private func kindDrafts(_ kind: ActionKind) -> [ActionDraftSnapshot] {
        drafts.filter { $0.actionKind == kind }
    }

    // MARK: Footer

    private var footnote: String {
        if refusedKinds.isEmpty {
            return both ? "Your iPhone will ask for each permission separately." : "Your iPhone will ask for access next."
        }
        if allRefused, both { return "Calendar and Reminders access is off. Turn it on in Settings, then come back." }
        let refused = refusedKinds.contains(.calendar) ? "Calendar" : "Reminders"
        return allRefused
            ? "\(refused) access is off. Turn it on in Settings, then come back."
            : "\(refused) access is off. Turn it on in Settings, or continue with the rest."
    }

    private var footer: some View {
        VStack(spacing: 16) {
            Text(footnote)
                .zuvanoTextStyle(.small)
                .foregroundStyle(ZuvanoColors.body)
                .multilineTextAlignment(.center)
            if allRefused {
                Button("Open Settings", action: onOpenSettings)
                    .buttonStyle(ZuvanoPrimaryButtonStyle())
                    .accessibilityHint("Opens Zuvano in the Settings app.")
            } else {
                Button("Continue", action: onContinue)
                    .buttonStyle(ZuvanoPrimaryButtonStyle())
                    .accessibilityHint(refusedKinds.isEmpty ? "Shows the iPhone access prompts." : "Saves what Zuvano has access to.")
                if !refusedKinds.isEmpty {
                    Button("Open Settings", action: onOpenSettings)
                        .buttonStyle(ZuvanoTextButtonStyle())
                        .accessibilityHint("Opens Zuvano in the Settings app.")
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(ZuvanoColors.paper)
    }
}
