import Foundation
import UIKit
import CoreGraphics
import CoreImage
import CoreVideo
import ImageIO
import UniformTypeIdentifiers
import Vision

struct CompositionCheck: Equatable {
    enum Issue: String {
        case good = "构图合适，可以直接生成"
        case noFace = "未检测到人脸，请露出完整正面五官"
        case multipleFaces = "检测到多张人脸，请只保留一人"
        case headTooHigh = "头顶留白不足，请向下拖动照片"
        case headTooLow = "头顶留白过多，请向上拖动照片"
        case tooSmall = "人脸偏小，请双指放大"
        case tooLarge = "人脸偏大，请双指缩小或后退"
        case offCenterLeft = "人脸偏左，请向右拖动照片"
        case offCenterRight = "人脸偏右，请向左拖动照片"
        case notFrontal = "请正对镜头，保持双耳与双眼水平"
    }

    let issue: Issue
    let faceRect: CGRect?

    var message: String { issue.rawValue }
    var isGood: Bool { issue == .good }
}

enum RenderQuality {
    case preview
    case export
}

enum ImageProcessor {

    private static let ciContext = CIContext(options: nil)

    // MARK: - Orientation & Memory

    /// 将任意 EXIF 方向的 UIImage 转为像素正向的 CGImage
    static func normalizedCGImage(from image: UIImage) -> CGImage? {
        guard let cg = image.cgImage else { return nil }
        if image.imageOrientation == .up { return cg }

        let size = CGSize(width: cg.width, height: cg.height)
        UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
        defer { UIGraphicsEndImageContext() }
        image.draw(in: CGRect(origin: .zero, size: size))
        return UIGraphicsGetImageFromCurrentImageContext()?.cgImage
    }

    /// 前置自拍水平镜像，使成片与取景预览左右一致
    static func mirrored(_ image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { context in
            let flip = CGAffineTransform(translationX: -image.size.width, y: 0)
                .scaledBy(x: -1, y: 1)
            context.ctm = context.ctm.concatenating(flip)
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    /// 限制导入图片最长边，避免高像素照片导致内存峰值与 Vision 卡顿
    static func downsample(imageData: Data, maxDimension: CGFloat = 3000) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil) else {
            return UIImage(data: imageData)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDimension
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return UIImage(data: imageData)
        }
        return UIImage(cgImage: cg)
    }

    // MARK: - Vision

