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

    private var customPreview: String {
        guard let w = Double(customWidth), let h = Double(customHeight),
              let dpi = Double(customDPI), w > 0, h > 0, dpi >= 72 else {
            return "请输入有效的宽高与分辨率"
        }
        if customUnit == .millimeter {
            let pw = PhotoSize.pixels(fromMillimeters: w, dpi: dpi)
            let ph = PhotoSize.pixels(fromMillimeters: h, dpi: dpi)
            return String(format: "%.0f × %.0f mm  →  %d × %d px @%ddpi", w, h, pw, ph, Int(dpi))
        } else {
            let mmW = w / dpi * 25.4
            let mmH = h / dpi * 25.4
            return String(format: "%d × %d px  →  %.1f × %.1f mm @%ddpi", Int(w), Int(h), mmW, mmH, Int(dpi))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("搜索尺寸或用途，如 签证、驾驶证、护照", text: $query)
                    }
                    Picker("分类", selection: $filter) {
                        ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("预设规格") {
                    if filteredSizes.isEmpty {
                        Text("没有匹配的尺寸，可使用下方自定义规格")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(filteredSizes) { size in
                        Button {
                            viewModel.selectSize(size)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(size.name).font(.headline).foregroundStyle(.primary)
                                        if size.id == viewModel.document.size.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(.tint).font(.caption)
                                        }
                                    }
                                    Text(size.millimeterDescription + "  ·  " + size.pixelDescription)
                                        .font(.subheadline).foregroundStyle(.secondary)
                                    Text(size.note)
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("自定义尺寸") {
                    Picker("输入单位", selection: $customUnit) {
                        ForEach(CustomUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        TextField("宽度", text: $customWidth)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.roundedBorder)
                        Text("×").foregroundStyle(.secondary)
                        TextField("高度", text: $customHeight)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.roundedBorder)
                    }
                    HStack {
                        Text("分辨率 DPI")
                        Spacer()
                        TextField("300", text: $customDPI)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 90)
                    }
                    Text(customPreview).font(.caption).foregroundStyle(.secondary)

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
            .navigationTitle("选择证件照尺寸")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func applyCustom() -> Bool {
        guard let w = Double(customWidth), let h = Double(customHeight),
              let dpi = Double(customDPI), w > 0, h > 0, dpi >= 72, dpi <= 1200 else {
            customError = "宽高需大于 0，DPI 需在 72–1200 之间"
            return false
        }
        customError = nil
        let mmW = customUnit == .millimeter ? w : w / dpi * 25.4
        let mmH = customUnit == .millimeter ? h : h / dpi * 25.4
        viewModel.selectSize(PhotoSize.makeCustom(widthMM: mmW, heightMM: mmH, dpi: dpi),
                             applyRecommendedBackground: false)
        return true
    }
}
