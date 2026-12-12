import SwiftUI

struct HomeView: View {
    let onPaste: (String) -> Void
    let onChoosePhoto: () -> Void
    let onEnterText: () -> Void
    let recentItems: [RecentActionItem]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZuvanoSpacing.section) {
                headerRow

                pasteCard

                captureTiles

                if !recentItems.isEmpty {
                    recentSection
                }

                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, ZuvanoSpacing.emptyStateVertical)
            .frame(maxWidth: .infinity)
        }
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    private var headerRow: some View {
        HStack(alignment: .center) {
            Text("Zuvano")
                .font(.largeTitle.bold())
                .foregroundStyle(ZuvanoColors.primaryText)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            NavigationLink(value: ZuvanoRoute.settings) {
                Image(systemName: "gearshape.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ZuvanoColors.primaryText)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(ZuvanoColors.cardBackground))
                    .overlay(Circle().strokeBorder(ZuvanoColors.cardBorder, lineWidth: 0.5))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
        .padding(.top, 8)
    }

    private var pasteCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Paste a message or drop a screenshot to turn it into events and reminders.")
                .font(.body)
                .foregroundStyle(ZuvanoColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Spacer()
                ZuvanoPasteControl { text in onPaste(text) }
                    .frame(width: 128, height: ZuvanoSpacing.buttonHeight)
                    .accessibilityLabel("Paste")
                    .accessibilityHint("Paste copied conversation text.")
            }
        }
        .zuvanoCard()
    }

    private var captureTiles: some View {
        HStack(spacing: 12) {
            captureTile(
                title: "Scan\nScreenshot",
                systemImage: "text.viewfinder",
                tint: ZuvanoColors.scanTint,
                action: onChoosePhoto
            )
            .accessibilityLabel("Scan Screenshot")
            .accessibilityHint("Select a screenshot of a conversation.")

            captureTile(
                title: "Enter\nText",
                systemImage: "doc.text",
                tint: ZuvanoColors.reminderTint,
                action: onEnterText
            )
            .accessibilityLabel("Enter Text")
            .accessibilityHint("Type or paste conversation text manually.")
        }
    }

    private func captureTile(title: String, systemImage: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(ZuvanoColors.primaryText)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 130)
            .background(
                RoundedRectangle(cornerRadius: ZuvanoRadius.captureTile, style: .continuous)
                    .fill(tint.opacity(0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: ZuvanoRadius.captureTile, style: .continuous)
                    .strokeBorder(tint.opacity(0.18), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            NavigationLink(value: ZuvanoRoute.recents) {
                HStack(spacing: 6) {
                    Text("Recents")
                    Image(systemName: "chevron.forward")
                        .font(.subheadline.weight(.semibold))
                }
                .font(.title2.bold())
                .foregroundStyle(ZuvanoColors.primaryText)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("View all past events and reminders.")

            VStack(spacing: 0) {
                ForEach(Array(recentItems.prefix(3))) { item in
                    NavigationLink(value: ZuvanoRoute.recentDetail(item)) {
                        RecentActionRow(item: item)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            Label {
                Text("Or share text or a screenshot to Zuvano from another app.")
                    .font(.subheadline)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .multilineTextAlignment(.center)
            } icon: {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(ZuvanoColors.secondaryText)
            }
            .labelStyle(.titleAndIcon)
            .symbolRenderingMode(.hierarchical)
            .accessibilityElement(children: .combine)

            Label {
                Text("Extraction happens on this iPhone. Screenshots and text are not uploaded to Zuvano.")
                    .multilineTextAlignment(.center)
                    .font(.footnote)
                    .foregroundStyle(ZuvanoColors.tertiaryText)
            } icon: {
                Image(systemName: "lock.fill").font(.caption2)
            }
            .labelStyle(.titleAndIcon)
            .foregroundStyle(ZuvanoColors.tertiaryText)
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}
