import SwiftUI
import GHealthCore

struct NightRidgeArt {
    let night: NightRidgeNight?
    let date: String
    let seed: UInt64

    private var palette: Goop.RidgePalette { night == nil ? .missing : .staged }
    private let skylinePoints = 300
    private let skyStops: [CGFloat] = [0, 58, 92, 128, 165, 205]
    private let farFloor: CGFloat = 198
    private let mockupHeight: CGFloat = 760
    private let moonRadius: CGFloat = 10
    private let newMoon = Date(timeIntervalSince1970: 947_182_440)
    private let lunarMonth: TimeInterval = 29.530588853 * 86_400

    func draw(in canvas: CGContext, size: CGSize) {
        var random = GoopBackgroundSeed(state: seed)
        vertical(canvas, from: 0, to: skyStops[5], colors: palette.sky.map { Self.ink($0) }, locations: skyStops.map { $0 / skyStops[5] })
        stars(canvas, width: size.width, random: &random)
        moon(canvas, at: CGPoint(x: size.width * 0.815, y: 115))
        ridges(canvas, size: size, random: &random)
    }

    private func ridges(_ canvas: CGContext, size: CGSize, random: inout GoopBackgroundSeed) {
        let measured: [CGFloat?]? = night.map { night in
            (0..<skylinePoints).map { index in
                let time = Double(index) / Double(skylinePoints - 1) * night.duration
                return night.stages.first { $0.start <= time && time < $0.end }?.height
            }
        }
        let profile = measured.map { smooth($0.map { $0 ?? 0 }, spread: 4) } ?? emptyProfile(random: &random)
        let floors: [CGFloat] = [farFloor, 305, 425, 600, 705]
        let relief: [CGFloat] = [112, 96, 85, 80, 62]
        let spread = [1, 5, 8, 11, 14]
        let rims: [CGFloat] = [0.40, 0.45, 0.36, 0.30, 0.26]
        let mist: [CGFloat] = [0, 0.16, 0.14, 0.24, 0.30]
        for layer in floors.indices {
            let floor = farFloor + (floors[layer] - farFloor) * (size.height - farFloor) / (mockupHeight - farFloor)
            let amplitude = relief[layer]
            let echo = layer == 0 ? profile : smooth(profile.indices.map { profile[($0 + layer * 41) % skylinePoints] }, spread: spread[layer])
            let phase = CGFloat.random(in: 0...(.pi * 2), using: &random)
            if layer > 0 {
                let color = palette.mist
                vertical(canvas, from: floor - amplitude - 50, to: floor + 30,
                         colors: [Self.ink(color, 0), Self.ink(color, mist[layer]), Self.ink(color, 0)], locations: [0, 0.55, 1], extend: false)
            }
            let rim = CGMutablePath()
            for index in echo.indices {
                let fraction = CGFloat(index) / CGFloat(skylinePoints - 1)
                let point = CGFloat(index)
                let roughness = 0.025 * sin(point / 2.6 + phase) + 0.035 * sin(point / 9 + phase * 2)
                let silhouette = layer == 0 ? echo[index] : 0.72 * echo[index] + 0.28 * (0.5 + 0.5 * sin(fraction * CGFloat(6 + layer * 3) + phase))
                let depth = layer == 0 && measured?[index] == nil && measured != nil ? 0 : max(0, 0.06 + 0.86 * silhouette + roughness)
                let vertex = CGPoint(x: fraction * (size.width + 20) - 10, y: floor - depth * amplitude)
                if index == 0 { rim.move(to: vertex) }
                else { rim.addLine(to: vertex) }
            }
            canvas.saveGState()
            canvas.addPath(rim)
            canvas.addLine(to: CGPoint(x: size.width + 10, y: size.height))
            canvas.addLine(to: CGPoint(x: -10, y: size.height))
            canvas.closePath()
            canvas.clip()
            let near = Self.ink(palette.layers[min(layer + 1, floors.count - 1)])
            let crest = mix(Self.ink(palette.layers[layer]), Self.ink(palette.rim), layer == 0 ? 0.05 : 0.1)
            vertical(canvas, from: floor - amplitude, to: floor + 120, colors: [crest, near], locations: [0, 1])
            canvas.restoreGState()

            canvas.addPath(rim)
            canvas.setStrokeColor(Self.ink(palette.rim, rims[layer]))
            canvas.setLineWidth(layer == 0 ? 1.3 : 1)
            canvas.strokePath()
        }
    }

    private func smooth(_ samples: [CGFloat], spread: Int) -> [CGFloat] {
        let radius = spread * 3
        let weights = (-radius...radius).map { exp(-CGFloat($0 * $0) / CGFloat(2 * spread * spread)) }
        return samples.indices.map { focus in
            var value: CGFloat = 0
            var total: CGFloat = 0
            for index in max(0, focus - radius)...min(samples.count - 1, focus + radius) {
                let weight = weights[index - focus + radius]
                value += samples[index] * weight
                total += weight
            }
            return value / total
        }
    }

