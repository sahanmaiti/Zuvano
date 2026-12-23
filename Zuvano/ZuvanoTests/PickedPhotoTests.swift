import Testing
import UIKit
@testable import Zuvano

struct PickedPhotoTests {
    @Test @MainActor func previewIsScreenSizedAndTheOriginalIsKept() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let large = UIGraphicsImageRenderer(size: CGSize(width: 3000, height: 6000), format: format).image {
            UIColor.red.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 3000, height: 6000))
        }
        let data = try #require(large.jpegData(compressionQuality: 0.5))

        let photo = await PickedPhoto.load(data)

        #expect(photo.preview?.size == CGSize(width: 800, height: 1600))
        #expect(photo.data == data)
    }

    @Test func unreadableFileHasNoPreview() async {
        let photo = await PickedPhoto.load(Data("not an image".utf8))
        #expect(photo.preview == nil)
    }
}
