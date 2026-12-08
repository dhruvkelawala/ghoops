import CoreGraphics
import SwiftUI
import UIKit
import XCTest
@testable import GHealth
import GHealthCore

@MainActor @Observable
private final class ScrollHostState {
    var showBanner = false
}

private struct ScrollHost: View {
    var state: ScrollHostState
    let backdrop: GoopCardBackdrop
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if state.showBanner {
                    Color.clear.frame(height: 60)
                }
                VStack(spacing: 12) {
                    GoopPair(spacing: 13) {
                        GoopMonitorCard(strain: nil, loading: true) {}
                    } trailing: {
                        GoopMonitorCard(strain: nil, loading: true) {}
                    }
                    GoopCard { Text("JOURNAL").goop(.labelCard) }
                    GoopActivitiesCard(rows: [
                        GoopActivity(id: "sleep-row", kind: .sleep, start: .now, end: .now, value: "7:17",
                                     name: "SLEEP", icon: "moon.fill", color: Goop.Color.sleep, accessible: "Sleep")
                    ], start: {}, add: {}) { _ in }
                    ForEach([TrendMetricKey.hrv, .sleepPerformance, .hours, .nonREMHR, .steps]) { metric in
                        GoopMetricRow(metric: metric, value: 64, windowDays: 30, tile: true) {}
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 200)
                .padding(.bottom, 500)
                .coordinateSpace(.named(GoopCardGround.contentSpace))
                .environment(\.goopCardBackdrop, backdrop)
            }
        }
    }
}

final class GoopCardGroundTests: XCTestCase {
    private static let screenSize = CGSize(width: 402, height: 874)
    private static let artSize = CGSize(width: 402, height: 874 * 1.25)
    private static let scale: CGFloat = 3
    private static let dialY: CGFloat = 213

    func testCardGlassTokensMatchSpecAndBandSelection() {
        XCTAssertEqual(Goop.CardGlass.ridge.veilOpacity, 0.35, accuracy: 0.0001)
        XCTAssertEqual(Goop.CardGlass.ridgeMissing.veilOpacity, 0.45, accuracy: 0.0001)
        XCTAssertEqual(Goop.CardGlass.contour.veilOpacity, 0.80, accuracy: 0.0001)
        XCTAssertEqual(Goop.CardGlass.aurora.veilOpacity, 0.65, accuracy: 0.0001)
        XCTAssertEqual(Goop.CardGlass.currents.veilOpacity, 0.25, accuracy: 0.0001)
        XCTAssertEqual(Goop.CardGlass.glow(.high).veilOpacity, 0.75, accuracy: 0.0001)
        XCTAssertEqual(Goop.CardGlass.glow(.medium).veilOpacity, 0.75, accuracy: 0.0001)
        XCTAssertEqual(Goop.CardGlass.glow(.low).veilOpacity, 0.75, accuracy: 0.0001)
        XCTAssertNotNil(Goop.CardGlass.glow(.high).rim)
        XCTAssertNotNil(Goop.CardGlass.glow(.medium).rim)
        XCTAssertNotNil(Goop.CardGlass.glow(.low).rim)
        XCTAssertNil(Goop.CardGlass.glow(nil).rim)
        XCTAssertNil(Goop.CardGlass.glow(.unknown("future")).rim)
        XCTAssertNil(Goop.CardGlass.glow(nil).tintSource)
        XCTAssertNil(Goop.CardGlass.missing(veilOpacity: 0.35).rim)
        XCTAssertNil(Goop.CardGlass.missing(veilOpacity: 0.35).tintSource)
    }

