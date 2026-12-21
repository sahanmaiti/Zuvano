import EventKit
import SwiftUI

/// Settings root (Figma `9:1068`): preferences, about, then Access & feedback and About & support.
struct SettingsView: View {
    @AppStorage(ZuvanoAppearance.preferenceKey) private var appearance = ZuvanoAppearance.system
    let onViewIntroduction: () -> Void

    var body: some View {
        SettingsPage(title: "Settings") {
            SettingsGroup(title: "Preferences") {
                Menu {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(ZuvanoAppearance.allCases) { Text($0.title).tag($0) }
                    }
                } label: {
                    ZuvanoRow(systemImage: "moon", title: "Appearance", value: appearance.title, showsChevron: true)
                }
                .accessibilityLabel("Appearance")
                .accessibilityValue(appearance.title)
                .accessibilityHint("Choose System, Morning or Midnight.")
                SettingsLink(route: .settingsPrivacy, systemImage: "checkmark.shield", title: "Privacy")
                SettingsLink(route: .recents, systemImage: "clock.arrow.circlepath", title: "Recently saved")
            }

            SettingsGroup(title: "About Zuvano") {
                Button(action: onViewIntroduction) {
                    ZuvanoRow(systemImage: "book", title: "View introduction", showsChevron: true)
                }
                .buttonStyle(ZuvanoCardButtonStyle())
                .accessibilityHint("Opens a short practice with an example.")
                SettingsLink(route: .shareGuide, systemImage: "square.and.arrow.up", title: "Share from other apps")
            }

            SettingsGroup(title: nil) {
                SettingsLink(route: .settingsAccess, systemImage: "iphone", title: "Access & feedback")
                if !ZuvanoExternalLinks.current.isEmpty {
                    SettingsLink(route: .settingsAbout, systemImage: "info.circle", title: "About & support")
                }
            }

            Text("Zuvano")
                .zuvanoTextStyle(.section)
                .foregroundStyle(ZuvanoColors.ink)
                .frame(maxWidth: .infinity)
                .padding(.top, 36)
                .accessibilityHidden(true)
        }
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
}
