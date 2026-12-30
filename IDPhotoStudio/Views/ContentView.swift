import SwiftUI
import PhotosUI
import UIKit

struct ContentView: View {
    @StateObject private var viewModel = PhotoEditorViewModel()
    @State private var showCamera = false
    @State private var showSizePicker = false
    @State private var showPhotoPicker = false
    @State private var pickerItem: PhotosPickerItem?

    private var fileLimitText: String {
        if let limit = viewModel.document.size.maxFileSizeKB {
            return "（≤ \(limit) KB）"
        }
        return ""
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ZStack {
                    Color.black.opacity(0.88)
                    if viewModel.hasPhoto {
                        CropEditorView(viewModel: viewModel)
                            .padding(20)
                    } else {
                        VStack(spacing: 14) {
                            Image(systemName: "person.crop.rectangle.stack")
                                .font(.system(size: 52))
                                .foregroundStyle(.white.opacity(0.55))
                            Text("拍摄或选择一张正面照")
                                .font(.headline).foregroundStyle(.white)
                            Text("请露出五官、正对镜头，背景尽量简洁")
                                .font(.caption).foregroundStyle(.white.opacity(0.65))
                            HStack(spacing: 12) {
                                Button("拍照") { showCamera = true }
                                    .buttonStyle(.borderedProminent)
                                Button("从相册选择") { showPhotoPicker = true }
                                    .buttonStyle(.bordered)
                                    .tint(.white)
                            }
                        }
                    }
                    if viewModel.isProcessing {
                        ProgressView()
                            .padding(10)
                            .background(.regularMaterial, in: Capsule())
                    }
                }
                .frame(maxHeight: .infinity)

                if let guidance = viewModel.faceGuidance {
                    HStack(spacing: 8) {
                        Image(systemName: guidance.isGood ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        Text(guidance.message)
                        Spacer()
                    }
                    .font(.caption)
                    .foregroundStyle(guidance.isGood ? .green : .orange)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.secondary.opacity(0.08))
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            showSizePicker = true
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("证件照尺寸").font(.caption).foregroundStyle(.secondary)
                                    Text("\(viewModel.document.size.name) · \(viewModel.document.size.millimeterDescription)")
                                        .font(.subheadline.weight(.semibold))
                                    Text(viewModel.document.size.pixelDescription)
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                            }
                            .padding(12)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)

                        HStack {
                            Text("背景底色").font(.subheadline.weight(.medium))
                            Spacer()
                            ForEach(BackgroundColor.all) { color in
                                Button {
                                    viewModel.selectBackground(color)
                                } label: {
                                    VStack(spacing: 4) {
                                        Circle()
                                            .fill(color.uiColor)
                                            .frame(width: 32, height: 32)
                                            .overlay(Circle().stroke(
                                                viewModel.document.backgroundColor.id == color.id ? Color.primary : Color.secondary.opacity(0.3),
                                                lineWidth: viewModel.document.backgroundColor.id == color.id ? 2.5 : 1
                                            ))
                                        Text(color.name).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal, 6)
                            }
                        }

                        HStack {
                            Toggle("智能换底色", isOn: Binding(
                                get: { viewModel.document.replaceBackground },
                                set: { viewModel.setReplaceBackground($0) }
                            ))
                            .font(.subheadline)
                            Spacer()
                            Button { viewModel.rotate90() } label: {
                                Label("旋转", systemImage: "rotate.right")
                            }
                            .buttonStyle(.bordered).controlSize(.small)
                            Button { viewModel.resetTransform() } label: {
                                Label("复位", systemImage: "arrow.counterclockwise")
                            }
                            .buttonStyle(.bordered).controlSize(.small)
                        }

                        HStack {
                            Text("导出格式").font(.subheadline)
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

                        HStack(spacing: 10) {
                            Button("拍照") { showCamera = true }
                                .buttonStyle(.bordered)
                            Button("相册") { showPhotoPicker = true }
                                .buttonStyle(.bordered)
                            Button {
                                Task { await viewModel.export() }
                            } label: {
                                Text("生成证件照").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!viewModel.hasPhoto || viewModel.isProcessing)
                        }
                        .padding(.top, 4)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("证件照工坊")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSizePicker = true } label: {
                        Label("尺寸", systemImage: "ruler")
                    }
                }
            }
            .sheet(isPresented: $showCamera) {
                CameraView(
                    onImage: { viewModel.selectSource($0) },
                    onDismiss: { showCamera = false }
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
            .alert("错误", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .onChange(of: pickerItem) { item in
                Task {
                    guard let item else { return }
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        viewModel.selectSource(image)
                    }
                    pickerItem = nil
                }
            }
            .overlay(alignment: .top) {
                if let toast = viewModel.toastMessage {
                    Text(toast)
                        .font(.caption)
                        .padding(10)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.top, 8)
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                viewModel.toastMessage = nil
                            }
                        }
                }
            }
        }
    }
}

private struct ExportResultView: View {
    @ObservedObject var viewModel: PhotoEditorViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showShare = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let image = viewModel.exportedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 360)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                if let data = viewModel.exportedData {
                    Text("\(viewModel.document.size.name) · \(viewModel.document.size.pixelDescription) · \(data.count / 1024) KB")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 14) {
                    Button("保存到相册") {
                        Task { await viewModel.saveToPhotos() }
                    }
                    .buttonStyle(.borderedProminent)
                    Button("分享") { showShare = true }
                        .buttonStyle(.bordered)
                }
            }
            .padding()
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
