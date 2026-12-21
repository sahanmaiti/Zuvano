import EventKit
import SwiftUI

// MARK: - Page scaffolding

/// A pushed Settings page: back button, heading, scrolling content and an optional pinned footer.
struct SettingsPage<Content: View, Footer: View>: View {
    var title: String?
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer
    @Environment(\.dismiss) private var dismiss

    init(title: String?, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer = { EmptyView() }) {
        self.title = title
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let title {
                    ZuvanoScreenHeader(title: title).padding(.top, 14)
                }
                content
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() }).background(ZuvanoColors.paper)
        }
        .safeAreaInset(edge: .bottom) {
            // A padded, filled EmptyView becomes a full-screen paper inset that hides the content.
            if Footer.self != EmptyView.self {
                footer.padding(.horizontal, 24).padding(.bottom, 8).background(ZuvanoColors.paper)
            }
        }
    }
}

/// Overline title, grouped card and an optional note under it (Figma settings groups).
struct SettingsGroup<Rows: View>: View {
    let title: String?
    var footnote: String?
    @ViewBuilder var rows: Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                ZuvanoSectionLabel(title: title)
                    .padding(.top, 42)
                    .padding(.bottom, 15)
            }
            ZuvanoGroupedCard { rows }
                .padding(.top, title == nil ? 23 : 0)
            if let footnote {
                Text(footnote)
                    .zuvanoTextStyle(.small)
                    .foregroundStyle(ZuvanoColors.body)
                    .padding(.horizontal, 6)
                    .padding(.top, 17)
            }
        }
    }
}

/// A row that pushes another page.
struct SettingsLink: View {
    let route: ZuvanoRoute
    let systemImage: String
    let title: String

    var body: some View {
        NavigationLink(value: route) {
            ZuvanoRow(systemImage: systemImage, title: title, showsChevron: true)
        }
        .buttonStyle(ZuvanoCardButtonStyle())
    }
}

/// Trailing "opens outside Zuvano" mark (Figma `Icon / external`).
private struct ExternalMark: View {
    var body: some View {
        Image(systemName: "arrow.up.right.square")
            .font(.system(size: 15))
            .foregroundStyle(ZuvanoColors.body)
            .accessibilityHidden(true)
    }
}

// MARK: - Privacy

