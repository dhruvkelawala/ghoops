import CoreGraphics
import SwiftUI
import UIKit
import XCTest
@testable import GHealth
import GHealthCore

/// background-spec.md §15.8: the inner screens' echo and the cards over it.
final class GoopSceneTests: XCTestCase {
    private static let screenSize = CGSize(width: 402, height: 874)
    private static let artSize = CGSize(width: 402, height: 874 * 1.25)
    private static let artScale: CGFloat = 2
    private static let screenScale: CGFloat = 3
    private static let dialY: CGFloat = 213

    func testInnerTokensMatchSpec() {
        XCTAssertEqual(Goop.Echo.cap, 0.034, accuracy: 0.0001)
        XCTAssertEqual(Goop.CardGlass.innerVeilOpacity, 0.35, accuracy: 0.0001)
        XCTAssertEqual(GoopEcho.blurRadius, 40)
        XCTAssertEqual(GoopEcho.downsampleFactor, 8)
        let size = GoopEcho.pixelSize(screen: Self.screenSize, scale: Self.screenScale)
        XCTAssertEqual(size.width, 151)
        XCTAssertEqual(size.height, 328)
        let inner = Goop.CardGlass.inner(.ridge)
        XCTAssertEqual(inner.veilOpacity, 0.35, accuracy: 0.0001)
        XCTAssertEqual(inner.rim, Goop.CardGlass.ridge.rim)
        XCTAssertEqual(inner.veil, Goop.CardGlass.ridge.veil)
        XCTAssertTrue(GoopEchoTarget.isGrey(style: .ridge, glass: .ridgeMissing, stale: false))
        XCTAssertTrue(GoopEchoTarget.isGrey(style: .glow, glass: .glow(nil), stale: false))
        XCTAssertFalse(GoopEchoTarget.isGrey(style: .aurora, glass: .aurora, stale: false))
    }

