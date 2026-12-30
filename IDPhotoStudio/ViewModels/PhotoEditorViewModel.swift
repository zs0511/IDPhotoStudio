import Foundation
import SwiftUI
import UIKit

@MainActor
final class PhotoEditorViewModel: ObservableObject {
    @Published var document = PhotoDocument()
    @Published var previewImage: UIImage?
    @Published var faceGuidance: FaceGuidance?
    @Published var isProcessing = false
    @Published var errorMessage: String?
    @Published var toastMessage: String?
    @Published var exportedImage: UIImage?
    @Published var exportedData: Data?
    @Published var showExportSheet = false

    private var cachedMask: CGImage?
    private var processingTask: Task<Void, Never>?

    var hasPhoto: Bool { document.sourceImage != nil }

    func selectSource(_ image: UIImage) {
        document.sourceImage = image
        document.scale = 1.0
        document.offset = .zero
        document.rotationDegrees = 0
        cachedMask = nil
        previewImage = nil
        faceGuidance = nil
        exportedImage = nil
        exportedData = nil
        isProcessing = true

        processingTask?.cancel()
        processingTask = Task {
            async let guidance = ImageProcessor.detectFace(in: image)
            async let mask = ImageProcessor.segmentPerson(in: image, accurate: false)
            let g = await guidance
            let m = await mask
            guard !Task.isCancelled else { return }
            self.faceGuidance = g
            self.cachedMask = m
            self.isProcessing = false
            self.refreshPreview()
        }
    }

    func selectSize(_ size: PhotoSize, applyRecommendedBackground: Bool = true) {
        document.size = size
        document.scale = 1.0
        document.offset = .zero
        if applyRecommendedBackground {
            document.backgroundColor = BackgroundColor.with(id: size.recommendedBackgroundID)
            if size.id == "custom" { toastMessage = "已切换自定义尺寸，可在尺寸页调整宽高" }
        }
        refreshPreview()
    }

    func selectBackground(_ color: BackgroundColor) {
        document.backgroundColor = color
        refreshPreview()
    }

    func setScale(_ scale: CGFloat) {
        document.scale = min(3.0, max(0.4, scale))
        refreshPreview()
    }

    func setOffset(_ offset: CGSize) {
        let maxX = CGFloat(document.size.widthPixels) * 1.2
        let maxY = CGFloat(document.size.heightPixels) * 1.2
        document.offset = CGSize(width: min(maxX, max(-maxX, offset.width)),
                                 height: min(maxY, max(-maxY, offset.height)))
        refreshPreview()
    }

    func rotate90() {
        document.rotationDegrees = (document.rotationDegrees + 90.0).truncatingRemainder(dividingBy: 360.0)
        refreshPreview()
    }

    func resetTransform() {
        document.scale = 1.0
        document.offset = .zero
        document.rotationDegrees = 0
        refreshPreview()
    }

    func setReplaceBackground(_ enabled: Bool) {
        document.replaceBackground = enabled
        refreshPreview()
    }

    func refreshPreview() {
        guard document.sourceImage != nil else {
            previewImage = nil
            return
        }
        previewImage = ImageProcessor.render(document: document, mask: cachedMask)
    }

    func export() async {
        guard let source = document.sourceImage else { return }
        isProcessing = true
        defer { isProcessing = false }

        let mask: CGImage?
        if document.replaceBackground {
            if let cachedMask { mask = cachedMask }
            else { mask = await ImageProcessor.segmentPerson(in: source, accurate: true) }
        } else {
            mask = nil
        }

        guard let image = ImageProcessor.render(document: document, mask: mask) else {
            errorMessage = "渲染失败，请重新选择照片"
            return
        }
        let limit = document.limitFileSize ? document.size.maxFileSizeKB : nil
        guard let data = ImageProcessor.exportData(image: image,
                                                   format: document.exportFormat,
                                                   maxFileSizeKB: limit) else {
            errorMessage = "生成图片数据失败"
            return
        }
        exportedImage = image
        exportedData = data
        showExportSheet = true
        if let limit, data.count > limit * 1024 {
            toastMessage = "已尽量压缩，仍超过 \(limit)KB；可切换 JPEG 或关闭大小限制"
        }
    }

    func saveToPhotos() async {
        guard let image = exportedImage else { return }
        let limit = document.limitFileSize ? document.size.maxFileSizeKB : nil
        do {
            try await PhotoLibrarySaver.save(image: image,
                                             format: document.exportFormat,
                                             maxFileSizeKB: limit)
            toastMessage = "已保存到相册"
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
