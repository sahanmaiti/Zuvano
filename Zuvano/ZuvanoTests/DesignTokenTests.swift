import Testing
import UIKit
@testable import Zuvano

struct DesignTokenTests {
    @Test(arguments: [
        ZuvanoTextStyle.serifMedium,
        ZuvanoTextStyle.serifMediumItalic,
        ZuvanoTextStyle.sansRegular,
        ZuvanoTextStyle.sansMedium,
        ZuvanoTextStyle.sansSemiBold,
    ])
    @MainActor func bundledFontIsRegistered(_ name: String) {
        #expect(UIFont(name: name, size: 17) != nil, "\(name) is missing from UIAppFonts or the bundle")
    }

    @Test @MainActor func lineSpacingReachesFigmaLineHeight() throws {
        let style = ZuvanoTextStyle.copy
        let font = try #require(UIFont(name: style.fontName, size: style.size))
        #expect(abs(font.lineHeight + style.lineSpacing - style.lineHeight) < 0.01)
    }
}
