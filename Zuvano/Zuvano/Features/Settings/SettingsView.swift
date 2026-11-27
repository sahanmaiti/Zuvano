import EventKit
import SwiftUI

struct SettingsView: View {
    let onOpenSystemSettings: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var calendarStatus = PermissionDisplayStatus.current(for: .event)
    @State private var remindersStatus = PermissionDisplayStatus.current(for: .reminder)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZuvanoSpacing.section) {
                ZuvanoScreenHeader(title: "Settings")

                VStack(spacing: 12) {
                    accessRow(
                        title: "Calendar Access",
                        subtitle: "Add events to your Apple Calendar.",
                        symbol: "calendar",
                        tint: ZuvanoColors.calendarTint,
                        status: calendarStatus
                    )
                    accessRow(
                        title: "Reminders Access",
                        subtitle: "Add tasks and reminders to your Apple Reminders.",
                        symbol: "checklist",
                        tint: ZuvanoColors.reminderTint,
                        status: remindersStatus
                    )
                }

                privacyLine
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, ZuvanoSpacing.emptyStateVertical)
        }
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() })
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshStatuses() }
        }
    }

    private func accessRow(
        title: String,
        subtitle: String,
        symbol: String,
        tint: Color,
        status: PermissionDisplayStatus
    ) -> some View {
        Button(action: onOpenSystemSettings) {
            HStack(spacing: 14) {
                ZuvanoIconTile(systemImage: symbol, tint: tint)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(ZuvanoColors.primaryText)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(ZuvanoColors.secondaryText)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 8)

                Text(status.label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(status.color)
            }
            .zuvanoCard()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(status.label).")
        .accessibilityHint("Opens Settings to change access.")
    }

    private var privacyLine: some View {
        Label {
            Text("Your data stays on your device. Zuvano only uses access to add items you approve.")
                .font(.footnote)
                .foregroundStyle(ZuvanoColors.tertiaryText)
                .multilineTextAlignment(.center)
        } icon: {
            Image(systemName: "lock.fill")
                .font(.caption2)
                .foregroundStyle(ZuvanoColors.tertiaryText)
        }
        .labelStyle(.titleAndIcon)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func refreshStatuses() {
        calendarStatus = .current(for: .event)
        remindersStatus = .current(for: .reminder)
    }
}

enum PermissionDisplayStatus {
    case allowed
    case denied
    case notDetermined

    static func current(for entityType: EKEntityType) -> PermissionDisplayStatus {
        switch EKEventStore.authorizationStatus(for: entityType) {
        case .fullAccess, .writeOnly, .authorized:
            return .allowed
        case .denied, .restricted:
            return .denied
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .notDetermined
        }
    }

    var label: String {
        switch self {
        case .allowed: "Allowed"
        case .denied: "Off"
        case .notDetermined: "Not set"
        }
    }

    var color: Color {
        switch self {
        case .allowed: ZuvanoColors.success
        case .denied: ZuvanoColors.error
        case .notDetermined: ZuvanoColors.secondaryText
        }
    }
}
