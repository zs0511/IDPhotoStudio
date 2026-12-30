import UIKit

struct BackgroundColor: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let red: UInt8
    let green: UInt8
    let blue: UInt8
    let hint: String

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

    static let blueID = "blue"
    static let whiteID = "white"
    static let redID = "red"

    static let blue = BackgroundColor(
        id: blueID, name: "蓝底", red: 67, green: 142, blue: 219,
        hint: "常用证件照标准蓝（#438EDB）"
    )
    static let white = BackgroundColor(
        id: whiteID, name: "白底", red: 255, green: 255, blue: 255,
        hint: "护照、签证、身份证标准白底"
    )
    static let red = BackgroundColor(
        id: redID, name: "红底", red: 255, green: 0, blue: 0,
        hint: "结婚证、社保等常用红底"
    )

    static let all: [BackgroundColor] = [blue, white, red]

    static func with(id: String) -> BackgroundColor {
        all.first { $0.id == id } ?? blue
    }
}
