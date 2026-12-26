import SwiftUI
import UIKit

extension Color {
    static let body = Accent.dynamic(light: 0x206D54, dark: 0x72D4AD)
    static let unfavorable = Accent.profile
}

enum Accent {
    static let today = Color.body
    static let trends = dynamic(light: 0x7E3A9E, dark: 0xD29CF2)
    static let lab = dynamic(light: 0x0B6A84, dark: 0x5CCBE6)
    static let profile = dynamic(light: 0xA3480A, dark: 0xFF9F52)

    nonisolated fileprivate static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? uiColor(dark) : uiColor(light) })
    }

    nonisolated private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension View {
    func sectionAccent(_ color: Color) -> some View {
        tint(color).background(LargeTitleColor(color: UIColor(color)))
    }
}

private struct LargeTitleColor: UIViewControllerRepresentable {
    let color: UIColor

    func makeUIViewController(context: Context) -> Controller { Controller(color: color) }

    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        private let color: UIColor

        init(color: UIColor) {
            self.color = color
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { nil }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            navigationController?.navigationBar.largeTitleTextAttributes = [.foregroundColor: color]
        }
    }
}

extension ShapeStyle where Self == Color {
    static var onBody: Color { Color(UIColor { $0.userInterfaceStyle == .dark ? .black : .white }) }

    static var mutedText: Color { Color.primary.opacity(0.7) }
}