    /// 使用系统 Vision 人像分割生成背景替换掩码（白=人像，黑=背景）
    static func segmentPerson(in image: UIImage, accurate: Bool = true) async -> CGImage? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let cgImage = normalizedCGImage(from: image) else {
                    continuation.resume(returning: nil)
                    return
                }
                let request = VNGeneratePersonSegmentationRequest()
                request.qualityLevel = accurate ? .accurate : .fast
                request.outputPixelFormat = kCVPixelFormatType_OneComponent8
                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                do {
                    try handler.perform([request])
                    guard let buffer = request.results?.first?.pixelBuffer else {
                        continuation.resume(returning: nil)
                        return
                    }
                    let ci = CIImage(cvPixelBuffer: buffer)
                    let mask = CIContext().createCGImage(ci, from: ci.extent)
                    continuation.resume(returning: mask)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    /// 基于最终成片检查证件照构图，给出可操作的调整建议
    static func checkComposition(in image: UIImage) async -> CompositionCheck {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let source = normalizedCGImage(from: image) else {
                    continuation.resume(returning: CompositionCheck(issue: .noFace, faceRect: nil))
                    return
                }
                // 小尺寸成片上采样后再检测，提升人脸框稳定性
                let cgImage: CGImage
                if max(source.width, source.height) < 800 {
                    let scale = 800.0 / Double(max(source.width, source.height))
                    let size = CGSize(width: Double(source.width) * scale, height: Double(source.height) * scale)
                    UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
                    UIImage(cgImage: source).draw(in: CGRect(origin: .zero, size: size))
                    cgImage = UIGraphicsGetImageFromCurrentImageContext()?.cgImage ?? source
                    UIGraphicsEndImageContext()
                } else {
                    cgImage = source
                }

                let request = VNDetectFaceRectanglesRequest()
                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                do {
                    try handler.perform([request])
                    let faces = request.results ?? []
                    if faces.isEmpty {
                        continuation.resume(returning: CompositionCheck(issue: .noFace, faceRect: nil))
                        return
                    }
                    if faces.count > 1 {
                        let largest = faces.max { $0.boundingBox.height < $1.boundingBox.height }!
                        continuation.resume(returning: CompositionCheck(
                            issue: .multipleFaces, faceRect: normalizedRect(largest.boundingBox)
                        ))
                        return
                    }
                    let face = faces[0]
                    let box = normalizedRect(face.boundingBox)
                    let yaw = face.yaw?.doubleValue ?? 0
                    let roll = face.roll?.doubleValue ?? 0
                    let centerX = box.midX
                    let faceHeight = box.height

                    let issue: CompositionCheck.Issue
                    if abs(yaw) > 0.42 || abs(roll) > 0.30 || box.width / max(0.001, faceHeight) > 1.08 {
                        issue = .notFrontal
                    } else if faceHeight < 0.36 {
                        issue = .tooSmall
                    } else if faceHeight > 0.78 {
                        issue = .tooLarge
                    } else if box.minY < 0.05 {
                        issue = .headTooHigh
                    } else if box.minY > 0.22 {
                        issue = .headTooLow
                    } else if centerX < 0.43 {
                        issue = .offCenterLeft
                    } else if centerX > 0.57 {
                        issue = .offCenterRight
                    } else {
                        issue = .good
                    }
                    continuation.resume(returning: CompositionCheck(issue: issue, faceRect: box))
                } catch {
                    continuation.resume(returning: CompositionCheck(issue: .noFace, faceRect: nil))
                }
            }
        }
    }

    /// Vision 的 boundingBox 原点在左下，转换为原点左上的归一化矩形
    private static func normalizedRect(_ box: CGRect) -> CGRect {
        CGRect(x: box.origin.x,
               y: 1.0 - box.origin.y - box.height,
               width: box.width,
               height: box.height)
    }

    // MARK: - Render

    /// 按目标尺寸、缩放/位移/旋转、底色与掩码渲染证件照
    static func render(document: PhotoDocument, mask: CGImage?, quality: RenderQuality = .export) -> UIImage? {
        guard let source = document.sourceImage,
              let cgImage = normalizedCGImage(from: source) else { return nil }

        let w = document.size.widthPixels
        let h = document.size.heightPixels
        guard w > 0, h > 0 else { return nil }

        let baseScale = max(Double(w) / Double(cgImage.width), Double(h) / Double(cgImage.height))
        let totalScale = baseScale * Double(max(0.2, document.scale))
        let angle = CGFloat(document.rotationDegrees * .pi / 180.0)

        func drawTransformed(into ctx: CGContext, image: CGImage) {
            // 转为左上原点、y 向下坐标系，便于与 SwiftUI 手势偏移保持一致
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: 1, y: -1)
            ctx.translateBy(x: CGFloat(w) / 2 + document.offset.width,
                            y: CGFloat(h) / 2 + document.offset.height)
            ctx.rotate(by: angle)
            ctx.scaleBy(x: CGFloat(totalScale), y: CGFloat(totalScale))
            ctx.draw(image, in: CGRect(x: -CGFloat(image.width) / 2,
                                       y: -CGFloat(image.height) / 2,
                                       width: CGFloat(image.width),
                                       height: CGFloat(image.height)))
        }

        func makeContext(transparent: Bool) -> CGContext? {
            let cs = CGColorSpaceCreateDeviceRGB()
            let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
            guard let ctx = CGContext(data: nil, width: w, height: h,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: cs, bitmapInfo: bitmapInfo) else { return nil }
            ctx.interpolationQuality = quality == .export ? .high : .medium
            if !transparent {
                drawBackground(into: ctx, document: document, width: w, height: h)
            }
            return ctx
        }

        func drawLayer(_ image: CGImage, transparent: Bool) -> CGImage? {
            guard let ctx = makeContext(transparent: transparent) else { return nil }
            drawTransformed(into: ctx, image: image)
            return ctx.makeImage()
        }

        guard let portrait = drawLayer(cgImage, transparent: true) else { return nil }

        if document.replaceBackground,
           let mask,
           mask.width == cgImage.width,
           mask.height == cgImage.height,
           let maskLayer = drawLayer(mask, transparent: false),
           let backgroundLayer = makeContext(transparent: false)?.makeImage() {

            let extent = CGRect(x: 0, y: 0, width: w, height: h)
            let portraitCI = CIImage(cgImage: portrait)
            let backgroundCI = CIImage(cgImage: backgroundLayer)
            let blurRadius = quality == .export ? 1.25 : 0.8
            let softMask = CIImage(cgImage: maskLayer)
                .clampedToExtent()
                .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: blurRadius])
                .cropped(to: extent)

            let blend = CIFilter(name: "CIBlendWithMask")
            blend?.setValue(backgroundCI, forKey: "inputBackgroundImage")
            blend?.setValue(portraitCI, forKey: "inputImage")
            blend?.setValue(softMask, forKey: "inputMaskImage")

            if let output = blend?.outputImage,
               let composited = ciContext.createCGImage(output, from: extent) {
                return UIImage(cgImage: composited)
            }
        }

        guard let flat = drawLayer(cgImage, transparent: false) else { return nil }
        return UIImage(cgImage: flat)
    }

    private static func drawBackground(into ctx: CGContext, document: PhotoDocument, width: Int, height: Int) {
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        if let bottom = document.backgroundColor.bottom {
            let colors = [document.backgroundColor.cgColor, bottom.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: colors, locations: [0.0, 1.0]) {
                ctx.drawLinearGradient(gradient,
                                       start: CGPoint(x: 0, y: 0),
                                       end: CGPoint(x: 0, y: CGFloat(height)),
                                       options: [])
                return
            }
        }
        ctx.setFillColor(document.backgroundColor.cgColor)
        ctx.fill(rect)
    }

    // MARK: - Export

    /// 按格式与文件大小上限生成导出数据；JPEG 质量下限 0.45 保证画质，并写入 DPI 元数据
    static func exportData(image: UIImage,
                           format: ExportFormat,
                           maxFileSizeKB: Int?,
                           dpi: Double = PhotoSize.defaultDPI) -> Data? {
        let opaque = flattenToOpaque(image)
        switch format {
        case .png:
            return imageData(from: opaque, type: UTType.png.identifier as CFString,
                             quality: nil, dpi: dpi)
        case .jpeg:
            guard let limit = maxFileSizeKB, limit > 0 else {
                return imageData(from: opaque, type: UTType.jpeg.identifier as CFString,
                                 quality: 0.95, dpi: dpi)
            }
            let maxBytes = limit * 1024
            var best: Data?
            var quality: CGFloat = 0.95
            while quality >= 0.45 {
                guard let data = imageData(from: opaque, type: UTType.jpeg.identifier as CFString,
                                           quality: quality, dpi: dpi) else { break }
                best = data
                if data.count <= maxBytes { return data }
                quality -= 0.05
            }
            return best
        }
    }

    /// 去除 alpha 并合成到白底，避免 JPEG 编码黑边与体积膨胀
    private static func flattenToOpaque(_ image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            UIColor.white.setFill()
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    /// 使用 CGImageDestination 输出带 DPI 元数据、无冗余信息的图片数据
    private static func imageData(from image: UIImage,
                                  type: CFString,
                                  quality: CGFloat?,
                                  dpi: Double) -> Data? {
        guard let cgImage = image.cgImage else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, type, 1, nil) else {
            return nil
        }
        var options: [CFString: Any] = [
            kCGImagePropertyDPIWidth: dpi,
            kCGImagePropertyDPIHeight: dpi
        ]
        if let quality { options[kCGImageDestinationLossyCompressionQuality] = quality }
        CGImageDestinationAddImage(destination, cgImage, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