    /// Every style's echo, on 30 seeded days with the no-data looks, peaks at or under 0.034, and a card's
    /// 35% veil plus the full sheen over that peak stays at or under the 0.036 card ground limit.
    @MainActor
    func testEchoBrightnessCapAcross30SeededDaysEveryStyle() throws {
        let cap = Goop.Echo.cap
        let cardCap = GoopCardGround.groundLuminanceCap
        var worst: (name: String, echo: Double, card: Double) = ("", 0, 0)
        func check(_ name: String, day: Int, blurred: CGImage, glass: Goop.CardGlass) throws {
            let grey = GoopEchoTarget.isGrey(style: .ridge, glass: glass, stale: false)
            let echo = try XCTUnwrap(GoopEcho.make(from: blurred, artSize: Self.artSize, screenSize: Self.screenSize,
                                                   scale: Self.screenScale, grey: grey))
            let pixels = try rgbaBytes(of: echo)
            var peak = 0.0
            var peakPixel = (0.0, 0.0, 0.0)
            for index in stride(from: 0, to: pixels.count, by: 4) {
                let lum = GoopEcho.luminance(pixels[index], pixels[index + 1], pixels[index + 2])
                if lum > peak {
                    peak = lum
                    peakPixel = (Double(pixels[index]) / 255, Double(pixels[index + 1]) / 255, Double(pixels[index + 2]) / 255)
                }
            }
            XCTAssertLessThanOrEqual(peak, cap, "\(name) day \(day): echo peak \(peak)")
            XCTAssertGreaterThan(peak, cap * 0.9, "\(name) day \(day): echo should be levelled up to its cap, got \(peak)")
            let inner: Goop.CardGlass = grey ? .missing(veilOpacity: Goop.CardGlass.innerVeilOpacity) : .inner(glass)
            let card = Self.cardGround(over: peakPixel, glass: inner)
            XCTAssertLessThanOrEqual(card, cardCap, "\(name) day \(day): card ground over the echo peak \(card)")
            if peak > worst.echo || card > worst.card { worst = (name, max(peak, worst.echo), max(card, worst.card)) }
        }

        let ridgeFade = Self.fade(top: Goop.RidgePalette.staged.top, base: Goop.RidgePalette.staged.base, ridge: true)
        let ridgeMissingFade = Self.fade(top: Goop.RidgePalette.missing.top, base: Goop.RidgePalette.missing.base, ridge: true)
        let contourFade = Self.fade(top: Goop.Color.contourRamp0, base: Goop.Color.contourRamp0, ridge: false)
        let auroraFade = Self.fade(top: Goop.Color.auroraSkyTop, base: Goop.Color.auroraSkyBase, ridge: false)
        let currentsFade = Self.fade(top: Goop.Color.currentsSkyTop, base: Goop.Color.currentsSkyBase, ridge: false)
        for day in 0..<30 {
            let date = GoopFormat.addingDays(day, to: "2026-03-01")
            var random = GoopBackgroundSeed(state: UInt64(day + 901))
            let seed = random.next()
            let night = Self.night(seed: random.next())
            let hardWeek: [Double?] = (0..<7).map { _ in Double.random(in: 17.9...21.0, using: &random) }
            let missingGlass = Goop.CardGlass.missing(veilOpacity: 0.8)
            let cases: [(String, GoopArtworkRequest.Source, GoopArtworkFade, Goop.CardGlass)] = [
                ("ridge", .ridge(night), ridgeFade, .ridge),
                ("ridge-none", .ridge(nil), ridgeMissingFade, .ridgeMissing),
                ("contour", .contour(hardWeek), contourFade, .contour),
                ("contour-none", .contour(Array(repeating: nil, count: 7)), contourFade, missingGlass),
                ("aurora", .aurora, auroraFade, .aurora),
                ("currents", .currents(hrv: 30 + Double(day) * 3, dialY: Self.dialY), currentsFade, .currents),
                ("currents-none", .currents(hrv: nil, dialY: Self.dialY), currentsFade, .missing(veilOpacity: 0.25))
            ]
            for (name, source, fade, glass) in cases {
                let request = GoopArtworkRequest(source: source, date: date, seed: seed, size: Self.artSize,
                                                 scale: Self.artScale, fade: fade, glass: glass)
                try check(name, day: day, blurred: try XCTUnwrap(request.render()?.blurred), glass: glass)
            }
            for band in [Band3.high, .medium, .low, nil] {
                let palette = GoopArtRecipe.glowPalette(band)
                let quarter = try XCTUnwrap(GoopArtworkBlur.renderGlowQuarter(palette: palette, seed: seed, size: Self.artSize,
                                                                              dialY: Self.dialY, scale: Self.artScale))
                let blurred = try XCTUnwrap(GoopArtworkBlur.blur(image: quarter, size: Self.artSize, scale: Self.artScale,
                                                                 fade: Self.fade(top: palette.base, base: palette.base, ridge: false)))
                try check("glow-\(band?.rawValue ?? "none")", day: day, blurred: blurred, glass: .glow(band))
            }
        }
        XCTAssertGreaterThan(worst.echo, 0)
        print("Echo worst: \(worst)")
    }

    @MainActor
    func testNoDataEchoHasZeroSaturation() throws {
        let fade = Self.fade(top: Goop.Color.currentsSkyTop, base: Goop.Color.currentsSkyBase, ridge: false)
        for source in [GoopArtworkRequest.Source.currents(hrv: nil, dialY: Self.dialY), .ridge(nil), .aurora] {
            let request = GoopArtworkRequest(source: source, date: "2026-03-04", seed: 11, size: Self.artSize,
                                             scale: Self.artScale, fade: fade, glass: .missing(veilOpacity: 0.25))
            let blurred = try XCTUnwrap(request.render()?.blurred)
            let grey = try rgbaBytes(of: try XCTUnwrap(GoopEcho.make(from: blurred, artSize: Self.artSize, screenSize: Self.screenSize,
                                                                     scale: Self.screenScale, grey: true)))
            for index in stride(from: 0, to: grey.count, by: 4) {
                XCTAssertEqual(grey[index], grey[index + 1], "\(source) pixel \(index / 4) has colour")
                XCTAssertEqual(grey[index], grey[index + 2], "\(source) pixel \(index / 4) has colour")
                if grey[index] != grey[index + 1] || grey[index] != grey[index + 2] { break }
            }
        }
        // The colour echo of the same art does carry colour, so the test above isn't vacuous.
        let request = GoopArtworkRequest(source: .currents(hrv: nil, dialY: Self.dialY), date: "2026-03-04", seed: 11,
                                         size: Self.artSize, scale: Self.artScale, fade: fade, glass: .currents)
        let colour = try rgbaBytes(of: try XCTUnwrap(GoopEcho.make(from: try XCTUnwrap(request.render()?.blurred),
                                                                   artSize: Self.artSize, screenSize: Self.screenSize,
                                                                   scale: Self.screenScale, grey: false)))
        let tinted = stride(from: 0, to: colour.count, by: 4).contains { colour[$0] != colour[$0 + 2] }
        XCTAssertTrue(tinted)
    }

