import Foundation

struct GoopArtworkNoise {
    private let order: [Int]
    private let directions: [SIMD2<Double>]

    init(seed: UInt64) {
        var random = GoopBackgroundSeed(state: seed)
        let permutation = Array(0..<256).shuffled(using: &random)
        order = permutation + permutation
        directions = permutation.map { _ in
            let angle = Double.random(in: 0...(2 * .pi), using: &random)
            return SIMD2(cos(angle), sin(angle))
        }
    }

    func sample(_ x: Double, _ y: Double) -> Double {
        let left = floor(x), top = floor(y)
        let u = x - left, v = y - top
        let ix = Int(left) & 255, iy = Int(top) & 255
        let xFade = curve(u), yFade = curve(v)
        let a = dot(order[ix], iy, u, v)
        let b = dot(order[ix + 1], iy, u - 1, v)
        let c = dot(order[ix], iy + 1, u, v - 1)
        let d = dot(order[ix + 1], iy + 1, u - 1, v - 1)
        let upper = a + (b - a) * xFade
        let lower = c + (d - c) * xFade
        return upper + (lower - upper) * yFade
    }

    func layers(_ x: Double, _ y: Double, count: Int) -> Double {
        var frequency = 1.0
        var amplitude = 0.5
        var sum = 0.0
        for _ in 0..<count {
            sum += amplitude * sample(x * frequency, y * frequency)
            frequency *= 2
            amplitude *= 0.5
        }
        return sum
    }

    private func dot(_ x: Int, _ y: Int, _ u: Double, _ v: Double) -> Double {
        let direction = directions[order[x + y]]
        return direction.x * u + direction.y * v
    }

    private func curve(_ value: Double) -> Double {
        value * value * value * (value * (value * 6 - 15) + 10)
    }
}
