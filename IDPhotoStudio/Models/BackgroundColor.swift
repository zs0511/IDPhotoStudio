import UIKit

struct RGB: Equatable, Hashable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    var uiColor: UIColor {
        UIColor(red: CGFloat(red) / 255.0,
                green: CGFloat(green) / 255.0,
                blue: CGFloat(blue) / 255.0,
                alpha: 1.0)
    }

    var cgColor: CGColor { uiColor.cgColor }

    var hexDescription: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }
}

struct BackgroundColor: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let top: RGB
    let bottom: RGB?
    let hint: String

    var uiColor: UIColor { top.uiColor }
    var cgColor: CGColor { top.cgColor }
    var hexDescription: String { top.hexDescription }
    var hasGradient: Bool { bottom != nil }

    static let blueID = "blue"
    static let gradientBlueID = "gradient-blue"
    static let whiteID = "white"
    static let redID = "red"

    static let blue = BackgroundColor(
        id: blueID, name: "蓝底", top: RGB(red: 67, green: 142, blue: 219), bottom: nil,
        hint: "常用证件照标准蓝（#438EDB）"
    )
    static let gradientBlue = BackgroundColor(
        id: gradientBlueID, name: "渐变蓝",
        top: RGB(red: 78, green: 152, blue: 226),
        bottom: RGB(red: 16, green: 88, blue: 174),
        hint: "照相馆常用渐变蓝底，层次更自然"
    )
    static let white = BackgroundColor(
        id: whiteID, name: "白底", top: RGB(red: 255, green: 255, blue: 255), bottom: nil,
        hint: "护照、签证、身份证标准白底"
    )
    static let red = BackgroundColor(
        id: redID, name: "红底", top: RGB(red: 255, green: 0, blue: 0), bottom: nil,
        hint: "结婚证、社保等常用红底"
    )

    static let all: [BackgroundColor] = [blue, gradientBlue, white, red]

    static func with(id: String) -> BackgroundColor {
        all.first { $0.id == id } ?? blue
    }
}