    @MainActor
    func testEchoIsMadeOncePerKey() async throws {
        let fade = Self.fade(top: Goop.RidgePalette.staged.top, base: Goop.RidgePalette.staged.base, ridge: true)
        let request = GoopArtworkRequest(source: .ridge(Self.night(seed: 5)), date: "2026-03-10", seed: 5,
                                         size: Self.artSize, scale: Self.artScale, fade: fade, glass: .ridge)
        let builder = GoopEchoTarget.Builder(style: .ridge, date: "2026-03-10", stale: false, artSize: Self.artSize,
                                             screenSize: Self.screenSize, scale: Self.screenScale)
        let target = builder.target(artID: request.backdropID, glass: .ridge)
        let store = GoopSceneStore()

        GoopSceneCounter.reset()
        async let first: Void = store.render(.art(request), for: target)
        async let second: Void = store.render(.art(request), for: target)
        _ = await (first, second)
        await store.render(.art(request), for: target)
        let blurred = try XCTUnwrap(request.render()?.blurred)
        await store.publish(blurred: blurred, for: target)
        XCTAssertNotNil(store.echo(for: target.key))
        XCTAssertEqual(GoopSceneCounter.makes, 1, "The echo is made once per key")

        // Another day is another key; days beyond the neighbours are dropped.
        let farTarget = GoopEchoTarget.Builder(style: .ridge, date: "2026-03-20", stale: false, artSize: Self.artSize,
                                               screenSize: Self.screenSize, scale: Self.screenScale)
            .target(artID: "far", glass: .ridge)
        await store.publish(blurred: blurred, for: farTarget)
        XCTAssertEqual(GoopSceneCounter.makes, 2)
        XCTAssertNil(store.echo(for: target.key), "Days other than the selected day and its neighbours are not kept")
        XCTAssertNotNil(store.echo(for: farTarget.key))
    }

