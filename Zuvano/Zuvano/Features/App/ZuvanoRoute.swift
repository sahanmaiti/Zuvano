import Foundation

/// Push destinations layered on top of the current app flow (Home or Action Review).
enum ZuvanoRoute: Hashable {
    case settings
    case settingsPrivacy
    case settingsAccess
    case settingsAbout
    case shareGuide
    case recents
    case recentDetail(RecentActionItem)
    case actionDetail(UUID)
    case editDraft(UUID)
    case sourceText
}
