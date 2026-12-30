import AVFoundation
import SwiftUI
import PhotosUI
import UIKit

struct ContentView: View {
    @StateObject private var viewModel = PhotoEditorViewModel()
    @State private var showCamera = false
    @State private var showSizePicker = false
    @State private var showPhotoPicker = false
    @State private var showSettingsAlert = false
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                previewArea
                compositionBar
                controlPanel
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("证件照工坊")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSizePicker = true } label: {
                        Label("尺寸", systemImage: "ruler")
                    }
                }
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraView(
                onImage: { image, isFront in
                    viewModel.selectSource(image, mirrored: isFront)
                },
                onDismiss: { showCamera = false },
                targetSize: viewModel.document.size
            )
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
        .sheet(isPresented: $showSizePicker) {
            SizeSelectionView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showExportSheet) {
            ExportResultView(viewModel: viewModel)
        }
        .alert("需要相机权限", isPresented: $showSettingsAlert) {
            Button("去设置") { openAppSettings() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("请在系统设置中允许「证件照工坊」使用相机。照片仅在本机处理，不会上传。")
        }
        .alert("错误", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .onChange(of: pickerItem) { item in
            Task { await loadPickedItem(item) }
        }
        .overlay(alignment: .top) {
            toastView
        }
    }

    private func loadPickedItem(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        if let data = try? await item.loadTransferable(type: Data.self) {
            viewModel.selectSourceData(data)
        }
        pickerItem = nil
    }

    private func openCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted { showCamera = true } else { showSettingsAlert = true }
                }
            }
        default:
            showSettingsAlert = true
        }
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private var previewArea: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.09, green: 0.13, blue: 0.22),
                         Color(red: 0.04, green: 0.06, blue: 0.11)],
                startPoint: .top, endPoint: .bottom
            )
            if viewModel.hasPhoto {
                CropEditorView(viewModel: viewModel)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 22)
                VStack {
                    HStack {
                        sizeBadge
                        Spacer()
                    }
                    Spacer()
                    HStack {
                        Spacer()
                        Text("拖动调整 · 双指缩放 · 双击复位")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.55))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.black.opacity(0.35), in: Capsule())
                    }
                }
                .padding(14)
                .allowsHitTesting(false)
            } else {
                emptyState
            }
            if viewModel.isProcessing || viewModel.isExporting {
                ProgressView()
                    .tint(.white)
                    .padding(12)
                    .background(.regularMaterial, in: Capsule())
            }
        }
    }

    private var sizeBadge: some View {
        Text("\(viewModel.document.size.name) · \(viewModel.document.size.pixelDescription)")
            .font(.caption2.weight(.medium))
            .foregroundStyle(.white.opacity(0.88))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.black.opacity(0.38), in: Capsule())
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.crop.rectangle.stack")
                .font(.system(size: 50, weight: .light))
                .foregroundStyle(.white.opacity(0.6))
            VStack(spacing: 5) {
                Text("拍一张合格证件照")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                Text("全程本地处理，照片不上传")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
            }
            HStack(spacing: 10) {
                Button(action: openCamera) {
                    Label("拍照", systemImage: "camera.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                Button { showPhotoPicker = true } label: {
                    Label("相册", systemImage: "photo.on.rectangle")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .tint(.white)
            }
            HStack(spacing: 8) {
                tipChip("光线均匀")
                tipChip("正对镜头")
                tipChip("露出眉耳")
                tipChip("纯色背景")
            }
            .padding(.top, 4)
        }
        .padding(24)
    }

    private func tipChip(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.75))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.white.opacity(0.10), in: Capsule())
    }

    @ViewBuilder
    private var compositionBar: some View {
        if let check = viewModel.compositionCheck {
            HStack(spacing: 8) {
                Image(systemName: check.isGood ? "checkmark.circle.fill" : "info.circle.fill")
                Text(check.message)
                Spacer()
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(check.isGood ? .green : .orange)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(check.isGood ? Color.green.opacity(0.10) : Color.orange.opacity(0.10))
            .animation(.easeInOut(duration: 0.2), value: check.issue)
        }
    }

    private var controlPanel: some View {
        ScrollView {
            VStack(spacing: 12) {
                sizeCard
                backgroundCard
                transformCard
                exportSettingsCard
                actionRow
            }
            .padding(16)
        }
    }

    private var sizeCard: some View {
        Button { showSizePicker = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "ruler")
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .frame(width: 34, height: 34)
                    .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 3) {
                    Text("证件照尺寸")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(viewModel.document.size.name) · \(viewModel.document.size.millimeterDescription)")
                        .font(.subheadline.weight(.semibold))
                    Text(viewModel.document.size.pixelDescription + "  ·  " + viewModel.document.size.dpiDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
            .cardStyle()
        }
        .buttonStyle(.plain)
    }

    private var backgroundCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("背景底色").font(.subheadline.weight(.semibold))
                Spacer()
                Text(viewModel.document.backgroundColor.hint)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            HStack(spacing: 0) {
                ForEach(BackgroundColor.all) { color in
                    backgroundButton(color)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(12)
        .cardStyle()
    }

    private func backgroundButton(_ color: BackgroundColor) -> some View {
        let selected = viewModel.document.backgroundColor.id == color.id
        return Button { viewModel.selectBackground(color) } label: {
            VStack(spacing: 5) {
                Circle()
                    .fill(swatchFill(color))
                    .frame(width: 34, height: 34)
                    .overlay(Circle()
                        .stroke(selected ? Color.accentColor : Color.secondary.opacity(0.35),
                                lineWidth: selected ? 2.6 : 1))
                    .shadow(color: .black.opacity(0.08), radius: 2)
                Text(color.name)
                    .font(.caption2.weight(selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.accentColor : .secondary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    private func swatchFill(_ color: BackgroundColor) -> AnyShapeStyle {
        if let bottom = color.bottom {
            return AnyShapeStyle(LinearGradient(
                colors: [Color(color.top.uiColor), Color(bottom.uiColor)],
                startPoint: .top, endPoint: .bottom
            ))
        }
        return AnyShapeStyle(Color(color.uiColor))
    }

    private var transformCard: some View {
        HStack(spacing: 8) {
            Toggle("智能换底色", isOn: Binding(
                get: { viewModel.document.replaceBackground },
                set: { viewModel.setReplaceBackground($0) }
            ))
            .font(.subheadline.weight(.medium))
            Spacer()
            Button { viewModel.rotate90() } label: {
                Label("旋转", systemImage: "rotate.right")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            Button { viewModel.resetTransform() } label: {
                Label("复位", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(12)
        .cardStyle()
    }

    private var exportSettingsCard: some View {
        VStack(spacing: 10) {
            HStack {
                Text("导出格式").font(.subheadline.weight(.medium))
                Spacer()
                Picker("格式", selection: Binding(
                    get: { viewModel.document.exportFormat },
                    set: { viewModel.document.exportFormat = $0 }
                )) {
                    ForEach(ExportFormat.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }
            Toggle("限制文件大小" + fileLimitText, isOn: Binding(
                get: { viewModel.document.limitFileSize },
                set: { viewModel.document.limitFileSize = $0 }
            ))
            .font(.subheadline)
        }
        .padding(12)
        .cardStyle()
    }

    private var fileLimitText: String {
        guard let limit = viewModel.document.size.maxFileSizeKB else { return "" }
        return "（≤ \(limit) KB）"
    }

    private var actionRow: some View {
        HStack(spacing: 10) {
            Button(action: openCamera) {
                Image(systemName: "camera.fill").font(.title3)
                    .frame(width: 46, height: 46)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            Button { showPhotoPicker = true } label: {
                Image(systemName: "photo.on.rectangle").font(.title3)
                    .frame(width: 46, height: 46)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            Button {
                Task { await viewModel.export() }
            } label: {
                HStack(spacing: 8) {
                    if viewModel.isExporting {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "wand.and.stars")
                    }
                    Text("生成证件照").font(.headline)
                }
                .frame(maxWidth: .infinity, minHeight: 46)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!viewModel.hasPhoto || viewModel.isProcessing || viewModel.isExporting)
        }
        .padding(.top, 2)
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast = viewModel.toastMessage {
            Text(toast)
                .font(.caption.weight(.medium))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.regularMaterial, in: Capsule())
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                        viewModel.toastMessage = nil
                    }
                }
        }
    }
}

private struct CardStyleModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color(uiColor: .secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 0.6))
    }
}

private extension View {
    func cardStyle() -> some View {
        modifier(CardStyleModifier())
    }
}

private struct ExportResultView: View {
    @ObservedObject var viewModel: PhotoEditorViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showShare = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let image = viewModel.exportedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 340)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                }
                VStack(spacing: 6) {
                    Text("证件照已生成")
                        .font(.headline)
                    if let data = viewModel.exportedData {
                        Text("\(viewModel.document.size.name) · \(viewModel.document.size.pixelDescription) · \(Int(viewModel.document.size.dpi))dpi · \(data.count / 1024) KB")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(viewModel.exportedFileName)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                HStack(spacing: 12) {
                    Button("保存到相册") {
                        Task { await viewModel.saveToPhotos() }
                    }
                    .buttonStyle(.borderedProminent)
                    Button("分享") { showShare = true }
                        .buttonStyle(.bordered)
                }
                Button("继续调整") { dismiss() }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .navigationTitle("生成完成")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .sheet(isPresented: $showShare) {
                if let image = viewModel.exportedImage {
                    ShareSheet(items: [image])
                }
            }
        }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
