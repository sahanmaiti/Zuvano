import EventKit
import SwiftUI

struct SettingsView: View {
    let onOpenSystemSettings: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(ZuvanoHaptics.preferenceKey) private var hapticsEnabled = true
    @State private var calendarStatus = PermissionDisplayStatus.current(for: .event)
    @State private var remindersStatus = PermissionDisplayStatus.current(for: .reminder)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZuvanoSpacing.section) {
                ZuvanoScreenHeader(title: "Settings")

                VStack(spacing: 12) {
                    accessRow(
                        title: "Calendar Access",
                        subtitle: "Choose a calendar and add events you approve.",
                        symbol: "calendar",
                        tint: ZuvanoColors.calendarTint,
                        status: calendarStatus
                    )
                    accessRow(
                        title: "Reminders Access",
                        subtitle: "Choose a list and add reminders you approve.",
                        symbol: "checklist",
                        tint: ZuvanoColors.reminderTint,
                        status: remindersStatus
                    )
                }

                Toggle("Haptic Feedback", isOn: $hapticsEnabled)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ZuvanoColors.primaryText)
                    .tint(ZuvanoColors.accent)
                    .zuvanoCard()
                    .accessibilityHint("Controls feedback from Zuvano. System controls use your device settings.")

                privacyLine

                let links = ZuvanoExternalLinks.current
                if !links.isEmpty {
                    VStack(spacing: 12) {
                        ForEach(links) { link in
                            externalLink(link)
                        }
                    }
                }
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
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 14))
        return Button(action: onOpenSystemSettings) {
            layout {
                ZuvanoIconTile(systemImage: symbol, tint: tint)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(ZuvanoColors.primaryText)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(ZuvanoColors.secondaryText)
                        .multilineTextAlignment(.leading)
                }

                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }

                Text(status.label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(status.color)
                    .contentTransition(.opacity)
                    .animation(ZuvanoMotion.emphasis, value: status)
            }
            .zuvanoCard()
        }
        .buttonStyle(ZuvanoCardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(status.accessibilityDescription).")
        .accessibilityHint("Opens Settings to change access.")
    }

    private func externalLink(_ link: ZuvanoExternalLinks.Link) -> some View {
        Link(destination: link.url) {
            HStack(spacing: 14) {
                ZuvanoIconTile(systemImage: link.systemImage, tint: ZuvanoColors.accent)
                Text(link.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ZuvanoColors.primaryText)
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ZuvanoColors.tertiaryText)
            }
            .zuvanoCard()
        }
        .accessibilityHint(link.accessibilityHint)
    }

    private var privacyLine: some View {
        Label {
            Text("Extraction happens on your device. Screenshots and text are not uploaded to Zuvano. You decide what gets saved. A place is sent to Apple Maps only if you choose Show map. Saved items can sync with the account for that calendar or reminder list.")
                .font(.footnote)
                .foregroundStyle(ZuvanoColors.secondaryText)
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
    case needsFullAccess
    case denied
    case notDetermined

    static func current(for entityType: EKEntityType) -> PermissionDisplayStatus {
        switch EKEventStore.authorizationStatus(for: entityType) {
        case .fullAccess, .authorized:
            return .allowed
        case .writeOnly:
            return .needsFullAccess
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
        case .needsFullAccess: "Limited"
        case .denied: "Off"
        case .notDetermined: "Not set"
        }
    }

    var accessibilityDescription: String {
        switch self {
        case .allowed: "Allowed"
        case .needsFullAccess: "Limited. Full access is required to choose a list and add items you approve."
        case .denied: "Off"
        case .notDetermined: "Not set"
        }
    }

    var color: Color {
        switch self {
        case .allowed: ZuvanoColors.success
        case .needsFullAccess: ZuvanoColors.error
        case .denied: ZuvanoColors.error
        case .notDetermined: ZuvanoColors.secondaryText
        }
    }
}
