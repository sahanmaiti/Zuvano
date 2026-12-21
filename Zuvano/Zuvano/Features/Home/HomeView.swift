import SwiftUI

/// Home (Figma `6:6`, first visit `8:266`): lake header under a paper sheet with the capture actions.
struct HomeView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var pasteHeight: CGFloat = ZuvanoSpacing.buttonHeight
    let onPaste: (String) -> Void
    let onChoosePhoto: () -> Void
    let onEnterText: () -> Void
    let recentItems: [RecentActionItem]
    var loadingPhoto = false
    /// Shown in place of the privacy note right after a review saves (Figma `8:1241`, `9:1431`).
    var savedSummary: String?

    /// Figma: the sheet starts 265 pt below the status bar and covers the last 102 pt of the lake.
    private let headerHeight: CGFloat = 265
    private let sheetOverlap: CGFloat = 102
    private let sheetRadius: CGFloat = 32

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    header(topInset: proxy.safeAreaInsets.top)
                    sheet
                }
                .animation(reduceMotion ? nil : ZuvanoMotion.card, value: recentItems.map(\.id))
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func header(topInset: CGFloat) -> some View {
        HStack(alignment: .top) {
            Text("Zuvano")
                .zuvanoTextStyle(.logo)
                .foregroundStyle(ZuvanoColors.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 4)

            Spacer()

            NavigationLink(value: ZuvanoRoute.settings) {
                ZuvanoCircularIcon(systemImage: "gearshape")
            }
            .buttonStyle(ZuvanoCardButtonStyle())
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 24)
        .padding(.top, topInset + 11)
        .frame(maxWidth: .infinity, minHeight: topInset + headerHeight, alignment: .top)
        .background {
            Image(decorative: "AlpineLake")
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                // Show the lake only above the sheet and in its rounded corners. Overlapping layers
                // would show through each other while a screen fades in.
                .mask(alignment: .top) {
                    VStack(spacing: 0) {
                        Rectangle()
                        SheetCornerNotches(radius: sheetRadius)
                            .fill(style: FillStyle(eoFill: true))
                            .frame(height: sheetRadius * 2)
                            .clipped()
                    }
                    .padding(.bottom, sheetOverlap - sheetRadius * 2)
                }
                .padding(.bottom, -sheetOverlap)
        }
    }

    private var sheet: some View {
        VStack(spacing: 0) {
            captureActions
                .zuvanoEntrance()

            Group {
                if let savedSummary {
                    Label(savedSummary, systemImage: "checkmark.circle")
                        .zuvanoTextStyle(.medium)
                        .foregroundStyle(ZuvanoColors.green)
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 28)
                } else {
                    ZuvanoPrivacyNote()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 11)

            Rectangle()
                .fill(ZuvanoColors.line)
                .frame(height: 1)
                .padding(.top, 22)

            if recentItems.isEmpty {
                emptyState
                    .padding(.top, 14)
                    .transition(ZuvanoMotion.reveal(reduced: reduceMotion))
            } else {
                recentSection
                    .padding(.top, 20)
                    .transition(ZuvanoMotion.reveal(reduced: reduceMotion))
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 32)
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: sheetRadius, topTrailingRadius: sheetRadius, style: .continuous)
                .fill(ZuvanoColors.paper)
        )
    }

    private var captureActions: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(spacing: 12) {
            ZuvanoPasteControl { text in onPaste(text) }
                .frame(maxWidth: .infinity)
                .frame(height: max(ZuvanoSpacing.buttonHeight, pasteHeight))
                .accessibilityLabel("Paste")
                .accessibilityHint("Paste copied conversation text.")

            layout {
                Button(action: onChoosePhoto) {
                    Label {
                        Text("Photo")
                    } icon: {
                        ZStack {
                            Image(systemName: "photo")
                                .foregroundStyle(ZuvanoColors.link)
                                .opacity(loadingPhoto ? 0 : 1)
                            if loadingPhoto { ProgressView() }
                        }
                        .animation(ZuvanoMotion.fade, value: loadingPhoto)
                    }
                }
                .buttonStyle(ZuvanoSecondaryButtonStyle())
                .disabled(loadingPhoto)
                .accessibilityLabel(loadingPhoto ? "Loading screenshot" : "Photo")
                .accessibilityHint("Select a screenshot of a conversation.")

                Button(action: onEnterText) {
                    Label {
                        Text("Type text")
                    } icon: {
                        Image(systemName: "square.and.pencil")
                            .foregroundStyle(ZuvanoColors.link)
                    }
                }
                .buttonStyle(ZuvanoSecondaryButtonStyle())
                .accessibilityHint("Type or paste conversation text manually.")
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text("Recently saved")
                    .zuvanoTextStyle(.section)
                    .foregroundStyle(ZuvanoColors.ink)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 8)

                NavigationLink(value: ZuvanoRoute.recents) {
                    HStack(spacing: 2) {
                        Text("See all")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                }
                .buttonStyle(ZuvanoTextButtonStyle())
                .accessibilityHint("View all past events and reminders.")
            }
            .padding(.bottom, 6)

            ForEach(Array(recentItems.prefix(3).enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Rectangle()
                        .fill(ZuvanoColors.line)
                        .frame(height: 1)
                        .padding(.leading, 60)
                }
                NavigationLink(value: ZuvanoRoute.recentDetail(item)) {
                    RecentActionRow(item: item)
                }
                .buttonStyle(ZuvanoCardButtonStyle())
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            Image(decorative: "PaperBoat")
                .frame(width: 140, height: 112)

            Text("Start with a message")
                .zuvanoTextStyle(.section)
                .foregroundStyle(ZuvanoColors.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 12)

            Text("Paste a conversation or share it from another app to find plans and tasks.")
                .zuvanoTextStyle(.detail)
                .foregroundStyle(ZuvanoColors.body)
                .multilineTextAlignment(.center)
                .padding(.top, 7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// The area outside the sheet's rounded top corners, within the given rect.
nonisolated private struct SheetCornerNotches: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        // Taller than the rect so the continuous corner curve matches the sheet exactly.
        let sheet = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height + radius * 4)
        path.addPath(
            UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius, style: .continuous)
                .path(in: sheet)
        )
        return path
    }
}
