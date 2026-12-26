import SwiftUI

extension View {
    func settling(value: some Equatable) -> some View {
        modifier(Settling(value: value))
    }
}

private struct Settling<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : .snappy(duration: 0.3), value: value)
    }
}