/// Your privacy (Figma `9:1825`).
struct SettingsPrivacyView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SettingsPage(title: "Your privacy") {
            VStack(alignment: .leading, spacing: 34) {
                point("iphone", "On this iPhone",
                      "Zuvano reads the text and photos you choose on your device. It doesn’t upload them to a server.")
                point("checkmark", "You choose what to save",
                      "Calendar and Reminders only receive the items you approve. Those apps may sync with your accounts.")
                point("lock", "Private history",
                      "Recents stores saved details on this iPhone. It leaves out your original messages and screenshots.")
                point("map", nil, "Show map sends the address to Apple Maps only when you tap it.")
            }
            .padding(.top, 38)
        } footer: {
            Button("Done") { dismiss() }
                .buttonStyle(ZuvanoSecondaryButtonStyle())
        }
    }

    private func point(_ systemImage: String, _ title: String?, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 19))
                .foregroundStyle(ZuvanoColors.link)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ZuvanoColors.reminderSurface))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                if let title {
                    Text(title)
                        .zuvanoTextStyle(.button)
                        .foregroundStyle(ZuvanoColors.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                Text(text)
                    .zuvanoTextStyle(.detail)
                    .foregroundStyle(ZuvanoColors.body)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Access & feedback

/// Access & feedback (Figma `64:6092`–`64:6278`): permission rows open iPhone Settings; haptics toggle.
struct SettingsAccessView: View {
    let onOpenSystemSettings: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(ZuvanoHaptics.preferenceKey) private var hapticsEnabled = true
    @State private var calendarStatus = PermissionDisplayStatus.current(for: .event)
    @State private var remindersStatus = PermissionDisplayStatus.current(for: .reminder)

    var body: some View {
        SettingsPage(title: "Access & feedback") {
            SettingsGroup(
                title: "iPhone Settings",
                footnote: "Tap a destination to open iPhone Settings. Zuvano asks for access when you save."
            ) {
                accessRow("Calendar", systemImage: "calendar", status: calendarStatus)
                accessRow("Reminders", systemImage: "bell", status: remindersStatus)
            }

            SettingsGroup(title: "Feedback", footnote: "Feel a gentle tap when an item is saved.") {
                ZuvanoRow(systemImage: "iphone", title: "Haptic feedback", minHeight: 62) {
                    Toggle("Haptic feedback", isOn: $hapticsEnabled)
                        .labelsHidden()
                        .tint(ZuvanoColors.primary)
                }
                .accessibilityRepresentation {
                    Toggle("Haptic feedback", isOn: $hapticsEnabled)
                }
                .accessibilityHint("Controls feedback from Zuvano. System controls use your device settings.")
            }
        } footer: {
            ZuvanoPrivacyNote().frame(maxWidth: .infinity)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                calendarStatus = .current(for: .event)
                remindersStatus = .current(for: .reminder)
            }
        }
    }

    private func accessRow(_ title: String, systemImage: String, status: PermissionDisplayStatus) -> some View {
        Button(action: onOpenSystemSettings) {
            ZuvanoRow(systemImage: systemImage, title: title, value: status.label) { ExternalMark() }
        }
        .buttonStyle(ZuvanoCardButtonStyle())
        .accessibilityLabel("\(title). \(status.accessibilityDescription).")
        .accessibilityHint("Opens iPhone Settings to change access.")
    }
}

// MARK: - About & support

/// About & support (Figma `64:6340`). Links come from Info.plist; missing ones are hidden.
struct SettingsAboutView: View {
    private let links = ZuvanoExternalLinks.current

    var body: some View {
        SettingsPage(title: "About & support") {
            group("Zuvano", kinds: [.website, .privacyPolicy, .termsOfUse])
            group("Help", kinds: [.support, .supportEmail])
            Image(decorative: "PaperBoat")
                .frame(width: 140, height: 112)
                .frame(maxWidth: .infinity)
                .padding(.top, 64)
        }
    }

    @ViewBuilder
    private func group(_ title: String, kinds: [ZuvanoExternalLinks.Link.Kind]) -> some View {
        let shown = kinds.compactMap { kind in links.first { $0.kind == kind } }
        if !shown.isEmpty {
            SettingsGroup(title: title) {
                ForEach(shown) { link in
                    Link(destination: link.url) {
                        ZuvanoRow(systemImage: link.systemImage, title: link.title) { ExternalMark() }
                    }
                    .buttonStyle(ZuvanoCardButtonStyle())
                    .accessibilityHint(link.accessibilityHint)
                }
            }
        }
    }
}

// MARK: - Share guide

/// Share to Zuvano (Figma `9:2180`). "Try an example" opens the Tour's practice.
struct ShareGuideView: View {
    let onTryExample: () -> Void

    var body: some View {
        SettingsPage(title: nil) {
            VStack(spacing: 0) {
                ZuvanoCircularIcon(systemImage: "square.and.arrow.up", size: 68)
                    .accessibilityHidden(true)
                    .padding(.top, 40)
                Text("Share to Zuvano")
                    .zuvanoTextStyle(.heading)
                    .foregroundStyle(ZuvanoColors.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 41)
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 44) {
                step(1, "Choose a message or photo", "In another app, select the text or screenshot with your plans.")
                step(2, "Tap Share", "Choose Zuvano in the share sheet. Look under More if you don’t see it.")
                step(3, "Review your plans", "Zuvano opens your shared text or photo for review. Check each item before saving.")
            }
            .padding(.top, 46)
        } footer: {
            Button("Try an example", action: onTryExample)
                .buttonStyle(ZuvanoPrimaryButtonStyle())
                .accessibilityHint("Practice with an example. Nothing is saved.")
        }
    }

    private func step(_ number: Int, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Text("\(number)")
                .zuvanoTextStyle(.button)
                .foregroundStyle(ZuvanoColors.link)
                .frame(width: 34, height: 34)
                .background(Circle().fill(ZuvanoColors.reminderSurface))
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .zuvanoTextStyle(.button)
                    .foregroundStyle(ZuvanoColors.ink)
                Text(text)
                    .zuvanoTextStyle(.detail)
                    .foregroundStyle(ZuvanoColors.body)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Step \(number). \(title). \(text)")
    }
}
