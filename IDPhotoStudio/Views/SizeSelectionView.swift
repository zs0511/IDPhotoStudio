import SwiftUI

struct SizeSelectionView: View {
    @ObservedObject var viewModel: PhotoEditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var filter: Filter = .all
    @State private var customUnit: CustomUnit = .millimeter
    @State private var customWidth = "25"
    @State private var customHeight = "35"
    @State private var customDPI = "300"
    @State private var customError: String?

    private enum Filter: String, CaseIterable {
        case all = "全部"
        case common = "常用规格"
        case identity = "身份证件"
        case exam = "考试与证书"
    }

    private enum CustomUnit: String, CaseIterable {
        case millimeter = "毫米 mm"
        case pixel = "像素 px"
    }

    private var filteredSizes: [PhotoSize] {
        PhotoSize.presets
            .filter { $0.category != PhotoSizeCategory.custom.rawValue }
            .filter { filter == .all || $0.category == filter.rawValue }
            .filter { $0.matches(query: query) }
    }

    private var customSize: PhotoSize? {
        guard let w = Double(customWidth), let h = Double(customHeight),
              let dpi = Double(customDPI), w > 0, h > 0, dpi >= 72, dpi <= 1200 else {
            return nil
        }
        let mmW = customUnit == .millimeter ? w : w / dpi * 25.4
        let mmH = customUnit == .millimeter ? h : h / dpi * 25.4
        return PhotoSize.makeCustom(widthMM: mmW, heightMM: mmH, dpi: dpi)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("搜索尺寸或用途，如 签证、驾驶证、护照", text: $query)
                            .textInputAutocapitalization(.never)
                    }
                    Picker("分类", selection: $filter) {
                        ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("预设规格 · 点击即选") {
                    if filteredSizes.isEmpty {
                        Text("没有匹配的尺寸，可使用下方自定义规格")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(filteredSizes) { size in
                        sizeRow(size)
                    }
                }

                Section("自定义尺寸") {
                    Picker("输入单位", selection: $customUnit) {
                        ForEach(CustomUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 8) {
                        TextField("宽度", text: $customWidth)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.roundedBorder)
                        Text("×").foregroundStyle(.secondary)
                        TextField("高度", text: $customHeight)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.roundedBorder)
                    }
                    HStack {
                        Text("分辨率 DPI").font(.subheadline)
                        Spacer()
                        TextField("300", text: $customDPI)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 90)
                    }

                    if let customSize {
                        HStack(spacing: 12) {
                            SizeThumbnail(widthMM: customSize.widthMM, heightMM: customSize.heightMM)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(customSize.millimeterDescription)
                                    .font(.subheadline.weight(.medium))
                                Text(customSize.pixelDescription + "  ·  " + customSize.dpiDescription)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    } else {
                        Text("请输入有效的宽高与分辨率（DPI 72–1200）")
                            .font(.caption).foregroundStyle(.orange)
                    }

                    Button("应用自定义尺寸") {
                        if applyCustom() { dismiss() }
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)

                    if let customError {
                        Text(customError).font(.caption).foregroundStyle(.red)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("选择证件照尺寸")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func sizeRow(_ size: PhotoSize) -> some View {
        let selected = size.id == viewModel.document.size.id
        let recommended = BackgroundColor.with(id: size.recommendedBackgroundID)
        return Button {
            viewModel.selectSize(size)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                SizeThumbnail(widthMM: size.widthMM, heightMM: size.heightMM)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(size.name).font(.headline).foregroundStyle(.primary)
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.tint)
                                .font(.caption)
                        }
                    }
                    Text(size.millimeterDescription + "  ·  " + size.pixelDescription)
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(recommended.top.uiColor))
                            .frame(width: 9, height: 9)
                            .overlay(Circle().stroke(Color.secondary.opacity(0.4), lineWidth: 0.6))
                        Text(size.note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private func applyCustom() -> Bool {
        guard let customSize else {
            customError = "宽高需大于 0，DPI 需在 72–1200 之间"
            return false
        }
        customError = nil
        viewModel.selectSize(customSize, applyRecommendedBackground: false)
        return true
    }
}

private struct SizeThumbnail: View {
    let widthMM: Double
    let heightMM: Double

    var body: some View {
        let ratio = CGFloat(widthMM / max(1, heightMM))
        ZStack {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color.accentColor.opacity(0.12))
            VStack(spacing: 2) {
                Rectangle()
                    .fill(Color.accentColor.opacity(0.32))
                    .frame(width: 16, height: 16)
                    .clipShape(Circle())
                Rectangle()
                    .fill(Color.accentColor.opacity(0.32))
                    .frame(width: 26, height: 14)
                    .clipShape(Capsule())
            }
            .offset(y: 4)
        }
        .frame(width: 34 * ratio, height: 34)
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.accentColor.opacity(0.35), lineWidth: 0.8))
    }
}
