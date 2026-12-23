import ImageIO
import SwiftUI
import UIKit

/// A photo the user picked, held until they confirm it.
nonisolated struct PickedPhoto: Identifiable, Sendable {
    let id = UUID()
    /// The original, sent to text reading at full size.
    let data: Data
    /// Screen-sized; nil when the file can't be shown.
    let preview: UIImage?

    /// Decodes the preview off the main thread, so a large photo doesn't stall the screen.
    @concurrent
    nonisolated static func load(_ data: Data) async -> PickedPhoto {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            // The preview is at most 320 pt wide and about 500 pt tall, at 3x.
            kCGImageSourceThumbnailMaxPixelSize: 1600,
        ] as CFDictionary
        let image = CGImageSourceCreateWithData(data as CFData, nil)
            .flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, options) }
        return PickedPhoto(data: data, preview: image.map { UIImage(cgImage: $0) })
    }
}

/// "Use this photo?" (Figma `8:455`, Night `10:2330`). Nothing is processed until "Find plans".
struct PhotoPreviewView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let photo: PickedPhoto
    /// True while "Choose another photo" is loading its replacement.
    let isLoadingAnother: Bool
    let onFindPlans: () -> Void
    let onChooseAnother: () -> Void
    let onCancel: () -> Void

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollView { content(previewHeight: 320) }
            } else {
                content(previewHeight: nil)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ZuvanoColors.paper)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            ZuvanoTopBar(onBack: onCancel, backSystemImage: "xmark")
        }
    }

    private func content(previewHeight: CGFloat?) -> some View {
        VStack(spacing: 0) {
            ZuvanoScreenHeader(
                title: "Use this photo?",
                subtitle: "Check that the message is easy to read."
            )

            preview
                .frame(maxWidth: 320)
                .frame(maxWidth: .infinity, minHeight: 120, maxHeight: previewHeight ?? .infinity, alignment: .top)
                .padding(.top, 20)

            ZuvanoPrivacyNote()
                .frame(maxWidth: .infinity)
                .padding(.top, 24)

            Button(action: onFindPlans) {
                if isLoadingAnother {
                    ProgressView()
                        .tint(ZuvanoColors.onPrimary)
                        .accessibilityLabel("Loading photo")
                } else {
                    Text("Find plans")
                }
            }
            .buttonStyle(ZuvanoPrimaryButtonStyle(isEnabled: !isLoadingAnother))
            .disabled(isLoadingAnother)
            .padding(.top, 18)

            Button("Choose another photo", action: onChooseAnother)
                .buttonStyle(ZuvanoTextButtonStyle())
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var preview: some View {
        if let image = photo.preview {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .zuvanoShadow(.card)
                .accessibilityLabel("Chosen photo")
        } else {
            // The pipeline decides whether it can read the file; the preview only says it can't show it.
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(ZuvanoColors.card)
                .overlay {
                    Label("Preview not available", systemImage: "photo")
                        .zuvanoTextStyle(.caption)
                        .foregroundStyle(ZuvanoColors.body)
                }
                .zuvanoShadow(.card)
        }
    }
}
