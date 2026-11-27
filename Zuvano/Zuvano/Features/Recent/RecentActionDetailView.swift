import SwiftUI

struct RecentActionDetailView: View {
    let item: RecentActionItem

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: ZuvanoSpacing.section) {
                VStack(spacing: 12) {
                    ZuvanoIconTile(
                        systemImage: ZuvanoDraftVisual.symbol(for: item),
                        tint: ZuvanoDraftVisual.tint(for: item),
                        size: 64,
                        cornerRadius: ZuvanoRadius.largeTile
                    )
                    Text(item.title)
                        .font(.title.bold())
                        .foregroundStyle(ZuvanoColors.primaryText)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

                VStack(spacing: 0) {
                    if let whenText = item.whenText {
                        detailRow(label: "When", value: whenText)
                        Divider()
                    }
                    if let location = item.location, !location.isEmpty {
                        detailRow(label: "Location", value: location)
                        Divider()
                    }
                    detailRow(label: "Added to", value: item.destinationName)
                }
                .zuvanoCard(padding: 4)

                Label(
                    "Added \(ZuvanoDateFormatting.relative(from: item.createdAt))",
                    systemImage: "checkmark.circle.fill"
                )
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ZuvanoColors.success)
                .labelStyle(.titleAndIcon)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, ZuvanoSpacing.emptyStateVertical)
        }
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() })
        }
    }

    private func detailRow(label: String, value: String) -> some View {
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
}
