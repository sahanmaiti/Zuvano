import SwiftUI

/// The end of a review where every kept item was saved: "All set." under the arrival lake for one or two
/// items (Figma `6:331`, `8:1153`, `8:1201`), a "Saved plans" list for more (`98:10410`).
struct SavedPlansView: View {
    let saved: [ActionDraftSnapshot]
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var appeared = false

    var body: some View {
        Group {
            if saved.count <= 2 {
                allSet
            } else {
                savedList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { appeared = true }
    }

    // MARK: All set

    private var allSet: some View {
        ScrollView {
            VStack(spacing: 0) {
                Image(decorative: "AlpineLakeArrival")
                    .resizable()
                    .scaledToFill()
                    .frame(height: 326)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .overlay(alignment: .bottom) {
                        UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32, style: .continuous)
                            .fill(ZuvanoColors.paper)
                            .frame(height: 20)
                    }
                    .overlay(alignment: .bottom) { checkBadge.offset(y: 14) }

                VStack(spacing: 0) {
                    Text("All set.")
                        .zuvanoTextStyle(.display)
                        .foregroundStyle(ZuvanoColors.ink)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 49)
                    Text(Self.subtitle(for: saved))
                        .zuvanoTextStyle(.copy)
                        .foregroundStyle(ZuvanoColors.body)
                        .multilineTextAlignment(.center)
                        .padding(.top, 12)

                    VStack(spacing: 0) {
                        ForEach(saved) { draft in
                            if draft.id != saved.first?.id {
                                Rectangle().fill(ZuvanoColors.line).frame(height: 1).padding(.leading, 60)
                            }
                            itemRow(draft)
                        }
                    }
                    .padding(.top, 41)

                    if typeSize.isAccessibilitySize { doneButton.padding(.top, 32) }
                }
                .padding(.horizontal, 24)
                .zuvanoEntrance(followsHeader: true)
            }
        }
        .ignoresSafeArea(edges: .top)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { doneButton }
        }
    }

    private var checkBadge: some View {
        Circle()
            .fill(ZuvanoColors.primary)
            .frame(width: 54, height: 54)
            .overlay(
                Image(systemName: "checkmark")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(ZuvanoColors.onPrimary)
            )
            .padding(7)
            .background(Circle().fill(ZuvanoColors.paper))
            .scaleEffect(appeared || reduceMotion ? 1 : 0.6)
            .opacity(appeared ? 1 : 0)
            .animation(reduceMotion ? ZuvanoMotion.fade : ZuvanoMotion.completion.delay(0.16), value: appeared)
            .accessibilityHidden(true)
    }

    private func itemRow(_ draft: ActionDraftSnapshot) -> some View {
        HStack(spacing: 14) {
            ZuvanoKindBadge(kind: draft.actionKind)
            VStack(alignment: .leading, spacing: 3) {
                Text(draft.title.isEmpty ? "Untitled" : draft.title)
                    .zuvanoTextStyle(.button)
                    .foregroundStyle(ZuvanoColors.ink)
                if let when = ZuvanoDateFormatting.whenLine(for: draft) {
                    Text(when)
                        .zuvanoTextStyle(.small)
                        .foregroundStyle(ZuvanoColors.body)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
    }

    // MARK: Saved plans (three or more)

    private var savedList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Saved plans")
                    .zuvanoTextStyle(.heading)
                    .foregroundStyle(ZuvanoColors.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 16)
                Label("Added to your iPhone", systemImage: "checkmark.circle")
                    .zuvanoTextStyle(.medium)
                    .foregroundStyle(ZuvanoColors.green)
                    .padding(.top, 28)

                VStack(spacing: 10) {
                    ForEach(saved) { draft in
                        HStack(spacing: 14) {
                            ZuvanoKindBadge(kind: draft.actionKind, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(draft.title.isEmpty ? "Untitled" : draft.title)
                                    .zuvanoTextStyle(.medium)
                                    .foregroundStyle(ZuvanoColors.ink)
                                Text("Added to \(draft.actionKind == .calendarEvent ? "Calendar" : "Reminders")")
                                    .zuvanoTextStyle(.small)
                                    .foregroundStyle(ZuvanoColors.body)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "checkmark.circle")
                                .foregroundStyle(ZuvanoColors.green)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 16)
                        .zuvanoOutlinedCard(cornerRadius: 18)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 36)
                .zuvanoEntrance(followsHeader: true)

                if typeSize.isAccessibilitySize { doneButton.padding(.horizontal, -24).padding(.top, 24) }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { doneButton }
        }
    }

    private var doneButton: some View {
        Button("Done", action: onDone)
            .buttonStyle(ZuvanoPrimaryButtonStyle())
            .accessibilityHint("Returns home and removes this conversation.")
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(ZuvanoColors.paper)
    }

    // MARK: Copy

    /// "Your event and reminder are saved.", "Your event is in Calendar.", "Your 2 reminders are in Reminders."
    nonisolated static func subtitle(for saved: [ActionDraftSnapshot]) -> String {
        let events = saved.filter { $0.actionKind == .calendarEvent }.count
        let reminders = saved.count - events
        switch (events, reminders) {
        case (1, 0): return "Your event is in Calendar."
        case (0, 1): return "Your reminder is in Reminders."
        case (_, 0): return "Your \(events) events are in Calendar."
        case (0, _): return "Your \(reminders) reminders are in Reminders."
        case (1, 1): return "Your event and reminder are saved."
        default: return "Your \(saved.count) plans are saved."
        }
    }
}
