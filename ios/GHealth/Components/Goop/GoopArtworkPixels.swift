import SwiftUI

enum GoopArtworkPixels {
    private static let encoding: [UInt8] = (0...4095).map { index in
        let value = Double(index) / 4095
        let encoded = value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055
        return UInt8((encoded * 255).rounded())
    }

    static func linear(_ token: Color) -> SIMD3<Double> {
        guard let values = token.cgColor?.components, values.count >= 3 else { return .zero }
        func decode(_ encoded: CGFloat) -> Double {
            encoded <= 0.04045 ? encoded / 12.92 : pow((encoded + 0.055) / 1.055, 2.4)
        }
        return SIMD3(decode(values[0]), decode(values[1]), decode(values[2]))
    }

    static func encode(_ linear: Double) -> UInt8 {
        encoding[Int((min(1, max(0, linear)) * 4095).rounded())]
    }

    static func luminance(_ linear: SIMD3<Double>) -> Double {
        0.2126 * linear.x + 0.7152 * linear.y + 0.0722 * linear.z
    }

    static func draw(_ bytes: [UInt8], width: Int, height: Int, in canvas: CGContext, rect: CGRect) {
        guard let profile = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                                  space: profile, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return }
        canvas.saveGState()
        canvas.translateBy(x: 0, y: rect.minY + rect.maxY)
        canvas.scaleBy(x: 1, y: -1)
        canvas.interpolationQuality = .medium
        canvas.draw(image, in: rect)
        canvas.restoreGState()
    }
}
