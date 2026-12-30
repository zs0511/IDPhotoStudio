import SwiftUI
import UIKit

struct CameraView: UIViewControllerRepresentable {
    let onImage: (UIImage, Bool) -> Void
    let onDismiss: () -> Void
    let targetSize: PhotoSize

    func makeCoordinator() -> Coordinator {
        Coordinator(onImage: onImage, onDismiss: onDismiss)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraDevice = .front
        picker.cameraCaptureMode = .photo
        picker.allowsEditing = false
        picker.showsCameraControls = true
        picker.delegate = context.coordinator
        picker.cameraOverlayView = CameraGuideOverlay(
            aspect: CGFloat(targetSize.widthPixels) / CGFloat(targetSize.heightPixels)
        )
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onImage: (UIImage, Bool) -> Void
        let onDismiss: () -> Void

        init(onImage: @escaping (UIImage, Bool) -> Void, onDismiss: @escaping () -> Void) {
            self.onImage = onImage
            self.onDismiss = onDismiss
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onDismiss()
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onImage(image, picker.cameraDevice == .front)
            }
            onDismiss()
        }
    }
}

/// 相机取景参考层：按目标尺寸比例显示取景框、头顶线与人脸框
private final class CameraGuideOverlay: UIView {
    let aspect: CGFloat

    init(aspect: CGFloat) {
        self.aspect = aspect
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let topInset: CGFloat = 92
        let bottomInset: CGFloat = 132
        let maxWidth = rect.width - 48
        let maxHeight = rect.height - topInset - bottomInset
        let width = min(maxWidth, maxHeight * aspect)
        let height = width / aspect
        let frame = CGRect(x: (rect.width - width) / 2, y: topInset, width: width, height: height)

        ctx.setFillColor(UIColor.black.withAlphaComponent(0.42).cgColor)
        ctx.fill(rect)
        ctx.clear(frame)

        ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.92).cgColor)
        ctx.setLineWidth(1.6)
        ctx.setLineDash(phase: 0, lengths: [7, 5])
        ctx.stroke(frame)

        let headLineY = frame.minY + frame.height * 0.07
        ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.65).cgColor)
        ctx.setLineWidth(1.2)
        ctx.move(to: CGPoint(x: frame.minX + 12, y: headLineY))
        ctx.addLine(to: CGPoint(x: frame.maxX - 12, y: headLineY))
        ctx.strokePath()

        let faceBox = CGRect(x: frame.minX + frame.width * 0.22,
                             y: frame.minY + frame.height * 0.13,
                             width: frame.width * 0.56,
                             height: frame.height * 0.62)
        ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.75).cgColor)
        ctx.stroke(faceBox)

        drawLabel("将面部置于虚线框内", at: CGPoint(x: 0, y: 52), width: rect.width, size: 15, bold: true)
        drawLabel("正对镜头 · 光线均匀 · 头顶留白约一指",
                  at: CGPoint(x: 0, y: frame.maxY + 16), width: rect.width, size: 13, bold: false)
    }

    private func drawLabel(_ text: String, at point: CGPoint, width: CGFloat, size: CGFloat, bold: Bool) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular),
            .foregroundColor: UIColor.white.withAlphaComponent(0.95),
            .paragraphStyle: paragraph,
            .shadow: {
                let shadow = NSShadow()
                shadow.shadowColor = UIColor.black.withAlphaComponent(0.6)
                shadow.shadowBlurRadius = 4
                return shadow
            }()
        ]
        text.draw(in: CGRect(x: 0, y: point.y, width: width, height: 28), withAttributes: attributes)
    }
}
