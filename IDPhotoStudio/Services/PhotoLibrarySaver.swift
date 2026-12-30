import Foundation
import Photos
import UIKit

enum PhotoLibraryError: LocalizedError {
    case denied
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .denied: return "未获得相册权限，请在系统设置中开启"
        case .saveFailed(let message): return "保存失败：\(message)"
        }
    }
}

enum PhotoLibrarySaver {
    static func requestAuthorization() async -> Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        switch status {
        case .authorized, .limited: return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                    continuation.resume(returning: status == .authorized || status == .limited)
                }
            }
        default: return false
        }
    }

    static func save(image: UIImage, format: ExportFormat, maxFileSizeKB: Int?) async throws {
        guard await requestAuthorization() else { throw PhotoLibraryError.denied }
        guard let data = ImageProcessor.exportData(image: image, format: format, maxFileSizeKB: maxFileSizeKB) else {
            throw PhotoLibraryError.saveFailed("无法生成图片数据")
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.uniformTypeIdentifier = format.mimeType
                request.addResource(with: .photo, data: data, options: options)
            } completionHandler: { success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: PhotoLibraryError.saveFailed(error?.localizedDescription ?? "未知错误"))
                }
            }
        }
    }
}
