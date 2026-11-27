import SwiftUI

struct RecentActionRow: View {
    let item: RecentActionItem
    var showsChevron = true

    var body: some View {
        HStack(spacing: 14) {
            ZuvanoIconTile(
                systemImage: ZuvanoDraftVisual.symbol(for: item),
                tint: ZuvanoDraftVisual.tint(for: item)
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ZuvanoColors.primaryText)
                    .lineLimit(1)

                if let subtitle = item.subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(ZuvanoColors.secondaryText)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Text(ZuvanoDateFormatting.relative(from: item.createdAt))
                    .font(.caption)
                    .foregroundStyle(ZuvanoColors.tertiaryText)
                    .lineLimit(1)

                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ZuvanoColors.tertiaryText)
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        var parts = [item.title]
        if let subtitle = item.subtitle { parts.append(subtitle) }
        parts.append("Added to \(item.destinationName)")
        parts.append(ZuvanoDateFormatting.relative(from: item.createdAt))
        return parts.joined(separator: ". ")
    }
}
