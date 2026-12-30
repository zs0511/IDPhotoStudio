import Foundation
import UIKit

enum ExportFormat: String, CaseIterable, Identifiable {
    case jpeg = "JPEG"
    case png = "PNG"

    var id: String { rawValue }
    var fileExtension: String { rawValue.lowercased() }
    var mimeType: String { rawValue == "JPEG" ? "image/jpeg" : "image/png" }
}

struct PhotoDocument: Equatable {
    var sourceImage: UIImage?
    var size: PhotoSize = PhotoSize.presets[0]
    var backgroundColor: BackgroundColor = .blue
    var scale: CGFloat = 1.0
    var offset: CGSize = .zero
    var rotationDegrees: Double = 0
    var replaceBackground: Bool = true
    var exportFormat: ExportFormat = .jpeg
    var limitFileSize: Bool = true

    var targetPixelSize: CGSize {
        CGSize(width: size.widthPixels, height: size.heightPixels)
    }

    var dpi: Double { size.dpi }

    var suggestedFileName: String {
        size.suggestedFileName(background: backgroundColor, format: exportFormat)
    }
}
