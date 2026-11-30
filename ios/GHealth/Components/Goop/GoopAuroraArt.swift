import SwiftUI

struct GoopAuroraArt {
    let seed: UInt64

    func draw(in canvas: CGContext, size: CGSize) {
        let width = Int(size.width.rounded(.up)), height = Int(size.height.rounded(.up))
        let designWidth = 390.0, designHeight = 760.0
        var random = GoopBackgroundSeed(state: seed)
        let noise = GoopArtworkNoise(seed: seed &* 11 &+ 7)
        let lights = [Goop.Color.auroraTeal, Goop.Color.auroraBlue, Goop.Color.auroraViolet].map(GoopArtworkPixels.linear)
        let curtains = [
            Curtain(baseline: 312, wave: 30, length: 62, ripple: 16, rise: 170, gain: 1, lane: 1.3),
            Curtain(baseline: 176, wave: 22, length: 90, ripple: 10, rise: 120, gain: 0.42, lane: 4.1),
            Curtain(baseline: 665, wave: 26, length: 70, ripple: 12, rise: 130, gain: 0.62, lane: 7.7)
        ].map { $0.prepare(width: Int(designWidth), lights: lights, noise: noise, random: &random) }
        let sky = [Goop.Color.auroraSkyTop, Goop.Color.auroraSkyMiddle,
                   Goop.Color.auroraSkyLower, Goop.Color.auroraSkyBase].map(GoopArtworkPixels.linear)
        let skyStops = [0.0, 260, 480, designHeight]
        let span = [1, 2, 3]
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for row in 0..<height {
            if Task.isCancelled { return }
            let y = Double(row) * designHeight / Double(height)
            let stop = span.first { y < skyStops[$0] } ?? 3
            let progress = (y - skyStops[stop - 1]) / (skyStops[stop] - skyStops[stop - 1])
            let skyColor = sky[stop - 1] + (sky[stop] - sky[stop - 1]) * progress
            for column in 0..<width {
                let x = Double(column) * designWidth / Double(width)
                var color = skyColor
                for curtain in curtains { color += curtain.light(x: x, y: y) }
                let luminance = GoopArtworkPixels.luminance(color)
                if luminance > 0.12 { color *= 0.12 / luminance }
                let index = (row * width + column) * 4
                pixels[index] = GoopArtworkPixels.encode(color.x)
                pixels[index + 1] = GoopArtworkPixels.encode(color.y)
                pixels[index + 2] = GoopArtworkPixels.encode(color.z)
            }
        }
        GoopArtworkPixels.draw(pixels, width: width, height: height, in: canvas, rect: CGRect(origin: .zero, size: size))
        stars(in: canvas, size: size, random: &random)
    }

    private func stars(in canvas: CGContext, size: CGSize, random: inout GoopBackgroundSeed) {
        guard let tint = Goop.Color.auroraStar.cgColor else { return }
        let height = size.height * 560 / 760
        for _ in 0..<240 {
            let x = CGFloat.random(in: 0...size.width, using: &random)
            let y = pow(CGFloat.random(in: 0...1, using: &random), 1.25) * height
            let radius = CGFloat.random(in: 0.25...0.8, using: &random)
            let opacity = CGFloat.random(in: 0.1...0.42, using: &random) * (1 - y / (height * 1.08))
            canvas.setFillColor(tint.copy(alpha: opacity) ?? tint)
            canvas.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
        }
    }

    private struct Curtain {
        let baseline: Double
        let wave: Double
        let length: Double
        let ripple: Double
        let rise: Double
        let gain: Double
        let lane: Double

        func prepare(width: Int, lights: [SIMD3<Double>], noise: GoopArtworkNoise,
                     random: inout GoopBackgroundSeed) -> PreparedCurtain {
            let phase = Double.random(in: 0...(2 * .pi), using: &random)
            let secondPhase = Double.random(in: 0...(2 * .pi), using: &random)
            let padding = 96
            let columns = (-padding...(width + padding)).map { column -> SIMD2<Double> in
                let x = Double(column)
                let edge = baseline + wave * sin(x / length + phase)
                    + ripple * sin(x / (length * 0.37) + secondPhase) + 14 * noise.sample(x / 80, lane)
                let fine = 0.5 + 0.5 * noise.sample(x / 6.5, lane + 2.3)
                let broad = 0.5 + 0.5 * noise.sample(x / 30, lane + 5)
                let fold = 0.5 + 0.5 * sin(x / length * 1.7 + phase * 2)
                return SIMD2(edge, (0.78 * fine * fine + 0.22 * broad) * (0.35 + 0.65 * fold))
            }
            let floor = 30
            let profile = (-floor...Int(rise * 3.4)).map { step -> SIMD3<Double> in
                let depth = Double(step)
                let intensity = depth >= 0 ? exp(-depth / rise) * (1 - exp(-(depth + 2) / 4)) : exp(depth / 4) * 0.55
                let progress = max(0, depth) / rise
                let color = progress < 0.45
                    ? lights[0] + (lights[1] - lights[0]) * (progress / 0.45)
                    : lights[1] + (lights[2] - lights[1]) * min(1, (progress - 0.45) / 0.9)
                return color * (intensity * gain * 0.62)
            }
            return PreparedCurtain(baseline: baseline, padding: padding, floor: floor, columns: columns, profile: profile)
        }
    }

    private struct PreparedCurtain {
        let baseline: Double
        let padding: Int
        let floor: Int
        let columns: [SIMD2<Double>]
        let profile: [SIMD3<Double>]

        func light(x: Double, y: Double) -> SIMD3<Double> {
            let shiftedX = x + (baseline - y) * 0.12 + Double(padding)
            let column = Int(shiftedX)
            let sample = columns[column] + (columns[column + 1] - columns[column]) * (shiftedX - Double(column))
            let depth = sample.x - y + Double(floor)
            guard depth >= 0, depth < Double(profile.count - 1) else { return .zero }
            let index = Int(depth)
            let color = profile[index] + (profile[index + 1] - profile[index]) * (depth - Double(index))
            return color * sample.y
        }
    }
}
