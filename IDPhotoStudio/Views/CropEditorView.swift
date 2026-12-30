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
                    Color.white.opacity(0.08)
                    ProgressView()
                        .tint(.white)
                }
                GuideOverlayView(
                    detectedFace: viewModel.compositionCheck?.faceRect,
                    isGood: viewModel.compositionCheck?.isGood ?? false
                )
            }
            .frame(width: displayWidth, height: displayHeight)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(0.22), lineWidth: 0.8)
            )
            .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        viewModel.setOffset(CGSize(
                            width: dragStartOffset.width + value.translation.width * pixelsPerPoint,
                            height: dragStartOffset.height + value.translation.height * pixelsPerPoint
                        ))
                    }
                    .onEnded { _ in
                        dragStartOffset = viewModel.document.offset
                        viewModel.scheduleCompositionCheck()
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        viewModel.setScale(zoomStartScale * value)
                    }
                    .onEnded { _ in
                        zoomStartScale = viewModel.document.scale
                        viewModel.scheduleCompositionCheck()
                    }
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
    let detectedFace: CGRect?
    let isGood: Bool

    var body: some View {
        Canvas { context, size in
            let dashed = StrokeStyle(lineWidth: 1.2, dash: [5, 5])
            let headTop = size.height * 0.07
            let shoulderLine = size.height * 0.83

            context.stroke(Path { path in
                path.move(to: CGPoint(x: size.width * 0.08, y: headTop))
                path.addLine(to: CGPoint(x: size.width * 0.92, y: headTop))
            }, with: .color(.white.opacity(0.45)), style: dashed)

            context.stroke(Path { path in
                path.move(to: CGPoint(x: size.width * 0.08, y: shoulderLine))
                path.addLine(to: CGPoint(x: size.width * 0.92, y: shoulderLine))
            }, with: .color(.white.opacity(0.28)), style: dashed)

            if let rect = detectedFace {
                let box = CGRect(x: rect.minX * size.width,
                                 y: rect.minY * size.height,
                                 width: rect.width * size.width,
                                 height: rect.height * size.height)
                let color: Color = isGood ? .green : .orange
                context.stroke(Path(roundedRect: box, cornerRadius: 6),
                               with: .color(color.opacity(0.9)),
                               style: StrokeStyle(lineWidth: 1.6, dash: [6, 4]))
            }
        }
        .allowsHitTesting(false)
        .animation(.easeInOut(duration: 0.2), value: detectedFace)
    }
}
