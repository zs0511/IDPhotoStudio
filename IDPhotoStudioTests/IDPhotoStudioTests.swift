import XCTest
import UIKit
@testable import IDPhotoStudio

final class IDPhotoStudioTests: XCTestCase {

    func testPresetPixelSizes() {
        XCTAssertEqual(PhotoSize.with(id: "one-inch")?.widthPixels, 295)
        XCTAssertEqual(PhotoSize.with(id: "one-inch")?.heightPixels, 413)
        XCTAssertEqual(PhotoSize.with(id: "two-inch")?.widthPixels, 413)
        XCTAssertEqual(PhotoSize.with(id: "two-inch")?.heightPixels, 579)
        XCTAssertEqual(PhotoSize.with(id: "small-one-inch")?.heightPixels, 378)
        XCTAssertEqual(PhotoSize.with(id: "large-one-inch")?.heightPixels, 567)
        XCTAssertEqual(PhotoSize.with(id: "small-two-inch")?.heightPixels, 531)
        XCTAssertEqual(PhotoSize.with(id: "large-two-inch")?.heightPixels, 626)
        XCTAssertEqual(PhotoSize.with(id: "id-card")?.widthPixels, 358)
        XCTAssertEqual(PhotoSize.with(id: "id-card")?.heightPixels, 441)
        XCTAssertEqual(PhotoSize.with(id: "social-security-card")?.widthPixels, 307)
    }

    func testUniquePresetIDsAndPositiveDimensions() {
        let ids = Set(PhotoSize.presets.map(\.id))
        XCTAssertEqual(ids.count, PhotoSize.presets.count)
        for size in PhotoSize.presets {
            XCTAssertGreaterThan(size.widthPixels, 0, size.id)
            XCTAssertGreaterThan(size.heightPixels, 0, size.id)
        }
    }

    func testPixelsRoundingAndInvalidInput() {
        XCTAssertEqual(PhotoSize.pixels(fromMillimeters: 25, dpi: 300), 295)
        XCTAssertEqual(PhotoSize.pixels(fromMillimeters: 0, dpi: 300), 0)
        XCTAssertEqual(PhotoSize.pixels(fromMillimeters: 25, dpi: 0), 0)
    }

    func testSearchAliases() {
        let size = PhotoSize.with(id: "small-one-inch")!
        XCTAssertTrue(size.matches(query: "驾驶证"))
        XCTAssertTrue(size.matches(query: "1寸") == false)
        XCTAssertTrue(PhotoSize.with(id: "large-one-inch")!.matches(query: "护照"))
    }

    func testBackgroundColorValues() {
        XCTAssertEqual(BackgroundColor.white.red, 255)
        XCTAssertEqual(BackgroundColor.white.green, 255)
        XCTAssertEqual(BackgroundColor.white.blue, 255)
        XCTAssertEqual(BackgroundColor.blue.hexDescription, "#438EDB")
        XCTAssertEqual(BackgroundColor.red.hexDescription, "#FF0000")
    }

    func testRenderMatchesTargetPixelSize() {
        let source = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 800)).image { ctx in
            UIColor.systemBlue.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 800))
        }
        var doc = PhotoDocument()
        doc.sourceImage = source
        doc.size = PhotoSize.with(id: "one-inch")!
        let output = ImageProcessor.render(document: doc, mask: nil)
        XCTAssertNotNil(output)
        XCTAssertEqual(output?.cgImage?.width, 295)
        XCTAssertEqual(output?.cgImage?.height, 413)
    }

    func testExportJPEGRespectsFileSizeLimit() {
        let source = UIGraphicsImageRenderer(size: CGSize(width: 295, height: 413)).image { ctx in
            UIColor.blue.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 295, height: 413))
        }
        let data = ImageProcessor.exportData(image: source, format: .jpeg, maxFileSizeKB: 10)
        XCTAssertNotNil(data)
        XCTAssertLessThanOrEqual(data!.count, 10 * 1024)
    }
}
