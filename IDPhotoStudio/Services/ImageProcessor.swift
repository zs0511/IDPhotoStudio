import Foundation
import UIKit
import CoreGraphics
import CoreImage
import CoreVideo
import UniformTypeIdentifiers
import Vision

struct FaceGuidance: Equatable {
    enum Status: String {
        case good = "构图合适"
        case noFace = "未检测到人脸"
        case multipleFaces = "画面中有多张人脸"
        case tooClose = "人脸过大，请稍微后退"
        case tooFar = "人脸过小，请靠近镜头"
        case offCenter = "请保持人脸居中"
        case invalidPosture = "请正对镜头，保持五官清晰"
    }

    let status: Status
    let faceRect: CGRect?

    var message: String { status.rawValue }
    var isGood: Bool { status == .good }
}

enum ImageProcessor {

    // MARK: - Orientation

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

    /// 检测人脸并给出证件照构图引导（faceRect 为归一化坐标，原点左上）
    static func detectFace(in image: UIImage) async -> FaceGuidance {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let cgImage = normalizedCGImage(from: image) else {
                    continuation.resume(returning: FaceGuidance(status: .noFace, faceRect: nil))
                    return
                }
                let request = VNDetectFaceRectanglesRequest()
                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                do {
                    try handler.perform([request])
                    let faces = request.results ?? []
                    if faces.isEmpty {
                        continuation.resume(returning: FaceGuidance(status: .noFace, faceRect: nil))
                        return
                    }
                    if faces.count > 1 {
                        let largest = faces.max { $0.boundingBox.height < $1.boundingBox.height }!
                        let rect = normalizedRect(largest.boundingBox)
                        continuation.resume(returning: FaceGuidance(status: .multipleFaces, faceRect: rect))
                        return
                    }
                    let face = faces[0]
                    let box = normalizedRect(face.boundingBox)
                    let centerX = box.midX
                    let faceHeight = box.height
                    let faceWidth = box.width
                    let yaw = face.yaw?.doubleValue ?? 0
                    let roll = face.roll?.doubleValue ?? 0

                    let status: FaceGuidance.Status
                    if faceHeight > 0.68 {
                        status = .tooClose
                    } else if faceHeight < 0.16 {
                        status = .tooFar
                    } else if abs(yaw) > 0.45 || abs(roll) > 0.35 {
                        status = .invalidPosture
                    } else if centerX < 0.35 || centerX > 0.65 {
                        status = .offCenter
                    } else if faceWidth / faceHeight > 1.05 {
                        status = .invalidPosture
                    } else {
                        status = .good
                    }
                    continuation.resume(returning: FaceGuidance(status: status, faceRect: box))
                } catch {
                    continuation.resume(returning: FaceGuidance(status: .noFace, faceRect: nil))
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

    /// 按目标尺寸、缩放/位移/旋转、底色与掩码渲染最终证件照
    static func render(document: PhotoDocument, mask: CGImage?) -> UIImage? {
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

        func drawLayer(_ image: CGImage, transparent: Bool) -> CGImage? {
            let cs = CGColorSpaceCreateDeviceRGB()
            let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
            guard let ctx = CGContext(data: nil, width: w, height: h,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: cs, bitmapInfo: bitmapInfo) else { return nil }
            if !transparent {
                ctx.setFillColor(document.backgroundColor.cgColor)
                ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            }
            drawTransformed(into: ctx, image: image)
            return ctx.makeImage()
        }

        guard let portrait = drawLayer(cgImage, transparent: true) else { return nil }

        if document.replaceBackground,
           let mask,
           mask.width == cgImage.width,
           mask.height == cgImage.height,
           let maskLayer = drawLayer(mask, transparent: false) {

            let ciContext = CIContext(options: nil)
            let extent = CGRect(x: 0, y: 0, width: w, height: h)
            let portraitCI = CIImage(cgImage: portrait)
            let backgroundCI = CIImage(color: CIColor(cgColor: document.backgroundColor.cgColor))
                .cropped(to: extent)
            let softMask = CIImage(cgImage: maskLayer)
                .clampedToExtent()
                .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 1.0])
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

    // MARK: - Export

    /// 按格式与文件大小上限生成导出数据（JPEG 自动迭代压缩质量）
    static func exportData(image: UIImage, format: ExportFormat, maxFileSizeKB: Int?) -> Data? {
        switch format {
        case .png:
            return image.pngData()
        case .jpeg:
            let opaque = flattenToOpaque(image)
            guard let limit = maxFileSizeKB, limit > 0 else {
                return jpegData(from: opaque, quality: 0.95)
            }
            let maxBytes = limit * 1024
            var best: Data?
            var quality: CGFloat = 0.95
            while quality >= 0.05 {
                guard let data = jpegData(from: opaque, quality: quality) else { break }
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

    /// 使用 CGImageDestination 输出无冗余元数据的 JPEG
    private static func jpegData(from image: UIImage, quality: CGFloat) -> Data? {
        guard let cgImage = image.cgImage else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else { return nil }
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, cgImage, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
