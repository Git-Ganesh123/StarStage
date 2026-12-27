import SwiftUI

enum Palette {
    static let night = Color(red: 0.027, green: 0.043, blue: 0.094)
    static let dusk = Color(red: 0.075, green: 0.145, blue: 0.255)
    static let horizon = Color(red: 0.255, green: 0.345, blue: 0.420)
    static let ground = Color(red: 0.012, green: 0.020, blue: 0.043)
    static let starlight = Color(red: 0.965, green: 0.945, blue: 0.890)
    static let amber = Color(red: 1.0, green: 0.800, blue: 0.470)
}

/// Presses to 0.96. Under Reduce Motion the press dims instead.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && isEnabled
        configuration.label
            .scaleEffect(pressed && !reduceMotion ? 0.96 : 1)
            .opacity(!isEnabled ? 0.4 : pressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15), value: pressed)
    }
}

/// Repeatable random numbers, so the drawn stars keep their places between frames.
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

func ease(_ x: Double) -> Double {
    let t = min(1, max(0, x))
    return t * t * (3 - 2 * t)
}

/// How far through a..b the value is, eased, from 0 to 1.
func phase(_ x: Double, _ a: Double, _ b: Double) -> Double { ease((x - a) / (b - a)) }
