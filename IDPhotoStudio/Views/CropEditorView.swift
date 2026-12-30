import SwiftUI

struct CropEditorView: View {
    @ObservedObject var viewModel: PhotoEditorViewModel
    @State private var dragStartOffset: CGSize = .zero
    @State private var zoomStartScale: CGFloat = 1.0

    var body: some View {
        GeometryReader { geo in
            let target = viewModel.document.targetPixelSize
            let ratio = CGFloat(target.width) / max(1, CGFloat(target.height))
            let displayWidth = min(geo.size.width, geo.size.height * ratio)
            let displayHeight = displayWidth / ratio
            let pixelsPerPoint = CGFloat(target.width) / max(1, displayWidth)

            ZStack {
                if let image = viewModel.previewImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else {
                    Color.secondary.opacity(0.12)
                    ProgressView()
                }
                GuideOverlayView()
            }
            .frame(width: displayWidth, height: displayHeight)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.25), lineWidth: 1))
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        viewModel.setOffset(CGSize(
                            width: dragStartOffset.width + value.translation.width * pixelsPerPoint,
                            height: dragStartOffset.height + value.translation.height * pixelsPerPoint
                        ))
                    }
                    .onEnded { _ in dragStartOffset = viewModel.document.offset }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        viewModel.setScale(zoomStartScale * value)
                    }
                    .onEnded { _ in zoomStartScale = viewModel.document.scale }
            )
            .onTapGesture(count: 2) {
                dragStartOffset = .zero
                zoomStartScale = 1.0
                viewModel.resetTransform()
            }
        }
    }
}

private struct GuideOverlayView: View {
    var body: some View {
        Canvas { context, size in
            let style = StrokeStyle(lineWidth: 1.4, dash: [6, 5])
            let faceBox = CGRect(x: size.width * 0.22,
                                 y: size.height * 0.13,
                                 width: size.width * 0.56,
                                 height: size.height * 0.62)
            context.stroke(Path(roundedRect: faceBox, cornerRadius: 10),
                           with: .color(.white.opacity(0.85)), style: style)

            let headTop = size.height * 0.07
            context.stroke(Path { path in
                path.move(to: CGPoint(x: size.width * 0.08, y: headTop))
                path.addLine(to: CGPoint(x: size.width * 0.92, y: headTop))
            }, with: .color(.white.opacity(0.55)), style: style)

            let shoulderLine = size.height * 0.83
            context.stroke(Path { path in
                path.move(to: CGPoint(x: size.width * 0.08, y: shoulderLine))
                path.addLine(to: CGPoint(x: size.width * 0.92, y: shoulderLine))
            }, with: .color(.white.opacity(0.35)), style: style)
        }
        .allowsHitTesting(false)
    }
}
