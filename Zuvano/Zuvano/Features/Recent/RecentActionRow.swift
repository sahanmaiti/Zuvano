import SwiftUI

/// Saved-item row (Figma "Recent / event|reminder", `4:81` / `4:99`).
struct RecentActionRow: View {
    let item: RecentActionItem
    var showsChevron = true

    var body: some View {
        HStack(spacing: 14) {
            ZuvanoKindBadge(kind: item.actionKind)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .zuvanoTextStyle(.button)
                    .foregroundStyle(ZuvanoColors.ink)
                    .lineLimit(1)

                if let subtitle = item.subtitle {
                    Text(subtitle)
                        .zuvanoTextStyle(.small)
                        .foregroundStyle(ZuvanoColors.body)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(ZuvanoColors.hint)
            }
        }
        .frame(minHeight: 72)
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
