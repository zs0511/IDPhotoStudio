import Foundation

enum PhotoSizeCategory: String, CaseIterable, Identifiable {
    case common = "常用规格"
    case identity = "身份证件"
    case exam = "考试与证书"
    case custom = "自定义"

    var id: String { rawValue }
}

struct PhotoSize: Identifiable, Equatable, Hashable, Codable {
    let id: String
    let name: String
    let widthMM: Double
    let heightMM: Double
    let dpi: Double
    let aliases: [String]
    let category: String
    let recommendedBackgroundID: String
    let maxFileSizeKB: Int?
    let note: String

    var widthPixels: Int { Self.pixels(fromMillimeters: widthMM, dpi: dpi) }
    var heightPixels: Int { Self.pixels(fromMillimeters: heightMM, dpi: dpi) }

    var pixelDescription: String { "\(widthPixels) × \(heightPixels) px" }
    var millimeterDescription: String {
        String(format: "%.0f × %.0f mm", widthMM, heightMM)
    }

    var dpiDescription: String { "\(Int(dpi)) dpi" }

    var safeFileNameBase: String {
        name.replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: " ", with: "")
    }

    func suggestedFileName(background: BackgroundColor, format: ExportFormat) -> String {
        "\(safeFileNameBase)_\(background.name)_\(widthPixels)x\(heightPixels).\(format.fileExtension)"
    }

    static let defaultDPI: Double = 300

    /// 毫米转像素，四舍五入（避免银行家舍入导致常见规格偏差 1px）
    static func pixels(fromMillimeters mm: Double, dpi: Double) -> Int {
        guard mm > 0, dpi > 0 else { return 0 }
        return Int((mm / 25.4 * dpi).rounded(.toNearestOrAwayFromZero))
    }

    func matches(query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return true }
        let haystack = ([name, note, id] + aliases).joined(separator: " ").lowercased()
        return haystack.contains(q)
    }

    static let presets: [PhotoSize] = [
        PhotoSize(
            id: "one-inch",
            name: "一寸",
            widthMM: 25, heightMM: 35, dpi: defaultDPI,
            aliases: ["标准一寸", "1寸", "简历照", "求职", "教师资格证", "报名照", "社保"],
            category: PhotoSizeCategory.common.rawValue,
            recommendedBackgroundID: BackgroundColor.blueID,
            maxFileSizeKB: 200,
            note: "最常用规格，适用于简历、报名表、教师资格证等"
        ),
        PhotoSize(
            id: "two-inch",
            name: "二寸",
            widthMM: 35, heightMM: 49, dpi: defaultDPI,
            aliases: ["标准二寸", "2寸", "职称", "职业资格", "执业证书"],
            category: PhotoSizeCategory.common.rawValue,
            recommendedBackgroundID: BackgroundColor.blueID,
            maxFileSizeKB: 200,
            note: "适用于职称评审、职业资格证书等"
        ),
        PhotoSize(
            id: "small-one-inch",
            name: "小一寸",
            widthMM: 22, heightMM: 32, dpi: defaultDPI,
            aliases: ["驾驶证", "机动车驾驶证", "驾照", "小型一寸"],
            category: PhotoSizeCategory.identity.rawValue,
            recommendedBackgroundID: BackgroundColor.whiteID,
            maxFileSizeKB: 100,
            note: "机动车驾驶证、部分考试报名"
        ),
        PhotoSize(
            id: "large-one-inch",
            name: "大一寸",
            widthMM: 33, heightMM: 48, dpi: defaultDPI,
            aliases: ["护照", "中国护照", "因私护照", "港澳通行证", "往来港澳通行证"],
            category: PhotoSizeCategory.identity.rawValue,
            recommendedBackgroundID: BackgroundColor.whiteID,
            maxFileSizeKB: 200,
            note: "中国因私护照、港澳通行证及部分签证"
        ),
        PhotoSize(
            id: "small-two-inch",
            name: "小二寸",
            widthMM: 35, heightMM: 45, dpi: defaultDPI,
            aliases: ["签证", "通用签证", "公务员考试", "考研", "研究生考试", "事业单位"],
            category: PhotoSizeCategory.exam.rawValue,
            recommendedBackgroundID: BackgroundColor.whiteID,
            maxFileSizeKB: 200,
            note: "多数国家签证、公务员及研究生考试报名"
        ),
        PhotoSize(
            id: "large-two-inch",
            name: "大二寸",
            widthMM: 35, heightMM: 53, dpi: defaultDPI,
            aliases: ["毕业证", "学位证", "结婚证", "毕业证书", "学位证书"],
            category: PhotoSizeCategory.exam.rawValue,
            recommendedBackgroundID: BackgroundColor.blueID,
            maxFileSizeKB: 200,
            note: "毕业证、学位证、结婚证等证书"
        ),
        PhotoSize(
            id: "id-card",
            name: "居民身份证",
            widthMM: 26, heightMM: 32, dpi: 350,
            aliases: ["身份证", "二代身份证", "第二代身份证", "358x441"],
            category: PhotoSizeCategory.identity.rawValue,
            recommendedBackgroundID: BackgroundColor.whiteID,
            maxFileSizeKB: 100,
            note: "第二代居民身份证制证规格，358 × 441 px @350dpi"
        ),
        PhotoSize(
            id: "social-security-card",
            name: "社保卡 / 医保卡",
            widthMM: 26, heightMM: 32, dpi: defaultDPI,
            aliases: ["社保", "医保", "医保卡", "社会保障卡"],
            category: PhotoSizeCategory.identity.rawValue,
            recommendedBackgroundID: BackgroundColor.whiteID,
            maxFileSizeKB: 100,
            note: "社会保障卡、医疗保险卡"
        ),
        PhotoSize(
            id: "custom",
            name: "自定义尺寸",
            widthMM: 25, heightMM: 35, dpi: defaultDPI,
            aliases: ["自定", "手动"],
            category: PhotoSizeCategory.custom.rawValue,
            recommendedBackgroundID: BackgroundColor.blueID,
            maxFileSizeKB: nil,
            note: "自行输入宽高（毫米或像素）与分辨率"
        ),
    ]

    static func with(id: String) -> PhotoSize? {
        presets.first { $0.id == id }
    }

    static func makeCustom(widthMM: Double, heightMM: Double, dpi: Double = defaultDPI) -> PhotoSize {
        PhotoSize(
            id: "custom",
            name: "自定义尺寸",
            widthMM: max(1, widthMM),
            heightMM: max(1, heightMM),
            dpi: max(72, dpi),
            aliases: [],
            category: PhotoSizeCategory.custom.rawValue,
            recommendedBackgroundID: BackgroundColor.blueID,
            maxFileSizeKB: nil,
            note: "自定义 \(String(format: "%.0f", widthMM)) × \(String(format: "%.0f", heightMM)) mm @ \(Int(dpi))dpi"
        )
    }
}