    @MainActor
    func testInnerBackgroundAndCardsDrawZeroTimesWhileScrolling() throws {
        let fade = Self.fade(top: Goop.RidgePalette.staged.top, base: Goop.RidgePalette.staged.base, ridge: true)
        let request = GoopArtworkRequest(source: .ridge(Self.night(seed: 7)), date: "2026-03-10", seed: 7,
                                         size: Self.artSize, scale: Self.artScale, fade: fade, glass: .ridge)
        let blurred = try XCTUnwrap(request.render()?.blurred)
        let target = GoopEchoTarget.Builder(style: .ridge, date: "2026-03-10", stale: false, artSize: Self.artSize,
                                            screenSize: Self.screenSize, scale: Self.screenScale)
            .target(artID: request.backdropID, glass: .ridge)
        let echo = try XCTUnwrap(GoopEcho.make(from: blurred, target: target))
        let card = GoopInnerCard(glass: .inner(.ridge), reduceTransparency: false)

        GoopSceneCounter.reset()
        GoopCardGroundCounter.reset()
        let view = ScrollView {
            VStack(spacing: 12) {
                ForEach(0..<4) { index in
                    GoopCard { Text("CARD \(index)").goop(.labelCard) }
                    GoopMetricRow(metric: .hrv, value: 64, windowDays: 30, tile: true) {}
                    GoopNotchedCard { Text("CONTRIBUTORS").goop(.labelCard).frame(maxWidth: .infinity, minHeight: 40) }
                    GoopInsightCard(text: "Insight \(index)", actionTitle: "MORE") {}
                    GoopRow("ROW \(index)", value: "value")
                }
            }.padding(16).padding(.bottom, 600)
        }
        .environment(\.goopInnerCard, card)
        .background {
            GoopEchoBackground(key: target.key, echo: echo, base: Goop.RidgePalette.staged.top,
                               screenSize: Self.screenSize, animates: false).equatable()
        }
        let (window, host) = Self.host(view)
        XCTAssertGreaterThan(GoopSceneCounter.draws, 0, "The echo background draws once on appear")
        XCTAssertGreaterThan(GoopCardGroundCounter.draws, 0, "Cards over the echo draw their veil once on appear")

        let scrollView = try XCTUnwrap(Self.scrollView(in: host.view))
        GoopSceneCounter.reset()
        GoopCardGroundCounter.reset()
        for step in 1...12 {
            scrollView.contentOffset = CGPoint(x: 0, y: CGFloat(step * 50))
            scrollView.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        scrollView.contentOffset = .zero
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(GoopSceneCounter.draws, 0, "The echo must not redraw while scrolling")
        XCTAssertEqual(GoopCardGroundCounter.draws, 0, "Cards over the echo must not redraw while scrolling")
        window.isHidden = true
    }

    /// On Classic (and under Increase Contrast, which draws Classic) the inner ground and its cards are today's pixels.
    @MainActor
    func testClassicInnerScreenIsPixelIdenticalToToday() throws {
        XCTAssertEqual(GoopHomeStyle.visible(.ridge, contrast: .increased), .classic)
        XCTAssertEqual(GoopHomeStyle.visible(.glow, contrast: .increased), .classic)
        let defaults = UserDefaults.standard
        let saved = defaults.string(forKey: GoopHomeStyle.preference)
        defer { defaults.set(saved, forKey: GoopHomeStyle.preference) }
        let model = AppModel()
        let store = GoopSceneStore()
        func page(scene: Bool) -> some View {
            let content = Self.innerSurfaces.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            return Group {
                if scene { content.goopInnerScene { Goop.Gradient.detailBackground.ignoresSafeArea() } }
                else { content.background(Goop.Gradient.detailBackground.ignoresSafeArea()) }
            }
            .environment(model).environment(store)
        }

        defaults.set(GoopHomeStyle.classic.rawValue, forKey: GoopHomeStyle.preference)
        // The first hosted render of a session can differ by an anti-aliased pixel from later ones, so warm up first.
        _ = try Self.snapshot(page(scene: false))
        let today = try Self.snapshot(page(scene: false))
        let classic = try Self.snapshot(page(scene: true))
        let differing = try Self.differingPixels(today, classic)
        XCTAssertEqual(differing.count, 0, "Classic inner screens must be pixel-identical to today: \(differing.count) pixels differ, first \(differing.prefix(5))")

        defaults.set(GoopHomeStyle.ridge.rawValue, forKey: GoopHomeStyle.preference)
        let ridge = try Self.snapshot(page(scene: true))
        XCTAssertNotEqual(today, ridge, "Night ridge draws the echo and glass cards, not Classic")
    }

    /// Under Reduce Transparency the echo stays and the cards over it draw the opaque tinted fills, with no Canvas.
    @MainActor
    func testReduceTransparencyUsesTintedFillsOverTheEcho() throws {
        let card = GoopInnerCard(glass: .inner(.ridge), reduceTransparency: true)
        GoopCardGroundCounter.reset()
        let cards = Self.innerSurfaces
        let (window, _) = Self.host(cards.environment(\.goopInnerCard, card))
        XCTAssertEqual(GoopCardGroundCounter.draws, 0, "Reduce Transparency draws opaque fills, not the veil")
        window.isHidden = true

        let tinted = try Self.snapshot(GoopCard { Color.clear.frame(height: 40) }.environment(\.goopInnerCard, card))
        let expected = try Self.snapshot(
            RoundedRectangle(cornerRadius: Goop.Metric.radiusCard)
                .fill(LinearGradient(colors: [GoopCardGround.tinted(Goop.Color.cardTop, glass: card.glass),
                                              GoopCardGround.tinted(Goop.Color.cardBottom, glass: card.glass)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(height: 72)
        )
        XCTAssertEqual(tinted, expected, "The card over the echo under Reduce Transparency is the tinted fill")
    }

    /// The REM share (I5) reaches 4.5:1 on Classic's card and on the brightest ground a card over the echo can have.
    func testREMShareReadsAtFourPointFiveToOne() {
        let text = Self.luminance(Self.sRGB(Goop.Color.stageREMText))
        for (name, ground) in [("cardTop", Self.luminance(Self.sRGB(Goop.Color.cardTop))),
                               ("cardBottom", Self.luminance(Self.sRGB(Goop.Color.cardBottom))),
                               ("card ground limit", GoopCardGround.groundLuminanceCap)] {
            let ratio = (text + 0.05) / (ground + 0.05)
            XCTAssertGreaterThanOrEqual(ratio, 4.5, "REM share on \(name): \(ratio)")
        }
        let old = Self.luminance(Self.sRGB(Goop.Color.stageREM))
        XCTAssertLessThan((old + 0.05) / (GoopCardGround.groundLuminanceCap + 0.05), 4.5, "stageREM itself is the gap I5 fixes")
    }

    /// Every surface §15.6 moves onto the card ground, plus chips, the range selector and a panel.
    @MainActor
    private static var innerSurfaces: some View {
        VStack(spacing: 12) {
            GoopCard { Text("JOURNAL").goop(.labelCard) }
            GoopMetricRow(metric: .hrv, value: 64, windowDays: 30, tile: true) {}
            GoopMonitorCard(strain: nil, loading: true) {}
            GoopNotchedCard { Text("CONTRIBUTORS").goop(.labelCard).frame(maxWidth: .infinity, minHeight: 40) }
            GoopInsightCard(text: "A raised breathing rate took points off.", actionTitle: "BREAK DOWN") {}
            GoopRow("PAIRED MAC", value: "<mac>")
            GoopChip(text: "+4", direction: nil, metric: .hrv)
            GoopRangeSelector(range: .constant(.week))
            GoopBreakdown { Text("TOTAL").goop(.labelCard) }
            GoopNotesField(text: .constant("Felt strong"), limit: nil)
        }
        .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// §15.9: stale values grey the echo only on the styles drawn from data. Aurora uses no health data and keeps its tint.
    func testStaleGreysOnlyStylesDrawnFromData() {
        for (style, glass) in [(GoopHomeStyle.ridge, Goop.CardGlass.ridge), (.contour, .contour), (.currents, .currents),
                               (.glow, .glow(.high))] {
            XCTAssertTrue(GoopEchoTarget.isGrey(style: style, glass: glass, stale: true), "\(style) stale draws grey")
            XCTAssertFalse(GoopEchoTarget.isGrey(style: style, glass: glass, stale: false), "\(style) fresh keeps its colour")
        }
        XCTAssertFalse(GoopEchoTarget.isGrey(style: .aurora, glass: .aurora, stale: true), "Aurora keeps its tint when stale")
        let builder = GoopEchoTarget.Builder(style: .aurora, date: "2026-03-10", stale: true, artSize: Self.artSize,
                                             screenSize: Self.screenSize, scale: Self.screenScale)
        XCTAssertFalse(builder.target(artID: "aurora", glass: .aurora).key.grey)
    }

    /// §15.9: the commit bar floats over the sheet's scrolling form, so it draws its slice of the echo under the glass and
    /// is opaque: the same bar over white and over black content gives the same pixels. Classic keeps `sheetBottom`.
    @MainActor
    func testCommitBarIsOpaqueOverScrollingContent() throws {
        let fade = Self.fade(top: Goop.RidgePalette.staged.top, base: Goop.RidgePalette.staged.base, ridge: true)
        let request = GoopArtworkRequest(source: .ridge(Self.night(seed: 9)), date: "2026-03-10", seed: 9,
                                         size: Self.artSize, scale: Self.artScale, fade: fade, glass: .ridge)
        let target = GoopEchoTarget.Builder(style: .ridge, date: "2026-03-10", stale: false, artSize: Self.artSize,
                                            screenSize: Self.screenSize, scale: Self.screenScale)
            .target(artID: request.backdropID, glass: .ridge)
        let echo = try XCTUnwrap(GoopEcho.make(from: try XCTUnwrap(request.render()?.blurred), target: target))
        let innerEcho = GoopInnerEcho(key: target.key, echo: echo, base: Goop.RidgePalette.staged.top, screenSize: Self.screenSize)

        func page(_ under: Color, card: GoopInnerCard?) -> some View {
            VStack(spacing: 0) { under.frame(maxWidth: .infinity, maxHeight: .infinity) }
                .safeAreaInset(edge: .bottom) {
                    Text("SAVE").frame(maxWidth: .infinity).frame(height: 54)
                        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 8).modifier(GoopCommitBarGround())
                }
                .coordinateSpace(.named(GoopCommitBarGround.space))
                .environment(\.goopInnerCard, card).environment(\.goopInnerEcho, card == nil ? nil : innerEcho)
        }
        let glass = GoopInnerCard(glass: .inner(.ridge), reduceTransparency: false)
        // A band inside the bar: 4 pt tall, 4 pt above its bottom edge (the snapshot is at 2x).
        func bar(_ data: Data) throws -> [UInt8] {
            let image = try XCTUnwrap(UIImage(data: data)?.cgImage)
            let band = try XCTUnwrap(image.cropping(to: CGRect(x: 0, y: image.height - 16, width: image.width, height: 8)))
            return try rgbaBytes(of: band)
        }
        let overWhite = try bar(Self.snapshot(page(.white, card: glass)))
        let overBlack = try bar(Self.snapshot(page(.black, card: glass)))
        XCTAssertEqual(overWhite, overBlack, "Over the echo the commit bar hides the content scrolling under it")
        let classicWhite = try bar(Self.snapshot(page(.white, card: nil)))
        let classicBlack = try bar(Self.snapshot(page(.black, card: nil)))
        XCTAssertEqual(classicWhite, classicBlack)
        XCTAssertEqual(Int(classicWhite[0]), 0x15, accuracy: 1)
        XCTAssertEqual(Int(classicWhite[1]), 0x1A, accuracy: 1)
        XCTAssertEqual(Int(classicWhite[2]), 0x1D, accuracy: 1)
        XCTAssertNotEqual(overWhite, classicWhite, "On art the bar is the echo under glass, not slate")
    }

    /// The echo grounds fit their container: a sheet shorter than the screen and a 72 pt commit bar, not the 874 pt image.
    /// (A flexible frame without a minimum takes its child's size, which made the bar's slice cover the form.)
    @MainActor
    func testEchoGroundsTakeTheirContainersHeight() throws {
        let fade = Self.fade(top: Goop.RidgePalette.staged.top, base: Goop.RidgePalette.staged.base, ridge: true)
        let request = GoopArtworkRequest(source: .ridge(Self.night(seed: 3)), date: "2026-03-10", seed: 3,
                                         size: Self.artSize, scale: Self.artScale, fade: fade, glass: .ridge)
        let target = GoopEchoTarget.Builder(style: .ridge, date: "2026-03-10", stale: false, artSize: Self.artSize,
                                            screenSize: Self.screenSize, scale: Self.screenScale)
            .target(artID: request.backdropID, glass: .ridge)
        let echo = try XCTUnwrap(GoopEcho.make(from: try XCTUnwrap(request.render()?.blurred), target: target))
        let inner = GoopInnerEcho(key: target.key, echo: echo, base: .black, screenSize: Self.screenSize)
        final class Sizes { var sheet: CGFloat = 0; var bar: CGFloat = 0 }
        let sizes = Sizes()
        let view = VStack(spacing: 0) {
            Color.clear.frame(height: 700).background {
                GoopEchoBackground(key: target.key, echo: echo, base: .black, screenSize: Self.screenSize, animates: false)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sizes.sheet = $0 }
            }
            Color.clear.frame(height: 72).background {
                GoopEchoSlice(echo: inner, top: 700)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sizes.bar = $0 }
            }
            Spacer(minLength: 0)
        }
        let (window, _) = Self.host(view)
        XCTAssertEqual(sizes.bar, 72, accuracy: 0.5, "The commit bar's slice is the bar's height")
        XCTAssertLessThanOrEqual(sizes.sheet, 700 + 0.5, "A sheet's echo ground is the sheet's height")
        window.isHidden = true
    }

    /// §15.9: on art, a task sheet's commit bar and notes field take the inner glass; on Classic they keep their slate fills.
    @MainActor
    func testTaskSheetCommitBarAndNotesFieldTakeTheGlassOnArt() throws {
        let defaults = UserDefaults.standard
        let saved = defaults.string(forKey: GoopHomeStyle.preference)
        defer { defaults.set(saved, forKey: GoopHomeStyle.preference) }
        let model = AppModel()
        let store = GoopSceneStore()
        func sheet() -> some View {
            GoopTaskSheet(title: "EDIT", commit: GoopCommit(title: "SAVE", symbol: "checkmark", identifier: "edit-save") {}) {
                GoopNotesField(text: .constant("Felt strong"), limit: nil)
            }
            .environment(model).environment(store)
        }

        defaults.set(GoopHomeStyle.classic.rawValue, forKey: GoopHomeStyle.preference)
        GoopCardGroundCounter.reset()
        let (classicWindow, _) = Self.host(sheet())
        XCTAssertEqual(GoopCardGroundCounter.draws, 0, "On Classic the commit bar and notes field keep their slate fills")
        classicWindow.isHidden = true

        defaults.set(GoopHomeStyle.ridge.rawValue, forKey: GoopHomeStyle.preference)
        GoopCardGroundCounter.reset()
        let (ridgeWindow, _) = Self.host(sheet())
        XCTAssertGreaterThanOrEqual(GoopCardGroundCounter.draws, 2, "On art the commit bar and notes field draw the glass")
        ridgeWindow.isHidden = true
    }

    /// journal-redesign-spec §5: the echo accent comes from the echo image's linear-light average,
    /// falls back to `text1` on grey echoes, and measures `sheetFill` on Classic.
    @MainActor
    func testEchoAccentComputesFromEchoAndFallsBackForGreyAndClassic() async throws {
        let fade = Self.fade(top: Goop.RidgePalette.staged.top, base: Goop.RidgePalette.staged.base, ridge: true)
        let request = GoopArtworkRequest(source: .ridge(Self.night(seed: 5)), date: "2026-03-10", seed: 5,
                                         size: Self.artSize, scale: Self.artScale, fade: fade, glass: .ridge)
        let target = GoopEchoTarget.Builder(style: .ridge, date: "2026-03-10", stale: false, artSize: Self.artSize,
                                            screenSize: Self.screenSize, scale: Self.screenScale)
            .target(artID: request.backdropID, glass: .ridge)
        let store = GoopSceneStore()
        await store.render(.art(request), for: target)

        let ridgeAccent = try XCTUnwrap(store.accent(for: target.key))
        let ridgeRGB = Self.sRGB(ridgeAccent)
        XCTAssertGreaterThan(ridgeRGB.2, ridgeRGB.1, "Night ridge echo accent carries its purple-blue hue")

        let greyTarget = GoopEchoTarget.Builder(style: .ridge, date: "2026-03-10", stale: true, artSize: Self.artSize,
                                                screenSize: Self.screenSize, scale: Self.screenScale)
            .target(artID: request.backdropID, glass: .ridgeMissing)
        await store.render(.art(request), for: greyTarget)
        let greyRGB = Self.sRGB(try XCTUnwrap(store.accent(for: greyTarget.key)))
        XCTAssertEqual(greyRGB.0, 1, accuracy: 0.01, "Grey echo falls back to white text1")
        XCTAssertEqual(greyRGB.1, 1, accuracy: 0.01)
        XCTAssertEqual(greyRGB.2, 1, accuracy: 0.01)

        let expectedClassic = try XCTUnwrap(EchoAccent.color(average: .init(hex: EchoAccent.sheetFillHex)))
        let classicRGB = Self.sRGB(GoopEcho.classicAccent)
        XCTAssertEqual(classicRGB.0, expectedClassic.red, accuracy: 0.01)
        XCTAssertEqual(classicRGB.1, expectedClassic.green, accuracy: 0.01)
        XCTAssertEqual(classicRGB.2, expectedClassic.blue, accuracy: 0.01)

        let farTarget = GoopEchoTarget.Builder(style: .ridge, date: "2026-03-25", stale: false, artSize: Self.artSize,
                                               screenSize: Self.screenSize, scale: Self.screenScale)
            .target(artID: "far", glass: .ridge)
        await store.publish(blurred: try XCTUnwrap(request.render()?.blurred), for: farTarget)
        XCTAssertNil(store.accent(for: target.key), "Pruned echoes also drop their cached accents")
        XCTAssertNotNil(store.accent(for: farTarget.key))
    }

    // MARK: - Helpers

    private static func cardGround(over pixel: (Double, Double, Double), glass: Goop.CardGlass) -> Double {
        let veil = sRGB(glass.veil)
        let alpha = glass.veilOpacity
        let sheen = GoopCardGround.sheenOpacity
        func layer(_ ground: Double, _ veil: Double) -> Double {
            let veiled = alpha * veil + (1 - alpha) * ground
            return veiled + sheen * (1 - veiled)
        }
        return luminance(layer(pixel.0, veil.0), layer(pixel.1, veil.1), layer(pixel.2, veil.2))
    }

    private static func fade(top: Color, base: Color, ridge: Bool) -> GoopArtworkFade {
        GoopArtworkFade(top: top, base: base, topOpacity: ridge ? 0.90 : 0.94,
                        topHold: ridge ? 48 : 72, topEnd: ridge ? 96 : 150, bottomFade: 0.15)
    }

    private static func night(seed: UInt64) -> NightRidgeNight {
        var random = GoopBackgroundSeed(state: seed)
        let duration: TimeInterval = 8 * 3600
        let step = duration / 24
        let heights: [CGFloat] = [0, 0.42, 0.6, 1.0, 1.0]
        let stages = (0..<24).map { index in
            NightRidgeNight.Stage(start: Double(index) * step, end: Double(index + 1) * step,
                                  height: heights[Int(random.next() % UInt64(heights.count))])
        }
        return NightRidgeNight(duration: duration, stages: stages)
    }

    @MainActor
    private static func host<V: View>(_ view: V) -> (UIWindow, UIHostingController<V>) {
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(origin: .zero, size: screenSize))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        return (window, host)
    }

    @MainActor
    private static func snapshot<V: View>(_ view: V) throws -> Data {
        let (window, host) = host(view.frame(width: screenSize.width, height: screenSize.height))
        defer { window.isHidden = true }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(bounds: host.view.bounds, format: format).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        return try XCTUnwrap(image.pngData())
    }

    private static func differingPixels(_ a: Data, _ b: Data) throws -> [(Int, Int)] {
        let left = try XCTUnwrap(UIImage(data: a)?.cgImage), right = try XCTUnwrap(UIImage(data: b)?.cgImage)
        XCTAssertEqual(left.width, right.width)
        XCTAssertEqual(left.height, right.height)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        func bytes(_ image: CGImage) -> [UInt8] {
            var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
            let context = CGContext(data: &data, width: image.width, height: image.height, bitsPerComponent: 8,
                                    bytesPerRow: image.width * 4, space: space,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return data
        }
        let l = bytes(left), r = bytes(right)
        var out: [(Int, Int)] = []
        for index in stride(from: 0, to: min(l.count, r.count), by: 4)
        where l[index] != r[index] || l[index + 1] != r[index + 1] || l[index + 2] != r[index + 2] {
            out.append(((index / 4) % left.width, (index / 4) / left.width))
        }
        return out
    }

    private static func scrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView { return scroll }
        for sub in view.subviews { if let found = scrollView(in: sub) { return found } }
        return nil
    }

    private func rgbaBytes(of image: CGImage) throws -> [UInt8] {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try XCTUnwrap(CGContext(data: &data, width: image.width, height: image.height, bitsPerComponent: 8,
                                              bytesPerRow: image.width * 4, space: space,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return data
    }

    fileprivate static func sRGB(_ color: Color) -> (Double, Double, Double) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let converted = color.cgColor?.converted(to: space, intent: .defaultIntent, options: nil),
              let c = converted.components, c.count >= 3 else { return (0, 0, 0) }
        return (Double(c[0]), Double(c[1]), Double(c[2]))
    }

    fileprivate static func luminance(_ c: (Double, Double, Double)) -> Double { luminance(c.0, c.1, c.2) }

    private static func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
        func lin(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
    }
}
