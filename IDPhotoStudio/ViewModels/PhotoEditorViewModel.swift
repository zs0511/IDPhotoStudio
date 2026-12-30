import Foundation
import SwiftUI
import UIKit

@MainActor
final class PhotoEditorViewModel: ObservableObject {
    @Published var document = PhotoDocument()
    @Published var previewImage: UIImage?
    @Published var compositionCheck: CompositionCheck?
    @Published var isProcessing = false
    @Published var isExporting = false
    @Published var segmentationAvailable = true
    @Published var errorMessage: String?
    @Published var toastMessage: String?
    @Published var exportedImage: UIImage?
    @Published var exportedData: Data?
    @Published var exportedFileName: String = ""
    @Published var showExportSheet = false

    private var fastMask: CGImage?
    private var accurateMask: CGImage?
    private var processingTask: Task<Void, Never>?
    private var compositionTask: Task<Void, Never>?

    var hasPhoto: Bool { document.sourceImage != nil }

    func selectSourceData(_ data: Data, mirrored: Bool = false) {
        guard var image = ImageProcessor.downsample(imageData: data) else {
            errorMessage = "无法读取这张照片，请换一张重试"
            return
        }
        if mirrored { image = ImageProcessor.mirrored(image) }
        selectSource(image)
    }

    func selectSource(_ image: UIImage, mirrored: Bool) {
        selectSource(mirrored ? ImageProcessor.mirrored(image) : image)
    }

    func selectSource(_ image: UIImage) {
        document.sourceImage = image
        document.scale = 1.0
        document.offset = .zero
        document.rotationDegrees = 0
        fastMask = nil
        accurateMask = nil
        previewImage = nil
        compositionCheck = nil
        exportedImage = nil
        exportedData = nil
        isProcessing = true

        processingTask?.cancel()
        compositionTask?.cancel()
        processingTask = Task {
            let mask = await ImageProcessor.segmentPerson(in: image, accurate: false)
            guard !Task.isCancelled else { return }
            self.fastMask = mask
            self.accurateMask = nil
            self.segmentationAvailable = mask != nil
            self.isProcessing = false
            self.refreshPreview()
            await self.validateComposition()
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
        haptic()
        refreshPreview()
        scheduleCompositionCheck()
    }

    func selectBackground(_ color: BackgroundColor) {
        document.backgroundColor = color
        haptic()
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
        haptic()
        refreshPreview()
        scheduleCompositionCheck()
    }

    func resetTransform() {
        document.scale = 1.0
        document.offset = .zero
        document.rotationDegrees = 0
        haptic()
        refreshPreview()
        scheduleCompositionCheck()
    }

    func setReplaceBackground(_ enabled: Bool) {
        document.replaceBackground = enabled
        haptic()
        refreshPreview()
    }

    func refreshPreview() {
        guard document.sourceImage != nil else {
            previewImage = nil
            return
        }
        previewImage = ImageProcessor.render(document: document, mask: fastMask, quality: .preview)
    }

    /// 手势结束后校验成片构图，避免拖动过程中频繁调用 Vision
    func scheduleCompositionCheck() {
        guard hasPhoto else { return }
        compositionTask?.cancel()
        compositionTask = Task {
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled else { return }
            await validateComposition()
        }
    }

    func validateComposition() async {
        guard let image = previewImage else { return }
        let check = await ImageProcessor.checkComposition(in: image)
        guard !Task.isCancelled else { return }
        compositionCheck = check
    }

    func export() async {
        guard let source = document.sourceImage else { return }
        isExporting = true
        defer { isExporting = false }

        let mask: CGImage?
        if document.replaceBackground {
            let accurate = accurateMask ?? (await ImageProcessor.segmentPerson(in: source, accurate: true))
            accurateMask = accurate
            mask = accurate
            segmentationAvailable = accurate != nil
            if accurate == nil {
                toastMessage = "人像分割未成功，已按原背景导出；可关闭智能换底色并在纯色墙前拍摄"
            }
        } else {
            mask = nil
        }

        guard let image = ImageProcessor.render(document: document, mask: mask, quality: .export) else {
            errorMessage = "渲染失败，请重新选择照片"
            return
        }
        let limit = document.limitFileSize ? document.size.maxFileSizeKB : nil
        guard let data = ImageProcessor.exportData(image: image,
                                                   format: document.exportFormat,
                                                   maxFileSizeKB: limit,
                                                   dpi: document.dpi) else {
            errorMessage = "生成图片数据失败"
            return
        }
        exportedImage = image
        exportedData = data
        exportedFileName = document.suggestedFileName
        showExportSheet = true
        haptic(.medium)
        if let limit, data.count > limit * 1024 {
            toastMessage = "已优先保证画质，文件 \(data.count / 1024)KB 超过 \(limit)KB；可关闭大小限制"
        }
    }

    func saveToPhotos() async {
        guard let data = exportedData else { return }
        do {
            try await PhotoLibrarySaver.save(data: data,
                                             filename: exportedFileName,
                                             mimeType: document.exportFormat.mimeType)
            toastMessage = "已保存到相册"
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}