    func testBlurKeepsVerticalOrientationAndQuarterDimensions() throws {
        let width = Int((Self.artSize.width * Self.scale).rounded(.up))
        let height = Int((Self.artSize.height * Self.scale).rounded(.up))
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let canvas = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                             bytesPerRow: 0, space: space,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        // Unflipped CGContext: y in [height/2, height) is the visual top half.
        canvas.setFillColor(CGColor(colorSpace: space, components: [0, 0, 0, 1])!)
        canvas.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
        canvas.setFillColor(CGColor(colorSpace: space, components: [1, 1, 1, 1])!)
        canvas.fill(CGRect(x: 0, y: height / 2, width: width, height: height - height / 2))
        let source = try XCTUnwrap(canvas.makeImage())
        let fade = GoopArtworkFade(top: .black, base: .black, topOpacity: 0, topHold: 0, topEnd: 1, bottomFade: 0)
        let blurred = try XCTUnwrap(GoopArtworkBlur.blur(image: source, size: Self.artSize, scale: Self.scale, fade: fade))
        XCTAssertEqual(blurred.width, Int((Self.artSize.width * Self.scale / 4).rounded(.up)))
        XCTAssertEqual(blurred.height, Int((Self.artSize.height * Self.scale / 4).rounded(.up)))

        let pixels = try rgbaBytes(of: blurred)
        let topSample = luminance(rgba: pixels, width: blurred.width, x: blurred.width / 2, y: blurred.height / 4)
        let bottomSample = luminance(rgba: pixels, width: blurred.width, x: blurred.width / 2, y: (blurred.height * 3) / 4)
        XCTAssertGreaterThan(topSample, 0.8)
        XCTAssertLessThan(bottomSample, 0.1)
    }

    @MainActor
    func testGlowQuarterImageRendersDistinctBandColours() throws {
        let fade = Self.fade(top: Goop.GlowPalette.high.base, base: Goop.GlowPalette.high.base, ridge: false)
        let quarter = try XCTUnwrap(GoopArtworkBlur.renderGlowQuarter(
            palette: .high, seed: 42, size: Self.artSize, dialY: Self.dialY, scale: Self.scale
        ))
        let blurred = try XCTUnwrap(GoopArtworkBlur.blur(image: quarter, size: Self.artSize, scale: Self.scale, fade: fade))
        let pixels = try rgbaBytes(of: blurred)
        // Around the Recovery dial, high band glow is bright teal-green (green > red and green > blue).
        let x = blurred.width / 2
        let y = Int(Self.dialY / Self.artSize.height * CGFloat(blurred.height))
        let index = (y * blurred.width + x) * 4
        let r = Double(pixels[index]) / 255
        let g = Double(pixels[index + 1]) / 255
        let b = Double(pixels[index + 2]) / 255
        XCTAssertGreaterThan(g, 0.25, "Glow quarter image failed to render bloom: rgb=(\(r),\(g),\(b))")
        XCTAssertGreaterThan(g, r * 1.4, "High band glow should be green-dominant: rgb=(\(r),\(g),\(b))")
    }

