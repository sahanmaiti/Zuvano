import SwiftUI
import UIKit

enum ZuvanoTypography {
    static let screenHeadline = Font.title2
    static let screenSubheadline = Font.title3
    static let meta = Font.subheadline
    static let footnote = Font.footnote
    static let button = Font.body
}

/// Figma text styles (docs/UI-Migration/FIGMA_INVENTORY.md §2). Fonts are bundled static cuts
/// registered via `UIAppFonts`; `textStyle` drives Dynamic Type scaling.
struct ZuvanoTextStyle {
    let fontName: String
    let size: CGFloat
    let lineHeight: CGFloat
    let tracking: CGFloat
    let textStyle: Font.TextStyle

    var font: Font { .custom(fontName, size: size, relativeTo: textStyle) }

    /// Extra leading needed to reach the Figma line height at the base size.
    var lineSpacing: CGFloat {
        max(0, lineHeight - (UIFont(name: fontName, size: size)?.lineHeight ?? lineHeight))
    }
}

extension ZuvanoTextStyle {
    static let serifMedium = "Newsreader-Medium"
    static let serifMediumItalic = "Newsreader-MediumItalic"
    static let sansRegular = "DMSans-Regular"
    static let sansMedium = "DMSans-Medium"
    static let sansSemiBold = "DMSans-SemiBold"

    static let logo = Self(fontName: serifMedium, size: 48, lineHeight: 53, tracking: -2.4, textStyle: .largeTitle)
    static let display = Self(fontName: serifMedium, size: 46, lineHeight: 50, tracking: -1.9, textStyle: .largeTitle)
    static let displayItalic = Self(fontName: serifMediumItalic, size: 46, lineHeight: 50, tracking: -1.9, textStyle: .largeTitle)
    static let heading = Self(fontName: serifMedium, size: 40, lineHeight: 46, tracking: -1.65, textStyle: .largeTitle)
    static let section = Self(fontName: serifMedium, size: 29, lineHeight: 35, tracking: -1, textStyle: .title)
    static let title = Self(fontName: sansSemiBold, size: 22, lineHeight: 28, tracking: -0.55, textStyle: .title2)
    static let lead = Self(fontName: sansSemiBold, size: 19, lineHeight: 26, tracking: -0.42, textStyle: .title3)
    static let button = Self(fontName: sansSemiBold, size: 17, lineHeight: 22, tracking: -0.28, textStyle: .body)
    static let copy = Self(fontName: sansRegular, size: 17, lineHeight: 24, tracking: -0.32, textStyle: .body)
    static let medium = Self(fontName: sansMedium, size: 16, lineHeight: 22, tracking: -0.24, textStyle: .callout)
    static let detail = Self(fontName: sansRegular, size: 16, lineHeight: 22, tracking: -0.25, textStyle: .callout)
    static let time = Self(fontName: sansSemiBold, size: 16, lineHeight: 21, tracking: -0.16, textStyle: .callout)
    static let link = Self(fontName: sansSemiBold, size: 15, lineHeight: 20, tracking: -0.16, textStyle: .subheadline)
    static let small = Self(fontName: sansRegular, size: 15, lineHeight: 21, tracking: -0.16, textStyle: .subheadline)
    static let caption = Self(fontName: sansMedium, size: 14, lineHeight: 19, tracking: -0.1, textStyle: .footnote)
    static let meta = Self(fontName: sansMedium, size: 13, lineHeight: 18, tracking: -0.05, textStyle: .caption)
    /// Uppercase section label. Callers uppercase the string itself (`localizedUppercase`):
    /// `.textCase` hides the scalable font from the accessibility audit.
    static let overline = Self(fontName: sansSemiBold, size: 12, lineHeight: 16, tracking: 1.1, textStyle: .caption2)
}

private struct ZuvanoTextStyleModifier: ViewModifier {
    let style: ZuvanoTextStyle
    @ScaledMetric private var tracking: CGFloat
    @ScaledMetric private var lineSpacing: CGFloat

    init(style: ZuvanoTextStyle) {
        self.style = style
        _tracking = ScaledMetric(wrappedValue: style.tracking, relativeTo: style.textStyle)
        _lineSpacing = ScaledMetric(wrappedValue: style.lineSpacing, relativeTo: style.textStyle)
    }

    func body(content: Content) -> some View {
        content
            .font(style.font)
            .tracking(tracking)
            .lineSpacing(lineSpacing)
    }
}

extension View {
    func zuvanoTextStyle(_ style: ZuvanoTextStyle) -> some View {
        modifier(ZuvanoTextStyleModifier(style: style))
    }

    func zuvanoScreenHeadlineStyle() -> some View {
        font(ZuvanoTypography.screenHeadline)
            .foregroundStyle(ZuvanoColors.primaryText)
            .multilineTextAlignment(.center)
    }

    func zuvanoContentHeadlineStyle() -> some View {
        font(ZuvanoTypography.screenHeadline)
            .foregroundStyle(ZuvanoColors.primaryText)
            .multilineTextAlignment(.leading)
    }

    func zuvanoMetaStyle() -> some View {
        font(ZuvanoTypography.meta)
            .foregroundStyle(ZuvanoColors.secondaryText)
            .multilineTextAlignment(.center)
    }

    func zuvanoLeadingMetaStyle() -> some View {
        font(ZuvanoTypography.meta)
            .foregroundStyle(ZuvanoColors.secondaryText)
            .multilineTextAlignment(.leading)
    }

    func zuvanoFootnoteStyle() -> some View {
        font(ZuvanoTypography.footnote)
            .foregroundStyle(ZuvanoColors.tertiaryText)
            .multilineTextAlignment(.center)
    }

    func zuvanoLeadingFootnoteStyle() -> some View {
        font(ZuvanoTypography.footnote)
            .foregroundStyle(ZuvanoColors.tertiaryText)
            .multilineTextAlignment(.leading)
    }
}

#Preview("Figma tokens") {
    let styles: [(String, ZuvanoTextStyle)] = [
        ("Logo", .logo), ("Display", .display), ("Italic", .displayItalic), ("Heading", .heading),
        ("Section", .section), ("Title", .title), ("Lead", .lead), ("Button", .button), ("Copy", .copy),
        ("Medium", .medium), ("Detail", .detail), ("Time", .time), ("Link", .link), ("Small", .small),
        ("Caption", .caption), ("Meta", .meta), ("Overline", .overline),
    ]
    let colors: [Color] = [
        ZuvanoColors.paper, ZuvanoColors.card, ZuvanoColors.ink, ZuvanoColors.body, ZuvanoColors.hint,
        ZuvanoColors.line, ZuvanoColors.primary, ZuvanoColors.link, ZuvanoColors.event, ZuvanoColors.eventSurface,
        ZuvanoColors.reminderSurface, ZuvanoColors.green, ZuvanoColors.warningInk, ZuvanoColors.sand,
    ]
    ScrollView {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                ForEach(colors.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 6).fill(colors[index]).frame(height: 32)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(ZuvanoColors.line))
                }
            }
            ForEach(styles, id: \.0) { name, style in
                Text(name == "Overline" ? "Overline label" : "\(name) · A little lighter")
                    .textCase(name == "Overline" ? .uppercase : nil)
                    .zuvanoTextStyle(style)
                    .foregroundStyle(ZuvanoColors.ink)
            }
        }
        .padding(24)
    }
    .background(ZuvanoColors.paper)
}
