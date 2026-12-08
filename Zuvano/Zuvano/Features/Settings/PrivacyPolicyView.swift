import SwiftUI

/// In-app privacy policy. Keep in step with the published policy and App Privacy answers.
struct PrivacyPolicyView: View {
    @Environment(\.dismiss) private var dismiss

    private let sections: [(title: String, body: String)] = [
        (
            "Summary",
            "Zuvano reads conversations you give it and suggests events and reminders. Nothing is added until you approve it. Zuvano has no account, no servers, no ads, no analytics and no tracking, and it doesn't send your conversations to the developer or to any AI service."
        ),
        (
            "What you give Zuvano",
            "Text you paste or type, screenshots you choose, and text or images you share to Zuvano from other apps. Zuvano reads screenshots with on-device text recognition and interprets conversations with Apple Intelligence on this iPhone when it's available, or with built-in rules when it isn't."
        ),
        (
            "What Zuvano stores on this iPhone",
            "Until you finish or discard a review, or start a new one, Zuvano keeps the conversation text, its suggestions and the status of each item, so your work survives if the app closes. Shared content waits in a private app folder until Zuvano opens it. Unopened shares more than 7 days old are deleted the next time you open Zuvano. A screenshot is deleted once its text is read, or kept for a retry until you discard the review if reading fails. When you finish or discard a review, its conversation text and suggestions are deleted. Zuvano asks iOS to leave this working data out of iCloud and device backups."
        ),
        (
            "Recent actions",
            "Zuvano keeps a list of up to 20 items you added, with their title, time, location and type, so you can see them on the Home screen. This list is stored in Zuvano's settings, which can be included in your device backup. You can delete items or clear the list in Previous Actions."
        ),
        (
            "Calendar and Reminders",
            "With your permission, Zuvano reads the names of your calendars and lists to find your default one, and adds the items you approve. It doesn't read your existing events or reminders. Items you add belong to Calendar and Reminders, which may sync them through your iCloud, Google, Exchange or other accounts and share them with anyone who can see that calendar or list. Removing Zuvano doesn't remove them."
        ),
        (
            "Maps",
            "If you tap Show on Map, the location text is sent to Apple Maps to find the place. Zuvano doesn't use your own location. Apple's handling of Maps requests is described in Apple's privacy policy."
        ),
        (
            "Your choices",
            "You can change Calendar and Reminders access at any time in Settings. You can discard a review, delete recent actions, or delete Zuvano to remove everything it stores on this iPhone."
        ),
        (
            "Contact",
            "For questions about privacy, use the support details on Zuvano's App Store page."
        )
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZuvanoSpacing.section) {
                ZuvanoScreenHeader(title: "Privacy Policy")

                ForEach(sections, id: \.title) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.title)
                            .font(.headline)
                            .foregroundStyle(ZuvanoColors.primaryText)
                            .accessibilityAddTraits(.isHeader)
                        Text(section.body)
                            .font(.body)
                            .foregroundStyle(ZuvanoColors.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, ZuvanoSpacing.emptyStateVertical)
        }
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: { dismiss() })
        }
    }
}