    private func emptyProfile(random: inout GoopBackgroundSeed) -> [CGFloat] {
        let phases = (0..<3).map { _ in CGFloat.random(in: 0...(.pi * 2), using: &random) }
        return (0..<skylinePoints).map { index in
            let progress = CGFloat(index) / CGFloat(skylinePoints - 1)
            return 0.45 + 0.22 * sin(progress * 7 + phases[0])
                + 0.16 * sin(progress * 15 + phases[1]) + 0.1 * sin(progress * 31 + phases[2])
        }
    }

    private func stars(_ canvas: CGContext, width: CGFloat, random: inout GoopBackgroundSeed) {
        let height: CGFloat = 150
        for _ in 0..<300 {
            let x = CGFloat.random(in: 0...width, using: &random)
            let y = pow(CGFloat.random(in: 0...1, using: &random), 1.25) * height
            let bright = CGFloat.random(in: 0...1, using: &random) > 0.93
            let radius = CGFloat.random(in: bright ? 0.9...1.7 : 0.3...0.85, using: &random)
            let alpha = CGFloat.random(in: 0.4...1, using: &random) * (1 - y / (height * 1.08))
            if bright { halo(canvas, at: CGPoint(x: x, y: y), radius: radius * 7, color: Goop.Color.starHalo, opacity: alpha * 0.22) }
            canvas.setFillColor(Self.ink(Goop.Color.text1, alpha))
            canvas.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
        }
    }

    private func moon(_ canvas: CGContext, at center: CGPoint) {
        guard let noon = GoopFormat.dateValue(date) else { return }
        let lunations = noon.timeIntervalSince(newMoon) / lunarMonth
        let phase = lunations - floor(lunations)
        let terminator = cos(2 * .pi * phase)
        let lit = (1 - terminator) / 2
        halo(canvas, at: center, radius: moonRadius * 4.2, color: Goop.Color.moonHalo, opacity: 0.10 + lit * 0.16)
        canvas.saveGState()
        canvas.translateBy(x: center.x, y: center.y)
        if phase > 0.5 { canvas.scaleBy(x: -1, y: 1) }
        canvas.setFillColor(Self.ink(Goop.Color.moonShade, 0.85))
        canvas.fillEllipse(in: CGRect(x: -moonRadius, y: -moonRadius, width: moonRadius * 2, height: moonRadius * 2))
        let light = CGMutablePath()
        light.addArc(center: .zero, radius: moonRadius, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
        for index in 1...48 {
            let angle = .pi / 2 - .pi * CGFloat(index) / 48
            light.addLine(to: CGPoint(x: moonRadius * terminator * cos(angle), y: moonRadius * sin(angle)))
        }
        light.closeSubpath()
        canvas.setFillColor(Self.ink(Goop.Color.moonLight))
        canvas.addPath(light)
        canvas.fillPath()
        canvas.restoreGState()
    }

    private func halo(_ canvas: CGContext, at point: CGPoint, radius: CGFloat, color: Color, opacity: CGFloat) {
        guard let shade = CGGradient(colorsSpace: nil, colors: [Self.ink(color, opacity), Self.ink(color, 0)] as CFArray, locations: [0, 1]) else { return }
        canvas.drawRadialGradient(shade, startCenter: point, startRadius: 0, endCenter: point, endRadius: radius, options: [])
    }

    private func vertical(_ canvas: CGContext, from: CGFloat, to: CGFloat, colors: [CGColor], locations: [CGFloat], extend: Bool = true) {
        guard let palette = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: locations) else { return }
        canvas.drawLinearGradient(palette, start: CGPoint(x: 0, y: from), end: CGPoint(x: 0, y: to),
                                  options: extend ? [.drawsBeforeStartLocation, .drawsAfterEndLocation] : [])
    }

    private static func ink(_ token: Color, _ alpha: CGFloat = 1) -> CGColor {
        token.cgColor?.copy(alpha: alpha) ?? CGColor(gray: 0, alpha: alpha)
    }

    private func mix(_ low: CGColor, _ high: CGColor, _ fraction: CGFloat) -> CGColor {
        guard let a = low.components, let b = high.components, a.count == 4, b.count == 4 else { return low }
        let rgb = zip(a, b).map { $0 + ($1 - $0) * fraction }
        return CGColor(red: rgb[0], green: rgb[1], blue: rgb[2], alpha: 1)
    }
}

/// The phone's art seed, kept in the App Group so the widgets draw the same stars and ridges as Home.
struct GoopBackgroundSeed: RandomNumberGenerator {
    static let key = "goop.background.seed"
    @MainActor static let phone: UInt64 = {
        let group = UserDefaults(suiteName: SharedAppGroup.id)
        if let seed = stored(in: group) { return seed }
        let seed = stored(in: .standard) ?? UInt64.random(in: .min ... .max)
        (group ?? .standard).set(String(seed, radix: 16), forKey: key)
        return seed
    }()

    /// The seed the app saved, read without writing. Widgets draw with this and never create one.
    static func stored(in defaults: UserDefaults?) -> UInt64? {
        guard let stored = defaults?.string(forKey: key) else { return nil }
        return UInt64(stored, radix: 16)
    }

    /// The seed for one day's art, so Home and the widgets draw the same stars and ridges for a date.
    static func day(_ date: String, base: UInt64) -> UInt64 {
        let day = UInt64(date.filter(\.isNumber)) ?? 0
        var random = GoopBackgroundSeed(state: base ^ day)
        return random.next()
    }

    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }
}