    /// Guard §14.3 / §14.6: across 30 seeded days on every style (data and no-data),
    /// every 60 pt band of the card column (x: 16...386, y: 300...1400) keeps its 99th-percentile
    /// composited ground luminance (blurred art + tinted veil + full 5% top sheen) at or below 0.036.
    @MainActor
    func testCardGroundLuminanceCapAcross30SeededDays() throws {
        let cap = GoopCardGround.groundLuminanceCap
        let dayCount = 30

        var worstOverall: (style: String, day: Int, lum: Double) = ("", 0, 0)
        func check(_ styleName: String, day: Int, blurred: CGImage, glass: Goop.CardGlass, base: Color) throws {
            let peak = try worstCardBandLuminance(blurred: blurred, glass: glass, base: base)
            if peak > worstOverall.lum { worstOverall = (styleName, day, peak) }
            XCTAssertLessThanOrEqual(peak, cap, "\(styleName) day \(day) exceeded card ground limit \(cap): got \(peak)")
        }

        // 1. Night ridge (staged with deep-sleep peaks + missing)
        let ridgeFade = Self.fade(top: Goop.RidgePalette.staged.top, base: Goop.RidgePalette.staged.base, ridge: true)
        let ridgeMissingFade = Self.fade(top: Goop.RidgePalette.missing.top, base: Goop.RidgePalette.missing.base, ridge: true)
        for dayIndex in 0..<dayCount {
            let date = GoopFormat.addingDays(dayIndex, to: "2026-03-01")
            var rng = GoopBackgroundSeed(state: UInt64(dayIndex + 101))
            let seed = rng.next()
            let night = Self.deepSleepNight(seed: rng.next())
            let req = GoopArtworkRequest(source: .ridge(night), date: date, seed: seed, size: Self.artSize,
                                         scale: 2, fade: ridgeFade, glass: .ridge)
            let blurred = try XCTUnwrap(req.render()?.blurred)
            try check("ridge", day: dayIndex, blurred: blurred, glass: .ridge, base: ridgeFade.base)

            let missingGlass = Goop.CardGlass.ridgeMissing
            let reqMissing = GoopArtworkRequest(source: .ridge(nil), date: date, seed: seed, size: Self.artSize,
                                                scale: 2, fade: ridgeMissingFade, glass: missingGlass)
            let blurredMissing = try XCTUnwrap(reqMissing.render()?.blurred)
            try check("ridge-missing", day: dayIndex, blurred: blurredMissing, glass: missingGlass, base: ridgeMissingFade.base)
        }

        // 2. Strain contours (hard Strain week 17.9...21 + missing)
        let contourFade = Self.fade(top: Goop.Color.contourRamp0, base: Goop.Color.contourRamp0, ridge: false)
        for dayIndex in 0..<dayCount {
            let date = GoopFormat.addingDays(dayIndex, to: "2026-03-01")
            var rng = GoopBackgroundSeed(state: UInt64(dayIndex + 201))
            let seed = rng.next()
            let hardWeek: [Double?] = (0..<7).map { _ in Double.random(in: 17.9...21.0, using: &rng) }
            let req = GoopArtworkRequest(source: .contour(hardWeek), date: date, seed: seed, size: Self.artSize,
                                         scale: 2, fade: contourFade, glass: .contour)
            let blurred = try XCTUnwrap(req.render()?.blurred)
            try check("contour", day: dayIndex, blurred: blurred, glass: .contour, base: contourFade.base)

            if dayIndex < 6 {
                let missingGlass = Goop.CardGlass.missing(veilOpacity: Goop.CardGlass.contour.veilOpacity)
                let reqMissing = GoopArtworkRequest(source: .contour(Array(repeating: nil, count: 7)), date: date, seed: seed,
                                                    size: Self.artSize, scale: 2, fade: contourFade, glass: missingGlass)
                let blurredMissing = try XCTUnwrap(reqMissing.render()?.blurred)
                try check("contour-missing", day: dayIndex, blurred: blurredMissing, glass: missingGlass, base: contourFade.base)
            }
        }

        // 3. Aurora
        let auroraFade = Self.fade(top: Goop.Color.auroraSkyTop, base: Goop.Color.auroraSkyBase, ridge: false)
        for dayIndex in 0..<dayCount {
            let date = GoopFormat.addingDays(dayIndex, to: "2026-03-01")
            var rng = GoopBackgroundSeed(state: UInt64(dayIndex + 301))
            let seed = rng.next()
            let req = GoopArtworkRequest(source: .aurora, date: date, seed: seed, size: Self.artSize,
                                         scale: 2, fade: auroraFade, glass: .aurora)
            let blurred = try XCTUnwrap(req.render()?.blurred)
            try check("aurora", day: dayIndex, blurred: blurred, glass: .aurora, base: auroraFade.base)
        }

        // 4. Currents (with HRV + missing)
        let currentsFade = Self.fade(top: Goop.Color.currentsSkyTop, base: Goop.Color.currentsSkyBase, ridge: false)
        for dayIndex in 0..<dayCount {
            let date = GoopFormat.addingDays(dayIndex, to: "2026-03-01")
            var rng = GoopBackgroundSeed(state: UInt64(dayIndex + 401))
            let seed = rng.next()
            let hrv = 35.0 + Double(dayIndex) * 2.5
            let req = GoopArtworkRequest(source: .currents(hrv: hrv, dialY: Self.dialY), date: date, seed: seed,
                                         size: Self.artSize, scale: 2, fade: currentsFade, glass: .currents)
            let blurred = try XCTUnwrap(req.render()?.blurred)
            try check("currents", day: dayIndex, blurred: blurred, glass: .currents, base: currentsFade.base)

            if dayIndex < 6 {
                let missingGlass = Goop.CardGlass.missing(veilOpacity: Goop.CardGlass.currents.veilOpacity)
                let reqMissing = GoopArtworkRequest(source: .currents(hrv: nil, dialY: Self.dialY), date: date, seed: seed,
                                                    size: Self.artSize, scale: 2, fade: currentsFade, glass: missingGlass)
                let blurredMissing = try XCTUnwrap(reqMissing.render()?.blurred)
                try check("currents-missing", day: dayIndex, blurred: blurredMissing, glass: missingGlass, base: currentsFade.base)
            }
        }

        // 5. Recovery glow (high, medium, low, missing)
        let glowCases: [(String, Band3?, Goop.GlowPalette)] = [
            ("glow-high", .high, .high),
            ("glow-medium", .medium, .medium),
            ("glow-low", .low, .low),
            ("glow-missing", nil, .missing)
        ]
        for (name, band, palette) in glowCases {
            let glowFade = Self.fade(top: palette.base, base: palette.base, ridge: false)
            let glass = Goop.CardGlass.glow(band)
            let count = band == nil ? 6 : dayCount
            for dayIndex in 0..<count {
                var rng = GoopBackgroundSeed(state: UInt64(dayIndex + 501))
                let seed = rng.next()
                let quarter = try XCTUnwrap(GoopArtworkBlur.renderGlowQuarter(
                    palette: palette, seed: seed, size: Self.artSize, dialY: Self.dialY, scale: 2
                ))
                let blurred = try XCTUnwrap(GoopArtworkBlur.blur(image: quarter, size: Self.artSize, scale: 2, fade: glowFade))
                try check(name, day: dayIndex, blurred: blurred, glass: glass, base: glowFade.base)
            }
        }

        XCTAssertGreaterThan(worstOverall.lum, 0)
    }

