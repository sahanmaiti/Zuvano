import SwiftUI

// Components follow the Figma design kit (node 4:2); see docs/UI-Migration/FIGMA_INVENTORY.md §3.

// MARK: - Elevation

enum ZuvanoElevation {
    /// Cards, secondary actions and circular controls: 0 3 5 #172746 @ 5%.
    case card
    /// Primary and paste actions: 0 5 7.5 #183CD2 @ 18%.
    case primary
    /// Tour photo prints and message cards: 0 2 2 #172746 @ 5%, then 0 12 13 @ 14%.
    case print
    case none
}

extension View {
    /// Figma drop shadow. SwiftUI's radius is about half of Figma's blur.
    func zuvanoShadow(_ elevation: ZuvanoElevation) -> some View {
        let ink = Color(red: 0x17 / 255, green: 0x27 / 255, blue: 0x46 / 255)
        let (color, radius, y): (Color, CGFloat, CGFloat) = switch elevation {
        case .card: (ink.opacity(0.05), 2.5, 3)
        case .primary: (Color(red: 0x18 / 255, green: 0x3C / 255, blue: 0xD2 / 255).opacity(0.18), 3.75, 5)
        case .print: (ink.opacity(0.05), 1, 2)
        case .none: (.clear, 0, 0)
        }
        return shadow(color: color, radius: radius, y: y)
            .shadow(color: elevation == .print ? ink.opacity(0.14) : .clear, radius: elevation == .print ? 6.5 : 0, y: elevation == .print ? 12 : 0)
    }
}

// MARK: - Surfaces

/// Card surface: white (Morning) / slate (Midnight) with a hairline border.
struct ZuvanoCardModifier: ViewModifier {
    var padding: CGFloat = 20
    var cornerRadius: CGFloat = ZuvanoRadius.card

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(ZuvanoColors.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(ZuvanoColors.line, lineWidth: 0.8)
            )
    }
}

extension View {
    func zuvanoCard(padding: CGFloat = 20, cornerRadius: CGFloat = ZuvanoRadius.card) -> some View {
        modifier(ZuvanoCardModifier(padding: padding, cornerRadius: cornerRadius))
    }
}

/// Grouped card that draws inset dividers between its rows (Figma settings and field cards).
struct ZuvanoGroupedCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id {
                        Rectangle()
                            .fill(ZuvanoColors.line)
                            .frame(height: 1)
                            .padding(.leading, 44)
                    }
                    row
                }
            }
        }
        .zuvanoOutlinedCard()
    }
}

extension View {
    /// White card with a hairline border (grouped field cards, notes, map prompts).
    func zuvanoOutlinedCard(cornerRadius: CGFloat = ZuvanoRadius.card) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(ZuvanoColors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(ZuvanoColors.line, lineWidth: 0.8)
        )
    }
}

/// Row for grouped cards: leading icon, label, optional value, chevron or custom accessory.
struct ZuvanoRow<Accessory: View>: View {
    let systemImage: String
    let title: String
    var value: String?
    var showsChevron = false
    /// Settings rows are 60 pt; field rows in item cards are 44 pt.
    var minHeight: CGFloat = 60
    @ViewBuilder var accessory: Accessory
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            // At accessibility sizes the value moves under the label instead of squeezing beside it.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 10) {
                        icon
                        titleText
                        Spacer(minLength: 8)
                        chevron
                    }
                    if let value {
                        Text(value)
                            .zuvanoTextStyle(.small)
                            .foregroundStyle(ZuvanoColors.body)
                    }
                    accessory
                }
                .padding(.vertical, 10)
            } else {
                HStack(spacing: 10) {
                    icon
                    titleText
                    Spacer(minLength: 8)
                    if let value {
                        Text(value)
                            .zuvanoTextStyle(.small)
                            .foregroundStyle(ZuvanoColors.body)
                            .multilineTextAlignment(.trailing)
                    }
                    accessory
                    chevron
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: minHeight)
        .contentShape(Rectangle())
    }

    private var icon: some View {
        Image(systemName: systemImage)
            .font(.system(size: 18))
            .foregroundStyle(ZuvanoColors.link)
            .frame(width: 19)
            .accessibilityHidden(true)
    }

    private var titleText: some View {
        Text(title)
            .zuvanoTextStyle(.medium)
            .foregroundStyle(ZuvanoColors.ink)
            // At AX5 a single long word ("Appearance") would break mid-word: keep it on one line and shrink it.
            .lineLimit(title.contains(" ") ? nil : 1)
            .minimumScaleFactor(0.8)
    }

    @ViewBuilder
    private var chevron: some View {
        if showsChevron {
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(ZuvanoColors.hint)
                .accessibilityHidden(true)
        }
    }
}

