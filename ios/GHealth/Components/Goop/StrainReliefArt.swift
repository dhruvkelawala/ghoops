import SwiftUI

struct StrainReliefArt {
    let values: [Double?]
    let seed: UInt64

    private let spacing = 2.0
    private let lineStep = 0.03
    private let lineCount = 33
    private let brightestGround = 0.19
    private let stopHeights = [0.0, 0.12, 0.25, 0.40, 0.55, 0.70, 0.85, 1]

    private struct Hill {
        let x: Double
        let y: Double
        let altitude: Double
        let spread: Double
    }

    private struct Field {
        let columns: Int
        let rows: Int
        let samples: [Double]

        subscript(_ x: Int, _ y: Int) -> Double { samples[y * columns + x] }
    }

    func draw(in canvas: CGContext, size: CGSize) {
        var random = GoopBackgroundSeed(state: seed)
        let measured = values.contains { $0?.isFinite == true }
        let hills = hills(size: size, measured: measured, random: &random)
        let noise = GoopArtworkNoise(seed: random.next())
        guard let field = field(size: size, hills: hills, noise: noise) else { return }
        let palette: Goop.ContourPalette = measured ? .measured : .missing
        paint(field, in: canvas, palette: palette)
        drawLines(field, in: canvas, palette: palette)
    }

    private func hills(size: CGSize, measured: Bool, random: inout GoopBackgroundSeed) -> [Hill] {
        let spots = [CGPoint(x: 46, y: 112), CGPoint(x: 262, y: 116), CGPoint(x: 372, y: 300),
                     CGPoint(x: 126, y: 318), CGPoint(x: 12, y: 520), CGPoint(x: 382, y: 610), CGPoint(x: 196, y: 705)]
            .shuffled(using: &random)
        let altitudes: [Double?] = measured ? values : spots.map { _ in Double.random(in: 0.24...0.47, using: &random) }
        return zip(spots, altitudes).compactMap { point, value in
            guard let value, value.isFinite else { return nil }
            let altitude = measured ? min(1, max(0, value / GoopScore.strain.maximum)) : value
            return Hill(x: point.x / 390 * size.width + Double.random(in: -20...20, using: &random),
                        y: point.y / 760 * size.height + Double.random(in: -20...20, using: &random),
                        altitude: altitude, spread: 38 + 70 * altitude)
        }
    }

    private func field(size: CGSize, hills: [Hill], noise: GoopArtworkNoise) -> Field? {
        let columns = Int(ceil(size.width / spacing)) + 2
        let rows = Int(ceil(size.height / spacing)) + 2
        var samples = [Double](repeating: 0, count: columns * rows)
        for row in 0..<rows {
            if Task.isCancelled { return nil }
            let y = Double(row) * spacing
            for column in 0..<columns {
                let x = Double(column) * spacing
                var height = 0.09 * (noise.layers(x / 150, y / 150, count: 4) + 0.55)
                for hill in hills {
                    let dx = x - hill.x, dy = y - hill.y
                    height += hill.altitude * exp(-(dx * dx + dy * dy) / (2 * hill.spread * hill.spread))
                }
                samples[row * columns + column] = height
            }
        }
        return Field(columns: columns, rows: rows, samples: samples)
    }

    private func paint(_ field: Field, in canvas: CGContext, palette: Goop.ContourPalette) {
        let colors = palette.ramp.map(GoopArtworkPixels.linear)
        var pixels = [UInt8](repeating: 255, count: field.columns * field.rows * 4)
        for y in 0..<field.rows {
            if Task.isCancelled { return }
            for x in 0..<field.columns {
                let height = min(1, max(0, field[x, y]))
                let upper = stopHeights.firstIndex { $0 >= height && $0 > 0 } ?? (stopHeights.count - 1)
                let lower = upper - 1
                let fraction = (height - stopHeights[lower]) / (stopHeights[upper] - stopHeights[lower])
                let dx = (field[min(field.columns - 1, x + 1), y] - field[max(0, x - 1), y]) / (2 * spacing)
                let dy = (field[x, min(field.rows - 1, y + 1)] - field[x, max(0, y - 1)]) / (2 * spacing)
                let light = min(1.45, max(0.45, 1 - 38.5 * (dx + dy)))
                let shaded = (colors[lower] + (colors[upper] - colors[lower]) * fraction) * light
                let luminance = GoopArtworkPixels.luminance(shaded)
                let rgb = shaded * (luminance > brightestGround ? brightestGround / luminance : 1)
                let start = 4 * (y * field.columns + x)
                pixels[start] = GoopArtworkPixels.encode(rgb.x)
                pixels[start + 1] = GoopArtworkPixels.encode(rgb.y)
                pixels[start + 2] = GoopArtworkPixels.encode(rgb.z)
            }
        }
        let rect = CGRect(x: -spacing / 2, y: -spacing / 2, width: Double(field.columns) * spacing, height: Double(field.rows) * spacing)
        GoopArtworkPixels.draw(pixels, width: field.columns, height: field.rows, in: canvas, rect: rect)
    }

    private func drawLines(_ field: Field, in canvas: CGContext, palette: Goop.ContourPalette) {
        let paths = (0..<lineCount).map { _ in CGMutablePath() }
        for row in 0..<(field.rows - 1) {
            if Task.isCancelled { return }
            for column in 0..<(field.columns - 1) {
                let a = field[column, row], b = field[column + 1, row]
                let c = field[column + 1, row + 1], d = field[column, row + 1]
                let low = max(1, Int(ceil(min(a, b, c, d) / lineStep)))
                let high = min(lineCount, Int(floor(max(a, b, c, d) / lineStep)))
                guard low <= high else { continue }
                let x = Double(column) * spacing, y = Double(row) * spacing
                for level in low...high {
                    let altitude = Double(level) * lineStep
                    let points = [
                        crossing(a, b, altitude).map { CGPoint(x: x + spacing * $0, y: y) },
                        crossing(b, c, altitude).map { CGPoint(x: x + spacing, y: y + spacing * $0) },
                        crossing(d, c, altitude).map { CGPoint(x: x + spacing * $0, y: y + spacing) },
                        crossing(a, d, altitude).map { CGPoint(x: x, y: y + spacing * $0) }
                    ].compactMap { $0 }
                    if points.count >= 2 {
                        paths[level - 1].move(to: points[0])
                        paths[level - 1].addLine(to: points[1])
                    }
                    if points.count == 4 {
                        paths[level - 1].move(to: points[2])
                        paths[level - 1].addLine(to: points[3])
                    }
                }
            }
        }
        for (index, path) in paths.enumerated() where !path.isEmpty {
            let major = (index + 1) % 5 == 0
            let opacity = major ? palette.indexOpacity : palette.lineOpacity
            guard let ink = (major ? palette.index : palette.line).cgColor?.copy(alpha: opacity) else { continue }
            canvas.setStrokeColor(ink)
            canvas.setLineWidth(major ? 1.1 : 0.6)
            canvas.addPath(path)
            canvas.strokePath()
        }
    }

    private func crossing(_ first: Double, _ second: Double, _ altitude: Double) -> Double? {
        (first < altitude) == (second < altitude) ? nil : (altitude - first) / (second - first)
    }
}