    @MainActor
    func testCardGroundDrawsZeroTimesWhileScrollingAndWhenBannersAppear() throws {
        let fade = Self.fade(top: Goop.RidgePalette.staged.top, base: Goop.RidgePalette.staged.base, ridge: true)
        let req = GoopArtworkRequest(source: .ridge(Self.deepSleepNight(seed: 7)), date: "2026-03-10", seed: 7,
                                     size: Self.artSize, scale: 2, fade: fade, glass: .ridge)
        let blurred = try XCTUnwrap(req.render()?.blurred)
        let backdrop = GoopCardBackdrop(
            artworkID: req.backdropID, blurred: blurred, glass: .ridge, base: fade.base,
            artOrigin: CGPoint(x: 0, y: -98), artSize: Self.artSize,
            coordinateSpace: GoopCardGround.contentSpace, animates: false, reduceTransparency: false
        )

        let state = ScrollHostState()

        GoopCardGroundCounter.reset()
        // Activity rows and the loading view name the host (HN3), so they read AppModel as the app's root provides it.
        let host = UIHostingController(rootView: ScrollHost(state: state, backdrop: backdrop).environment(AppModel()))
        let window = UIWindow(frame: CGRect(origin: .zero, size: Self.screenSize))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.frame = window.bounds
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))

        XCTAssertGreaterThan(GoopCardGroundCounter.draws, 0, "Expected initial Canvas draws for Home cards")

        func findScrollView(in view: UIView) -> UIScrollView? {
            if let sv = view as? UIScrollView { return sv }
            for sub in view.subviews {
                if let found = findScrollView(in: sub) { return found }
            }
            return nil
        }

        let scrollView = try XCTUnwrap(findScrollView(in: host.view))
        GoopCardGroundCounter.reset()
        for step in 1...10 {
            scrollView.contentOffset = CGPoint(x: 0, y: CGFloat(step * 40))
            scrollView.setNeedsLayout()
            scrollView.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        scrollView.contentOffset = .zero
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(GoopCardGroundCounter.draws, 0, "GoopCardGround must not redraw while scrolling")

        // Adding a banner above dayContent moves art and cards together with zero card redraws.
        state.showBanner = true
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(GoopCardGroundCounter.draws, 0, "GoopCardGround must not redraw when banners appear above dayContent")

        window.isHidden = true
    }

    @MainActor
    func testCardGroundDrawsZeroCanvasPassesWhenBackdropIsNil() {
        GoopCardGroundCounter.reset()
        let view = VStack(spacing: 12) {
            GoopMonitorCard(strain: nil, loading: true) {}
            GoopCard { Text("JOURNAL").goop(.labelCard) }
            GoopActivitiesCard(rows: [
                GoopActivity(id: "sleep-row", kind: .sleep, start: .now, end: .now, value: "7:17",
                             name: "SLEEP", icon: "moon.fill", color: Goop.Color.sleep, accessible: "Sleep")
            ], start: {}, add: {}) { _ in }
            GoopMetricRow(metric: .hrv, value: 64, windowDays: 30, tile: true) {}
            GoopBanner(text: "Updated 2 hours ago")
        }.padding(16).environment(AppModel())
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(origin: .zero, size: Self.screenSize))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(GoopCardGroundCounter.draws, 0, "Classic and off-Home cards must draw today's gradients with no Canvas")
        window.isHidden = true
    }

    @MainActor
    func testReduceTransparencyUsesOpaqueEqualLuminanceTintedFills() {
        let bases: [(String, Color)] = [
            ("monitorTop", Goop.Color.monitorTop),
            ("cardTop", Goop.Color.cardTop),
            ("tileTop", Goop.Color.tileTop),
            ("activitiesFill", Goop.Color.activitiesFill),
            ("activityRow", Goop.Color.activityRow)
        ]
        let glasses: [(String, Goop.CardGlass)] = [
            ("ridge", .ridge),
            ("contour", .contour),
            ("aurora", .aurora),
            ("currents", .currents),
            ("glowHigh", .glow(.high)),
            ("glowMedium", .glow(.medium)),
            ("glowLow", .glow(.low))
        ]
        for (baseName, baseColor) in bases {
            let baseRGB = sRGBComponents(baseColor)
            let baseLum = Self.sRGBLuminance(baseRGB.0, baseRGB.1, baseRGB.2)
            for (styleName, glass) in glasses {
                let tinted = GoopCardGround.tinted(baseColor, glass: glass)
                let tintedRGB = sRGBComponents(tinted)
                let tintedLum = Self.sRGBLuminance(tintedRGB.0, tintedRGB.1, tintedRGB.2)
                XCTAssertEqual(tintedLum, baseLum, accuracy: 0.002,
                               "\(styleName) \(baseName) tinted luminance drifted from \(baseLum) to \(tintedLum)")
                let delta = abs(tintedRGB.0 - baseRGB.0) + abs(tintedRGB.1 - baseRGB.1) + abs(tintedRGB.2 - baseRGB.2)
                XCTAssertGreaterThan(delta, 0.02, "\(styleName) \(baseName) should lean toward the style hue")
            }
            // No-data / missing band keeps today's neutral fill unchanged.
            for missing in [Goop.CardGlass.ridgeMissing, Goop.CardGlass.glow(nil)] {
                let unchanged = GoopCardGround.tinted(baseColor, glass: missing)
                let unchangedRGB = sRGBComponents(unchanged)
                XCTAssertEqual(unchangedRGB.0, baseRGB.0, accuracy: 0.005)
                XCTAssertEqual(unchangedRGB.1, baseRGB.1, accuracy: 0.005)
                XCTAssertEqual(unchangedRGB.2, baseRGB.2, accuracy: 0.005)
            }
        }

        // Reduce Transparency draws opaque tinted views with zero Canvas passes.
        GoopCardGroundCounter.reset()
        let backdrop = GoopCardBackdrop(
            artworkID: "rt", blurred: nil, glass: .ridge, base: Goop.RidgePalette.staged.base,
            artOrigin: .zero, artSize: Self.artSize, coordinateSpace: GoopCardGround.contentSpace,
            animates: false, reduceTransparency: true
        )
        let view = VStack(spacing: 12) {
            GoopMonitorCard(strain: nil, loading: true) {}
            GoopCard { Text("JOURNAL").goop(.labelCard) }
            GoopActivitiesCard(rows: [], start: {}, add: {}) { _ in }
            GoopMetricRow(metric: .hrv, value: 64, windowDays: 30, tile: true) {}
        }
        .padding(16)
        .environment(\.goopCardBackdrop, backdrop)
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(origin: .zero, size: Self.screenSize))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(GoopCardGroundCounter.draws, 0, "Reduce Transparency must draw opaque Option 2 fills with no Canvas")
        window.isHidden = true
    }

    /// Home bakes each style's veil into the slice so Breathe can fade them together. At rest the card must be the
    /// same veil-over-slice that the 0.036 cap test composites.
    @MainActor
    func testBakedVeilIsTheVeilOverTheSlice() throws {
        let fade = Self.fade(top: Goop.RidgePalette.staged.top, base: Goop.RidgePalette.staged.base, ridge: true)
        let req = GoopArtworkRequest(source: .ridge(Self.deepSleepNight(seed: 7)), date: "2026-03-10", seed: 7,
                                     size: Self.artSize, scale: 2, fade: fade, glass: .ridge)
        let blurred = try XCTUnwrap(req.render()?.blurred)
        let slice = try rgbaBytes(of: blurred)
        for glass in [Goop.CardGlass.ridge, .contour, .aurora, .currents, .glow(.high), .glow(.low), .ridgeMissing] {
            let baked = try XCTUnwrap(GoopVeiledSlice.render(blurred, veil: glass.veil, opacity: glass.veilOpacity))
            XCTAssertEqual(baked.width, blurred.width)
            XCTAssertEqual(baked.height, blurred.height)
            let pixels = try rgbaBytes(of: baked)
            let veil = sRGBComponents(glass.veil)
            var worst = 0.0
            for index in stride(from: 0, to: pixels.count, by: 4 * 37) {
                for channel in 0..<3 {
                    let veilChannel = [veil.0, veil.1, veil.2][channel]
                    let expected = glass.veilOpacity * veilChannel + (1 - glass.veilOpacity) * Double(slice[index + channel]) / 255
                    worst = max(worst, abs(Double(pixels[index + channel]) / 255 - expected))
                }
            }
            XCTAssertLessThanOrEqual(worst, 1.5 / 255, "\(glass): the baked veil must match the veil drawn over the slice")
        }
    }

    // MARK: - Helpers

    private static func fade(top: Color, base: Color, ridge: Bool) -> GoopArtworkFade {
        GoopArtworkFade(top: top, base: base, topOpacity: ridge ? 0.90 : 0.94,
                        topHold: ridge ? 48 : 72, topEnd: ridge ? 96 : 150, bottomFade: 0.15)
    }

    private static func deepSleepNight(seed: UInt64) -> NightRidgeNight {
        var rng = GoopBackgroundSeed(state: seed)
        let duration: TimeInterval = 8 * 3600
        let count = 24
        let step = duration / Double(count)
        let heights: [CGFloat] = [0, 0.42, 0.6, 1.0, 1.0]
        let stages = (0..<count).map { index in
            let height = heights[Int(rng.next() % UInt64(heights.count))]
            return NightRidgeNight.Stage(start: Double(index) * step, end: Double(index + 1) * step, height: height)
        }
        return NightRidgeNight(duration: duration, stages: stages)
    }

    private func worstCardBandLuminance(blurred: CGImage, glass: Goop.CardGlass, base: Color) throws -> Double {
        let pixels = try rgbaBytes(of: blurred)
        let bw = blurred.width
        let bh = blurred.height
        let veil = sRGBComponents(glass.veil)
        let alpha = glass.veilOpacity
        let sheen = GoopCardGround.sheenOpacity
        let baseRGB = sRGBComponents(base)

        let step = 2
        let x0 = 16, x1 = 386, y0 = 300, y1 = 1400
        let cols = (x1 - x0) / step
        let rows = (y1 - y0) / step
        var lums = [Double](repeating: 0, count: cols * rows)

        for row in 0..<rows {
            let yPt = Double(y0 + row * step)
            let py = Int((yPt / Double(Self.artSize.height) * Double(bh)).rounded(.down))
            for col in 0..<cols {
                let xPt = Double(x0 + col * step)
                let px = min(bw - 1, max(0, Int((xPt / Double(Self.artSize.width) * Double(bw)).rounded(.down))))
                var r: Double, g: Double, b: Double
                if py >= 0 && py < bh {
                    let i = (py * bw + px) * 4
                    r = Double(pixels[i]) / 255
                    g = Double(pixels[i + 1]) / 255
                    b = Double(pixels[i + 2]) / 255
                } else {
                    (r, g, b) = baseRGB
                }
                // Composite veil (sRGB source-over) then full-strength top sheen (white at 5%)
                r = alpha * veil.0 + (1 - alpha) * r
                g = alpha * veil.1 + (1 - alpha) * g
                b = alpha * veil.2 + (1 - alpha) * b
                r += sheen * (1 - r)
                g += sheen * (1 - g)
                b += sheen * (1 - b)
                lums[row * cols + col] = Self.sRGBLuminance(r, g, b)
            }
        }

        let bandRows = 60 / step
        let strideRows = 10 / step
        var worst = 0.0
        var band = [Double]()
        band.reserveCapacity(bandRows * cols)
        for startRow in stride(from: 0, through: rows - bandRows, by: strideRows) {
            band.removeAll(keepingCapacity: true)
            let offset = startRow * cols
            band.append(contentsOf: lums[offset..<(offset + bandRows * cols)])
            band.sort()
            let p99 = band[min(band.count - 1, Int(Double(band.count) * 0.99))]
            if p99 > worst { worst = p99 }
        }
        return worst
    }

    private func rgbaBytes(of image: CGImage) throws -> [UInt8] {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: image.width, height: image.height, bitsPerComponent: 8,
                                          bytesPerRow: image.width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return data
    }

    private func sRGBComponents(_ color: Color) -> (Double, Double, Double) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let converted = color.cgColor?.converted(to: space, intent: .defaultIntent, options: nil),
              let c = converted.components, c.count >= 3 else { return (0, 0, 0) }
        return (Double(c[0]), Double(c[1]), Double(c[2]))
    }

    private func luminance(rgba: [UInt8], width: Int, x: Int, y: Int) -> Double {
        let i = (y * width + x) * 4
        return Self.sRGBLuminance(Double(rgba[i]) / 255, Double(rgba[i + 1]) / 255, Double(rgba[i + 2]) / 255)
    }

    private static func sRGBLuminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
        func lin(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
    }
}
