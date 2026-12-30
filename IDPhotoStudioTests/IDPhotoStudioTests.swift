import XCTest
import ImageIO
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
        XCTAssertFalse(size.matches(query: "1寸"))
        XCTAssertTrue(PhotoSize.with(id: "large-one-inch")!.matches(query: "护照"))
    }

    func testBackgroundColorValues() {
        XCTAssertEqual(BackgroundColor.white.top.red, 255)
        XCTAssertEqual(BackgroundColor.white.top.green, 255)
        XCTAssertEqual(BackgroundColor.white.top.blue, 255)
        XCTAssertEqual(BackgroundColor.blue.hexDescription, "#438EDB")
        XCTAssertEqual(BackgroundColor.red.hexDescription, "#FF0000")
        XCTAssertTrue(BackgroundColor.gradientBlue.hasGradient)
        XCTAssertEqual(BackgroundColor.all.count, 4)
    }

    func testSuggestedFileName() {
        let name = PhotoSize.with(id: "one-inch")!
            .suggestedFileName(background: .blue, format: .jpeg)
        XCTAssertEqual(name, "一寸_蓝底_295x413.jpeg")
    }

    func testRenderMatchesTargetPixelSize() {
        let source = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 800)).image { ctx in
            UIColor.systemBlue.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 800))
        }
        var doc = PhotoDocument()
        doc.sourceImage = source
        doc.size = PhotoSize.with(id: "one-inch")!
        doc.backgroundColor = .gradientBlue
        let output = ImageProcessor.render(document: doc, mask: nil, quality: .preview)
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

    func testExportIncludesDPIMetadata() {
        let source = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 140)).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 100, height: 140))
        }
        guard let data = ImageProcessor.exportData(image: source, format: .jpeg,
                                                   maxFileSizeKB: nil, dpi: 350),
              let imageSource = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any],
              let dpiX = props[kCGImagePropertyDPIWidth] as? Double else {
            XCTFail("Missing JPEG data or DPI metadata")
            return
        }
        XCTAssertEqual(dpiX, 350, accuracy: 1)
    }

    func testMirroredImageKeepsDimensions() {
        let source = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 160)).image { ctx in
            UIColor.red.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 40, height: 160))
        }
        let mirrored = ImageProcessor.mirrored(source)
        XCTAssertEqual(mirrored.size, source.size)
        XCTAssertEqual(mirrored.cgImage?.width, source.cgImage?.width)
        XCTAssertEqual(mirrored.cgImage?.height, source.cgImage?.height)
    }

    func testCompositionCheckOnBlankImage() async {
        let blank = UIGraphicsImageRenderer(size: CGSize(width: 295, height: 413)).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 295, height: 413))
        }
        let check = await ImageProcessor.checkComposition(in: blank)
        XCTAssertEqual(check.issue, .noFace)
    }
}
