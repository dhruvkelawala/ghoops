import Foundation

public enum EchoAccent {
    public struct RGB: Sendable {
        public let red: Double
        public let green: Double
        public let blue: Double

        public init(red: Double, green: Double, blue: Double) {
            self.red = red
            self.green = green
            self.blue = blue
        }

        public init(hex: UInt32) {
            self.init(red: Double((hex >> 16) & 255) / 255,
                      green: Double((hex >> 8) & 255) / 255,
                      blue: Double(hex & 255) / 255)
        }

        fileprivate var luminance: Double {
            func linear(_ value: Double) -> Double {
                value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }
    }

    public static let sheetFillHex: UInt32 = 0x14191D

    /// Lifts the hue of an sRGB average measured in linear light. A grey average supplies no hue.
    public static func color(average: RGB) -> RGB? {
        let high = max(average.red, average.green, average.blue)
        let low = min(average.red, average.green, average.blue)
        let range = high - low
        let lightness = (high + low) / 2
        guard range > 0, range / (1 - abs(2 * lightness - 1)) >= 0.08 else { return nil }

        // Normalized channels retain the hue's position between its two neighbouring primaries.
        let sheetLuminance = RGB(hex: sheetFillHex).luminance
        for percent in stride(from: 72, through: 80, by: 2) {
            let liftedLightness = Double(percent) / 100
            let chroma = (1 - abs(2 * liftedLightness - 1)) * 0.85
            let base = liftedLightness - chroma / 2
            func lift(_ value: Double) -> Double { base + chroma * (value - low) / range }
            let accent = RGB(red: lift(average.red), green: lift(average.green), blue: lift(average.blue))
            if (accent.luminance + 0.05) / (sheetLuminance + 0.05) >= 3 { return accent }
        }
        return nil
    }
}