extension ZuvanoRow where Accessory == EmptyView {
    init(systemImage: String, title: String, value: String? = nil, showsChevron: Bool = false, minHeight: CGFloat = 60) {
        self.init(systemImage: systemImage, title: title, value: value, showsChevron: showsChevron, minHeight: minHeight) {
            EmptyView()
        }
    }
}

/// Tinted callout with an icon (Figma "Notice").
struct ZuvanoNoticeCard: View {
    var systemImage = "info.circle"
    let text: String
    /// Sand warning variant (Figma "Notice / warning"): something must be fixed first.
    var isWarning = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 11) {
            Image(systemName: systemImage)
                .font(.system(size: 17))
                .foregroundStyle(isWarning ? ZuvanoColors.warningInk : ZuvanoColors.link)
                .accessibilityHidden(true)
            Text(text)
                .zuvanoTextStyle(.small)
                .foregroundStyle(ZuvanoColors.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isWarning ? ZuvanoColors.sand : ZuvanoColors.reminderSurface)
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Labels

/// "Processed on this iPhone" privacy line.
struct ZuvanoPrivacyNote: View {
    var text = "Processed on this iPhone"
    @ScaledMetric(relativeTo: .caption) private var lockSize: CGFloat = 12

    var body: some View {
        Label {
            Text(text).zuvanoTextStyle(.meta).multilineTextAlignment(.center)
        } icon: {
            Image(systemName: "lock").font(.system(size: lockSize, weight: .medium))
                .accessibilityHidden(true)
        }
        .labelStyle(ZuvanoCompactLabelStyle())
        .foregroundStyle(ZuvanoColors.body)
        .frame(minHeight: 28)
    }
}

private struct ZuvanoCompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}

/// Uppercase section label (Figma `overline`).
struct ZuvanoSectionLabel: View {
    let title: String

    var body: some View {
        Text(title.localizedUppercase)
            .zuvanoTextStyle(.overline)
            .foregroundStyle(ZuvanoColors.hint)
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Kind badge

/// Event / reminder badge (Figma "Kind / event", "Kind / reminder").
struct ZuvanoKindBadge: View {
    let kind: ActionKind
    var size: CGFloat = 46

    var body: some View {
        let isEvent = kind == .calendarEvent
        RoundedRectangle(cornerRadius: size * 16 / 46, style: .continuous)
            .fill(isEvent ? ZuvanoColors.eventSurface : ZuvanoColors.reminderSurface)
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: isEvent ? "calendar" : "bell")
                    .font(.system(size: size / 2))
                    .foregroundStyle(isEvent ? ZuvanoColors.event : ZuvanoColors.link)
            )
            .accessibilityHidden(true)
    }
}

// MARK: - Icon tile

/// Rounded, softly tinted tile holding an SF Symbol. Legacy; replaced screen by screen (removed in M13).
struct ZuvanoIconTile: View {
    let systemImage: String
    var tint: Color = ZuvanoColors.accent
    var size: CGFloat = 44
    var cornerRadius: CGFloat = ZuvanoRadius.tile

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(tint.opacity(0.16))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(tint)
                    .contentTransition(.opacity)
            )
            .accessibilityHidden(true)
    }
}

// MARK: - Selection

/// Selection circle (Figma "Selection / On|Off"). Callers own the 44 pt hit area and accessibility.
struct ZuvanoSelectionMark: View {
    let isSelected: Bool
    /// Blue selects a draft; pass `ZuvanoColors.green` for a confirmed save.
    var fill: Color = ZuvanoColors.primary

    var body: some View {
        ZStack {
            Circle().fill(isSelected ? fill : ZuvanoColors.card)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(ZuvanoColors.onPrimary)
            } else {
                Circle().strokeBorder(ZuvanoColors.hint, lineWidth: 1.6)
            }
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }
}

// MARK: - Buttons

/// Full-width primary action (Figma "Action / primary").
struct ZuvanoPrimaryButtonStyle: ButtonStyle {
    var isEnabled = true
    /// `.destructive` gives the red, shadowless Figma "Discard" action.
    var role: ButtonRole?

