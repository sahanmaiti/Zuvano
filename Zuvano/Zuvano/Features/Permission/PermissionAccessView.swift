import SwiftUI

struct PermissionAccessView: View {
    let needsCalendar: Bool
    let needsReminders: Bool
    let onContinue: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 28) {
                    heroIcon
                        .zuvanoEntrance()
                        .padding(.top, 24)

                    VStack(spacing: 10) {
                        Text("Allow Access\nto Your Data")
                            .font(.largeTitle.bold())
                            .foregroundStyle(ZuvanoColors.primaryText)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)

                        Text("Zuvano needs access to add events and reminders to your apps based on the items you approve.")
                            .font(.body)
                            .foregroundStyle(ZuvanoColors.secondaryText)
                            .multilineTextAlignment(.center)
                    }

                    VStack(spacing: 12) {
                        if needsCalendar {
                            accessRow(
                                title: "Calendar Access",
                                subtitle: "Add events directly to your Apple Calendar.",
                                symbol: "calendar",
                                tint: ZuvanoColors.calendarTint
                            )
                        }
                        if needsReminders {
                            accessRow(
                                title: "Reminders Access",
                                subtitle: "Add tasks and reminders to your Apple Reminders.",
                                symbol: "checklist",
                                tint: ZuvanoColors.reminderTint
                            )
                        }
                    }
                    .zuvanoEntrance(followsHeader: true)

                    privacyLine
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }

            VStack(spacing: 8) {
                Button("Continue", action: onContinue)
                    .buttonStyle(ZuvanoPrimaryButtonStyle())
                    .accessibilityHint("Shows the system prompts to allow access.")

                Button("Not Now", action: onCancel)
                    .font(.headline)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .frame(minHeight: ZuvanoSpacing.minimumTouchTarget)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ZuvanoColors.tertiaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zuvanoContentBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: onCancel)
        }
    }

    private var heroIcon: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [ZuvanoColors.LogoGradient.blue, ZuvanoColors.indigo],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 108, height: 108)
                .overlay(
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 46, weight: .semibold))
                        .foregroundStyle(.white)
                )

            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ZuvanoColors.reminderTint)
                .frame(width: 48, height: 48)
                .overlay(
                    Image(systemName: "calendar")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(ZuvanoColors.canvas, lineWidth: 4)
                )
                .offset(x: 14, y: 14)
        }
        .accessibilityHidden(true)
    }

    private func accessRow(title: String, subtitle: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 14) {
            ZuvanoIconTile(systemImage: symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ZuvanoColors.primaryText)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(ZuvanoColors.secondaryText)
                    .multilineTextAlignment(.leading)
            }
        }
        .zuvanoCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(subtitle)")
    }

    private var privacyLine: some View {
        Label {
            Text("Extraction happens on your device. Screenshots and text are not uploaded to Zuvano. You decide what gets saved. Items you add can sync with the account for that calendar or reminder list.")
                .font(.footnote)
                .foregroundStyle(ZuvanoColors.tertiaryText)
                .multilineTextAlignment(.center)
        } icon: {
            Image(systemName: "lock.fill")
                .font(.caption2)
                .foregroundStyle(ZuvanoColors.tertiaryText)
        }
        .labelStyle(.titleAndIcon)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

}
