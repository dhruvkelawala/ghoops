import SwiftUI

struct GoopCurrentsArt {
    let hrv: Double?
    let dialY: CGFloat
    let seed: UInt64

    private let lineCount = 2_350
    private let halfSteps = 60
    private let stepLength = 2.2

    func draw(in canvas: CGContext, size: CGSize) {
        let sky = [Goop.Color.currentsSkyTop, Goop.Color.currentsSkyMiddle, Goop.Color.currentsSkyBase]
        guard let gradient = CGGradient(colorsSpace: nil, colors: sky.compactMap(\.cgColor) as CFArray, locations: [0, 0.39, 1]) else { return }
        canvas.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])

        let colors = hrv == nil
            ? [Goop.Color.currentsSlate, Goop.Color.currentsSteel, Goop.Color.currentsSilver, Goop.Color.currentsPearl]
            : [Goop.Color.currentsIndigo, Goop.Color.currentsBlue, Goop.Color.currentsTeal, Goop.Color.currentsViolet]
        let palette = colors.compactMap { token -> SIMD3<Double>? in
            guard let values = token.cgColor?.components, values.count >= 3 else { return nil }
            return SIMD3(values[0], values[1], values[2])
        }
        guard palette.count == colors.count else { return }
        var mixing = GoopBackgroundSeed(state: seed ^ (hrv?.bitPattern ?? 0))
        let noise = GoopArtworkNoise(seed: mixing.next())
        var random = GoopBackgroundSeed(state: mixing.next())
        let angle = Double.random(in: -0.05...0.55, using: &random)
        let endDial = GoopHomeDialLayout.endInset + ScoreRing.Variant.home.diameter / 2
        let dials = [endDial, size.width / 2, size.width - endDial].map { SIMD2(Double($0), Double(dialY)) }
        let field = Field(size: size, drift: SIMD2(cos(angle), sin(angle)), dials: dials, noise: noise)
        let spacing = sqrt((size.width + 60) * (size.height + 60) / CGFloat(lineCount))
        canvas.setLineWidth(0.8)
        canvas.setBlendMode(.plusLighter)
        var points: [CGPoint] = []
        points.reserveCapacity(2 * halfSteps + 1)
        for y in stride(from: -30.0, to: Double(size.height) + 30, by: Double(spacing)) {
            if Task.isCancelled { return }
            for x in stride(from: -30.0, to: Double(size.width) + 30, by: Double(spacing)) {
                let offsetX = Double.random(in: -4...4, using: &random)
                let offsetY = Double.random(in: -4...4, using: &random)
                let start = SIMD2(x + offsetX, y + offsetY)
                guard field.contains(start) else { continue }
                points.removeAll(keepingCapacity: true)
                points.append(CGPoint(x: start.x, y: start.y))
                trace(from: start, step: -stepLength, through: field, into: &points)
                points.reverse()
                trace(from: start, step: stepLength, through: field, into: &points)
                guard points.count > 1 else { continue }

                let tone = min(1, max(0, 0.5 + 1.3 * noise.sample(start.x / 260 + 3.1, start.y / 260 - 1.7)))
                let index = tone * Double(palette.count - 1)
                let lower = min(Int(index), palette.count - 2)
                let tint = palette[lower] + (palette[lower + 1] - palette[lower]) * (index - Double(lower))
                let opacity = random.next() % 25 == 0 ? 0.26 : 0.105
                canvas.setStrokeColor(red: tint.x, green: tint.y, blue: tint.z, alpha: opacity)
                canvas.addLines(between: points)
                canvas.strokePath()
            }
        }
        canvas.setBlendMode(.darken)
        if let limit = Goop.Color.currentsHighlightLimit.cgColor {
            canvas.setFillColor(limit)
            canvas.fill(CGRect(origin: .zero, size: size))
        }
        canvas.setBlendMode(.normal)
    }

    private func trace(from start: SIMD2<Double>, step: Double, through field: Field, into points: inout [CGPoint]) {
        var position = start
        for _ in 0..<halfSteps {
            let midpoint = position + field.direction(at: position) * (step / 2)
            guard field.contains(midpoint) else { break }
            let next = position + field.direction(at: midpoint) * step
            guard field.contains(next) else { break }
            position = next
            points.append(CGPoint(x: position.x, y: position.y))
        }
    }

    private struct Field {
        private static let margin = 40.0
        private static let spacing = 6.0
        private static let radiusSquared = 60.0 * 60
        private let width: Double
        private let height: Double
        private let columns: Int
        private let dials: [SIMD2<Double>]
        private let velocities: [SIMD2<Double>]

        init(size: CGSize, drift: SIMD2<Double>, dials: [SIMD2<Double>], noise: GoopArtworkNoise) {
            let columns = Int(ceil((size.width + 2 * Self.margin) / Self.spacing)) + 1
            let rows = Int(ceil((size.height + 2 * Self.margin) / Self.spacing)) + 1
            self.width = size.width
            self.height = size.height
            self.columns = columns
            self.dials = dials
            var velocities: [SIMD2<Double>] = []
            velocities.reserveCapacity(columns * rows)
            for row in 0..<rows {
                let y = Double(row) * Self.spacing - Self.margin
                for column in 0..<columns {
                    let x = Double(column) * Self.spacing - Self.margin
                    let position = SIMD2(x, y)
                    let curl = Self.curl(at: position, noise: noise)
                    var velocity = drift + curl
                    for dial in dials { velocity += Self.deflection(position - dial, drift: drift) }
                    velocities.append(velocity)
                }
            }
            self.velocities = velocities
        }

        func contains(_ position: SIMD2<Double>) -> Bool {
            guard position.x >= -Self.margin, position.y >= -Self.margin,
                  position.x < width + Self.margin, position.y < height + Self.margin else { return false }
            for dial in dials {
                let offset = position - dial
                if offset.x * offset.x + offset.y * offset.y < Self.radiusSquared { return false }
            }
            return true
        }

        func direction(at position: SIMD2<Double>) -> SIMD2<Double> {
            let x = (position.x + Self.margin) / Self.spacing
            let y = (position.y + Self.margin) / Self.spacing
            let column = Int(x), row = Int(y)
            let index = row * columns + column
            let dx = x - Double(column), dy = y - Double(row)
            let upper = velocities[index] + (velocities[index + 1] - velocities[index]) * dx
            let lower = velocities[index + columns] + (velocities[index + columns + 1] - velocities[index + columns]) * dx
            let vector = upper + (lower - upper) * dy
            let length = sqrt(vector.x * vector.x + vector.y * vector.y)
            return vector / max(length, 0.001)
        }

        private static func curl(at position: SIMD2<Double>, noise: GoopArtworkNoise) -> SIMD2<Double> {
            let x = position.x / 170, y = position.y / 170
            let offset = 1.5 / 170
            let vertical = noise.layers(x, y + offset, count: 3) - noise.layers(x, y - offset, count: 3)
            let horizontal = noise.layers(x + offset, y, count: 3) - noise.layers(x - offset, y, count: 3)
            return SIMD2(vertical, -horizontal) * (230 / 3)
        }

        private static func deflection(_ offset: SIMD2<Double>, drift: SIMD2<Double>) -> SIMD2<Double> {
            let x = offset.x, y = offset.y
            let distanceSquared = max(x * x + y * y, radiusSquared)
            let real = x * x - y * y, imaginary = -2 * x * y
            let strength = radiusSquared / (distanceSquared * distanceSquared)
            return SIMD2(-(drift.x * real - drift.y * imaginary), drift.x * imaginary + drift.y * real) * strength
        }
    }
}
