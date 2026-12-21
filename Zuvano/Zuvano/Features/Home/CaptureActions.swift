import SwiftUI

/// Paste, Photo and Type text: Home's sheet and the Tour's last step (Figma `31:3478`).
struct CaptureActions: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var pasteHeight: CGFloat = ZuvanoSpacing.buttonHeight
    let onPaste: (String) -> Void
    let onChoosePhoto: () -> Void
    let onEnterText: () -> Void
    var loadingPhoto = false

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(spacing: 12) {
            ZuvanoPasteControl { text in onPaste(text) }
                .frame(maxWidth: .infinity)
                .frame(height: max(ZuvanoSpacing.buttonHeight, pasteHeight))
                .accessibilityLabel("Paste")
                .accessibilityHint("Paste copied conversation text.")

            layout {
                Button(action: onChoosePhoto) {
                    Label {
                        Text("Photo")
                    } icon: {
                        ZStack {
                            Image(systemName: "photo")
                                .foregroundStyle(ZuvanoColors.link)
                                .opacity(loadingPhoto ? 0 : 1)
                            if loadingPhoto { ProgressView() }
                        }
                        .animation(ZuvanoMotion.fade, value: loadingPhoto)
                    }
                }
                .buttonStyle(ZuvanoSecondaryButtonStyle())
                .disabled(loadingPhoto)
                .accessibilityLabel(loadingPhoto ? "Loading screenshot" : "Photo")
                .accessibilityHint("Select a screenshot of a conversation.")

                Button(action: onEnterText) {
                    Label {
                        Text("Type text")
                    } icon: {
                        Image(systemName: "square.and.pencil")
                            .foregroundStyle(ZuvanoColors.link)
                    }
                }
                .buttonStyle(ZuvanoSecondaryButtonStyle())
                .accessibilityHint("Type or paste conversation text manually.")
            }
        }
    }
}