    func makeBody(configuration: Configuration) -> some View {
        let isDestructive = role == .destructive
        configuration.label
            .zuvanoTextStyle(.button)
            .foregroundStyle(ZuvanoColors.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: ZuvanoSpacing.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous)
                    .fill(isDestructive ? ZuvanoColors.red : ZuvanoColors.primary)
            )
            .zuvanoShadow(isDestructive ? .none : .primary)
            .opacity(isEnabled ? 1 : 0.42)
            .zuvanoPress(configuration.isPressed)
            .contentShape(RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous))
    }
}

/// Full-width secondary action on a card surface (Figma "Action / secondary").
struct ZuvanoSecondaryButtonStyle: ButtonStyle {
    var role: ButtonRole?

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .zuvanoTextStyle(.medium)
            .foregroundStyle(role == .destructive ? AnyShapeStyle(ZuvanoColors.error) : AnyShapeStyle(ZuvanoColors.ink))
            .frame(maxWidth: .infinity)
            .frame(minHeight: ZuvanoSpacing.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous)
                    .fill(ZuvanoColors.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous)
                    .strokeBorder(ZuvanoColors.line, lineWidth: 1)
            )
            .zuvanoShadow(.card)
            .zuvanoPress(configuration.isPressed)
            .contentShape(RoundedRectangle(cornerRadius: ZuvanoRadius.button, style: .continuous))
    }
}

/// Text-only action such as "Cancel" or "View original message" (Figma `link`).
struct ZuvanoTextButtonStyle: ButtonStyle {
    var color: Color = ZuvanoColors.link

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .zuvanoTextStyle(.link)
            .foregroundStyle(color)
            .frame(minHeight: ZuvanoSpacing.minimumTouchTarget)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

// MARK: - Circular control

/// 44 pt circular icon (Figma "Control / …"); the label for buttons and navigation links.
struct ZuvanoCircularIcon: View {
    let systemImage: String
    /// 44 pt controls; the Share guide shows the same control at 68 pt (Figma `9:2185`).
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 17 / 44, weight: .medium))
            .foregroundStyle(ZuvanoColors.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(ZuvanoColors.card))
            .overlay(Circle().strokeBorder(ZuvanoColors.line, lineWidth: 0.65))
            .zuvanoShadow(.card)
            .contentShape(Circle())
    }
}

struct ZuvanoCircularButton: View {
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZuvanoCircularIcon(systemImage: systemImage)
        }
        .buttonStyle(ZuvanoCardButtonStyle())
    }
}

// MARK: - Previews

#Preview("Components") {
    ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            Button("Save 2 items") {}.buttonStyle(ZuvanoPrimaryButtonStyle())
            Button("Save changes") {}.buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: false))
            Button("Review message") {}.buttonStyle(ZuvanoSecondaryButtonStyle())
            HStack {
                ZuvanoKindBadge(kind: .calendarEvent)
                ZuvanoKindBadge(kind: .reminder)
                ZuvanoSelectionMark(isSelected: true)
                ZuvanoSelectionMark(isSelected: false)
                ZuvanoSelectionMark(isSelected: true, fill: ZuvanoColors.green)
                Spacer()
                ZuvanoCircularButton(systemImage: "chevron.left") {}
                ZuvanoCircularButton(systemImage: "xmark") {}
                ZuvanoCircularButton(systemImage: "gearshape") {}
            }
            ZuvanoPrivacyNote().frame(maxWidth: .infinity)
            ZuvanoSectionLabel(title: "Preferences")
            ZuvanoGroupedCard {
                ZuvanoRow(systemImage: "moon", title: "Appearance", value: "Morning", showsChevron: true)
                ZuvanoRow(systemImage: "checkmark.shield", title: "Privacy", showsChevron: true)
                ZuvanoRow(systemImage: "iphone", title: "Haptic feedback") {
                    Toggle("Haptic feedback", isOn: .constant(true)).labelsHidden().tint(ZuvanoColors.primary)
                }
            }
            ZuvanoNoticeCard(text: "Check Calendar before adding the same event again.")
            Button("View original message") {}.buttonStyle(ZuvanoTextButtonStyle())
        }
        .padding(24)
    }
    .background(ZuvanoColors.paper)
}
