import SwiftUI
import UIKit

extension Color {
    static let body = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x72 / 255, green: 0xD4 / 255, blue: 0xAD / 255, alpha: 1)
            : UIColor(red: 0x20 / 255, green: 0x6D / 255, blue: 0x54 / 255, alpha: 1)
    })
}

extension ShapeStyle where Self == Color {
    static var onBody: Color { Color(UIColor { $0.userInterfaceStyle == .dark ? .black : .white }) }

    static var mutedText: Color { Color.primary.opacity(0.7) }
}
