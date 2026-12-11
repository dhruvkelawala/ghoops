import UIKit
import XCTest

final class GHealthUITests: XCTestCase {
    @MainActor func testFarEastReportingZone() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "far_east"]
        app.launchEnvironment["TZ"] = "Europe/London"
        app.launch()

        let date = app.buttons["date-label"]
        XCTAssertTrue(date.waitForExistence(timeout: 15))
        XCTAssertEqual(date.label, "Showing today")
        capture("far-east-home", app: app)
        app.buttons["date-prev"].tap()
        XCTAssertEqual(date.label, "Showing Monday 9 March")
        date.tap()

        app.buttons["sleep-link"].tap()
        let chart = app.descendants(matching: .any)["hypnogram"]
        reveal(chart, in: app)
        XCTAssertTrue((chart.value as? String)?.contains("Unstaged 14:29 to 15:41") == true)
        capture("far-east-sleep", app: app)
        for _ in 0..<3 { scrollPage(app, up: false) }
        app.buttons["back-button"].tap()

        let add = app.buttons["activity-open-add"]
        reveal(add, in: app)
        add.tap()
        let currentDay = app.buttons["add-day-2026-03-10"]
        XCTAssertTrue(currentDay.waitForExistence(timeout: 5))
        XCTAssertTrue(currentDay.isSelected)
        XCTAssertTrue(app.buttons["add-day-2026-03-09"].exists)
        XCTAssertFalse(app.buttons["add-day-2026-03-11"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["add-chart"].waitForExistence(timeout: 5))
        capture("far-east-add-past", app: app)
        reveal(app.staticTexts["add-end-date"], in: app)
        XCTAssertEqual(app.staticTexts["add-start-date"].label, "Tue 10 Mar")
        XCTAssertEqual(app.staticTexts["add-end-date"].label, "Wed 11 Mar")
        XCTAssertEqual(app.datePickers["add-start"].buttons["Time Picker"].value as? String, "23:40")
        XCTAssertEqual(app.datePickers["add-end"].buttons["Time Picker"].value as? String, "00:40")
        app.buttons["activity-add-close"].tap()

        app.buttons["tab-more"].tap()
        let zone = app.descendants(matching: .any)["host-timezone"].firstMatch
        XCTAssertTrue(zone.waitForExistence(timeout: 5))
        XCTAssertTrue(zone.label.contains("Asia/Singapore"))
        let caution = app.staticTexts["host-timezone-caution"]
        XCTAssertEqual(caution.label, "Google Health uses Etc/UTC. Run ghoops timezone set on Studio if you've moved.")
        capture("far-east-more", app: app)
    }

    @MainActor func testHomeBackgroundChoicePersistsBeforeFirstSync() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "before_sync"]
        app.launch()
        XCTAssertTrue(app.staticTexts["No data yet"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["tab-more"].exists)
        app.buttons["tab-more"].tap()
        let picker = app.descendants(matching: .any)["background-style"].firstMatch
        reveal(picker, in: app)
        XCTAssertEqual(picker.value as? String, "Night ridge")
        picker.tap()
        XCTAssertTrue(app.buttons["Classic"].waitForExistence(timeout: 5))
        app.buttons["Classic"].tap()
        XCTAssertEqual(picker.value as? String, "Classic")

        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 8))
        app.buttons["tab-more"].tap()
        reveal(picker, in: app)
        XCTAssertEqual(picker.value as? String, "Classic")
        picker.tap()
        app.buttons["Night ridge"].tap()
        XCTAssertEqual(picker.value as? String, "Night ridge")

        app.terminate()
        app.launchArguments = ["-GHealthFixture", "unpaired"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["pairing-screen"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["tab-more"].exists)
    }

    @MainActor func testHomeDialWellKeepsTheRedArcReadable() throws {
        let app = XCUIApplication()
        for (fixture, minimumRed, target) in [("background_low", 0.97, 4.5), ("background_stale_low", 0.7, 3)] {
            app.launchArguments = ["-GHealthFixture", fixture, "-GHealthBackground", "ridge"]
            app.launch()
            let recovery = app.buttons["recovery-link"]
            XCTAssertTrue(recovery.waitForExistence(timeout: 8))
            XCTAssertTrue(recovery.label.contains("low"))
            let dial = recovery.frame
            let screenshot = try XCTUnwrap(app.screenshot().image.cgImage)
            let scale = CGFloat(screenshot.width) / app.frame.width
            let points = (0..<Int(dial.height / 2)).map { offset in
                CGPoint(x: dial.midX + 22, y: dial.minY + CGFloat(offset))
            }
            let arc = try XCTUnwrap(points.first { point in
                let ink = try Self.pixel(screenshot, at: point, scale: scale)
                return ink.red > minimumRed && ink.red > 2 * ink.blue
            })
            let ink = try Self.pixel(screenshot, at: arc, scale: scale).luminance
            let inside = CGPoint(x: arc.x - 3, y: arc.y + 6)
            let well = try Self.pixel(screenshot, at: inside, scale: scale).luminance
            XCTAssertGreaterThanOrEqual((ink + 0.05) / (well + 0.05), target)
            app.terminate()
        }
    }

    @MainActor func testRecoveryGlowUsesTheMacBandAndGoesSlateWithoutIt() throws {
        let app = XCUIApplication()
        for fixture in ["fresh", "background_medium", "background_low", "calibrating", "stale"] {
            app.launchArguments = ["-GHealthFixture", fixture, "-GHealthBackground", "glow"]
            app.launch()
            let recovery = app.buttons["recovery-link"]
            XCTAssertTrue(recovery.waitForExistence(timeout: 8))
            let screenshot = try XCTUnwrap(app.screenshot().image.cgImage)
            let scale = CGFloat(screenshot.width) / app.frame.width
            let glow = try Self.pixel(screenshot, at: CGPoint(x: recovery.frame.midX - 63, y: recovery.frame.minY - 16), scale: scale)
            switch fixture {
            case "fresh":
                XCTAssertGreaterThan(glow.green, glow.red * 1.3)
            case "background_medium":
                XCTAssertGreaterThan(glow.green, glow.blue * 1.5)
                XCTAssertGreaterThan(glow.red, glow.green)
            case "background_low":
                XCTAssertGreaterThan(glow.red, glow.blue)
                XCTAssertGreaterThan(glow.blue, glow.green * 1.3)
            default:
                XCTAssertGreaterThan(glow.blue, glow.red)
            }
            app.terminate()
        }
    }

    @MainActor func testNightRidgeGoesGreyWithoutStagedMainSleep() throws {
        let app = XCUIApplication()
        for fixture in ["fresh", "no_sleep", "sleep_classic"] {
            app.launchArguments = ["-GHealthFixture", fixture, "-GHealthBackground", "ridge"]
            app.launch()
            let dial = app.buttons["recovery-link"]
            XCTAssertTrue(dial.waitForExistence(timeout: 8))
            let screenshot = try XCTUnwrap(app.screenshot().image.cgImage)
            let scale = CGFloat(screenshot.width) / app.frame.width
            let samples = try [0.25, 0.50, 0.65].map { fraction in
                let point = CGPoint(x: app.frame.width * fraction, y: dial.frame.minY - 56)
                return try Self.pixel(screenshot, at: point, scale: scale)
            }
            let matchingSky = samples.filter { sample in
                let blueOverGreen = sample.blue - sample.green
                return sample.blue > 0.12 && (fixture == "fresh" ? blueOverGreen > 0.16 : blueOverGreen < 0.15)
            }
            XCTAssertGreaterThanOrEqual(matchingSky.count, 2, fixture)
            app.terminate()
        }
    }

    @MainActor func testStrainContoursUseBlueWhenTheWeekHasStrain() throws {
        let app = XCUIApplication()
        var blues: [Double] = []
        for fixture in ["fresh", "background_no_strain"] {
            app.launchArguments = ["-GHealthFixture", fixture, "-GHealthBackground", "contour"]
            app.launch()
            XCTAssertTrue(app.buttons["strain-link"].waitForExistence(timeout: 8))
            let screenshot = try XCTUnwrap(app.screenshot().image.cgImage)
            let scale = CGFloat(screenshot.width) / app.frame.width
            let sideSamples = stride(from: 155, to: 752, by: 16).flatMap { y in
                [CGPoint(x: 6, y: CGFloat(y)), CGPoint(x: app.frame.width - 6, y: CGFloat(y))]
            }
            let skySamples = stride(from: 24, to: Int(app.frame.width) - 20, by: 16).map { x in
                CGPoint(x: CGFloat(x), y: 117)
            }
            let excess = try (sideSamples + skySamples).map { point -> Double in
                let color = try Self.pixel(screenshot, at: point, scale: scale)
                return color.blue - color.green
            }
            blues.append(try XCTUnwrap(excess.max()))
            app.terminate()
        }
        XCTAssertGreaterThan(blues[0], blues[1] + 0.02)
        XCTAssertLessThan(blues[1], 0.09)
    }

    @MainActor func testAuroraFollowsTheDateWithoutSleepData() throws {
        let app = XCUIApplication()
        var curtains: [[Double]] = []
        for fixture in ["fresh", "no_sleep"] {
            app.launchArguments = ["-GHealthFixture", fixture, "-GHealthBackground", "aurora"]
            app.launch()
            XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 8))
            let capture = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let scene = try? Self.auroraSamples(in: app) else { return false }
                return scene.contains { $0 > 0.07 }
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [capture], timeout: 8), .completed, fixture)
            curtains.append(try Self.auroraSamples(in: app))
            app.terminate()
        }
        XCTAssertEqual(curtains[0], curtains[1])
    }

    @MainActor private static func auroraSamples(in app: XCUIApplication) throws -> [Double] {
        let screenshot = try XCTUnwrap(app.screenshot().image.cgImage)
        let scale = CGFloat(screenshot.width) / app.frame.width
        return try stride(from: 390, to: 740, by: 8).flatMap { y in
            try [2.0, app.frame.width - 2].map { x in
                let ink = try pixel(screenshot, at: CGPoint(x: x, y: CGFloat(y)), scale: scale)
                return ink.green - ink.red
            }
        }
    }

    @MainActor func testCurrentsChangeWithOvernightHRVAndGoGreyWithoutIt() throws {
        let app = XCUIApplication()
        var scenes: [[Double]] = []
        for fixture in ["fresh", "background_changed_hrv", "background_no_hrv"] {
            app.launchArguments = ["-GHealthFixture", fixture, "-GHealthBackground", "currents"]
            app.launch()
            XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 8))
            let screenshot = try XCTUnwrap(app.screenshot().image.cgImage)
            let scale = CGFloat(screenshot.width) / app.frame.width
            let colors = try stride(from: 390, to: 740, by: 5).flatMap { y in
                try [3.0, 9.0, app.frame.width - 9, app.frame.width - 3].map { x in
                    let ink = try Self.pixel(screenshot, at: CGPoint(x: x, y: CGFloat(y)), scale: scale)
                    return ink.blue - ink.red
                }
            }
            scenes.append(colors)
            app.terminate()
        }
        let colorChanges = zip(scenes[0], scenes[1]).filter { abs($0 - $1) > 0.015 }
        XCTAssertGreaterThan(colorChanges.count, scenes[0].count / 5)
        let colouredPeak = max(scenes[0].max() ?? 0, scenes[1].max() ?? 0)
        XCTAssertGreaterThan(colouredPeak, (scenes[2].max() ?? 0) + 0.02)
    }

    @MainActor func testBreathePersistsAndUsesOnlyAMeasuredNightlyRate() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthBackground", "glow"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 8))
        app.buttons["tab-more"].tap()
        let picker = app.descendants(matching: .any)["background-motion"].firstMatch
        reveal(picker, in: app)
        XCTAssertEqual(picker.value as? String, "Still")
        picker.tap()
        app.buttons["Breathe"].tap()
        app.buttons["tab-home"].tap()
        XCTAssertGreaterThan(try Self.glowBrightnessSwing(in: app), 0.003)

        app.terminate()
        app.launchArguments = ["-GHealthFixture", "no_sleep", "-GHealthBackground", "glow"]
        app.launch()
        XCTAssertLessThan(try Self.glowBrightnessSwing(in: app), 0.001)
        app.buttons["tab-more"].tap()
        reveal(picker, in: app)
        XCTAssertEqual(picker.value as? String, "Breathe")
        picker.tap()
        app.buttons["Still"].tap()
        XCTAssertEqual(picker.value as? String, "Still")
    }

    @MainActor func testHomeArtCardsBlendReduceTransparencyAndMostlyInRange() throws {
        continueAfterFailure = false
        let app = XCUIApplication()

        // 1. Classic keeps neutral slate on monitor cards.
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthBackground", "classic"]
        app.launch()
        let classicMonitor = app.buttons["monitor-health-link"]
        XCTAssertTrue(classicMonitor.waitForExistence(timeout: 8))
        let classicShot = try XCTUnwrap(app.screenshot().image.cgImage)
        let classicScale = CGFloat(classicShot.width) / app.frame.width
        let classicSample = try Self.pixel(classicShot, at: CGPoint(x: classicMonitor.frame.maxX - 24, y: classicMonitor.frame.minY + 12), scale: classicScale)
        XCTAssertLessThan(abs(classicSample.blue - classicSample.red), 0.05)
        app.terminate()

        // 2. Night ridge blends cards with violet tint; Activities sheet and Health tab stay neutral slate.
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthBackground", "ridge"]
        app.launch()
        let ridgeMonitor = app.buttons["monitor-health-link"]
        XCTAssertTrue(ridgeMonitor.waitForExistence(timeout: 8))
        let ridgeReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let img = app.screenshot().image.cgImage,
                  let px = try? Self.pixel(img, at: CGPoint(x: ridgeMonitor.frame.maxX - 24, y: ridgeMonitor.frame.minY + 12),
                                           scale: CGFloat(img.width) / app.frame.width) else { return false }
            return px.blue - px.green > 0.05
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [ridgeReady], timeout: 8), .completed)
        let ridgeShot = try XCTUnwrap(app.screenshot().image.cgImage)
        let ridgeScale = CGFloat(ridgeShot.width) / app.frame.width
        let ridgeCard = try Self.pixel(ridgeShot, at: CGPoint(x: ridgeMonitor.frame.maxX - 24, y: ridgeMonitor.frame.minY + 12), scale: ridgeScale)
        let ridgeRim = try Self.pixel(ridgeShot, at: CGPoint(x: ridgeMonitor.frame.midX, y: ridgeMonitor.frame.minY + 0.5), scale: ridgeScale)
        XCTAssertGreaterThan(ridgeCard.blue, ridgeCard.green + 0.05)
        XCTAssertGreaterThan(ridgeRim.luminance, ridgeCard.luminance + 0.01)

        // The Health tab sits on Night ridge's echo, so its status card takes the violet veil too (background-spec.md §15).
        app.buttons["tab-health"].tap()
        let healthStatus = app.descendants(matching: .any)["health-status"]
        XCTAssertTrue(healthStatus.waitForExistence(timeout: 5))
        let healthShot = try XCTUnwrap(app.screenshot().image.cgImage)
        let healthScale = CGFloat(healthShot.width) / app.frame.width
        let healthCard = try Self.pixel(healthShot, at: CGPoint(x: healthStatus.frame.maxX - 16, y: healthStatus.frame.minY + 12), scale: healthScale)
        XCTAssertGreaterThan(healthCard.blue, healthCard.green + 0.02)
        app.terminate()

        // 3. Recovery glow card tint follows the Mac's Recovery band (high teal-green, medium amber, low rose, calibrating slate).
        for fixture in ["fresh", "background_medium", "background_low", "calibrating"] {
            app.launchArguments = ["-GHealthFixture", fixture, "-GHealthBackground", "glow"]
            app.launch()
            let monitor = app.buttons["monitor-health-link"]
            XCTAssertTrue(monitor.waitForExistence(timeout: 8))
            Thread.sleep(forTimeInterval: 0.6)
            let shot = try XCTUnwrap(app.screenshot().image.cgImage)
            let scale = CGFloat(shot.width) / app.frame.width
            let sample = try Self.pixel(shot, at: CGPoint(x: monitor.frame.maxX - 24, y: monitor.frame.minY + 12), scale: scale)
            switch fixture {
            case "fresh":
                XCTAssertGreaterThan(sample.green, sample.red + 0.02, fixture)
            case "background_medium":
                XCTAssertGreaterThan(sample.red, sample.blue + 0.04, fixture)
            case "background_low":
                XCTAssertGreaterThan(sample.red, sample.green + 0.04, fixture)
            default:
                XCTAssertLessThan(abs(sample.red - sample.blue), 0.05, fixture)
            }
            app.terminate()
        }

        // 4. Reduce Transparency draws opaque Option 2 tinted fill with no rim light.
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthBackground", "ridge", "-GHealthReduceTransparency"]
        app.launch()
        let rtMonitor = app.buttons["monitor-health-link"]
        XCTAssertTrue(rtMonitor.waitForExistence(timeout: 8))
        let rtShot = try XCTUnwrap(app.screenshot().image.cgImage)
        let rtScale = CGFloat(rtShot.width) / app.frame.width
        let rtCard = try Self.pixel(rtShot, at: CGPoint(x: rtMonitor.frame.maxX - 24, y: rtMonitor.frame.minY + 12), scale: rtScale)
        let rtRim = try Self.pixel(rtShot, at: CGPoint(x: rtMonitor.frame.midX, y: rtMonitor.frame.minY + 0.5), scale: rtScale)
        XCTAssertGreaterThan(rtCard.blue, rtCard.green + 0.05)
        XCTAssertLessThan(abs(rtRim.luminance - rtCard.luminance), 0.015)
        app.terminate()

        // 5. MOSTLY IN RANGE (C4) uses text2 (brighter than neutral) on both Classic and art.
        for bg in ["classic", "ridge"] {
            app.launchArguments = ["-GHealthFixture", "honest", "-GHealthBackground", bg]
            app.launch()
            let monitor = app.buttons["monitor-health-link"]
            XCTAssertTrue(monitor.waitForExistence(timeout: 8))
            XCTAssertTrue(monitor.label.contains("mostly in range"))
            let shot = try XCTUnwrap(app.screenshot().image.cgImage)
            let scale = CGFloat(shot.width) / app.frame.width
            // Sample the MOSTLY IN RANGE label band (x: minX+54..maxX-16, y: minY+48..minY+60) for peak glyph luminance.
            var peak = 0.0
            for y in stride(from: monitor.frame.minY + 46, through: monitor.frame.minY + 62, by: 1) {
                for x in stride(from: monitor.frame.minX + 52, through: monitor.frame.maxX - 16, by: 1) {
                    let px = try Self.pixel(shot, at: CGPoint(x: x, y: y), scale: scale)
                    if px.luminance > peak { peak = px.luminance }
                }
            }
            // text2 (#A4A8AB) luminance is ~0.39; neutral (#848586) is ~0.23.
            XCTAssertGreaterThan(peak, 0.32, "MOSTLY IN RANGE on \(bg) should render in text2, got peak lum \(peak)")
            app.terminate()
        }
    }

    /// Breathe must read on a phone: the brightest art loses a clear share of its light at the exhale, and the card
    /// grounds dim with it, so a card looks the same against the art beside it at the inhale and the exhale.
    @MainActor func testBreatheIsVisibleAndCardsBreatheWithTheArt() throws {
        continueAfterFailure = false
        var report: [String] = []
        for style in ["ridge", "glow", "aurora", "currents", "contour"] {
            let app = XCUIApplication()
            app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthBackground", style,
                                   "-goop.background.motion", "breathe"]
            app.launch()
            let monitor = app.buttons["monitor-health-link"]
            XCTAssertTrue(monitor.waitForExistence(timeout: 8))
            Thread.sleep(forTimeInterval: 2.5)
            let card = monitor.frame
            var frames: [(shot: XCUIScreenshot, lum: [Float], srgb: [Float])] = []
            for _ in 0..<18 {
                let shot = app.screenshot()
                let points = try Self.pointPixels(try XCTUnwrap(shot.image.cgImage), width: Int(app.frame.width),
                                                  height: Int(app.frame.height))
                frames.append((shot, points.luminance, points.encoded))
                Thread.sleep(forTimeInterval: 0.12)
            }
            let width = Int(app.frame.width)
            let means = frames.map { $0.lum.reduce(0, +) / Float($0.lum.count) }
            let peak = frames[means.firstIndex(of: means.max()!)!]
            let trough = frames[means.firstIndex(of: means.min()!)!]

            // Art that breathes loses at least a quarter of its light at the exhale; text, numbers, rims and the
            // dial hold still. Report how much of the screen that is, and the brightest 1% of it.
            let breathing = peak.lum.indices.filter { peak.lum[$0] > 0.002 && trough.lum[$0] < peak.lum[$0] * 0.75 }
            let share = Float(breathing.count) / Float(peak.lum.count)
            let brightest = breathing.sorted { peak.lum[$0] > peak.lum[$1] }.prefix(max(1, breathing.count / 100))
            let peakBright = brightest.map { peak.lum[$0] }.reduce(0, +) / Float(brightest.count)
            let troughBright = brightest.map { trough.lum[$0] }.reduce(0, +) / Float(brightest.count)

            // The step across the monitor card's left edge, 4 pt either side, over the middle of its height,
            // in encoded sRGB (close to how bright it looks). It must not grow at the exhale.
            func edge(_ frame: [Float], x: CGFloat) -> Float {
                let ys = Int(card.midY - 12)..<Int(card.midY + 12)
                return ys.map { frame[$0 * width + Int(x)] }.reduce(0, +) / Float(ys.count)
            }
            let inside = (peak: edge(peak.srgb, x: card.minX + 4), trough: edge(trough.srgb, x: card.minX + 4))
            let outside = (peak: edge(peak.srgb, x: card.minX - 4), trough: edge(trough.srgb, x: card.minX - 4))
            let stepAtPeak = (inside.peak - outside.peak) * 255
            let stepAtTrough = (inside.trough - outside.trough) * 255

            let line = String(format: "%@: %.0f%% of the screen breathes; its brightest 1%% %.4f → %.4f (swing %.4f, −%.0f%%); card ground %.1f → %.1f /255, art beside it %.1f → %.1f /255; edge step %+.1f /255 at peak, %+.1f /255 at trough",
                              style, 100 * share, peakBright, troughBright, peakBright - troughBright,
                              100 * (peakBright - troughBright) / peakBright,
                              inside.peak * 255, inside.trough * 255, outside.peak * 255, outside.trough * 255,
                              stepAtPeak, stepAtTrough)
            report.append(line)
            print("BREATHE " + line)
            for (name, frame) in [("peak", peak), ("trough", trough)] {
                let attachment = XCTAttachment(screenshot: frame.shot)
                attachment.name = "breathe-\(style)-\(name).png"
                attachment.lifetime = .keepAlways
                add(attachment)
            }

            XCTAssertGreaterThan(share, 0.05, "\(style): the breath must reach a visible share of the art")
            XCTAssertGreaterThan(peakBright - troughBright, 0.01, "\(style): the brightest art must visibly fade")
            XCTAssertLessThan(inside.trough, inside.peak - 2 / 255, "\(style): the card ground must breathe with the art")
            XCTAssertLessThanOrEqual(abs(stepAtTrough), abs(stepAtPeak) + 1.5,
                                     "\(style): no step may open at a card's edge at the exhale")
            app.terminate()
        }
        let attachment = XCTAttachment(string: report.joined(separator: "\n"))
        attachment.name = "breathe-swing.txt"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Per point (the screenshot drawn at 1x), row by row: relative luminance, and the mean encoded sRGB value.
    private static func pointPixels(_ image: CGImage, width: Int, height: Int) throws -> (luminance: [Float], encoded: [Float]) {
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        try rgba.withUnsafeMutableBytes { buffer in
            let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
            let context = try XCTUnwrap(CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                                  bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        let linear = (0..<256).map { value -> Float in
            let c = Float(value) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let count = width * height
        let luminance = (0..<count).map { index in
            0.2126 * linear[Int(rgba[index * 4])] + 0.7152 * linear[Int(rgba[index * 4 + 1])] + 0.0722 * linear[Int(rgba[index * 4 + 2])]
        }
        let encoded = (0..<count).map { index in
            (Float(rgba[index * 4]) + Float(rgba[index * 4 + 1]) + Float(rgba[index * 4 + 2])) / 765
        }
        return (luminance, encoded)
    }

    @MainActor private static func glowBrightnessSwing(in app: XCUIApplication) throws -> Double {
        let dial = app.buttons["recovery-link"]
        XCTAssertTrue(dial.waitForExistence(timeout: 8))
        let point = CGPoint(x: dial.frame.midX - 63, y: dial.frame.minY - 16)
        let width = app.frame.width
        var brightness: [Double] = []
        for _ in 0..<8 {
            let screenshot = try XCTUnwrap(app.screenshot().image.cgImage)
            brightness.append(try pixel(screenshot, at: point, scale: CGFloat(screenshot.width) / width).luminance)
            Thread.sleep(forTimeInterval: 0.55)
        }
        return (brightness.max() ?? 0) - (brightness.min() ?? 0)
    }

    private static func pixel(_ image: CGImage, at point: CGPoint, scale: CGFloat) throws -> (red: Double, green: Double, blue: Double, luminance: Double) {
        let crop = CGRect(x: Int(point.x * scale), y: Int(point.y * scale), width: 1, height: 1)
        let pixel = try XCTUnwrap(image.cropping(to: crop))
        var rgba = [UInt8](repeating: 0, count: 4)
        try rgba.withUnsafeMutableBytes { buffer in
            let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
            let context = try XCTUnwrap(CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                                                  bytesPerRow: 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        let rgb = rgba.prefix(3).map { Double($0) / 255 }
        let linear = rgb.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return (rgb[0], rgb[1], rgb[2], 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2])
    }

    @MainActor func testSleepEditFlow() {
        continueAfterFailure = false
        let app = sleepApp("detail")
        let open = app.buttons["sleep-edit-open"]
        reveal(open, in: app)
        XCTAssertTrue(open.isHittable)
        capture("sleep-edit-sleep", app: app)
        open.tap()
        XCTAssertTrue(app.buttons["sleep-edit-save"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["sleep-edit-save"].isEnabled)
        XCTAssertEqual(app.staticTexts["sleep-edit-value-asleep"].label, "6:55")
        let chart = app.descendants(matching: .any)["sleep-edit-chart"]
        let handle = app.descendants(matching: .any)["sleep-edit-handle-end"]
        let from = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 72.25 / 797 * (chart.frame.width - 60), dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.1)
        XCTAssertEqual(handle.label, "Wake, 07:41")
        XCTAssertEqual(app.staticTexts["sleep-edit-value-asleep"].label, "8:07")
        XCTAssertTrue(app.descendants(matching: .any)["sleep-edit-start-date"].exists)
        capture("sleep-edit-edit", app: app)
        app.buttons["sleep-edit-save"].tap()
        XCTAssertTrue(app.buttons["sleep-edit-save"].waitForNonExistence(timeout: 8))
        let footnote = app.descendants(matching: .any)["sleep-edited-footnote"]
        reveal(footnote, in: app)
        XCTAssertTrue(footnote.waitForExistence(timeout: 8))
        XCTAssertEqual(footnote.label, "Edited in ghoops. Google Health has 23:12 to 06:29.")
        XCTAssertTrue(app.staticTexts["8:29"].exists)
        capture("sleep-edit-edited", app: app)
        app.terminate()

        // A shortening that waits, then settles: the Mac's values replace the projection (oss-data-audit row 3).
        let settle = sleepApp("reconnect", wake: "05:59")
        XCTAssertTrue(settle.descendants(matching: .any)["change-waiting-banner"].waitForExistence(timeout: 8))
        XCTAssertEqual(settle.staticTexts["insight-text"].label, "Your Sleep Performance will update once Studio has the change to your sleep. You slept 6:31.")
        XCTAssertFalse(settle.buttons["contributor-sleep_performance"].label.contains("93"))
        capture("sleep-edit-short-before-retry", app: settle)
        XCUIDevice.shared.press(.home)
        settle.activate()
        XCTAssertTrue(settle.descendants(matching: .any)["change-waiting-banner"].waitForNonExistence(timeout: 8))
        let settled = settle.staticTexts["insight-text"]
        XCTAssertTrue(settled.waitForLabel(prefix: "Your Sleep Performance is optimal. You got 6:31 of the 7:24 you needed.", timeout: 8), settled.label)
        XCTAssertTrue(settle.buttons["contributor-sleep_performance"].label.contains("88"))
        capture("sleep-edit-short-settled", app: settle)
        settle.buttons["back-button"].tap()
        let settledTile = settle.buttons["tile-sleep_performance"]
        reveal(settledTile, in: settle)
        XCTAssertTrue(settledTile.label.contains("91"))
        XCTAssertTrue(settle.buttons["tile-hours"].label.contains("6:31"))
        capture("sleep-edit-short-settled-home", app: settle)
        settle.terminate()
    }

    @MainActor func testSleepEditRestore() {
        continueAfterFailure = false
        let app = sleepApp(nil, set: "sleep_edit")
        reveal(app.buttons["sleep-edit-open"], in: app)
        XCTAssertTrue(app.descendants(matching: .any)["sleep-edited-footnote"].exists)
        app.buttons["sleep-edit-open"].tap()
        let restore = app.buttons["sleep-edit-restore"]
        reveal(restore, in: app)
        restore.tap()
        XCTAssertTrue(app.alerts["Restore Google's times?"].waitForExistence(timeout: 5))
        app.alerts.buttons["Restore"].tap()
        XCTAssertTrue(app.buttons["sleep-edit-save"].waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["sleep-edit-open"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.descendants(matching: .any)["sleep-edited-footnote"].exists)
        XCTAssertTrue(app.staticTexts["7:17"].exists)
        capture("sleep-edit-restored", app: app)
        app.terminate()
    }

    @MainActor func testSleepEditLimits() {
        continueAfterFailure = false
        for key in ["old", "no_stages"] {
            let app = sleepApp(key)
            let note = app.descendants(matching: .any)[key == "old" ? "sleep-edit-horizon" : "sleep-edit-no-stages"]
            reveal(note, in: app)
            XCTAssertTrue(note.exists)
            XCTAssertFalse(app.buttons["sleep-edit-open"].exists)
            XCTAssertEqual(note.label, key == "old" ? "Only nights from the last 30 days can be edited." : "This night has no sleep stages from your band, so ghoops can't edit it.")
            capture("sleep-edit-\(key)", app: app)
            app.terminate()
        }
    }

    @MainActor func testSleepEditWaitingAndRollback() {
        continueAfterFailure = false
        for key in ["waiting", "rollback"] {
            let app = sleepApp(key)
            let banner = app.descendants(matching: .any)[key == "waiting" ? "change-waiting-banner" : "change-rollback-banner"]
            XCTAssertTrue(banner.waitForExistence(timeout: 8))
            if key == "rollback" { XCTAssertTrue(app.staticTexts["NOT SAVED"].exists) }
            capture(key == "rollback" ? "sleep-edit-error" : "sleep-edit-waiting", app: app)
            app.buttons["back-button"].tap()
            let row = app.buttons["sleep-activity-link"]
            reveal(row, in: app)
            if key == "waiting" { XCTAssertTrue(row.label.contains("waiting for Studio")) }
            else { XCTAssertTrue(app.descendants(matching: .any)["change-rollback-banner-0"].exists) }
            app.terminate()
        }

        // A three-hour shortening shows its hours at once and never the old verdict; a refusal restores Google's night (oss-data-audit row 3).
        for key in ["waiting", "rollback"] {
            let app = sleepApp(key, wake: "03:29")
            let banner = app.descendants(matching: .any)[key == "waiting" ? "change-waiting-banner" : "change-rollback-banner"]
            XCTAssertTrue(banner.waitForExistence(timeout: 8))
            let insight = app.staticTexts["insight-text"]
            let performance = app.buttons["contributor-sleep_performance"]
            var hours = "6:55"
            if key == "waiting" {
                let prefix = "Your Sleep Performance will update once Studio has the change to your sleep. You slept "
                XCTAssertTrue(insight.label.hasPrefix(prefix), insight.label)
                hours = String(insight.label.dropFirst(prefix.count).dropLast())
                XCTAssertNotEqual(hours, "6:55")
                XCTAssertTrue(performance.waitForLabel(containing: "updating", timeout: 5))
                XCTAssertFalse(performance.label.contains("93"))
            } else {
                XCTAssertTrue(insight.label.hasPrefix("Your Sleep Performance is optimal. You got 6:55 of the 7:24 you needed."), insight.label)
                XCTAssertTrue(performance.label.contains("93"))
            }
            capture("sleep-edit-short-\(key)", app: app)
            app.buttons["info-button"].tap()
            let scale = app.descendants(matching: .any)["scale-hours"]
            reveal(scale, in: app)
            XCTAssertTrue(scale.label.hasPrefix(key == "rollback" ? "Hours vs. needed, 93%." : "Hours vs. needed, no value."), scale.label)
            XCTAssertEqual(scale.label.contains("Today:"), key == "rollback")
            capture("sleep-edit-short-\(key)-info", app: app)
            app.buttons["sheet-close"].tap()
            reveal(insight, in: app)
            capture("sleep-edit-short-\(key)-insight", app: app)
            for _ in 0..<3 { scrollPage(app, up: false) }
            app.buttons["back-button"].tap()
            let tile = app.buttons["tile-sleep_performance"]
            reveal(tile, in: app)
            XCTAssertEqual(tile.label.contains("94"), key == "rollback")
            if key == "waiting" { XCTAssertTrue(tile.waitForLabel(containing: "updating", timeout: 5)) }
            XCTAssertTrue(app.buttons["tile-hours"].label.contains(hours))
            capture("sleep-edit-short-\(key)-home", app: app)
            app.terminate()
        }
    }

    @MainActor func testSleepEditUpdating() {
        continueAfterFailure = false
        let app = sleepApp("saving")
        XCTAssertTrue(app.staticTexts["UPDATING"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["contributor-sleep_performance"].label.contains("updating"))
        XCTAssertTrue(app.buttons["contributor-consistency"].label.contains("updating"))
        XCTAssertTrue(app.buttons["contributor-efficiency"].label.contains("96"))
        XCTAssertFalse(app.buttons["contributor-efficiency"].label.contains("updating"))
        XCTAssertTrue(app.staticTexts["—"].firstMatch.exists)
        XCTAssertEqual(app.staticTexts["insight-text"].label, "Your Sleep Performance will update once Studio has the change to your sleep. You slept 8:07.")
        capture("sleep-edit-saving", app: app)
        app.buttons["back-button"].tap()
        let tile = app.buttons["tile-sleep_performance"]
        reveal(tile, in: app)
        XCTAssertEqual(tile.label, "Sleep Performance, updating")
        XCTAssertTrue(app.buttons["tile-hours"].label.contains("8:07"))
        app.terminate()
    }

    @MainActor private func sleepApp(_ key: String?, set: String = "fresh", large: Bool = false, wake: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", set]
        if let key { app.launchArguments += ["-GHealthSleepEditFixture", key] }
        if let wake { app.launchArguments += ["-GHealthSleepEditWake", wake] }
        if large { app.launchArguments += ["-GHealthAccessibility5"] }
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 15))
        return app
    }

    @MainActor func testSleepClassicAndUnknownStages() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "sleep_classic"]
        app.launch()
        XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
        app.buttons["sleep-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 5))
        // Classic sleep keeps its duration and draws no stage it never had (oss-data-audit row 4).
        let classic = app.descendants(matching: .any)["hypnogram"]
        reveal(classic, in: app)
        XCTAssertEqual(classic.label, "Classic sleep: no sleep stages for this night")
        XCTAssertTrue(app.staticTexts["7:17"].exists)
        capture("sleep-classic-card", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "sleep_unknown_stage"]
        app.launch()
        XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
        app.buttons["sleep-link"].tap()
        let chart = app.descendants(matching: .any)["hypnogram"]
        reveal(chart, in: app)
        XCTAssertEqual(chart.value as? String, "Unknown stage 00:46 to 01:04, 18 minutes")
        XCTAssertTrue(app.buttons["stage-rem"].exists)
        capture("sleep-unknown-stage-card", app: app)
        app.terminate()
    }

    @MainActor func testSleepUnstaged() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "sleep_unstaged"]
        app.launch()
        XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
        app.buttons["sleep-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 5))
        capture("sleep-unstaged-top", app: app)
        let row = app.buttons["stage-unstaged"]
        reveal(row, in: app)
        XCTAssertEqual(row.label, "Unstaged, 15 percent, 1 hour 12 minutes")
        let chart = app.descendants(matching: .any)["hypnogram"]
        XCTAssertEqual(chart.value as? String, "Unstaged 06:29 to 07:41, 72 minutes; Fitbit resting heart rate, 56 beats per minute")
        capture("sleep-unstaged-card", app: app)
        row.tap()
        XCTAssertTrue(row.isSelected)
        capture("sleep-unstaged-selected", app: app)
        for _ in 0..<3 { scrollPage(app, up: false) }
        app.buttons["info-button"].tap()
        let note = app.staticTexts["Includes 1:12 without stages"]
        reveal(note, in: app)
        XCTAssertTrue(note.exists)
        capture("sleep-unstaged-info", app: app)
        let rule = app.staticTexts["Time with no sleep stages at the start or end of a night counts as sleep. It shows as unstaged."]
        reveal(rule, in: app)
        XCTAssertTrue(rule.exists)
        capture("sleep-unstaged-rule", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
        app.buttons["sleep-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 5))
        capture("sleep-fresh-top", app: app)
        reveal(app.buttons["stage-rem"], in: app)
        XCTAssertFalse(app.buttons["stage-unstaged"].exists)
        capture("sleep-fresh-card", app: app)
        app.terminate()
    }

    @MainActor func testGoopTour() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.buttons["recovery-link"].label, "Recovery, 73 percent, high")
        XCTAssertTrue(app.buttons["monitor-health-link"].label.contains("outside range"))
        XCTAssertTrue(app.buttons["sleep-activity-link"].exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "workout-link-")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts["My Day"].exists)
        XCTAssertTrue(app.staticTexts["My Dashboard"].exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "CUSTOMIZE")).firstMatch.exists)
        capture("fresh-home", app: app)
        scrollPage(app, up: true)
        capture("fresh-home-2", app: app)
        scrollPage(app, up: true)
        capture("fresh-home-3", app: app)
        let tiles = ["hrv", "sleep_performance", "hours", "non_rem_hr", "steps"].map { app.buttons["tile-\($0)"] }
        XCTAssertTrue(tiles.allSatisfy { $0.exists })
        XCTAssertEqual(tiles.map { $0.frame.minY }, tiles.map { $0.frame.minY }.sorted())
        scrollPage(app, up: false)
        scrollPage(app, up: false)
        app.buttons["recovery-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["recovery-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["contributor-hrv"].exists)
        capture("fresh-recovery", app: app)
        app.buttons["contributor-hrv"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["trend-view-screen"].waitForExistence(timeout: 5))
        app.buttons["back-button"].tap()
        XCTAssertTrue(app.buttons["insight-action"].exists)
        XCTAssertTrue(app.staticTexts["BREAK DOWN MY RECOVERY"].exists)
        scrollPage(app, up: true)
        XCTAssertTrue(app.buttons["weekly-trend-recovery"].exists)
        capture("fresh-recovery-2", app: app)
        app.buttons["insight-action"].tap()
        XCTAssertTrue(app.staticTexts["RECOVERY"].exists)
        capture("fresh-recovery-sheet", app: app)
        app.buttons["sheet-close"].tap()
        XCTAssertFalse(app.buttons["sheet-close"].exists)
        scrollPage(app, up: false)
        scrollPage(app, up: false)
        app.buttons["back-button"].tap()
        app.buttons["strain-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["strain-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Strain, 12.8 of 21, moderate, so far")).firstMatch.exists)
        XCTAssertTrue(app.buttons["contributor-zones_1_3"].exists)
        XCTAssertTrue(app.buttons["contributor-strength"].exists)
        XCTAssertTrue(app.buttons["contributor-steps"].label.contains("since midnight"))
        XCTAssertTrue(app.staticTexts["SO FAR"].exists)
        XCTAssertTrue(app.staticTexts["EXPLORE MY STRAIN"].exists)
        capture("fresh-strain", app: app)
        scrollPage(app, up: true)
        capture("fresh-strain-2", app: app)
        XCTAssertTrue(app.buttons["weekly-trend-strain"].exists)
        app.buttons["insight-action"].tap()
        capture("fresh-strain-sheet", app: app)
        app.buttons["sheet-close"].tap()
        scrollPage(app, up: false)
        scrollPage(app, up: false)
        app.buttons["back-button"].tap()
        app.buttons["sleep-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["DIVE INTO MY SLEEP"].exists)
        capture("fresh-sleep", app: app)
        scrollPage(app, up: true)
        XCTAssertTrue(app.descendants(matching: .any)["hypnogram"].exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Typical range")).firstMatch.exists)
        capture("fresh-sleep-2", app: app)
        scrollPage(app, up: true)
        capture("fresh-sleep-3", app: app)
        XCTAssertTrue(app.staticTexts["RESTORATIVE SLEEP"].exists)
        app.buttons["stage-deep"].tap()
        XCTAssertTrue(app.buttons["stage-deep"].isSelected)
        scrollPage(app, up: false)
        capture("fresh-sleep-stage-selected", app: app)
        scrollPage(app, up: true)
        scrollPage(app, up: true)
        XCTAssertTrue(app.staticTexts["HOURS VS. NEEDED"].exists)
        capture("fresh-sleep-4", app: app)
        for _ in 0..<4 { scrollPage(app, up: false) }
        app.buttons["info-button"].tap()
        capture("fresh-sleep-sheet", app: app)
        app.buttons["sheet-close"].tap()
        app.buttons["back-button"].tap()
        let workout = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "workout-link-")).firstMatch
        reveal(workout, in: app)
        workout.tap()
        XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["ACTIVITY STRAIN"].exists)
        XCTAssertTrue(app.staticTexts["AVERAGE HR"].exists)
        capture("fresh-workout", app: app)
        scrollPage(app, up: true)
        capture("fresh-workout-2", app: app)
        XCTAssertTrue(app.staticTexts["ZONE 5"].exists)
        XCTAssertTrue(app.staticTexts["ZONE 0"].exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "heart rate reserve")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts["Wrist heart rate can read low in boxing and weightlifting, so Strain and zones may be low."].exists)
        scrollPage(app, up: false)
        scrollPage(app, up: false)
        app.buttons["back-button"].tap()
        scrollPage(app, up: true)
        app.buttons["tile-hrv"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["trend-view-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["metric-picker"].label.contains("Heart Rate Variability"))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Typical range")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["range-next"].isEnabled)
        capture("fresh-trend-hrv-w", app: app)
        app.buttons["range-M"].tap()
        Thread.sleep(forTimeInterval: 1)
        capture("fresh-trend-hrv-m", app: app)
        app.buttons["range-6M"].tap()
        XCTAssertTrue(app.staticTexts["Needs a connection to Studio"].waitForExistence(timeout: 5))
        capture("fresh-trend-6m-offline", app: app)
        app.buttons["back-button"].tap()
        app.buttons["tab-trends"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["trends-screen"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["back-button"].exists)
        capture("fresh-trends-tab", app: app)
        app.buttons["tab-health"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["health-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["HEALTH MONITOR"].exists)
        XCTAssertTrue(app.staticTexts["Vitals"].exists)
        XCTAssertTrue(app.buttons["vital-respiratory_rate"].label.contains("above typical range"))
        capture("fresh-health", app: app)
        scrollPage(app, up: true)
        capture("fresh-health-2", app: app)
        app.buttons["view-trends"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["trend-view-screen"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["metric-picker"].label, "Heart Rate Variability")
        app.buttons["metric-picker"].tap()
        XCTAssertTrue(app.buttons["metric-non_rem_hr"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["metric-hrv"].isSelected)
        capture("fresh-metric-sheet", app: app)
        app.buttons["metric-non_rem_hr"].tap()
        XCTAssertTrue(app.buttons["metric-non_rem_hr"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["metric-picker"].label, "Non-REM Heart Rate")
        app.buttons["back-button"].tap()
        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["more-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["HOST"].exists)
        XCTAssertEqual(app.descendants(matching: .any)["host-name"].label, "Name, Studio")
        XCTAssertTrue(app.staticTexts["Studio"].exists)
        XCTAssertTrue(app.buttons["UNPAIR"].exists)
        app.buttons["test-connection"].tap()
        XCTAssertEqual(app.staticTexts["connection-result"].label, "200 · 0 ms")
        capture("fresh-more", app: app)
        scrollPage(app, up: true)
        capture("fresh-more-2", app: app)
        scrollPage(app, up: true)
        capture("fresh-more-3", app: app)
        scrollPage(app, up: true)
        capture("fresh-more-4", app: app)
        XCTAssertTrue(app.buttons["fixture-mode"].isHittable)
        app.buttons["tab-home"].tap()
        scrollPage(app, up: false)
        scrollPage(app, up: false)
        app.buttons["activities-expand"].tap()
        XCTAssertTrue(app.buttons["sheet-close"].waitForExistence(timeout: 5))
        capture("fresh-activities-sheet", app: app)
        app.descendants(matching: .any)["activities-sheet"].buttons["sleep-activity-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["sheet-close"].exists)
        app.terminate()
        app.launchArguments = ["-GHealthFixture", "unpaired"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["pairing-screen"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["tab-home"].exists)
        capture("unpaired-pairing", app: app)
        app.terminate()
    }
    @MainActor func testNavigationShell() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 15))
        for (tab, screen) in [("health", "health"), ("trends", "trends"), ("more", "more"), ("home", "today")] {
            app.buttons["tab-\(tab)"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["\(screen)-screen"].waitForExistence(timeout: 5))
        }
        app.buttons["recovery-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["recovery-screen"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["tab-home"].exists)
        app.buttons["back-button"].tap()
        XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 5))
        app.buttons["recovery-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["recovery-screen"].waitForExistence(timeout: 5))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)).press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)))
        XCTAssertTrue(app.buttons["tab-home"].waitForExistence(timeout: 5))
        app.buttons["date-prev"].tap()
        XCTAssertTrue(app.staticTexts["Needs a connection to Studio"].waitForExistence(timeout: 5))
        app.buttons["BACK TO TODAY"].tap()
        XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["date-label"].label.contains("today"))
        app.terminate()
    }
    @MainActor func testStatesTour() {
        continueAfterFailure = false
        for set in ["stale", "no_sleep", "calibrating", "new_user", "offline", "unpaired", "fresh"] {
            let app = XCUIApplication()
            app.launchArguments = ["-GHealthFixture", set]
            app.launch()
            let screen = set == "unpaired" ? "pairing" : "today"
            XCTAssertTrue(app.descendants(matching: .any)["\(screen)-screen"].waitForExistence(timeout: 15))
            if set == "unpaired" {
                XCTAssertFalse(app.buttons["tab-home"].exists)
                capture("unpaired-pairing", app: app)
                app.terminate()
                continue
            }
            if set == "fresh" {
                app.buttons["date-prev"].tap()
                XCTAssertTrue(app.staticTexts["Needs a connection to Studio"].waitForExistence(timeout: 5))
                capture("fresh-past-day", app: app)
                app.buttons["tab-health"].tap()
                XCTAssertTrue(app.staticTexts["Needs a connection to Studio"].waitForExistence(timeout: 5))
                capture("fresh-past-day-health", app: app)
                app.buttons["BACK TO TODAY"].tap()
                XCTAssertTrue(app.buttons["vital-hrv_rmssd"].waitForExistence(timeout: 5))
                app.buttons["tab-home"].tap()
                XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 5))
                app.terminate()
                continue
            }
            switch set {
            case "stale":
                XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Studio last collected data")).firstMatch.exists)
                XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Updated ")).firstMatch.exists)
            case "no_sleep":
                XCTAssertEqual(app.buttons["recovery-link"].label, "Recovery, no data")
                XCTAssertTrue(app.staticTexts["Waiting for last night's sleep"].firstMatch.exists)
                XCTAssertFalse(app.buttons["sleep-activity-link"].exists)
            case "calibrating":
                XCTAssertTrue(app.staticTexts["Calibrating"].exists)
                XCTAssertEqual(app.buttons["recovery-link"].label, "Recovery, 80 percent, high, calibrating")
            case "new_user": XCTAssertTrue(app.staticTexts["Calibrating: 3 of 7 nights"].exists)
            case "offline": XCTAssertTrue(app.staticTexts["Offline. Showing your saved data."].exists)
            default: break
            }
            capture("\(set)-home", app: app)
            for detail in ["recovery", "strain", "sleep", "workout"] {
                let button = detail == "workout" ? app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "workout-link-")).firstMatch : app.buttons["\(detail)-link"]
                if detail == "workout" && set == "no_sleep" { continue }
                reveal(button, in: app)
                button.tap()
                XCTAssertTrue(app.descendants(matching: .any)["\(detail)-screen"].waitForExistence(timeout: 5))
                if detail == "recovery" && ["no_sleep", "calibrating"].contains(set) { capture("\(set)-recovery", app: app) }
                if (set == "stale" && ["recovery", "sleep"].contains(detail)) || (set == "offline" && ["strain", "workout"].contains(detail)) {
                    capture("\(set)-\(detail)", app: app)
                }
                if detail == "recovery" && set == "calibrating" {
                    scrollPage(app, up: true)
                    XCTAssertTrue(app.staticTexts["CALIBRATING"].firstMatch.exists)
                    capture("calibrating-recovery-2", app: app)
                    scrollPage(app, up: false)
                }
                if detail == "sleep" && set == "no_sleep" {
                    XCTAssertTrue(app.staticTexts["Waiting for last night's sleep"].firstMatch.exists)
                    XCTAssertEqual(app.buttons["contributor-consistency"].label, "Sleep Consistency, —")
                    XCTAssertEqual(app.buttons["contributor-sleep_performance"].label, "HOURS VS. NEEDED, —")
                    XCTAssertEqual(app.buttons["contributor-efficiency"].label, "Sleep Efficiency, —")
                    capture("no_sleep-sleep", app: app)
                    scrollPage(app, up: true)
                    XCTAssertTrue(app.staticTexts["TONIGHT'S NEED SO FAR"].exists)
                    capture("no_sleep-sleep-2", app: app)
                    scrollPage(app, up: false)
                }
                if detail == "sleep" && set == "new_user" {
                    scrollPage(app, up: true)
                    capture("new_user-sleep-2", app: app)
                    scrollPage(app, up: false)
                }
                app.buttons["back-button"].tap()
                for _ in 0..<3 { scrollPage(app, up: false) }
            }
            app.buttons["tab-health"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["health-screen"].waitForExistence(timeout: 5))
            if set == "new_user" {
                XCTAssertTrue(app.staticTexts["Building baseline"].firstMatch.exists)
                capture("new_user-health", app: app)
            }
            if set == "stale" {
                let footer = app.staticTexts["ghoops shows estimates and your own ranges. It does not diagnose. Talk to a clinician about health concerns."]
                reveal(footer, in: app)
                XCTAssertLessThan(footer.frame.maxY, app.buttons["tab-home"].frame.minY)
                capture("stale-health-footer", app: app)
            }
            app.buttons["tab-more"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["more-screen"].waitForExistence(timeout: 5))
            if set == "offline" {
                app.buttons["test-connection"].tap()
                XCTAssertTrue(app.staticTexts["connection-result"].waitForExistence(timeout: 5))
                XCTAssertEqual(app.staticTexts["connection-result"].label, "Can't reach Studio over Tailscale. Is Tailscale on?")
            }
            app.buttons["tab-trends"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["trends-screen"].waitForExistence(timeout: 5))
            if set == "offline" {
                app.buttons["range-6M"].tap()
                XCTAssertTrue(app.staticTexts["Needs a connection to Studio"].waitForExistence(timeout: 5))
                capture("offline-trend-6m", app: app)
            }
            app.terminate()
        }
    }

    @MainActor func testMissingValueBlocks() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "missing_values"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 15))
        let dayHR = app.buttons["monitor-dayhr-link"]
        XCTAssertTrue(dayHR.waitForExistence(timeout: 5))
        XCTAssertTrue(dayHR.label.contains("average no data"))
        capture("missing-home-2", app: app)
        let kickboxing = app.buttons["workout-link-7000000000000000002"]
        reveal(kickboxing, in: app)
        XCTAssertEqual(kickboxing.label, "Kickboxing, strain no data, 12:00 to 13:00")
        XCTAssertEqual(app.buttons["workout-link-effort-2026-03-10T09:05:00Z"].label, "Detected effort, strain no data, 09:05 to 09:40")
        XCTAssertEqual(app.buttons["sleep-activity-link"].label, "Sleep, no data in bed, 23:12 to 06:29")
        capture("missing-home", app: app)
        kickboxing.tap()
        XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 5))
        capture("missing-workout", app: app)
        app.buttons["back-button"].tap()
        let strain = app.buttons["strain-link"]
        XCTAssertTrue(strain.waitForExistence(timeout: 5))
        for _ in 0..<6 where !strain.isHittable { scrollPage(app, up: false) }
        strain.tap()
        XCTAssertTrue(app.descendants(matching: .any)["strain-screen"].waitForExistence(timeout: 5))
        app.buttons["info-button"].tap()
        let coverage = app.descendants(matching: .any)["strain-window"]
        XCTAssertTrue(coverage.waitForExistence(timeout: 5))
        reveal(coverage, in: app)
        XCTAssertTrue(coverage.label.hasSuffix("heart rate recorded —"))
        capture("missing-strain-window", app: app)
        app.buttons["sheet-close"].tap()
        app.buttons["back-button"].tap()
        let sleep = app.buttons["sleep-link"]
        XCTAssertTrue(sleep.waitForExistence(timeout: 5))
        sleep.tap()
        XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 5))
        app.buttons["info-button"].tap()
        let night = app.descendants(matching: .any)["night-window"]
        XCTAssertTrue(night.waitForExistence(timeout: 5))
        reveal(night, in: app)
        XCTAssertTrue(night.label.hasSuffix("no data in bed"))
        capture("missing-night-window", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "engine_none", "-GHealthLiveFixture", "boxing_23m"]
        app.launch()
        XCTAssertTrue(app.buttons["activity-minimise"].waitForExistence(timeout: 15))
        app.buttons["activity-minimise"].tap()
        let live = app.buttons["activity-live-row"]
        XCTAssertTrue(live.waitForExistence(timeout: 5))
        reveal(live, in: app)
        XCTAssertTrue(live.label.hasSuffix(" bpm"))
        capture("missing-live-row", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthGallery", "fresh"]
        app.launch()
        XCTAssertTrue(app.scrollViews["component-gallery"].waitForExistence(timeout: 15))
        let heading = app.staticTexts["gallery-heading-Missing values"]
        for _ in 0..<40 where !heading.isHittable { scrollPage(app, up: true) }
        XCTAssertTrue(heading.isHittable)
        if heading.frame.minY >= app.frame.midY {
            scrollPage(app, up: true, distance: 0.25)
        }
        XCTAssertTrue(heading.isHittable)
        capture("missing-gallery", app: app)
        app.terminate()
    }

    @MainActor func testOldPairingLinkShowsBanner() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        let today = app.descendants(matching: .any)["today-screen"]
        XCTAssertTrue(today.waitForExistence(timeout: 15))
        let banner = app.descendants(matching: .any)["old-pairing-link"]
        XCTAssertFalse(banner.exists)

        app.terminate()
        app.open(URL(string: "ghealth://pair" + "?url=invalid&token=fixture")!)
        XCTAssertTrue(banner.waitForExistence(timeout: 15))
        XCTAssertTrue(today.exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        let message = "ghoops no longer opens pairing links. On Studio, run ghoops pair, then scan its code in More › PAIR AGAIN."
        XCTAssertTrue(banner.staticTexts.matching(NSPredicate(format: "label == %@", message)).firstMatch.exists)
        capture("old-link", app: app)
        banner.buttons.firstMatch.tap()
        XCTAssertFalse(banner.exists)
        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.staticTexts["Studio"].exists)
        app.terminate()
    }

    @MainActor func testSecurePairingFlow() {
        continueAfterFailure = false
        let app = securePairingApp("approve")
        XCTAssertTrue(app.buttons["pairing-scan"].waitForExistence(timeout: 15))
        capture("start", app: app)
        openPairingCheck(in: app, host: "mac-a.invalid")
        XCTAssertTrue(app.staticTexts["mac-a.invalid"].exists)
        XCTAssertTrue(app.staticTexts["8787"].exists)
        XCTAssertFalse(app.staticTexts["CONFIRM PAIRING"].exists)
        capture("confirm", app: app)
        app.buttons["pairing-confirm"].tap()
        let digits = app.staticTexts["pairing-verification-code"]
        XCTAssertTrue(digits.waitForExistence(timeout: 5))
        XCTAssertTrue(digits.label == "482 913")
        capturePairingRedacted("verify", app: app, hiding: digits)
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 20))
        XCTAssertTrue(digits.waitForNonExistence(timeout: 5))
        app.terminate()
    }

    @MainActor func testSecurePairingExpired() {
        continueAfterFailure = false
        let app = securePairingApp("expired")
        openPairingCheck(in: app, host: "mac-a.invalid")
        app.buttons["pairing-confirm"].tap()
        XCTAssertTrue(app.buttons["pairing-close"].waitForNonExistence(timeout: 8))
        let issue = app.descendants(matching: .any)["pairing-screen"].staticTexts["pairing-issue"]
        XCTAssertTrue(issue.waitForExistence(timeout: 8))
        XCTAssertEqual(issue.label, "This code has expired or was already used. Run ghoops pair on your host again.")
        XCTAssertFalse(app.staticTexts["pairing-verification-code"].exists)
        capturePairingRedacted("expired", app: app, hiding: app.textFields["pairing-code"])
        app.terminate()
    }

    @MainActor func testSecurePairingDeclined() {
        continueAfterFailure = false
        let app = securePairingApp("decline")
        openPairingCheck(in: app, host: "mac-a.invalid")
        app.buttons["pairing-confirm"].tap()
        XCTAssertTrue(app.buttons["pairing-close"].waitForNonExistence(timeout: 10))
        let issue = app.descendants(matching: .any)["pairing-screen"].staticTexts["pairing-issue"]
        XCTAssertTrue(issue.waitForExistence(timeout: 10))
        XCTAssertEqual(issue.label, "Studio didn't pair this iPhone. Run ghoops pair on it to try again.")
        XCTAssertFalse(app.buttons["tab-home"].exists)
        app.terminate()
    }

    @MainActor func testPairAgainReplace() {
        continueAfterFailure = false
        let app = securePairingApp("approve", fixture: "fresh")
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 15))
        app.buttons["tab-more"].tap()
        let pairAgain = app.buttons["pair-again"]
        XCTAssertTrue(pairAgain.waitForExistence(timeout: 5))
        capture("more", app: app)
        pairAgain.tap()
        XCTAssertTrue(app.staticTexts["SCAN CODE"].waitForExistence(timeout: 5))
        openPairingCheck(in: app, host: "mac-b.invalid")
        XCTAssertTrue(app.staticTexts["PAIRED NOW"].exists)
        XCTAssertTrue(app.staticTexts["ADDRESS IN THE CODE"].exists)
        XCTAssertTrue(app.staticTexts["mac-a.invalid"].exists)
        XCTAssertTrue(app.staticTexts["mac-b.invalid"].exists)
        app.buttons["pairing-confirm"].tap()
        let alert = app.alerts["Replace the current pairing?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.staticTexts["This iPhone switches to mac-b.invalid, port 8787. Nothing is deleted on Studio."].exists)
        capture("replace", app: app)
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["PAIRED NOW"].exists)
        XCTAssertFalse(app.staticTexts["pairing-verification-code"].exists)
        app.terminate()
    }

    @MainActor private func securePairingApp(_ outcome: String, fixture: String = "unpaired") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthEnrolmentFixture", outcome]
        if fixture != "unpaired" { app.launchArguments += ["-GHealthFixture", fixture] }
        app.launch()
        return app
    }

    @MainActor private func openPairingCheck(in app: XCUIApplication, host: String) {
        let field = app.textFields["pairing-code"]
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        field.tap()
        field.typeText("GHOOPS1 https://\(host):8787 " + String(repeating: "A", count: 43))
        app.buttons["pairing-continue"].tap()
        XCTAssertTrue(app.buttons["pairing-confirm"].waitForExistence(timeout: 5))
    }

    @MainActor private func capturePairingRedacted(_ name: String, app: XCUIApplication, hiding field: XCUIElement) {
        let frame = field.frame
        XCTAssertFalse(frame.isEmpty)
        let image = app.screenshot().image
        let appFrame = app.frame
        let scale = image.size.width / appFrame.width
        let area = frame.offsetBy(dx: -appFrame.minX, dy: -appFrame.minY)
            .applying(CGAffineTransform(scaleX: scale, y: scale)).insetBy(dx: -3 * scale, dy: -2 * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let redacted = UIGraphicsImageRenderer(size: image.size, format: format).image { context in
            image.draw(at: .zero)
            UIColor(red: 42 / 255, green: 46 / 255, blue: 51 / 255, alpha: 1).setFill()
            context.fill(area)
            let placeholder = NSAttributedString(string: "<code>", attributes: [
                .font: UIFont.systemFont(ofSize: 15 * scale), .foregroundColor: UIColor.white,
            ])
            let size = placeholder.size()
            placeholder.draw(at: CGPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2))
        }
        let attachment = XCTAttachment(image: redacted)
        attachment.name = name + ".png"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testUnpair() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 15))
        app.buttons["tab-more"].tap()
        reveal(app.buttons["UNPAIR"], in: app)
        app.buttons["UNPAIR"].tap()
        let unpair = app.alerts["Unpair from Studio?"]
        XCTAssertTrue(unpair.waitForExistence(timeout: 3))
        XCTAssertTrue(unpair.buttons["Unpair"].exists)
        XCTAssertTrue(unpair.buttons["Cancel"].exists)
        XCTAssertEqual(unpair.buttons.count, 2)
        XCTAssertTrue(unpair.staticTexts["This iPhone stops reading from Studio and deletes the scores saved on it. Nothing is deleted on Studio."].exists)
        capture("alert-unpair", app: app)
        unpair.buttons["Cancel"].tap()
        XCTAssertFalse(unpair.exists)
        XCTAssertTrue(app.descendants(matching: .any)["more-screen"].exists)
        app.buttons["UNPAIR"].tap()
        unpair.buttons["Unpair"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["pairing-screen"].waitForExistence(timeout: 10))
    }

    @MainActor func testUnpairWithWaitingWorkouts() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthLiveFixture", "ended_pending"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 15))
        app.buttons["back-button"].tap()
        app.buttons["tab-more"].tap()
        reveal(app.buttons["UNPAIR"], in: app)
        app.buttons["UNPAIR"].tap()
        let unpair = app.alerts["Unpair from Studio?"]
        XCTAssertTrue(unpair.waitForExistence(timeout: 3))
        XCTAssertEqual(unpair.buttons.count, 3)
        XCTAssertTrue(unpair.buttons["Unpair, keep workouts"].exists)
        XCTAssertTrue(unpair.buttons["Unpair, delete workouts"].exists)
        XCTAssertTrue(unpair.buttons["Cancel"].exists)
        let message = "This iPhone stops reading from Studio and deletes the scores saved on it. Nothing is deleted on Studio. 1 workout hasn't reached Studio yet."
        XCTAssertTrue(unpair.staticTexts.matching(NSPredicate(format: "label == %@", message)).firstMatch.exists)
        capture("alert-unpair-waiting", app: app)
        unpair.buttons["Unpair, keep workouts"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["pairing-screen"].waitForExistence(timeout: 10))
    }

    @MainActor func testDestructiveAlerts() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthLiveFixture", "ended_pending"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 15))
        reveal(app.buttons["activity-delete"], in: app)
        app.buttons["activity-delete"].tap()
        let delete = app.alerts["Delete this activity?"]
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        capture("alert-delete", app: app)
        delete.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["activity-delete"].exists)
        app.buttons["back-button"].tap()
        app.buttons["tab-more"].tap()
        app.buttons["pair-again"].tap()
        openPairingCheck(in: app, host: "mac-b.invalid")
        app.buttons["pairing-confirm"].tap()
        let replace = app.alerts["Replace the current pairing?"]
        XCTAssertTrue(replace.waitForExistence(timeout: 5))
        let countedMessage = "This iPhone switches to mac-b.invalid, port 8787. Nothing is deleted on Studio. If this is a different ghoops host, 1 unsent activity stays on this iPhone for Studio."
        XCTAssertTrue(replace.staticTexts.matching(NSPredicate(format: "label == %@", countedMessage)).firstMatch.exists)
        capture("unsent-replace-alert", app: app)
        replace.buttons["Cancel"].tap()
        app.terminate()
    }

    @MainActor func testUnsentActivities() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthLiveFixture", "held"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 15))
        let screen = app.descendants(matching: .any)["unsent-screen"]
        XCTAssertFalse(screen.exists)
        app.buttons["tab-more"].tap()
        let row = app.buttons["unsent-row"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("3"))
        capture("unsent-more", app: app)
        row.tap()
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Saved for Studio B."].exists)
        XCTAssertFalse(app.staticTexts["SAVED FOR STUDIO B"].exists)
        XCTAssertTrue(app.staticTexts["SAVED BEFORE THIS UPDATE"].exists)
        XCTAssertTrue(app.staticTexts["BOXING"].exists)
        XCTAssertTrue(app.staticTexts["RUNNING"].exists)
        XCTAssertTrue(app.staticTexts["WALKING"].exists)
        let discard = app.buttons["unsent-discard"]
        reveal(discard, in: app)
        capture("unsent-page", app: app)
        discard.tap()
        let alert = app.alerts["Discard unsent activities?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.staticTexts["3 activities are deleted from this iPhone. Nothing else changes."].exists)
        capture("unsent-discard-alert", app: app)
        alert.buttons["Cancel"].tap()

        let send = app.buttons["unsent-send-0"]
        XCTAssertEqual(send.label, "SEND NOW")
        send.tap()
        XCTAssertTrue(app.staticTexts["Saved for Studio B."].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["SAVED BEFORE THIS UPDATE"].exists)
        capture("unsent-after-send", app: app)
        app.buttons["back-button"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("1"))
        app.buttons["tab-home"].tap()
        let allActivities = app.buttons["activities-expand"]
        reveal(allActivities, in: app)
        allActivities.tap()
        let activities = app.descendants(matching: .any)["activities-sheet"]
        let adopted = activities.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fixture unsent run,")).firstMatch
        XCTAssertTrue(adopted.waitForExistence(timeout: 5))
        app.buttons["sheet-close"].tap()

        app.buttons["tab-more"].tap()
        row.tap()
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
        discard.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.staticTexts["1 activity is deleted from this iPhone. Nothing else changes."].exists)
        alert.buttons["Discard"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["more-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(screen.waitForNonExistence(timeout: 5))
        XCTAssertFalse(row.exists)
        app.terminate()
    }

    @MainActor func testHealthAttention() {
        let app = XCUIApplication()
        let phrase = "outside your typical range for 2 nights in a row"
        let message = "2 overnight vitals have been outside your usual range for 2 nights in a row, in the less favourable direction."
        app.launchArguments = ["-GHealthFixture", "health_attention"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts[message].exists)
        capture("health-attention-home", app: app)
        let homeLabel = app.buttons["monitor-health-link"].label
        app.buttons["tab-health"].tap()
        XCTAssertTrue(app.buttons["vital-non_rem_hr"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[message].exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "vitals_outside_range").firstMatch.exists)
        capture("health-attention", app: app)
        XCTAssertTrue(homeLabel.hasSuffix(phrase))
        XCTAssertTrue(app.buttons["vital-non_rem_hr"].label.hasSuffix(phrase))
        XCTAssertTrue(app.descendants(matching: .any)["health-status"].label.hasSuffix(phrase))
        XCTAssertFalse(app.buttons["vital-hrv_rmssd"].label.hasSuffix(phrase))
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "health_one_night"]
        app.launch()
        XCTAssertTrue(app.buttons["monitor-health-link"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts[message].exists)
        XCTAssertFalse(app.buttons["monitor-health-link"].label.contains(phrase))
        app.buttons["tab-health"].tap()
        XCTAssertTrue(app.buttons["vital-non_rem_hr"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[message].exists)
        XCTAssertFalse(app.buttons["vital-non_rem_hr"].label.contains(phrase))
        capture("health-one-night", app: app)
        app.terminate()
    }

    @MainActor func testHealthMonitorRestingRow() {
        continueAfterFailure = false
        let accessibility = ["-GHealthAccessibility5", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        for large in [false, true] {
            let app = XCUIApplication()
            app.launchArguments = ["-GHealthFixture", "fresh"] + (large ? accessibility : [])
            app.launch()
            XCTAssertTrue(app.buttons["tab-health"].waitForExistence(timeout: 15))
            app.buttons["tab-health"].tap()
            XCTAssertTrue(app.staticTexts["Vitals"].waitForExistence(timeout: 5))
            let nonREM = app.buttons["vital-non_rem_hr"], resting = app.buttons["vital-resting_hr"]
            XCTAssertTrue(resting.waitForExistence(timeout: 5))
            XCTAssertEqual(resting.label, "Resting heart rate, 56 beats per minute, within typical range 54 to 59")
            reveal(resting, in: app)
            if large {
                // One column: the resting tile follows non-REM heart rate directly.
                XCTAssertGreaterThan(resting.frame.minY, nonREM.frame.maxY)
                XCTAssertLessThan(resting.frame.minY - nonREM.frame.maxY, 30)
                XCTAssertEqual(resting.frame.minX, nonREM.frame.minX, accuracy: 1)
                capture("health-monitor-resting-ax5", app: app)
            } else {
                // Two columns: the two heart rates share a row, then the two HRV tiles.
                XCTAssertEqual(resting.frame.minY, nonREM.frame.minY, accuracy: 1)
                XCTAssertGreaterThan(resting.frame.minX, nonREM.frame.maxX)
                XCTAssertEqual(app.buttons["vital-hrv_trend"].frame.minY, app.buttons["vital-hrv_rmssd"].frame.minY, accuracy: 1)
                XCTAssertGreaterThan(app.buttons["vital-skin_temp_deviation"].frame.minY, app.buttons["vital-hrv_rmssd"].frame.maxY)
                capture("health-monitor-resting", app: app)
                resting.tap()
                XCTAssertTrue(app.descendants(matching: .any)["trend-view-screen"].waitForExistence(timeout: 5))
                XCTAssertEqual(app.buttons["metric-picker"].label, "Resting Heart Rate")
                XCTAssertTrue(app.staticTexts["RESTING HEART RATE"].exists)
                capture("health-monitor-resting-trend", app: app)
            }
            app.terminate()
        }
        // A host before 3.2.0 sends no resting heart rate: the grid keeps its five tiles and the weekly HRV slot.
        let older = XCUIApplication()
        older.launchArguments = ["-GHealthFixture", "engine_none"]
        older.launch()
        XCTAssertTrue(older.buttons["tab-health"].waitForExistence(timeout: 15))
        older.buttons["tab-health"].tap()
        XCTAssertTrue(older.buttons["vital-non_rem_hr"].waitForExistence(timeout: 5))
        XCTAssertFalse(older.buttons["vital-resting_hr"].exists)
        XCTAssertEqual(older.buttons["vital-hrv_rmssd"].frame.minY, older.buttons["vital-non_rem_hr"].frame.minY, accuracy: 1)
        older.terminate()
    }

    @MainActor func testHealthMonitorRestingOutside() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "vitals_resting_up"]
        app.launch()
        let monitor = app.buttons["monitor-health-link"]
        XCTAssertTrue(monitor.waitForExistence(timeout: 15))
        XCTAssertTrue(monitor.label.contains("mostly in range, 5 of 6 metrics"), monitor.label)
        app.buttons["tab-health"].tap()
        let status = app.descendants(matching: .any)["health-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertEqual(status.label, "MOSTLY IN RANGE, Resting heart rate was above its typical range.")
        XCTAssertFalse(status.label.contains("Amber"))
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "vitals_outside_range").firstMatch.exists)
        XCTAssertEqual(app.buttons["vital-resting_hr"].label, "Resting heart rate, 62 beats per minute, above typical range 54 to 59")
        XCTAssertTrue(app.buttons["vital-respiratory_rate"].label.contains("within typical range"))
        capture("health-monitor-resting-outside", app: app)
        app.terminate()
    }

    @MainActor func testHRVTrend() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let tile = app.buttons["vital-hrv_trend"]
        let hrv = app.buttons["vital-hrv_rmssd"]
        let status = app.descendants(matching: .any)["health-status"]
        let banner = app.descendants(matching: .any).matching(identifier: "vitals_outside_range").firstMatch
        let sentence = app.staticTexts["Your 7-day HRV average is below your usual range. 6 of 7 days have data."]
        let cases = [
            ("fresh", "within", "52.7 milliseconds, within typical range 47.0 to 57.4"),
            ("hrv_trend_below", "below", "46.1 milliseconds, below typical range 48.5 to 62.7"),
            ("hrv_trend_building", "building", "54.9 milliseconds, building baseline"),
            ("hrv_trend_few_nights", "few-nights", "no data, 3 of 7 nights")
        ]
        for style in ["ridge", "classic"] {
            var freshStatus = ""
            for (fixture, state, label) in cases {
                app.launchArguments = ["-GHealthFixture", fixture, "-GHealthBackground", style]
                app.launch()
                XCTAssertTrue(app.buttons["tab-health"].waitForExistence(timeout: 15))
                app.buttons["tab-health"].tap()
                XCTAssertTrue(tile.waitForExistence(timeout: 5))
                XCTAssertEqual(tile.label, "HRV 7-day average, " + label)
                XCTAssertGreaterThan(tile.frame.minX, hrv.frame.minX)
                XCTAssertEqual(tile.frame.minY, hrv.frame.minY, accuracy: 1)
                XCTAssertFalse(banner.exists)
                if fixture == "fresh" { freshStatus = status.label }
                XCTAssertFalse(freshStatus.isEmpty)
                XCTAssertEqual(status.label, freshStatus)
                capture("hrv-trend-\(style)-\(state)", app: app)
                if fixture == "hrv_trend_below" {
                    tile.tap()
                    XCTAssertTrue(app.descendants(matching: .any)["trend-view-screen"].waitForExistence(timeout: 5))
                    XCTAssertEqual(app.buttons["metric-picker"].label, "Heart Rate Variability")
                    XCTAssertTrue(app.buttons["range-W"].isSelected)
                    XCTAssertTrue(sentence.waitForExistence(timeout: 5))
                    capture("hrv-trend-\(style)-week-below", app: app)
                    if style == "classic" {
                        app.buttons["range-prev"].tap()
                        let oldWeek = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Your average HRV over these 7 days")).firstMatch
                        XCTAssertTrue(oldWeek.waitForExistence(timeout: 5))
                        XCTAssertFalse(sentence.exists)
                        app.buttons["range-next"].tap()
                        XCTAssertTrue(sentence.waitForExistence(timeout: 5))
                        app.buttons["range-M"].tap()
                        let month = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Your average HRV over these 30 days")).firstMatch
                        XCTAssertTrue(month.waitForExistence(timeout: 5))
                        XCTAssertFalse(sentence.exists)
                    }
                }
                app.terminate()
            }
        }

        app.launchArguments = ["-GHealthFixture", "hrv_trend_few_nights", "-GHealthBackground", "ridge", "-GHealthAccessibility5"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-health"].waitForExistence(timeout: 15))
        app.buttons["tab-health"].tap()
        reveal(tile, in: app)
        XCTAssertEqual(tile.frame.minX, hrv.frame.minX, accuracy: 1)
        XCTAssertGreaterThan(tile.frame.minY, hrv.frame.maxY)
        XCTAssertEqual(tile.label, "HRV 7-day average, no data, 3 of 7 nights")
        capture("hrv-trend-ridge-few-nights-ax5", app: app)
        app.terminate()
    }

    @MainActor func testHRVTrendUsesMacWindow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let tile = app.buttons["vital-hrv_trend"]
        app.launchArguments = ["-GHealthFixture", "engine_odd"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-health"].waitForExistence(timeout: 15))
        app.buttons["tab-health"].tap()
        XCTAssertTrue(tile.waitForExistence(timeout: 5))
        XCTAssertTrue(tile.label.hasPrefix("HRV 10-day average,"), tile.label)
        tile.tap()
        let fallback = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Your average HRV over these 7 days")).firstMatch
        XCTAssertTrue(fallback.waitForExistence(timeout: 5))
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "engine_none"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-health"].waitForExistence(timeout: 15))
        app.buttons["tab-health"].tap()
        XCTAssertTrue(app.buttons["vital-skin_temp_deviation"].waitForExistence(timeout: 5))
        XCTAssertFalse(tile.exists)
        app.terminate()
    }

    @MainActor func testWeekReview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let card = app.buttons["week-review-card"]
        let any = app.descendants(matching: .any)
        func open(_ extra: [String]) {
            app.launchArguments = ["-GHealthFixture", "fresh"] + extra
            app.launch()
            XCTAssertTrue(app.buttons["tab-trends"].waitForExistence(timeout: 15))
            app.buttons["tab-trends"].tap()
            XCTAssertTrue(any["trends-screen"].waitForExistence(timeout: 10))
        }
        func sheet(last: Bool) {
            card.tap()
            XCTAssertTrue(any["week-tile-sleep"].waitForExistence(timeout: 10))
            if last {
                app.buttons["week-last"].tap()
                XCTAssertTrue(any["week-span"].waitForExistence(timeout: 5))
                XCTAssertTrue(app.staticTexts["Mon 2 – Sun 8 Mar"].waitForExistence(timeout: 5))
            }
        }

        for style in ["ridge", "classic"] {
            open(["-GHealthBackground", style])
            XCTAssertTrue(card.waitForExistence(timeout: 10))
            XCTAssertEqual(card.label, "Week in review, Monday 9 to Sunday 15 March, so far. 5 days left. 0 of 3 targets met so far. Sleep, 1 of 5 nights. Zone minutes, 2 hours 25 of 2 hours 30. Strength, 0 of 2 days.")
            XCTAssertLessThan(card.frame.maxY, app.buttons["metric-picker"].frame.minY)
            capture("week-review-\(style)-card", app: app)
            sheet(last: false)
            XCTAssertEqual(any["week-headline"].label, "5 days left. 0 of 3 targets met so far.")
            XCTAssertEqual(any["week-tile-sleep"].label, "Sleep, 1 of 5 nights of 7 h or more, so far")
            XCTAssertEqual(any["week-tile-activity"].label, "Zone minutes, 2 hours 25 of 2 hours 30, so far")
            XCTAssertTrue(app.staticTexts["VS SAME DAYS LAST WEEK"].exists)
            capture("week-review-\(style)-this-week", app: app)
            app.buttons["week-last"].tap()
            XCTAssertTrue(app.staticTexts["Mon 2 – Sun 8 Mar"].waitForExistence(timeout: 5))
            XCTAssertEqual(any["week-headline"].label, "1 of 3 targets met.")
            XCTAssertEqual(any["week-tile-sleep"].label, "Sleep, 4 of 5 nights of 7 h or more, no data, 1 night missing")
            XCTAssertEqual(any["week-tile-activity"].label, "Zone minutes, 3 hours 42 of 2 hours 30, met")
            XCTAssertEqual(any["week-tile-strength"].label, "Strength, 0 of 2 days, not met")
            XCTAssertEqual(any["week-tile-workouts"].label, "Workouts, 4, week before 5. Kickboxing 2, Boxing 1, Walking 1")
            XCTAssertTrue(app.staticTexts["VS WEEK BEFORE"].exists)
            XCTAssertEqual(any["week-strip-note"].label, "Averages leave out 1 missing night.")
            capture("week-review-\(style)-last-week", app: app)
            app.buttons["week-this"].tap()
            XCTAssertTrue(app.staticTexts["Mon 9 – Sun 15 Mar · so far"].waitForExistence(timeout: 5))
            app.terminate()
        }

        open(["-GHealthBackground", "ridge", "-GHealthWeekFixture", "empty"])
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        capture("week-review-ridge-no-data-card", app: app)
        sheet(last: true)
        XCTAssertEqual(any["week-headline"].label, "No data this week.")
        XCTAssertEqual(any["week-tile-sleep"].label, "Sleep, 0 of 5 nights of 7 h or more, no data, 7 nights missing")
        XCTAssertEqual(any["week-tile-activity"].label, "Zone minutes, no data of 2 hours 30, no data, 7 days missing")
        XCTAssertEqual(any["week-strip-note"].label, "No nights or days recorded this week.")
        capture("week-review-ridge-no-data", app: app)
        app.terminate()

        open(["-GHealthBackground", "ridge", "-GHealthReduceTransparency"])
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        sheet(last: true)
        capture("week-review-ridge-reduce-transparency", app: app)
        app.terminate()

        open(["-GHealthWeekFixture", "missing"])
        XCTAssertTrue(app.buttons["metric-picker"].waitForExistence(timeout: 5))
        XCTAssertFalse(card.waitForExistence(timeout: 2))
        app.terminate()

        open(["-GHealthWeekFixture", "offline"])
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Needs a connection to Studio"].waitForExistence(timeout: 5))
        card.tap()
        XCTAssertTrue(app.buttons["week-retry"].waitForExistence(timeout: 5))
        app.terminate()

        open(["-GHealthBackground", "ridge", "-GHealthAccessibility5", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        capture("week-review-ridge-ax5-card", app: app)
        sheet(last: true)
        let workouts = any["week-tile-workouts"]
        XCTAssertGreaterThan(workouts.frame.minY, any["week-tile-strength"].frame.maxY)
        capture("week-review-ridge-ax5-last-week", app: app)
        app.terminate()
    }

    @MainActor func testGalleryTour() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthGallery", "fresh"]
        app.launch()
        XCTAssertTrue(app.scrollViews["component-gallery"].waitForExistence(timeout: 15))
        for index in 1...100 {
            let visible = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "gallery-heading-")).allElementsBoundByIndex.filter { $0.isHittable }.map { $0.label }
            print("GALLERY_CAPTURE \(index): " + visible.joined(separator: ", "))
            capture(String(format: "gallery-%02d", index), app: app)
            if app.staticTexts["gallery-end"].isHittable { break }
            scrollPage(app, up: true)
        }
        XCTAssertTrue(app.staticTexts["gallery-end"].isHittable)
        app.terminate()
    }

    @MainActor func testWidgetsTour() {
        continueAfterFailure = false
        for set in ["fresh", "stale", "unpaired", "before_sync", "honest_missing"] {
            let app = XCUIApplication()
            app.launchArguments = ["-GHealthWidgetPreview", set]
            app.launch()
            XCTAssertTrue(app.descendants(matching: .any)["widget-preview"].waitForExistence(timeout: 15))
            func labelled(_ text: String) -> XCUIElement {
                app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", text)).firstMatch
            }
            if set == "unpaired" { XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@", "Open ghoops to pair")).firstMatch.exists) }
            // widgets-redesign-spec §12: each Ridge score reads as one element, value and label together.
            if set == "fresh" || set == "honest_missing" {
                XCTAssertTrue(app.descendants(matching: .any)["widget-ridge-medium"].exists)
                XCTAssertTrue(labelled("Sleep, 93%").exists)
                XCTAssertTrue(labelled("Recovery, 73%").exists)
                XCTAssertTrue(labelled("Strain, 12.8, so far").exists)
                XCTAssertTrue(app.staticTexts["14:08 · 64%"].exists || set == "honest_missing")
            }
            if set == "stale" {
                XCTAssertTrue(app.staticTexts["6h"].exists)
                XCTAssertTrue(labelled("Sleep, 93%, as of 14:08").exists)
            }
            if set == "before_sync" {
                XCTAssertTrue(app.staticTexts["No data yet"].firstMatch.exists)
                XCTAssertTrue(labelled("Sleep, —").exists)
            }
            capture("widgets-\(set)", app: app)
            scrollPage(app, up: true)
            capture("widgets-\(set)-2", app: app)
            if set != "unpaired" {
                let large = app.descendants(matching: .any)["widget-ridge-large"]
                reveal(large, in: app)
                let bedBy = large.descendants(matching: .any)["ridge-bed-by"].firstMatch
                let hrv = large.descendants(matching: .any)["ridge-hrv"].firstMatch
                XCTAssertTrue(bedBy.exists && hrv.exists)
                if set == "fresh" {
                    XCTAssertEqual(bedBy.label, "Bed by, 22:19")
                    XCTAssertTrue(hrv.label.hasPrefix("HRV, 56 milliseconds"))
                }
                if set == "honest_missing" { XCTAssertEqual(bedBy.label, "Bed by, —") }
                capture("widgets-\(set)-large", app: app)
            }
            reveal(app.descendants(matching: .any)["widget-parity"], in: app)
            if set == "fresh" {
                XCTAssertTrue(app.descendants(matching: .any)["widget-hrv-small"].descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "HRV, 56 milliseconds")).firstMatch.exists)
                XCTAssertTrue(app.descendants(matching: .any)["widget-lock-rect-bedtime"].descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "22:19")).firstMatch.exists)
                XCTAssertTrue(app.descendants(matching: .any)["widget-lock-rect-hrv"].descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "56")).firstMatch.exists)
            }
            capture("widgets-\(set)-3", app: app)
            reveal(app.staticTexts["font-check"], in: app)
            XCTAssertEqual(app.staticTexts["font-check"].label, "wght=750 OK, wght=650 OK")
            capture("widgets-\(set)-4", app: app)
            app.terminate()
        }
    }

    @MainActor func testWidgetsAfterWake() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func open(_ set: String, clock: String? = nil) {
            app.launchArguments = ["-GHealthWidgetPreview", set] + (clock.map { ["-GHealthClock", $0] } ?? [])
            app.launch()
            XCTAssertTrue(app.descendants(matching: .any)["widget-preview"].waitForExistence(timeout: 15))
        }
        func labelled(_ predicate: String, _ text: String) -> XCUIElement {
            app.descendants(matching: .any).matching(NSPredicate(format: "label \(predicate) %@", text)).firstMatch
        }
        // Downloaded before wake, then a failed refresh after it: the scores carry their day or a dash (oss-data-audit row 6).
        open("after_midnight", clock: "2026-03-11T05:00:00Z")
        XCTAssertTrue(app.staticTexts["Scores from Tue 10"].exists)
        XCTAssertTrue(app.staticTexts["Tue 10"].firstMatch.exists)
        XCTAssertTrue(labelled("==", "Recovery, 73%, from Tuesday 10 March").exists)
        XCTAssertTrue(labelled("==", "Recovery, —, from Tuesday 10 March").exists)
        XCTAssertFalse(labelled("==", "Recovery, 73%").exists)
        capture("widgets-after-wake", app: app)
        scrollPage(app, up: true)
        capture("widgets-after-wake-2", app: app)
        app.terminate()

        // The same download before any refresh is due is still today.
        open("after_midnight", clock: "2026-03-11T00:20:00Z")
        XCTAssertFalse(labelled("CONTAINS", ", from ").exists)
        XCTAssertTrue(labelled("==", "Recovery, 73%").exists)
        app.terminate()

        // A fresh download of old data never says now: the age counts from the band's last sync.
        open("stale", clock: "2026-03-10T15:00:00Z")
        XCTAssertFalse(app.staticTexts["now"].exists)
        XCTAssertTrue(app.staticTexts["52m"].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["14:08 · 64%"].exists)
        XCTAssertTrue(labelled("==", "Recovery, 73%, as of 14:08").exists)
        capture("widgets-stale-download", app: app)
        app.terminate()

        // Fresh and calibrating open cycles stay current.
        for set in ["fresh", "calibrating"] {
            open(set)
            XCTAssertFalse(labelled("CONTAINS", ", from ").exists)
            XCTAssertFalse(labelled("CONTAINS", ", as of ").exists)
            XCTAssertTrue(app.staticTexts["14:08 · 64%"].exists)
            capture("widgets-\(set)-current", app: app)
            app.terminate()
        }
    }

    @MainActor func testRidgeHonestQualifiers() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for (set, score, small, spoken) in [
            ("calibrating", "recovery", "widget-ridge-small", "Recovery, 80%, calibrating"),
            ("strain_sparse", "strain", "widget-ridge-small-strain", "Strain, 0.2, low data"),
            ("honest_dials", "recovery", "widget-ridge-small", "Recovery, 73%, no skin temp"),
            ("honest_dials", "strain", "widget-ridge-small-strain", "Strain, 12.8, based on 72%, so far")
        ] {
            app.launchArguments = ["-GHealthWidgetPreview", set]
            app.launch()
            let any = app.descendants(matching: .any)
            XCTAssertTrue(any["widget-preview"].waitForExistence(timeout: 15))
            for (widget, shot) in [("widget-ridge-small-all", "small-all"), (small, "small"),
                                   ("widget-ridge-medium", "medium"), ("widget-ridge-large", "large")] {
                let surface = any[widget]
                reveal(surface, in: app)
                XCTAssertEqual(surface.descendants(matching: .any)["ridge-score-\(score)"].label, spoken)
                if shot != "small-all" { capture("honest-ridge-\(set)-\(shot)", app: app) }
            }
            let circle = any["widget-lock-\(score)"]
            reveal(circle, in: app)
            XCTAssertEqual(circle.label, spoken)
            if set == "strain_sparse" {
                let inline = any["widget-lock-inline"]
                reveal(inline, in: app)
                XCTAssertTrue(inline.label.hasSuffix("Strain, 0.2, low data"))
            }
            app.terminate()
        }
    }

    @MainActor func testAccessibilityTour() {
        continueAfterFailure = false
        for key in ["open", "saving"] {
            let sleep = sleepApp(key, large: true)
            XCTAssertTrue(sleep.staticTexts[key == "open" ? "sleep-edit-value-asleep" : "UPDATING"].firstMatch.waitForExistence(timeout: 8))
            capture("sleep-edit-\(key)-ax5", app: sleep)
            if key == "open" {
                reveal(sleep.descendants(matching: .any)["sleep-edit-end"], in: sleep)
                XCTAssertTrue(sleep.buttons["sleep-edit-save"].isHittable)
                capture("sleep-edit-open-ax5-2", app: sleep)
            }
            sleep.terminate()
        }
        let rating = ratingApp("ask", extra: ["-GHealthAccessibility5", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(rating.descendants(matching: .any)["rating-sheet"].waitForExistence(timeout: 15))
        capture("rating-ask-ax5", app: rating)
        let meter = rating.descendants(matching: .any)["rating-meter"]
        reveal(meter, in: rating)
        XCTAssertTrue(meter.isHittable)
        XCTAssertTrue(rating.staticTexts["Your rating stays on Studio. It doesn't change Strain."].isHittable)
        capture("rating-ask-ax5-2", app: rating)
        rating.terminate()
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthAccessibility5"]
        app.launch()
        XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.buttons["recovery-link"].label, "Recovery, 73 percent, high")
        capture("fresh-home-ax5", app: app)
        scrollPage(app, up: true)
        capture("fresh-home-ax5-2", app: app)
        scrollPage(app, up: false)
        app.buttons["sleep-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 5))
        capture("fresh-sleep-ax5", app: app)
        for index in 2...4 {
            scrollPage(app, up: true)
            capture("fresh-sleep-ax5-\(index)", app: app)
        }
        for _ in 0..<4 { scrollPage(app, up: false) }
        app.buttons["back-button"].tap()
        reveal(app.buttons["tile-hrv"], in: app)
        app.buttons["tile-hrv"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["trend-view-screen"].waitForExistence(timeout: 5))
        capture("fresh-trend-ax5", app: app)
        app.terminate()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "edit", "-GHealthAccessibility5", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["edit-close"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["edit-sport-row"].exists)
        XCTAssertTrue(app.staticTexts["Editing changes this activity, not your Day Strain."].exists)
        XCTAssertGreaterThan(app.buttons["edit-sport-row"].staticTexts["SPORT"].frame.height, 20)
        XCTAssertTrue(app.buttons["edit-save"].isHittable)
        capture("edit-edit-ax5", app: app)
        reveal(app.descendants(matching: .any)["edit-notes"], in: app)
        capture("edit-edit-ax5-2", app: app)
        app.terminate()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthAccessibility5"]
        app.launch()
        XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
        app.buttons["sleep-link"].tap()
        reveal(app.descendants(matching: .any)["tonight-card"], in: app)
        capture("parity1-sleep-plan-ax5", app: app)
        app.terminate()
        for key in ["home-waiting", "rollback"] {
            app.launchArguments = ["-GHealthFixture", "edit", "-GHealthInstantFixture", key, "-GHealthAccessibility5"]
            app.launch()
            let banner = app.descendants(matching: .any)[key == "rollback" ? "change-rollback-banner-0" : "pending-changes-banner"]
            XCTAssertTrue(banner.waitForExistence(timeout: 15))
            capture("instant-\(key)-ax5", app: app)
            if key == "home-waiting" {
                let running = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Running, strain")).firstMatch
                reveal(running, in: app)
                XCTAssertTrue(running.label.contains("waiting for Studio"))
                capture("instant-home-waiting-ax5-2", app: app)
            }
            app.terminate()
        }
    }

    @MainActor func testBackgroundRefreshProbe() throws {
        guard ProcessInfo.processInfo.environment["GHEALTH_BG_PROBE"] == "1" else { throw XCTSkip("Run make ios-bg-probe to attach the debugger") }
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthBackgroundProbe"]
        app.launch()
        XCTAssertTrue(app.staticTexts["background-probe-count"].waitForExistence(timeout: 15))
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 3)
        print("BG_PROBE_READY")
        Thread.sleep(forTimeInterval: 30)
        app.activate()
        let counter = app.staticTexts["background-probe-count"]
        let state = app.staticTexts["background-probe-state"].label
        print("BG_PROBE_STATE=" + state)
        if state.contains("scheduler error 1") && counter.label == "Stubbed background requests: 0" {
            app.terminate()
            print("BG_PROBE_UNAVAILABLE")
            throw XCTSkip("BGTaskScheduler error 1: Simulator does not support background processing")
        }
        XCTAssertEqual(counter.label, "Stubbed background requests: 1")
        if counter.label == "Stubbed background requests: 1" { print("BG_PROBE_REQUESTS=1") }
        app.terminate()
    }

    @MainActor func testActivityFlow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 15))
        let start = app.buttons["activity-open-picker"]
        reveal(start, in: app)
        start.tap()
        XCTAssertTrue(app.buttons["activity-sport-BOXING"].waitForExistence(timeout: 5))
        app.buttons["activity-sport-BOXING"].tap()
        app.buttons["activity-start"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["activity-live-screen"].waitForExistence(timeout: 5))
        let timer = app.staticTexts["activity-timer"]
        let hold = app.buttons["activity-hold-end"]
        hold.press(forDuration: 0.3)
        XCTAssertTrue(timer.exists)
        app.buttons["activity-pause"].tap()
        XCTAssertEqual(app.buttons["activity-pause"].label, "Resume")
        let frozen = timer.label
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", frozen), object: timer)
        changed.isInverted = true
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 2.2), .completed)
        app.buttons["activity-pause"].tap()
        app.buttons["activity-minimise"].tap()
        let live = app.buttons["activity-live-row"]
        XCTAssertTrue(live.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["activity-open-picker"].exists)
        live.tap()
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        let minute = XCTNSPredicateExpectation(predicate: NSPredicate { element, _ in
            let parts = (element as? XCUIElement)?.label.split(separator: ":").compactMap { Int($0) } ?? []
            return parts.count == 3 && parts[0] * 3600 + parts[1] * 60 + parts[2] >= 60
        }, object: timer)
        XCTAssertEqual(XCTWaiter.wait(for: [minute], timeout: 80), .completed)
        hold.press(forDuration: 2.5)
        XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 8))
        closeRatingAsk(app, required: true)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Saved on your phone.")).firstMatch.exists)
        capture("activity-flow-pending", app: app)
        app.buttons["back-button"].tap()
        XCTAssertTrue(app.staticTexts["PENDING"].exists)
        let pending = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS[c] %@", "workout-link-", "Boxing")).firstMatch
        reveal(pending, in: app)
        pending.tap()
        let delete = app.buttons["activity-delete"]
        reveal(delete, in: app)
        delete.tap()
        XCTAssertTrue(app.alerts["Delete this activity?"].waitForExistence(timeout: 3))
        app.alerts.buttons["Cancel"].tap()
        XCTAssertTrue(delete.exists)
        delete.tap()
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["PENDING"].exists)
        app.terminate()
    }

    @MainActor func testTodayActivitiesFollowTheGhoopsDay() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for fixture in ["fresh", "after_midnight"] {
            app.launchArguments = ["-GHealthFixture", fixture]
            app.launch()
            XCTAssertTrue(app.buttons["Showing today"].waitForExistence(timeout: 15))
            scrollPage(app, up: true)
            capture("\(fixture)-today-home", app: app)
            XCTAssertTrue(app.staticTexts["TODAY'S ACTIVITIES"].exists)
            let start = app.buttons["activity-open-picker"]
            XCTAssertTrue(start.exists)
            XCTAssertFalse(app.buttons["activity-live-row"].exists)
            let add = app.buttons["activity-open-add"]
            reveal(add, in: app)
            add.tap()
            let day = app.buttons["add-day-2026-03-10"]
            XCTAssertTrue(day.waitForExistence(timeout: 5))
            XCTAssertTrue(day.isSelected)
            XCTAssertFalse(app.buttons["add-day-2026-03-11"].exists)
            capture("\(fixture)-today-past", app: app)
            app.terminate()

            app.launchArguments = ["-GHealthFixture", fixture, "-GHealthLiveFixture", "boxing_23m"]
            app.launch()
            XCTAssertTrue(app.buttons["activity-minimise"].waitForExistence(timeout: 15))
            app.buttons["activity-minimise"].tap()
            let live = app.buttons["activity-live-row"]
            XCTAssertTrue(live.waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["TODAY'S ACTIVITIES"].exists)
            XCTAssertFalse(app.buttons["activity-open-picker"].exists)
            let end = app.buttons["activity-end-open"]
            XCTAssertEqual(end.label, "End Boxing")
            reveal(end, in: app)
            capture("\(fixture)-today-live", app: app)
            end.tap()
            app.buttons["activity-hold-end"].press(forDuration: 2.5)
            XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 8))
            closeRatingAsk(app)
            app.buttons["back-button"].tap()
            XCTAssertTrue(app.staticTexts["TODAY'S ACTIVITIES"].waitForExistence(timeout: 5))
            let saved = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@", "workout-link-goop-", "Boxing,")).firstMatch
            XCTAssertTrue(saved.exists)
            if fixture == "after_midnight" { XCTAssertTrue(saved.label.contains("23:46 to 00:")) }
            reveal(saved, in: app)
            capture("\(fixture)-today-saved", app: app)
            app.terminate()
        }
    }

    @MainActor func testAfterMidnightSessionSaveStaysOnToday() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "after_midnight"]
        app.launch()
        XCTAssertTrue(app.buttons["Showing today"].waitForExistence(timeout: 15))
        let start = app.buttons["activity-open-picker"]
        reveal(start, in: app)
        start.tap()
        app.buttons["activity-sport-BOXING"].tap()
        app.buttons["activity-start"].tap()
        let timer = app.staticTexts["activity-timer"]
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        let minute = XCTNSPredicateExpectation(predicate: NSPredicate { element, _ in
            let parts = (element as? XCUIElement)?.label.split(separator: ":").compactMap { Int($0) } ?? []
            return parts.count == 3 && parts[0] * 3600 + parts[1] * 60 + parts[2] >= 60
        }, object: timer)
        XCTAssertEqual(XCTWaiter.wait(for: [minute], timeout: 80), .completed)
        app.buttons["activity-hold-end"].press(forDuration: 2.5)
        XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 8))
        closeRatingAsk(app)
        capture("after-midnight-save-detail", app: app)
        XCTAssertTrue(app.staticTexts["ACTIVITY STRAIN"].exists)
        XCTAssertTrue(app.staticTexts["148–167"].exists)
        app.buttons["back-button"].tap()
        XCTAssertTrue(app.buttons["Showing today"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["TODAY'S ACTIVITIES"].exists)
        let saved = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@", "workout-link-goop-", "Boxing,")).firstMatch
        capture("after-midnight-save-today", app: app)
        XCTAssertTrue(saved.exists)
        XCTAssertTrue(saved.label.contains("00:10 to 00:"))
        reveal(saved, in: app)
        saved.tap()
        XCTAssertTrue(app.staticTexts["ACTIVITY STRAIN"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["148–167"].exists)
        app.terminate()
    }

    @MainActor func testActivitySearchAndShortDiscard() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 15))
        let start = app.buttons["activity-open-picker"]
        reveal(start, in: app)
        start.tap()
        let search = app.textFields["activity-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap(); search.typeText("bOxInG")
        XCTAssertTrue(app.buttons["activity-sport-BOXING"].exists)
        XCTAssertFalse(app.buttons["activity-sport-WALKING"].exists)
        app.buttons["activity-sport-BOXING"].tap()
        app.buttons["activity-start"].tap()
        XCTAssertTrue(app.buttons["activity-hold-end"].waitForExistence(timeout: 5))
        app.buttons["activity-hold-end"].press(forDuration: 2.5)
        let toast = app.descendants(matching: .any)["activity-too-short"]
        XCTAssertTrue(toast.waitForExistence(timeout: 3))
        capture("activity-too-short", app: app)
        XCTAssertTrue(toast.waitForNonExistence(timeout: 6))
        XCTAssertFalse(app.buttons["activity-live-row"].exists)
        XCTAssertFalse(app.staticTexts["PENDING"].exists)
        app.terminate()
    }

    @MainActor func testActivityScreensTour() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["today-screen"].waitForExistence(timeout: 15))
        capture("activity-a", app: app)
        let start = app.buttons["activity-open-picker"]
        reveal(start, in: app)
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["activity-picker"].waitForExistence(timeout: 5))
        XCTAssertGreaterThan(app.buttons["activity-picker-close"].frame.midX, app.frame.midX)
        XCTAssertFalse(app.staticTexts["start-target-note"].exists)
        app.buttons["activity-sport-BOXING"].tap()
        capture("activity-b", app: app)
        app.terminate()
        for name in ["boxing_23m", "no_hr", "stale", "paused", "ended_pending", "ended_estimate", "ended_settled"] {
            app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthLiveFixture", name]
            app.launch()
            let saved = name.hasPrefix("ended_")
            XCTAssertTrue(app.descendants(matching: .any)[saved ? "workout-screen" : "activity-live-screen"].waitForExistence(timeout: 15))
            if name == "no_hr" { XCTAssertFalse(app.staticTexts["activity-target-note"].exists) }
            if name == "ended_pending" { XCTAssertTrue(app.descendants(matching: .any)["activity-save-banner"].exists) }
            if name == "ended_estimate" {
                XCTAssertTrue(app.staticTexts["Live estimate. Strain from your band arrives once Studio collects it, usually within 30 minutes."].exists)
            }
            if name == "ended_settled" {
                XCTAssertTrue(app.descendants(matching: .any)["activity-settled-banner"].exists)
                XCTAssertTrue(app.staticTexts["Strain from your band's data. Live estimate was 8.4."].exists)
                XCTAssertTrue(app.buttons["edit-button"].exists)
                XCTAssertFalse(app.buttons["activity-delete"].exists)
                XCTAssertFalse(app.descendants(matching: .any)["activity-save-banner"].exists)
            }
            capture(name == "boxing_23m" ? "activity-c" : name == "ended_estimate" ? "activity-f" : "activity-" + name, app: app)
            if name == "boxing_23m" {
                app.buttons["activity-minimise"].tap()
                XCTAssertTrue(app.buttons["activity-live-row"].waitForExistence(timeout: 5))
                capture("activity-e", app: app)
                scrollPage(app, up: true)
                XCTAssertTrue(app.buttons["activity-end-open"].exists)
                capture("activity-e-2", app: app)
            }
            app.terminate()
        }
    }

    @MainActor func testLiveActivityPreview() {
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthWidgetPreview", "live"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["live-widget-preview"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.descendants(matching: .any)["live-activity-view"].exists)
        XCTAssertTrue(app.staticTexts["EST. STRAIN"].firstMatch.exists)
        capture("activity-d", app: app)
        scrollPage(app, up: true)
        XCTAssertTrue(app.descendants(matching: .any)["live-island-preview"].exists)
        capture("activity-island", app: app)
        app.terminate()
    }

    @MainActor func testLiveEnded() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let elements = app.descendants(matching: .any)
        let lock = elements["live-activity-view"].firstMatch
        app.launchArguments = ["-GHealthWidgetPreview", "live"]
        app.launch()
        XCTAssertTrue(lock.waitForExistence(timeout: 15))
        let liveHeight = lock.frame.height
        XCTAssertTrue(lock.descendants(matching: .any)["live-activity-bpm"].firstMatch.exists)
        app.terminate()

        for (preview, note, strain) in [
            ("live_ended", "Saved on your phone. Band Strain comes from Studio.", "7.9"),
            ("live_ended_no_strain", "Saved on your phone. Strain needs Studio.", "—")
        ] {
            app.launchArguments = ["-GHealthWidgetPreview", preview]
            app.launch()
            XCTAssertTrue(lock.waitForExistence(timeout: 15))
            let content = lock.descendants(matching: .any)
            XCTAssertFalse(content["live-activity-bpm"].firstMatch.exists)
            XCTAssertFalse(content["live-activity-zone-meter"].firstMatch.exists)
            XCTAssertEqual(content["live-activity-sport"].firstMatch.label, "Boxing")
            XCTAssertEqual(content["live-activity-status"].firstMatch.label, "Ended")
            XCTAssertEqual(content["live-activity-note"].firstMatch.label, note)
            XCTAssertEqual(lock.frame.height, liveHeight, accuracy: 0.5)
            XCTAssertTrue(lock.staticTexts["23:14"].exists)
            XCTAssertTrue(lock.staticTexts[strain].exists)
            XCTAssertTrue(lock.staticTexts["146"].exists)
            print("LIVE_ENDED_HEIGHT \(preview)=\(lock.frame.height) live=\(liveHeight)")
            capture("live-ended-\(preview)", app: app)

            scrollPage(app, up: true)
            let island = elements["live-island-preview"].firstMatch
            let compact = island.descendants(matching: .any)
            XCTAssertEqual(compact["live-island-bpm"].firstMatch.label, "Ended")
            XCTAssertEqual(compact["live-island-minimal"].firstMatch.label, "Ended")
            XCTAssertTrue(island.staticTexts["23:14"].firstMatch.exists)
            let expanded = compact["live-island-expanded"].firstMatch
            XCTAssertEqual(expanded.descendants(matching: .any)["live-activity-sport"].firstMatch.label, "Boxing")
            XCTAssertFalse(expanded.descendants(matching: .any)["live-activity-note"].firstMatch.exists)
            capture("live-ended-\(preview)-island", app: app)
            app.terminate()
        }

        app.launchArguments = ["-GHealthWidgetPreview", "live_ended", "-GHealthHostName", "long"]
        app.launch()
        XCTAssertTrue(lock.waitForExistence(timeout: 15))
        XCTAssertEqual(lock.descendants(matching: .any)["live-activity-note"].firstMatch.label,
                       "Saved on your phone. Band Strain comes from Studio rack servers in the spare bedroom.")
        XCTAssertEqual(lock.frame.height, liveHeight, accuracy: 0.5)
        capture("live-ended-long", app: app)
        app.terminate()
    }

    /// More names the host, offline copy names it, and no name falls back to "your ghoops host" (host-name-spec §6.3).
    @MainActor func testHostName() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let elements = app.descendants(matching: .any)
        func openMore(_ arguments: [String]) -> XCUIElement {
            app.launchArguments = arguments
            app.launch()
            XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 15))
            app.buttons["tab-more"].tap()
            XCTAssertTrue(elements["more-screen"].waitForExistence(timeout: 5))
            let row = elements["host-name"].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["HOST"].exists)
            return row
        }
        func offlineTrend(_ placeholder: String) {
            app.buttons["tab-trends"].tap()
            XCTAssertTrue(elements["trends-screen"].waitForExistence(timeout: 5))
            app.buttons["range-6M"].tap()
            XCTAssertTrue(app.staticTexts[placeholder].waitForExistence(timeout: 5))
        }

        var row = openMore(["-GHealthFixture", "fresh"])
        XCTAssertEqual(row.label, "Name, Studio")
        let oneLine = row.frame.height
        capture("host-more", app: app)
        app.terminate()

        row = openMore(["-GHealthFixture", "offline"])
        XCTAssertEqual(row.label, "Name, Studio")
        offlineTrend("Needs a connection to Studio")
        app.terminate()

        row = openMore(["-GHealthFixture", "offline", "-GHealthHostName", "none"])
        XCTAssertEqual(row.label, "Name, unknown")
        offlineTrend("Needs a connection to your ghoops host")
        app.terminate()

        row = openMore(["-GHealthFixture", "fresh", "-GHealthHostName", "long"])
        XCTAssertEqual(row.label, "Name, Studio rack servers in the spare bedroom")
        XCTAssertEqual(row.frame.height, oneLine, accuracy: 0.5)
        capture("host-long-more", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "unpaired"]
        app.launch()
        XCTAssertTrue(elements["pairing-screen"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Pair with your host"].exists)
        XCTAssertTrue(app.staticTexts["On your host, run ghoops pair. Then scan the code it shows."].exists)
        app.terminate()
    }

    /// widgets-redesign-spec §6 and §12: the Ridge Live Activity in each state, its status words, the trail, and its height.
    @MainActor func testRidgeLiveActivity() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let elements = app.descendants(matching: .any)
        var heights: [String: Double] = [:]
        for (preview, status, trail) in [
            ("live", "Zone 4", true), ("live_target", "Zone 4", true), ("live_no_zone", "Zone unknown", true),
            ("live_no_hr", "No heart rate", true), ("live_stale", "Reconnecting", true), ("live_paused", "Zone 4", true),
            ("live_ended", "Ended", false)
        ] {
            app.launchArguments = ["-GHealthWidgetPreview", preview]
            app.launch()
            let lock = elements["live-activity-view"].firstMatch
            XCTAssertTrue(lock.waitForExistence(timeout: 15))
            let content = lock.descendants(matching: .any)
            XCTAssertEqual(content["live-activity-status"].firstMatch.label, status)
            XCTAssertEqual(content["live-activity-trail"].firstMatch.exists, trail)
            XCTAssertFalse(content["live-activity-zone-meter"].firstMatch.exists)
            if preview == "live_target" {
                XCTAssertTrue(lock.staticTexts["EST. DAY STRAIN"].exists && lock.staticTexts["TARGET"].exists)
            }
            if preview == "live_ended" {
                let note = content["live-activity-note"].firstMatch.label
                XCTAssertEqual(note, "Saved on your phone. Band Strain comes from Studio.")
                print("RIDGE_LIVE_ENDED_NOTE \(note)")
            }
            let measured = Double(content["live-activity-height"].firstMatch.label) ?? .infinity
            heights[preview] = measured
            XCTAssertLessThanOrEqual(measured, 160)
            XCTAssertEqual(lock.frame.height, measured, accuracy: 0.5)
            capture("ridge-live-\(preview)", app: app)
            scrollPage(app, up: true)
            XCTAssertTrue(elements["live-island-expanded"].firstMatch.exists)
            XCTAssertTrue(elements["live-island-minimal"].firstMatch.exists)
            capture("ridge-live-\(preview)-island", app: app)
            app.terminate()
        }
        print("RIDGE_LIVE_HEIGHTS \(heights.sorted { $0.key < $1.key })")
        XCTAssertEqual(heights.values.max()!, heights.values.min()!, accuracy: 0.5)
    }

    @MainActor func testLiveHeartStates() {
        continueAfterFailure = false
        let app = XCUIApplication()
        var heights: [CGFloat] = []
        for (preview, bpm, status, chip) in [
            ("live", "158 bpm", "Zone 4", "Live"),
            ("live_target", "161 bpm", "Zone 4", "Live"),
            ("live_no_zone", "158 bpm", "Zone unknown", "Live"),
            ("live_no_hr", "No heart rate", "No heart rate", "No heart rate"),
            ("live_stale", "159 bpm, reconnecting", "Reconnecting", "Reconnecting"),
            ("live_paused", "158 bpm", "Zone 4", "Live")
        ] {
            app.launchArguments = ["-GHealthWidgetPreview", preview]
            app.launch()
            XCTAssertTrue(app.descendants(matching: .any)["live-widget-preview"].waitForExistence(timeout: 15))
            let lock = app.descendants(matching: .any)["live-activity-view"].firstMatch
            XCTAssertTrue(lock.exists)
            XCTAssertEqual(lock.descendants(matching: .any)["live-activity-bpm"].firstMatch.label, bpm)
            XCTAssertEqual(lock.descendants(matching: .any)["live-activity-status"].firstMatch.label, status)
            if preview != "live_target" { heights.append(lock.frame.height) }
            print("LIVE_HEART_HEIGHT \(preview)=\(lock.frame.height)")
            capture("live-hr-\(preview)", app: app)
            scrollPage(app, up: true)
            XCTAssertEqual(app.descendants(matching: .any)["live-island-bpm"].firstMatch.label, bpm)
            XCTAssertEqual(app.descendants(matching: .any)["live-island-minimal"].firstMatch.label, chip)
            let expanded = app.descendants(matching: .any)["live-island-expanded"].firstMatch
            XCTAssertTrue(expanded.exists)
            let expandedStatus = expanded.descendants(matching: .any)["live-activity-status"].firstMatch
            // The Ridge expanded island always shows the status beside the estimate (widgets-redesign-spec §6.3).
            XCTAssertTrue(expandedStatus.exists)
            XCTAssertEqual(expandedStatus.label, status)
            capture("live-hr-\(preview)-island", app: app)
            app.terminate()
        }
        XCTAssertEqual(heights.max()!, heights.min()!, accuracy: 0.5)
        let elements = app.descendants(matching: .any)
        for (fixture, seed, chip) in [
            ("engine_none", "boxing_23m", "Live"),
            ("fresh", "stale", "Reconnecting"),
            ("fresh", "no_hr", "No heart rate"),
            ("fresh", "boxing_23m", "Live"),
            ("fresh", "paused", "Live")
        ] {
            app.launchArguments = ["-GHealthFixture", fixture, "-GHealthLiveFixture", seed]
            app.launch()
            XCTAssertTrue(elements["activity-live-screen"].waitForExistence(timeout: 15))
            XCTAssertEqual(elements["activity-hr-state"].firstMatch.label, chip)
            switch (fixture, seed) {
            case ("engine_none", _):
                XCTAssertNotNil(elements["activity-bpm"].firstMatch.label.range(of: "^[0-9]{2,3} bpm$", options: .regularExpression))
                XCTAssertEqual(elements["activity-zone-label"].firstMatch.label, "Zone unknown")
                for id in ["activity-zone-range", "activity-zones45", "activity-strain"] {
                    XCTAssertEqual(elements[id].firstMatch.label, "—")
                }
                XCTAssertEqual(elements["activity-ring-caption"].firstMatch.label, "Strain needs Studio")
                capture("live-hr-app-no-zone", app: app)
            case (_, "stale"):
                XCTAssertEqual(elements["activity-bpm"].firstMatch.label, "159 bpm, reconnecting")
                XCTAssertEqual(elements["activity-zone-label"].firstMatch.label, "Zone 4")
                XCTAssertNotNil(elements["activity-zones45"].firstMatch.label.range(of: "^[0-9]+:[0-9]{2}$", options: .regularExpression))
                capture("live-hr-app-stale", app: app)
            case (_, "no_hr"):
                XCTAssertEqual(elements["activity-bpm"].firstMatch.label, "No heart rate")
                XCTAssertEqual(elements["activity-zone-label"].firstMatch.label, "Zone unknown")
                XCTAssertEqual(elements["activity-zones45"].firstMatch.label, "—")
                XCTAssertEqual(elements["activity-ring-caption"].firstMatch.label, "Est. Activity Strain")
                capture("live-hr-app-no-hr", app: app)
            case (_, "boxing_23m"):
                XCTAssertNotNil(elements["activity-zone-label"].firstMatch.label.range(of: "^Zone [0-5]$", options: .regularExpression))
                XCTAssertNotNil(elements["activity-zones45"].firstMatch.label.range(of: "^[0-9]+:[0-9]{2}$", options: .regularExpression))
                app.buttons["activity-minimise"].tap()
                XCTAssertTrue(app.buttons["activity-live-row"].waitForExistence(timeout: 5))
                XCTAssertTrue(app.buttons["activity-live-row"].label.contains("estimated activity strain"))
                XCTAssertTrue(app.buttons["activity-live-row"].label.hasSuffix(" bpm"))
            default:
                XCTAssertEqual(elements["activity-ring-caption"].firstMatch.label, "Paused")
            }
            app.terminate()
        }
    }

    @MainActor func testStrainTarget() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.buttons["strain-link"].waitForExistence(timeout: 15))
        app.buttons["strain-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["strain-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Today's target is 13.7 to 16.7 for high recovery. The target is ghoops' own rule of thumb, not a published method. You are below it.")).firstMatch.exists)
        reveal(app.staticTexts["insight-text"], in: app)
        capture("strain-complete-insight", app: app)
        app.terminate()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthLiveFixture", "boxing_23m"]
        app.launch()
        let target = app.descendants(matching: .any)["activity-target"]
        XCTAssertTrue(target.waitForExistence(timeout: 15))
        XCTAssertEqual(app.staticTexts["activity-target-range"].label, "13.7–16.7")
        XCTAssertTrue(app.descendants(matching: .any)["activity-target-within"].exists)
        XCTAssertNotNil(app.staticTexts["activity-target-estimate"].label.range(of: #"^1[3-6]\.[0-9]$"#, options: .regularExpression))
        let note = "From your band's last sync at 14:08"
        XCTAssertEqual(app.staticTexts["activity-target-note"].label, note)
        XCTAssertTrue(target.label.hasSuffix(". \(note)."))
        capture("honest-live-target-sync", app: app)
        app.terminate()
    }

    @MainActor func testLoadAwareStrainTargetShowsMacRange() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "strain_load"]
        app.launch()
        XCTAssertTrue(app.buttons["strain-link"].waitForExistence(timeout: 15))
        app.buttons["strain-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["strain-screen"].waitForExistence(timeout: 5))
        let insight = app.staticTexts["insight-text"]
        reveal(insight, in: app)
        XCTAssertTrue(insight.label.hasPrefix("Today's target is 2.7 to 5.7"))
        XCTAssertTrue(insight.label.contains("You are above it."))
        capture("strain-load-insight", app: app)
        app.terminate()
    }

    @MainActor func testSparseStrainShowsScoreAndCoverageWithoutTargetVerdict() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "strain_sparse"]
        app.launch()
        XCTAssertTrue(app.buttons["strain-link"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts["Low data"].exists)
        XCTAssertEqual(app.buttons["strain-link"].label, "Strain, 0.2 of 21, light, low data")
        app.buttons["strain-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["strain-screen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Strain, 0.2 of 21")).firstMatch.exists)
        XCTAssertFalse(app.buttons["contributor-strength"].exists)
        let insight = app.staticTexts["insight-text"]
        reveal(insight, in: app)
        XCTAssertTrue(insight.label.contains("target is"))
        XCTAssertTrue(insight.label.contains("of the day's heart rate"))
        XCTAssertFalse(insight.label.contains("You finished"))
        XCTAssertFalse(insight.label.contains("You are"))
        capture("strain-sparse-insight", app: app)
        app.terminate()
    }

    @MainActor func testTonightsSleep() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
        app.buttons["sleep-link"].tap()
        reveal(app.descendants(matching: .any)["tonight-card"], in: app)
        XCTAssertEqual(app.staticTexts["tonight-need"].label, "8:03")
        XCTAssertEqual(app.staticTexts["tonight-wake"].label, "07:07")
        XCTAssertEqual(app.descendants(matching: .any)["tonight-goal-100"].firstMatch.label, "100 percent of need: 8 hours 48 minutes in bed, bed by 22:19")
        app.buttons["tonight-info"].tap()
        let inBed = app.descendants(matching: .any)["plan-in-bed"]
        XCTAssertTrue(inBed.waitForExistence(timeout: 5))
        XCTAssertEqual(inBed.value as? String, "8:48")
        XCTAssertEqual(app.descendants(matching: .any)["need-total"].value as? String, "8:03")
        XCTAssertEqual(app.descendants(matching: .any)["plan-asleep"].value as? String, "8:03")
        XCTAssertEqual(app.descendants(matching: .any)["plan-awake"].value as? String, "+0:45")
        XCTAssertEqual(app.descendants(matching: .any)["plan-window"].label, "Bed by 22:19, wake at 07:07, 8 hours 48 minutes in bed")
        app.buttons["plan-goal-85"].tap()
        XCTAssertTrue(app.buttons["plan-goal-85"].isSelected)
        XCTAssertEqual(inBed.value as? String, "7:30")
        XCTAssertEqual(app.descendants(matching: .any)["plan-asleep"].value as? String, "6:51")
        XCTAssertEqual(app.descendants(matching: .any)["plan-awake"].value as? String, "+0:39")
        XCTAssertEqual(app.descendants(matching: .any)["plan-window"].label, "Bed by 23:37, wake at 07:07, 7 hours 30 minutes in bed")
        app.terminate()
    }

    @MainActor func testCompositeSleepPerformance() throws {
        continueAfterFailure = false
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "snapshot_composite", withExtension: "json"))
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let sleep = try XCTUnwrap(body["sleep"] as? [String: Any])
        let version = try XCTUnwrap(sleep["score_version"] as? String)
        let app = XCUIApplication()

        for set in ["composite", "fresh"] {
            let composite = set == "composite"
            let score = composite ? 84 : 93
            app.launchArguments = ["-GHealthFixture", set]
            app.launch()
            let homeDial = app.buttons["sleep-link"]
            XCTAssertTrue(homeDial.waitForExistence(timeout: 15))
            XCTAssertEqual(homeDial.label, "Sleep, \(score) percent")
            capture("\(set)-home", app: app)

            homeDial.tap()
            XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 5))
            let detailDial = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Sleep, \(score) percent")).firstMatch
            XCTAssertTrue(detailDial.isHittable)
            let hours = app.buttons["contributor-sleep_performance"]
            XCTAssertEqual(hours.label, "HOURS VS. NEEDED, \(composite ? 94 : 93)%, optimal")
            if composite {
                XCTAssertEqual(app.staticTexts["insight-text"].label, "Your Sleep Performance is sufficient. You got 7:24 of the 7:52 you needed. Changes in when you slept and woke, plus time awake in bed, lowered it.")
            }
            capture("\(set)-sleep", app: app)

            app.buttons["info-button"].tap()
            let total = app.descendants(matching: .any)["sleep-performance-total"]
            let hoursScale = app.descendants(matching: .any)["scale-hours"]
            reveal(total, in: app)
            XCTAssertEqual(total.value as? String, "\(score)%")
            if composite {
                for (label, value) in [
                    ("Hours vs. needed, 94% · 70% weight", "+65.8"),
                    ("Consistency, 52% · 15% weight", "+7.8"),
                    ("Efficiency, 84% · scores 70 · 15% weight", "+10.5")
                ] {
                    let row = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
                    XCTAssertEqual(row.value as? String, value)
                }
                capture("composite-sleep-sheet", app: app)
                let scale = app.descendants(matching: .any)["scale-sleep-performance"]
                XCTAssertTrue(scale.label.hasPrefix("Sleep performance, 84%."))
                XCTAssertTrue(scale.label.hasSuffix("Today: Sufficient"))
                XCTAssertTrue(hoursScale.label.hasPrefix("Hours vs. needed, 94%."))
                reveal(app.staticTexts["Score version \(version)"], in: app)
                capture("composite-sleep-scales", app: app)
            } else {
                reveal(hoursScale, in: app)
                XCTAssertTrue(hoursScale.label.hasPrefix("Hours vs. needed, 93%."))
                capture("fresh-sleep-sheet", app: app)
            }
            app.buttons["sheet-close"].tap()
            app.buttons["back-button"].tap()

            let tile = app.buttons["tile-sleep_performance"]
            reveal(tile, in: app)
            if composite {
                XCTAssertEqual(tile.label, "Sleep Performance, 84%, versus prior 30 days average 86%")
            }
            capture("\(set)-home-dashboard", app: app)
            if composite {
                tile.tap()
                let summary = app.staticTexts["Your average sleep performance over these 7 days was 86%. 6 of 7 days have data."]
                XCTAssertTrue(summary.waitForExistence(timeout: 10))
            }
            app.terminate()
        }

        app.launchArguments = ["-GHealthWidgetPreview", "composite"]
        app.launch()
        let widgetScore = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Sleep, 84%")).firstMatch
        XCTAssertTrue(widgetScore.waitForExistence(timeout: 15))
        app.terminate()
    }

    @MainActor func testHonestSleepAndHealthReadMacVitals() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "honest"]
        app.launch()

        let monitor = app.buttons["monitor-health-link"]
        XCTAssertTrue(monitor.waitForExistence(timeout: 15))
        XCTAssertTrue(monitor.label.contains("mostly in range, 5 of 6 metrics"), monitor.label)
        monitor.tap()
        let status = app.descendants(matching: .any)["health-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.label.hasPrefix("MOSTLY IN RANGE, Non-REM heart rate was above its typical range last night."), status.label)
        let oxygen = app.buttons["vital-spo2"]
        XCTAssertTrue(oxygen.label.contains("96.4 percent"), oxygen.label)
        XCTAssertTrue(oxygen.label.contains("95.8% to 97.6%"), oxygen.label)

        app.buttons["tab-home"].tap()
        app.buttons["sleep-link"].tap()
        app.buttons["info-button"].tap()
        XCTAssertTrue(app.buttons["sheet-close"].waitForExistence(timeout: 5))
        for section in ["SLEEPING HEART RATE", "BLOOD OXYGEN", "OVERNIGHT HRV"] {
            reveal(app.staticTexts[section], in: app)
            XCTAssertTrue(app.staticTexts[section].isHittable)
        }
        let deepSleepHRV = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value == %@", "Deep sleep HRV", "61 ms")).firstMatch
        XCTAssertTrue(deepSleepHRV.exists)

        app.buttons["sheet-close"].tap()
        let chart = app.descendants(matching: .any)["hypnogram"]
        reveal(chart, in: app)
        XCTAssertTrue((chart.value as? String)?.contains("Fitbit resting heart rate, 56 beats per minute") == true)
    }

    @MainActor func testHonestComparisonsAndTrendsUseDayStatus() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "honest"]
        app.launch()
        XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))

        let hrv = app.buttons["tile-hrv"]
        reveal(hrv, in: app)
        XCTAssertTrue(hrv.label.contains("54 ms, same versus"), hrv.label)
        let heartRate = app.buttons["tile-non_rem_hr"]
        reveal(heartRate, in: app)
        XCTAssertTrue(heartRate.label.contains("59 bpm, up versus"), heartRate.label)
        let steps = app.buttons["tile-steps"]
        reveal(steps, in: app)
        XCTAssertEqual(steps.label, "Steps, 6,904, versus prior 30 days average 8,190")
        capture("honest-home-dashboard", app: app)

        reveal(hrv, in: app)
        hrv.tap()
        XCTAssertTrue(app.staticTexts["Your 7-day HRV average is within your usual range. 6 of 7 days have data."].waitForExistence(timeout: 5))
        let chart = app.descendants(matching: .any)["trend-chart"]
        let key = app.staticTexts["Not final: in progress, calibrating or low data"]
        XCTAssertFalse(key.exists)
        capture("honest-trends-hrv", app: app)

        app.buttons["back-button"].tap()
        app.buttons["tab-trends"].tap()
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
        XCTAssertTrue((chart.value as? String)?.contains("7 Mar, 10 Mar") == true)
        capture("honest-trends-recovery", app: app)
        app.buttons["metric-picker"].tap()
        let strain = app.buttons["metric-strain"]
        reveal(strain, in: app)
        strain.tap()
        let average = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Your average day strain over these 7 days was 11.3.")).firstMatch
        XCTAssertTrue(average.waitForExistence(timeout: 5))
        XCTAssertTrue(average.label.contains("Today is still in progress and isn't in the average."))
        XCTAssertTrue(key.exists)
        XCTAssertTrue((chart.value as? String)?.contains("7 Mar, 10 Mar") == true)
        capture("honest-trends-strain", app: app)

        app.buttons["range-M"].tap()
        let month = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "That's about the same as the 30 days before.")).firstMatch
        XCTAssertTrue(month.waitForExistence(timeout: 5))
        capture("honest-trends-strain-month", app: app)

        app.terminate()
        app.launch()
        let strainDial = app.buttons["strain-link"]
        XCTAssertTrue(strainDial.waitForExistence(timeout: 15))
        strainDial.tap()
        let weekly = app.buttons["weekly-trend-strain"]
        reveal(weekly, in: app)
        XCTAssertTrue(key.exists)
        capture("honest-weekly-strain", app: app)
    }

    @MainActor func testHonestWorkoutUsesMacComparison() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "honest"]
        app.launch()
        XCTAssertTrue(app.buttons["date-prev"].waitForExistence(timeout: 15))
        app.buttons["date-prev"].tap()

        let walk = app.buttons["workout-link-7000000000000000001"]
        reveal(walk, in: app)
        walk.tap()
        let note = app.staticTexts["workout-comparison-note"]
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        XCTAssertEqual(note.label, "Compared with your usual Walking: 14 sessions in the last 90 days. A higher heart rate isn't better or worse on its own.")
        let strain = app.descendants(matching: .any)["workout-comparison-strain"]
        let averageHR = app.descendants(matching: .any)["workout-comparison-hr"]
        XCTAssertEqual(strain.label, "0.8 above usual")
        XCTAssertEqual(averageHR.label, "6 bpm above usual")
        let screenshot = try XCTUnwrap(app.screenshot().image.cgImage)
        let scale = CGFloat(screenshot.width) / app.frame.width
        let mark = CGPoint(x: averageHR.frame.minX + 12, y: averageHR.frame.midY)
        let ink = try Self.pixel(screenshot, at: mark, scale: scale)
        XCTAssertEqual(ink.red, 0.52, accuracy: 0.04)
        XCTAssertEqual(ink.green, ink.red, accuracy: 0.02)
        XCTAssertEqual(ink.blue, ink.red, accuracy: 0.02)
        capture("honest-workout", app: app)

        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
        let kickboxing = app.buttons["workout-link-7000000000000000002"]
        reveal(kickboxing, in: app)
        kickboxing.tap()
        XCTAssertTrue(app.staticTexts["AVERAGE HR"].waitForExistence(timeout: 5))
        XCTAssertFalse(strain.exists)
        XCTAssertFalse(averageHR.exists)
        XCTAssertFalse(note.exists)
        capture("honest-workout-no-comparison", app: app)
    }

    @MainActor func testExplanationSheets() {
        continueAfterFailure = false
        var defaultHeights: [String: CGFloat] = [:]
        for accessibility in [false, true] {
            let size = accessibility ? "-ax5" : ""
            let app = XCUIApplication()
            app.launchArguments = ["-GHealthFixture", "fresh"] + (accessibility ? ["-GHealthAccessibility5", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : [])
            app.launch()
            XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
            app.buttons["sleep-link"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["sleep-screen"].waitForExistence(timeout: 5))
            app.buttons["info-button"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["plan-in-bed"].waitForExistence(timeout: 5))
            capture("sheets-sleep-1\(size)", app: app)
            for page in 2...4 {
                scrollPage(app, up: true)
                capture("sheets-sleep-\(page)\(size)", app: app)
            }
            for text in ["Sleep stages come from your band and are estimates.", "Past days are recalculated when Google updates your data or a ghoops setting changes."] {
                let note = app.staticTexts[text]
                reveal(note, in: app)
                XCTAssertTrue(note.isHittable)
                if accessibility { XCTAssertGreaterThan(note.frame.height, defaultHeights[text] ?? .infinity) }
                else { defaultHeights[text] = note.frame.height }
            }
            capture("sheets-sleep-honesty\(size)", app: app)
            let night = app.descendants(matching: .any)["night-window"]
            XCTAssertEqual(night.label, "Bedtime 23:12, wake 06:29, 7 hours 17 minutes in bed")
            XCTAssertEqual(app.descendants(matching: .any)["scale-hours"].label, "Hours vs. needed, 93%. Poor 0–69%, Sufficient 70–84%, Optimal 85–100%. Today: Optimal")
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", "the middle 50% of your last 30 nights with sleep stages (shown after 7 such nights).")).firstMatch.exists)
            app.buttons["sheet-close"].tap()
            app.buttons["back-button"].tap()
            app.buttons["recovery-link"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["recovery-screen"].waitForExistence(timeout: 5))
            app.buttons["info-button"].tap()
            let total = app.descendants(matching: .any)["recovery-total"]
            XCTAssertTrue(total.waitForExistence(timeout: 5))
            XCTAssertEqual(total.value as? String, "73")
            let hrv = app.descendants(matching: .any)["recovery-hrv"]
            XCTAssertEqual(hrv.label, "HRV, 56 ms · usual 52 · 55% weight")
            XCTAssertEqual(hrv.value as? String, "+42.1")
            XCTAssertEqual(app.descendants(matching: .any)["recovery-non-rem-hr"].value as? String, "+10.1")
            XCTAssertEqual(app.descendants(matching: .any)["recovery-sleep"].value as? String, "+23.3")
            XCTAssertFalse(app.descendants(matching: .any)["recovery-inputs"].exists)
            XCTAssertTrue(app.descendants(matching: .any)["scale-recovery"].label.hasSuffix("Today: High"))
            capture("sheets-recovery-1\(size)", app: app)
            scrollPage(app, up: true)
            capture("sheets-recovery-2\(size)", app: app)
            let revision = app.staticTexts["Past days are recalculated when Google updates your data or a ghoops setting changes."]
            reveal(revision, in: app)
            XCTAssertTrue(revision.isHittable)
            if accessibility { XCTAssertGreaterThan(revision.frame.height, defaultHeights[revision.label] ?? .infinity) }
            else { defaultHeights[revision.label] = revision.frame.height }
            capture("sheets-recovery-honesty\(size)", app: app)
            app.buttons["sheet-close"].tap()
            app.buttons["back-button"].tap()
            app.buttons["strain-link"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["strain-screen"].waitForExistence(timeout: 5))
            let strength = app.staticTexts["Workouts recorded or started as strength."]
            reveal(strength, in: app)
            XCTAssertTrue(strength.isHittable)
            for _ in 0..<4 { scrollPage(app, up: false) }
            app.buttons["info-button"].tap()
            let window = app.descendants(matching: .any)["strain-window"]
            XCTAssertTrue(window.waitForExistence(timeout: 5))
            XCTAssertEqual(window.label, "From 06:29 to 14:08, heart rate recorded 100%")
            capture("sheets-strain-1\(size)", app: app)
            for (key, text) in [
                ("wrist", "Wrist heart rate can read low in boxing and weightlifting, so Strain and zones may be low."),
                ("max", "Age-based maximums can be well off for one person. Set yours on Studio."),
                ("scale", "Strain uses Banister's published heart-rate formula, on a scale ghoops set from public examples. It isn't WHOOP's Strain."),
                ("revision", "Past days are recalculated when Google updates your data or a ghoops setting changes.")
            ] {
                let note = app.staticTexts[text]
                XCTAssertTrue(note.exists)
                reveal(note, in: app)
                XCTAssertTrue(note.isHittable)
                if accessibility { XCTAssertGreaterThan(note.frame.height, defaultHeights[text] ?? .infinity) }
                else { defaultHeights[text] = note.frame.height }
                capture("sheets-strain-honesty-\(key)\(size)", app: app)
            }
            XCTAssertTrue(app.descendants(matching: .any)["scale-strain"].label.hasSuffix("Today: Moderate"))
            app.terminate()
        }
    }


    @MainActor func testHonestMissingInputsAndDeviceStatus() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let battery = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Band battery ")).firstMatch
        for set in ["fresh", "stale", "honest_missing"] {
            app.launchArguments = ["-GHealthFixture", set]
            app.launch()
            XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
            XCTAssertEqual(battery.exists, set != "stale")
            capture("honesty-battery-\(set)", app: app)
            app.terminate()
        }
        app.launchArguments = ["-GHealthFixture", "honest_dials"]
        app.launch()
        XCTAssertTrue(app.buttons["strain-link"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts["No skin temp"].exists)
        XCTAssertFalse(app.staticTexts["Based on 72%"].exists)
        XCTAssertEqual(app.buttons["recovery-link"].label, "Recovery, 73 percent, high, no skin temp")
        XCTAssertEqual(app.buttons["strain-link"].label, "Strain, 12.8 of 21, moderate, based on 72%, so far")
        capture("honest-home-dials", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "honest_missing"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-health"].waitForExistence(timeout: 15))
        app.buttons["tab-health"].tap()
        let skin = app.buttons["vital-skin_temp_deviation"]
        reveal(skin, in: app)
        XCTAssertTrue(skin.label.hasPrefix("Skin temp vs usual, "))
        XCTAssertFalse(skin.label.contains("within"))
        XCTAssertTrue(skin.label.contains("typical range"))
        XCTAssertTrue(app.staticTexts["SKIN TEMP VS USUAL"].exists)
        XCTAssertFalse(app.staticTexts["SKIN TEMP"].exists)
        capture("honesty-skin-position-missing", app: app)
        app.buttons["tab-home"].tap()
        app.buttons["sleep-link"].tap()
        let recent = app.descendants(matching: .any)["need-strain"]
        reveal(recent, in: app)
        XCTAssertEqual(recent.value as? String, "—")
        XCTAssertEqual(app.descendants(matching: .any)["need-debt"].label, "Sleep debt, From 2 nights")
        capture("honesty-need-missing", app: app)
        for _ in 0..<4 { scrollPage(app, up: false) }
        app.buttons["info-button"].tap()
        XCTAssertTrue(app.buttons["sheet-close"].waitForExistence(timeout: 5))
        let sheet = app.scrollViews.containing(.button, identifier: "sheet-close").element
        XCTAssertEqual(sheet.descendants(matching: .any)["need-strain"].value as? String, "—")
        XCTAssertEqual(sheet.descendants(matching: .any)["need-debt"].label, "Sleep debt, From 1 nights")
        capture("honesty-plan-missing", app: app)
        app.buttons["sheet-close"].tap()
        app.buttons["back-button"].tap()
        let workout = app.buttons["workout-link-7000000000000000002"]
        reveal(workout, in: app)
        workout.tap()
        let wrist = app.staticTexts["Wrist heart rate can read low in boxing and weightlifting, so Strain and zones may be low."]
        reveal(wrist, in: app)
        XCTAssertTrue(wrist.isHittable)
        capture("honesty-strength-wrist", app: app)
        app.terminate()
    }

    @MainActor func testEngineNumbersFromMac() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for odd in [true, false] {
            app.launchArguments = ["-GHealthFixture", odd ? "engine_odd" : "engine_none"]
            app.launch()
            XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 15))
            app.buttons["recovery-link"].tap()
            XCTAssertTrue(app.staticTexts[odd ? "vs. prior 28 days" : "vs. prior 30 days"].exists)
            app.buttons["info-button"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["recovery-total"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.descendants(matching: .any)["scale-recovery"].label, odd ? "Low 0–39, Medium 40–69, High 70–100. Today: High" : "Low —, Medium —, High —. Today: High")
            XCTAssertTrue(app.staticTexts[odd ? "Breathing rate and skin temperature only subtract, up to 8 points each, when they run above usual." : "Breathing rate and skin temperature only subtract when they run above usual."].exists)
            XCTAssertTrue(app.staticTexts[odd ? "4 nights to start · 12 for full confidence" : "7 nights to start · 14 for full confidence"].exists)
            capture(odd ? "engine-odd-recovery" : "engine-none-recovery", app: app)
            app.buttons["sheet-close"].tap()
            app.buttons["back-button"].tap()
            if odd {
                app.buttons["strain-link"].tap()
                app.buttons["info-button"].tap()
                XCTAssertTrue(app.descendants(matching: .any)["strain-window"].waitForExistence(timeout: 5))
                XCTAssertTrue(app.staticTexts["155–173"].exists)
                capture("engine-odd-strain-zones", app: app)
                for _ in 0..<2 { scrollPage(app, up: true) }
                XCTAssertEqual(app.descendants(matching: .any)["scale-strain"].label, "Light 0–10.9, Moderate 11–15.4, Strenuous 15.5–18.9, All Out 19–21. Today: Moderate")
                capture("engine-odd-strain", app: app)
                app.buttons["sheet-close"].tap()
                app.buttons["back-button"].tap()
            }
            app.buttons["sleep-link"].tap()
            app.buttons["info-button"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["plan-in-bed"].waitForExistence(timeout: 5))
            for _ in 0..<3 { scrollPage(app, up: true) }
            if odd {
                XCTAssertEqual(app.descendants(matching: .any)["scale-hours"].label, "Hours vs. needed, 93%. Poor 0–74%, Sufficient 75–89%, Optimal 90–100%. Today: Optimal")
            }
            XCTAssertEqual(app.descendants(matching: .any)["scale-efficiency"].label, odd ? "Efficiency, 95%. Poor 0–87%, Sufficient 88–92%, Optimal 93–100%. Today: Optimal" : "Efficiency, 95%. Poor —, Sufficient —, Optimal —")
            capture(odd ? "engine-odd-sleep" : "engine-none-sleep", app: app)
            app.terminate()
        }
    }

    @MainActor func testJournalSheetTap() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthClock", "2026-03-10T07:42:00Z", "-GHealthBackground", "ridge"]
        app.launch()
        let journalButton = app.buttons["journal-button"]
        XCTAssertTrue(journalButton.waitForExistence(timeout: 15))
        XCTAssertFalse(app.descendants(matching: .any)["journal-card"].exists)
        capture("journal-moons-home", app: app)

        journalButton.tap()
        let sheet = app.descendants(matching: .any)["journal-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        let dateLabel = sheet.buttons["date-label"]
        XCTAssertEqual(dateLabel.label, "Showing Monday 9 March")
        XCTAssertEqual(sheet.staticTexts["journal-status"].label, "Nothing tapped. A normal night.")

        let alcohol = sheet.switches["journal-habit-alcohol"]
        XCTAssertEqual(alcohol.label, "Alcohol, Mon 9 Mar")
        XCTAssertEqual(alcohol.value as? String, "0")
        XCTAssertFalse(alcohol.isSelected)
        alcohol.tap()
        XCTAssertTrue(alcohol.waitForValue("1", timeout: 5))
        XCTAssertTrue(alcohol.isSelected)
        XCTAssertEqual(sheet.staticTexts["journal-status"].label, "1 tapped")

        alcohol.tap()
        XCTAssertTrue(alcohol.waitForValue("0", timeout: 5))
        XCTAssertFalse(alcohol.isSelected)
        XCTAssertEqual(sheet.staticTexts["journal-status"].label, "Nothing tapped. A normal night.")

        let next = sheet.buttons["date-next"]
        next.tap()
        XCTAssertEqual(dateLabel.label, "Showing today")
        XCTAssertFalse(next.isEnabled)
        sheet.buttons["date-prev"].tap()
        XCTAssertEqual(dateLabel.label, "Showing Monday 9 March")
        dateLabel.tap()
        XCTAssertEqual(dateLabel.label, "Showing today")
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthJournalFixture", "waiting", "-GHealthBackground", "ridge"]
        app.launch()
        XCTAssertTrue(journalButton.waitForExistence(timeout: 15))
        journalButton.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        let lateMeal = sheet.switches["journal-habit-late_meal"]
        lateMeal.tap()
        XCTAssertTrue(lateMeal.waitForValue("1", timeout: 5))
        XCTAssertTrue(sheet.staticTexts["journal-pending"].waitForLabel(containing: "PENDING", timeout: 5))
        XCTAssertTrue(sheet.staticTexts["journal-impact-updating"].exists)
        sheet.buttons["sheet-close"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["pending-changes-banner"].exists)
    }

    @MainActor func testJournalMoonsAligned() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let rows = [
            ["alcohol", "late_caffeine", "late_meal", "screen_in_bed", "stress"],
            ["sick", "travel", "sauna", "cold_exposure", "melatonin"]
        ]

        app.launchArguments = ["-GHealthFixture", "journal_all", "-GHealthClock", "2026-03-10T07:42:00Z", "-GHealthBackground", "ridge"]
        app.launch()
        XCTAssertTrue(app.buttons["journal-button"].waitForExistence(timeout: 15))
        app.buttons["journal-button"].tap()
        let sheet = app.descendants(matching: .any)["journal-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        XCTAssertEqual(sheet.staticTexts["journal-status"].label, "2 tapped")

        for row in rows {
            let frames = row.map { key -> CGRect in
                let control = sheet.switches["journal-habit-\(key)"]
                XCTAssertTrue(control.exists, "Missing journal-habit-\(key)")
                return control.frame
            }
            let base = frames[0]
            for (index, frame) in frames.enumerated() {
                XCTAssertEqual(frame.minY, base.minY, accuracy: 0.5, "Row item \(row[index]) minY drift")
                XCTAssertEqual(frame.height, base.height, accuracy: 0.5, "Row item \(row[index]) height drift")
                XCTAssertEqual(frame.width, base.width, accuracy: 1.0, "Row item \(row[index]) width drift")
            }
        }
        capture("journal-moons-sheet", app: app)

        sheet.switches["journal-habit-alcohol"].tap()
        sheet.switches["journal-habit-screen_in_bed"].tap()
        XCTAssertTrue(sheet.staticTexts["journal-status"].waitForLabel(containing: "Nothing tapped", timeout: 5))
        XCTAssertTrue(sheet.staticTexts["journal-impact-updating"].waitForNonExistence(timeout: 5))
        capture("journal-moons-empty", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "journal_all", "-GHealthClock", "2026-03-10T07:42:00Z", "-GHealthBackground", "contour"]
        app.launch()
        XCTAssertTrue(app.buttons["journal-button"].waitForExistence(timeout: 15))
        capture("journal-moons-home-contour", app: app)
        app.buttons["journal-button"].tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        capture("journal-moons-sheet-contour", app: app)
        sheet.switches["journal-habit-alcohol"].tap()
        sheet.switches["journal-habit-screen_in_bed"].tap()
        XCTAssertTrue(sheet.staticTexts["journal-status"].waitForLabel(containing: "Nothing tapped", timeout: 5))
        XCTAssertTrue(sheet.staticTexts["journal-impact-updating"].waitForNonExistence(timeout: 5))
        capture("journal-moons-empty-contour", app: app)
        app.terminate()

        for (style, suffix) in [("ridge", ""), ("contour", "-contour")] {
            app.launchArguments = ["-GHealthFixture", "journal_all", "-GHealthClock", "2026-03-10T07:42:00Z", "-GHealthBackground", style,
                                   "-GHealthAccessibility5", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
            app.launch()
            XCTAssertTrue(app.buttons["journal-button"].waitForExistence(timeout: 15))
            app.buttons["journal-button"].tap()
            XCTAssertTrue(sheet.waitForExistence(timeout: 5))
            let first = sheet.switches["journal-habit-alcohol"].frame
            let second = sheet.switches["journal-habit-late_caffeine"].frame
            XCTAssertGreaterThan(second.minY, first.minY, "At AX5, moons stack vertically")
            XCTAssertEqual(second.minX, first.minX, accuracy: 1, "At AX5, moons share one column")
            capture("journal-moons-ax5\(suffix)", app: app)
            app.terminate()
        }
    }

    @MainActor func testJournalRecoveryRow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthClock", "2026-03-10T07:42:00Z", "-GHealthBackground", "ridge"]
        app.launch()
        let recovery = app.buttons["recovery-link"]
        XCTAssertTrue(recovery.waitForExistence(timeout: 15))
        recovery.tap()
        let row = app.buttons["recovery-journal"]
        reveal(row, in: app)
        XCTAssertEqual(row.label, "Journal")
        XCTAssertEqual(row.value as? String, "Nothing tapped the night before")
        row.tap()

        let sheet = app.descendants(matching: .any)["journal-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        XCTAssertEqual(sheet.buttons["date-label"].label, "Showing Monday 9 March")
        let impact = sheet.descendants(matching: .any)["journal-impact-card"]
        XCTAssertTrue(impact.staticTexts["10 yes · 18 no"].exists)
        XCTAssertTrue(impact.staticTexts["−33"].exists)
        let unclear = impact.descendants(matching: .any)["journal-impact-unclear"]
        XCTAssertTrue(unclear.label.contains("No clear difference yet."))
        XCTAssertTrue(unclear.label.contains("13 yes, 15 no"))
        let insufficient = impact.descendants(matching: .any)["journal-impact-insufficient"]
        XCTAssertTrue(insufficient.label.contains("Needs more nights."))
        XCTAssertTrue(insufficient.label.contains("4 yes, 24 no"))
        XCTAssertTrue(insufficient.label.contains("Needs 10 of each."))

        let alcohol = sheet.switches["journal-habit-alcohol"]
        alcohol.tap()
        XCTAssertTrue(alcohol.waitForValue("1", timeout: 5))
        sheet.buttons["sheet-close"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
        XCTAssertEqual(row.value as? String, "1 tapped the night before")
    }

    @MainActor func testJournalHidden() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "journal_none"]
        app.launch()
        XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["journal-button"].exists)
        XCTAssertTrue(app.buttons["More and settings"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["journal-card"].exists)
        app.buttons["recovery-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["recovery-screen"].waitForExistence(timeout: 5))
        for _ in 0..<4 { scrollPage(app, up: true) }
        XCTAssertFalse(app.descendants(matching: .any)["recovery-journal"].exists)
    }

    @MainActor func testJournalFirstDay() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "journal_first", "-GHealthClock", "2026-03-10T07:42:00Z", "-GHealthBackground", "ridge"]
        app.launch()
        let journalButton = app.buttons["journal-button"]
        XCTAssertTrue(journalButton.waitForExistence(timeout: 15))
        journalButton.tap()
        let sheet = app.descendants(matching: .any)["journal-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        XCTAssertEqual(sheet.staticTexts["journal-first-day"].label,
                       "Results appear once a habit has 10 mornings after a tapped night and 10 after an untapped one.")
        XCTAssertEqual(sheet.staticTexts["journal-impact-footnote"].label,
                       "Days you didn't tap count as no, from the first day you tap something. Your taps stay on Studio.")
        capture("journal-moons-first", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "journal_first", "-GHealthClock", "2026-03-10T07:42:00Z", "-GHealthBackground", "contour"]
        app.launch()
        XCTAssertTrue(journalButton.waitForExistence(timeout: 15))
        journalButton.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        capture("journal-moons-first-contour", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "engine_none", "-GHealthClock", "2026-03-10T07:42:00Z", "-GHealthBackground", "ridge"]
        app.launch()
        XCTAssertTrue(journalButton.waitForExistence(timeout: 15))
        journalButton.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        let footnote = sheet.staticTexts["journal-impact-footnote"]
        reveal(footnote, in: app)
        XCTAssertEqual(footnote.label, "Days you didn't tap count as no. Associated with, not caused by. Fewer mornings make it less certain.")
        let insufficient = sheet.descendants(matching: .any)["journal-impact-insufficient"]
        XCTAssertFalse(insufficient.label.contains("Needs 10 of each"))
    }

    @MainActor func testBedtimeReminderRow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 15))
        app.buttons["tab-more"].tap()
        let toggle = app.switches["bedtime-reminder-switch"]
        reveal(toggle, in: app)
        XCTAssertEqual(toggle.label, "Bedtime reminder")
        XCTAssertEqual(toggle.value as? String, "0")
        let caption = app.staticTexts["bedtime-reminder-caption"]
        reveal(caption, in: app)
        XCTAssertEqual(caption.label, "A notification 30 minutes before tonight's suggested bedtime.")
        XCTAssertFalse(app.buttons["bedtime-open-settings"].exists)
        capture("bedtime-reminder-more-off", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "fresh", "-bedtime.reminder.enabled", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 15))
        app.buttons["tab-more"].tap()
        reveal(caption, in: app)
        XCTAssertEqual(toggle.value as? String, "1")
        XCTAssertEqual(caption.label, "Tonight's reminder is at 21:49.")
        capture("bedtime-reminder-more-on", app: app)
    }

    @MainActor func testTrendsYearRange() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let chart = app.descendants(matching: .any)["trend-chart"]
        func openYear(_ arguments: [String]) -> XCUIElement {
            app.launchArguments = arguments
            app.launch()
            XCTAssertTrue(app.buttons["tab-trends"].waitForExistence(timeout: 15))
            app.buttons["tab-trends"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["trends-screen"].waitForExistence(timeout: 5))
            let year = app.buttons["range-Y"]
            reveal(year, in: app)
            year.tap()
            XCTAssertTrue(year.isSelected)
            XCTAssertEqual(app.staticTexts["range-label"].label, "MAR 11, 25 - MAR 10, 26")
            XCTAssertFalse(app.buttons["range-prev"].isEnabled)
            return year
        }
        func pick(_ metric: String) {
            app.buttons["metric-picker"].tap()
            let row = app.buttons["metric-\(metric)"]
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            reveal(row, in: app)
            row.tap()
            XCTAssertTrue(chart.waitForExistence(timeout: 5))
        }

        _ = openYear(["-GHealthFixture", "trends_short"])
        pick("hrv")
        reveal(chart, in: app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", " 28 of 365 days have data.")).firstMatch.exists)
        capture("trends-year-hrv", app: app)
        pick("strain")
        reveal(chart, in: app)
        XCTAssertTrue((chart.value as? String ?? "").hasPrefix("Not final: w/c 9 Mar"))
        XCTAssertTrue(app.staticTexts["Not final: in progress, calibrating or low data"].exists)
        capture("trends-year-strain", app: app)
        app.terminate()

        let year = openYear(["-GHealthFixture", "trends_short", "-GHealthAccessibility5"])
        XCTAssertGreaterThan(year.frame.minY, app.staticTexts["AVERAGE"].frame.maxY)
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
        capture("trends-year-ax5", app: app)
        app.terminate()

        _ = openYear(["-GHealthFixture", "fresh"])
        XCTAssertTrue(app.staticTexts["Needs a connection to Studio"].waitForExistence(timeout: 5))
        XCTAssertFalse(chart.exists)
        capture("trends-year-fresh-offline", app: app)
    }

    @MainActor func testRecoveryWeightsFromMac() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "recovery_weights"]
        app.launch()
        XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.buttons["recovery-link"].label, "Recovery, 71 percent, high")
        app.buttons["recovery-link"].tap()
        app.buttons["info-button"].tap()
        let hrv = app.descendants(matching: .any)["recovery-hrv"]
        XCTAssertTrue(hrv.waitForExistence(timeout: 5))
        for (id, label, value) in [
            ("recovery-hrv", "HRV, 56 ms · usual 52 · 40% weight", "+30.6"),
            ("recovery-non-rem-hr", "Non-REM heart rate, 56 bpm · usual 56 · 30% weight", "+15.2"),
            ("recovery-sleep", "Sleep performance, 93% · 30% weight", "+27.9")
        ] {
            let row = app.descendants(matching: .any)[id]
            XCTAssertEqual(row.label, label)
            XCTAssertEqual(row.value as? String, value)
        }
        XCTAssertEqual(app.descendants(matching: .any)["recovery-breathing"].value as? String, "−2.3")
        XCTAssertEqual(app.descendants(matching: .any)["recovery-skin"].value as? String, "0.0")
        XCTAssertEqual(app.descendants(matching: .any)["recovery-total"].value as? String, "71")
        XCTAssertFalse(app.descendants(matching: .any)["recovery-inputs"].exists)
        capture("recovery-weights-sheet", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "recovery_no_weights"]
        app.launch()
        XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 15))
        app.buttons["recovery-link"].tap()
        app.buttons["info-button"].tap()
        XCTAssertTrue(hrv.waitForExistence(timeout: 5))
        XCTAssertEqual(hrv.label, "HRV, 56 ms · usual 52")
        XCTAssertEqual(hrv.value as? String, "—")
        let inputs = app.descendants(matching: .any)["recovery-inputs"]
        XCTAssertEqual(inputs.label, "HRV, non-REM heart rate and sleep, Update ghoops on Studio to see each part")
        XCTAssertEqual(inputs.value as? String, "+75.5")
        XCTAssertEqual(app.descendants(matching: .any)["recovery-total"].value as? String, "73")
        capture("recovery-no-weights-sheet", app: app)
        app.terminate()
    }

    @MainActor func testSportSuggestion() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "parity", "-GHealthParityFixture", "sport"]
        app.launch()
        let boxing = app.buttons["edit-sport-BOXING"]
        XCTAssertTrue(boxing.waitForExistence(timeout: 15))
        XCTAssertTrue(boxing.isSelected)
        XCTAssertEqual(boxing.label, "Boxing, usual on Monday")
        XCTAssertTrue(app.staticTexts["Usual on Mon"].exists)
        let use = app.buttons["edit-sport-use"]
        XCTAssertTrue(use.isEnabled)
        XCTAssertTrue(use.staticTexts["USE BOXING"].exists)
        use.tap()
        XCTAssertTrue(app.buttons["edit-sport-row"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["edit-sport-row"].label.contains("Boxing"))
        XCTAssertTrue(app.buttons["edit-save"].staticTexts["SAVE BOXING"].exists)
        app.buttons["edit-close"].tap()
        XCTAssertTrue(app.buttons["edit-close"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["edit-button"].exists)
        app.terminate()
    }

    @MainActor func testParityScreensTour() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.buttons["strain-link"].waitForExistence(timeout: 15))
        app.buttons["strain-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["strain-screen"].waitForExistence(timeout: 5))
        capture("parity1-strain-target", app: app)
        scrollPage(app, up: true)
        capture("parity1-strain-target-2", app: app)
        app.terminate()
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthLiveFixture", "boxing_23m"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["activity-target"].waitForExistence(timeout: 15))
        capture("parity1-live-target", app: app)
        app.terminate()
        var heights: [CGFloat] = []
        for preview in ["live", "live_target"] {
            app.launchArguments = ["-GHealthWidgetPreview", preview]
            app.launch()
            XCTAssertTrue(app.descendants(matching: .any)["live-widget-preview"].waitForExistence(timeout: 15))
            let view = app.descendants(matching: .any)["live-activity-view"].firstMatch
            XCTAssertTrue(view.exists)
            heights.append(view.frame.height)
            XCTAssertGreaterThan(view.frame.height, 100)
            if preview == "live_target" { capture("parity1-lock-live", app: app) }
            app.terminate()
        }
        print("PARITY_LIVE_ACTIVITY_HEIGHT original=\(heights[0]) target=\(heights[1])")
        XCTAssertLessThanOrEqual(heights[1], heights[0])
        app.launchArguments = ["-GHealthFixture", "fresh"]
        app.launch()
        XCTAssertTrue(app.buttons["sleep-link"].waitForExistence(timeout: 15))
        app.buttons["sleep-link"].tap()
        reveal(app.descendants(matching: .any)["tonight-card"], in: app)
        capture("parity1-sleep-plan", app: app)
        app.buttons["tonight-info"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan-in-bed"].waitForExistence(timeout: 5))
        capture("parity1-sleep-info", app: app)
        app.terminate()
        app.launchArguments = ["-GHealthFixture", "parity", "-GHealthParityFixture", "sport"]
        app.launch()
        XCTAssertTrue(app.buttons["edit-sport-BOXING"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["edit-sport-BOXING"].isSelected)
        capture("parity1-sport-suggest", app: app)
        app.terminate()
        app.launchArguments = ["-GHealthWidgetPreview", "fresh"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["widget-preview"].waitForExistence(timeout: 15))
        reveal(app.descendants(matching: .any)["widget-parity"], in: app)
        capture("parity1-widgets", app: app)
        app.terminate()
    }

    @MainActor func testAddStartCard() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for (key, category) in [
            ("card", ""),
            ("card-ax5", "UICTContentSizeCategoryAccessibilityXXXL"),
            ("card-xl", "UICTContentSizeCategoryXL"),
            ("card-xxl", "UICTContentSizeCategoryXXL"),
            ("card-xxxl", "UICTContentSizeCategoryXXXL")
        ] {
            app.launchArguments = ["-GHealthFixture", "fresh"]
            if !category.isEmpty { app.launchArguments += ["-UIPreferredContentSizeCategoryName", category] }
            if key == "card-ax5" { app.launchArguments += ["-GHealthAccessibility5"] }
            app.launch()
            XCTAssertTrue(app.buttons["activity-open-add"].waitForExistence(timeout: 15))
            let add = app.buttons["activity-open-add"], start = app.buttons["activity-open-picker"]
            reveal(start, in: app)
            let sideBySide = abs(add.frame.minY - start.frame.minY) < 1
            print("ADD START \(key): add=\(add.frame) start=\(start.frame) sideBySide=\(sideBySide)")
            if key == "card" {
                XCTAssertEqual(add.frame.minY, start.frame.minY, accuracy: 1)
                XCTAssertLessThan(add.frame.maxX, start.frame.minX)
                XCTAssertEqual(add.frame.width, start.frame.width, accuracy: 1)
            } else if key == "card-ax5" {
                XCTAssertLessThan(add.frame.maxY, start.frame.minY)
                XCTAssertEqual(add.frame.width, app.frame.width - 58, accuracy: 1)
                XCTAssertEqual(start.frame.width, app.frame.width - 58, accuracy: 1)
            }
            capture("add-start-" + key, app: app)
            if key == "card" {
                start.tap()
                XCTAssertTrue(app.buttons["activity-start"].waitForExistence(timeout: 5))
                XCTAssertFalse(app.buttons["LIVE"].exists)
                XCTAssertEqual(app.staticTexts["start-target-range"].label, "13.7–16.7")
                XCTAssertEqual(app.staticTexts["start-target-value"].label, "12.8")
                capture("add-start-start", app: app)
            }
            app.terminate()
        }
        app.launchArguments = ["-GHealthFixture", "fresh", "-GHealthLiveFixture", "boxing_23m"]
        app.launch()
        XCTAssertTrue(app.buttons["activity-minimise"].waitForExistence(timeout: 15))
        app.buttons["activity-minimise"].tap()
        let end = app.buttons["activity-end-open"]
        reveal(end, in: app)
        XCTAssertEqual(end.label, "End Boxing")
        XCTAssertEqual(end.frame.width, app.frame.width - 58, accuracy: 1)
        XCTAssertFalse(app.buttons["activity-open-add"].exists)
        capture("add-start-card-live", app: app)
        app.terminate()
        app.launchArguments = ["-GHealthFixture", "new_user"]
        app.launch()
        XCTAssertTrue(app.buttons["activity-open-picker"].waitForExistence(timeout: 15))
        reveal(app.buttons["activity-open-picker"], in: app)
        app.buttons["activity-open-picker"].tap()
        XCTAssertTrue(app.buttons["activity-start"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["start-target"].exists)
        app.terminate()
        for odd in [false, true] {
            app.launchArguments = ["-GHealthFixture", "edit"]
            if odd { app.launchArguments += ["-GHealthEditLimits", "odd"] }
            app.launch()
            XCTAssertTrue(app.buttons["back-button"].waitForExistence(timeout: 15))
            app.buttons["back-button"].tap()
            app.buttons["date-label"].tap()
            XCTAssertEqual(app.buttons["date-label"].label, "Showing today")
            app.buttons["date-prev"].tap()
            XCTAssertEqual(app.buttons["date-label"].label, "Showing Wednesday 11 March")
            let add = app.buttons["activity-open-add"]
            reveal(add, in: app)
            XCTAssertEqual(add.frame.width, app.frame.width - 58, accuracy: 1)
            XCTAssertFalse(app.buttons["activity-open-picker"].exists)
            if !odd { capture("add-start-card-past", app: app) }
            add.tap()
            XCTAssertTrue(app.buttons["add-day-2026-03-11"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["add-day-2026-03-11"].isSelected)
            app.buttons["activity-add-close"].tap()
            for _ in 0..<4 {
                if app.buttons["date-prev"].isHittable { break }
                scrollPage(app, up: false)
            }
            for _ in 0..<(odd ? 2 : 3) { app.buttons["date-prev"].tap() }
            XCTAssertEqual(app.buttons["date-label"].label, odd ? "Showing Monday 9 March" : "Showing Sunday 8 March")
            XCTAssertTrue(app.staticTexts["ACTIVITIES"].exists)
            XCTAssertFalse(app.buttons["activity-open-add"].exists)
            XCTAssertFalse(app.buttons["activity-open-picker"].exists)
            app.terminate()
        }
    }

    @MainActor func testAddAcrossMidnight() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for midnight in [false, true] {
            app.launchArguments = ["-GHealthFixture", "edit"]
            if midnight { app.launchArguments += ["-GHealthClock", "2026-03-13T00:40:00Z", "-GHealthMutationMode", "hold"] }
            app.launch()
            XCTAssertTrue(app.buttons["back-button"].waitForExistence(timeout: 15))
            app.buttons["back-button"].tap()
            app.buttons["date-label"].tap()
            XCTAssertEqual(app.buttons["date-label"].label, "Showing today")
            reveal(app.buttons["activity-open-add"], in: app)
            app.buttons["activity-open-add"].tap()
            XCTAssertTrue(app.buttons["add-day-2026-03-12"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["add-day-2026-03-12"].isSelected)
            XCTAssertTrue(app.buttons["add-sport-row"].label.contains("Choose"))
            XCTAssertFalse(app.buttons["add-commit"].isEnabled)
            if !midnight {
                XCTAssertTrue(app.descendants(matching: .any)["add-chart"].waitForExistence(timeout: 5))
                capture("add-start-add", app: app)
                app.terminate()
                continue
            }
            app.buttons["add-sport-row"].tap()
            app.buttons["add-sport-BOXING"].tap()
            app.buttons["add-sport-use"].tap()
            reveal(app.staticTexts["add-end-date"], in: app)
            XCTAssertEqual(app.staticTexts["add-start-date"].label, "Thu 12 Mar")
            XCTAssertEqual(app.staticTexts["add-end-date"].label, "Fri 13 Mar")
            XCTAssertEqual(app.datePickers["add-start"].buttons["Time Picker"].value as? String, "23:40")
            XCTAssertEqual(app.datePickers["add-end"].buttons["Time Picker"].value as? String, "00:40")
            capture("add-start-add-midnight", app: app)
            app.buttons["add-commit"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 5))
            closeRatingAsk(app)
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "23:40 to 00:40")).firstMatch.exists)
            app.buttons["back-button"].tap()
            XCTAssertEqual(app.buttons["date-label"].label, "Showing today")
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "workout-link-goop-")).firstMatch.exists)
            app.terminate()
        }
    }

    @MainActor func testAddActivitySheet() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "add"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["activity-add"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["add-day-2026-03-11"].isSelected)
        XCTAssertTrue(app.buttons["add-effort-row"].label.contains("18:04 to 19:04"))
        XCTAssertTrue(app.buttons["add-sport-row"].label.contains("Choose"))
        XCTAssertEqual(app.buttons["add-commit"].label, "Add activity")
        XCTAssertFalse(app.buttons["add-commit"].isEnabled)
        XCTAssertFalse(app.descendants(matching: .any)["heart-rate-banner"].exists)
        app.buttons["add-sport-row"].tap()
        XCTAssertTrue(app.buttons["add-sport-use"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["add-sport-use"].label, "Use activity")
        XCTAssertFalse(app.buttons["add-sport-use"].isEnabled)
        app.buttons["add-sport-BOXING"].tap()
        app.buttons["add-sport-use"].tap()
        XCTAssertEqual(app.buttons["add-commit"].label, "Add Boxing")
        XCTAssertTrue(app.buttons["add-commit"].isEnabled)
        XCTAssertFalse(app.staticTexts["add-start-date"].exists)
        app.buttons["add-day-2026-03-12"].tap()
        XCTAssertTrue(app.buttons["add-day-2026-03-12"].isSelected)
        XCTAssertTrue(app.buttons["add-effort-row"].label.contains("1 found"))
        capture("add-start-a2-sheet", app: app)
        app.terminate()
    }

    @MainActor func testEditScreensTour() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for key in ["detail", "edit", "sport", "merge", "delete", "undo", "effort", "add", "offline", "alias"] {
            app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", key]
            app.launch()
            if ["edit", "sport", "merge", "delete", "offline"].contains(key) {
                XCTAssertTrue(app.buttons["edit-close"].waitForExistence(timeout: 15))
                if key == "offline" { XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label == %@", "Can't reach Studio over Tailscale. Is Tailscale on?")).firstMatch.waitForExistence(timeout: 5)) }
                else if key == "sport" { XCTAssertTrue(app.buttons["edit-sport-BOXING"].waitForExistence(timeout: 5)) }
                else if key == "delete" { XCTAssertTrue(app.alerts["Delete this activity?"].waitForExistence(timeout: 5)) }
                else if key == "merge" { XCTAssertTrue(app.buttons["edit-merge-commit"].waitForExistence(timeout: 5)); XCTAssertFalse(app.descendants(matching: .any)["edit-handle-start"].exists) }
                else {
                    XCTAssertTrue(app.descendants(matching: .any)["edit-chart"].waitForExistence(timeout: 5))
                    XCTAssertTrue(app.staticTexts["Editing changes this activity, not your Day Strain."].exists)
                }
            } else if key == "add" {
                XCTAssertTrue(app.buttons["add-commit"].waitForExistence(timeout: 15))
                XCTAssertTrue(app.buttons["add-day-2026-03-11"].isSelected)
                XCTAssertTrue(app.buttons["add-effort-row"].label.contains("18:04 to 19:04"))
                XCTAssertFalse(app.descendants(matching: .any)["heart-rate-banner"].exists)
            } else if key == "undo" { XCTAssertTrue(app.buttons["activity-undo"].waitForExistence(timeout: 15)) }
            else { XCTAssertTrue(app.buttons["edit-button"].waitForExistence(timeout: 15)) }
            capture("edit-" + key, app: app)
            if ["detail", "edit", "effort", "add"].contains(key) {
                scrollPage(app, up: true)
                capture("edit-" + key + "-2", app: app)
                if key == "detail" { scrollPage(app, up: true); capture("edit-detail-3", app: app) }
                if key == "effort" { XCTAssertTrue(app.staticTexts["Wrist heart rate can read low in boxing and weightlifting, so Strain and zones may be low."].exists) }
            }
            app.terminate()
        }
    }

    @MainActor func testInstantEditFlow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "unedited", "-GHealthMutationMode", "hold"]
        app.launch()
        XCTAssertTrue(app.buttons["edit-button"].waitForExistence(timeout: 15))
        saveBoxingEdit(in: app)
        XCTAssertTrue(app.buttons["edit-save"].waitForNonExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "17:56 to 19:12")).firstMatch.waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["17:56 to 19:12 · Saving"].waitForExistence(timeout: 2))
        reveal(app.staticTexts["workout-notes"], in: app)
        XCTAssertEqual(app.staticTexts["workout-notes"].label, "Sparring, 6 rounds of 3 minutes.")
        XCTAssertFalse(app.buttons["edit-button"].exists)
        capture("instant-edit-saved", app: app)
        app.terminate()
    }

    @MainActor func testInstantStatesTour() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for key in ["saving", "waiting", "home-waiting", "updating", "rollback", "delete-waiting"] {
            app.launchArguments = ["-GHealthFixture", "edit", "-GHealthInstantFixture", key]
            app.launch()
            switch key {
            case "saving":
                XCTAssertTrue(app.staticTexts["17:56 to 19:12 · Saving"].waitForExistence(timeout: 15))
                XCTAssertFalse(app.buttons["edit-button"].exists)
            case "waiting":
                XCTAssertTrue(app.descendants(matching: .any)["change-waiting-banner"].waitForExistence(timeout: 15))
                XCTAssertTrue(app.staticTexts["17:56 to 19:12 · Edited"].exists)
            case "updating":
                XCTAssertTrue(app.buttons["contributor-strength"].waitForExistence(timeout: 15))
                XCTAssertEqual(app.buttons["contributor-strength"].label, "Strength, updating")
            case "rollback":
                XCTAssertTrue(app.staticTexts["Kickboxing changed on Studio. It's back as it was."].waitForExistence(timeout: 15))
            default:
                XCTAssertTrue(app.descendants(matching: .any)["pending-changes-banner"].waitForExistence(timeout: 15))
                if key == "delete-waiting" { XCTAssertTrue(app.buttons["activity-undo"].exists) }
            }
            capture("instant-\(key)", app: app)
            if key == "home-waiting" || key == "updating" {
                let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", key == "home-waiting" ? "waiting for Studio" : "saving to Studio")).firstMatch
                reveal(row, in: app)
                capture("instant-\(key)-rows", app: app)
            }
            app.terminate()
        }
    }

    @MainActor func testInstantRollbackAndUndo() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthInstantFixture", "rollback"]
        app.launch()
        let text = "Kickboxing changed on Studio. It's back as it was."
        XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: 15))
        for _ in 0..<2 { app.buttons["date-prev"].tap() }
        let kickboxing = app.buttons["workout-link-7300000000000000101"]
        reveal(kickboxing, in: app)
        XCTAssertTrue(kickboxing.label.hasPrefix("Kickboxing, strain"))
        kickboxing.tap()
        XCTAssertTrue(app.staticTexts["18:05 to 19:02"].waitForExistence(timeout: 5))
        let banner = app.descendants(matching: .any)["change-rollback-banner"]
        XCTAssertTrue(banner.exists)
        XCTAssertTrue(app.staticTexts[text].exists)
        capture("instant-rollback-workout", app: app)
        app.buttons["Dismiss: \(text)"].tap()
        XCTAssertFalse(banner.exists)
        app.buttons["back-button"].tap()
        XCTAssertFalse(app.descendants(matching: .any)["change-rollback-banner-0"].exists)
        app.terminate()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthInstantFixture", "delete-waiting"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["pending-changes-banner"].waitForExistence(timeout: 15))
        app.buttons["activity-undo"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["pending-changes-banner"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["activity-undo"].exists)
        for _ in 0..<2 { app.buttons["date-prev"].tap() }
        let boxing = app.buttons["workout-link-7300000000000000101"]
        reveal(boxing, in: app)
        XCTAssertTrue(boxing.label.hasPrefix("Boxing, strain"))
        capture("instant-delete-cancelled", app: app)
        app.terminate()
    }

    @MainActor func testInstantWaitingClears() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "unedited", "-GHealthMutationMode", "offline-once"]
        app.launch()
        XCTAssertTrue(app.buttons["edit-button"].waitForExistence(timeout: 15))
        saveBoxingEdit(in: app)
        XCTAssertTrue(app.descendants(matching: .any)["change-waiting-banner"].waitForExistence(timeout: 5))
        app.buttons["back-button"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["pending-changes-banner"].waitForExistence(timeout: 5))
        capture("instant-waiting-before-retry", app: app)
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.descendants(matching: .any)["pending-changes-banner"].waitForNonExistence(timeout: 8))
        let boxing = app.buttons["workout-link-7300000000000000101"]
        reveal(boxing, in: app)
        boxing.tap()
        XCTAssertTrue(app.buttons["edit-button"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["17:56 to 19:12 · Edited"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["change-waiting-banner"].exists)
        capture("instant-waiting-cleared", app: app)
        app.terminate()
    }

    @MainActor private func saveBoxingEdit(in app: XCUIApplication) {
        app.buttons["edit-button"].tap()
        XCTAssertTrue(app.buttons["edit-sport-row"].waitForExistence(timeout: 5))
        app.buttons["edit-sport-row"].tap()
        app.textFields["edit-sport-search"].tap()
        app.textFields["edit-sport-search"].typeText("box")
        app.buttons["edit-sport-BOXING"].tap()
        app.buttons["edit-sport-use"].tap()
        let chart = app.descendants(matching: .any)["edit-chart"]
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
        let start = app.descendants(matching: .any)["edit-handle-start"]
        let from = start.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: -8.75 / 117 * chart.frame.width, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.1)
        XCTAssertEqual(start.label, "Start, 17:56")
        XCTAssertEqual(app.staticTexts["edit-value-duration"].label, "1:06")
        XCTAssertEqual(app.staticTexts["edit-prior-duration"].label, "0:57")
        let end = app.descendants(matching: .any)["edit-handle-end"]
        let endFrom = end.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        endFrom.press(forDuration: 0.1, thenDragTo: endFrom.withOffset(CGVector(dx: 10.25 / 126 * chart.frame.width, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.1)
        XCTAssertEqual(end.label, "End, 19:12")
        XCTAssertEqual(app.staticTexts["edit-value-duration"].label, "1:16")
        let notes = app.descendants(matching: .any)["edit-notes"]
        reveal(notes, in: app)
        notes.tap()
        notes.typeText("Sparring, 6 rounds of 3 minutes.")
        app.buttons["edit-save"].tap()
    }

    @MainActor func testEditFlow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "unedited"]
        app.launch()
        XCTAssertTrue(app.buttons["edit-button"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "· Edited")).firstMatch.exists)
        saveBoxingEdit(in: app)
        XCTAssertTrue(app.buttons["edit-save"].waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "· Edited")).firstMatch.waitForExistence(timeout: 8))
        reveal(app.staticTexts["workout-notes"], in: app)
        XCTAssertEqual(app.staticTexts["workout-notes"].label, "Sparring, 6 rounds of 3 minutes.")
        XCTAssertTrue(app.staticTexts["workout-edited-footnote"].label.contains("Kickboxing, 18:05 to 19:02"))
        capture("edit-flow-saved", app: app)
        for _ in 0..<3 { scrollPage(app, up: false) }
        app.buttons["edit-button"].tap()
        reveal(app.buttons["edit-restore"], in: app)
        app.buttons["edit-restore"].tap()
        app.alerts["Restore the band's version?"].buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["edit-close"].exists)
        app.buttons["edit-restore"].tap()
        app.alerts["Restore the band's version?"].buttons["Restore"].tap()
        XCTAssertTrue(app.buttons["edit-button"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "18:05 to 19:02")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "· Edited")).firstMatch.exists)
        capture("edit-flow-restored", app: app)
        app.terminate()
    }

    @MainActor func testEditLimitsFromMac() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "edit", "-GHealthEditLimits", "odd"]
        app.launch()
        let chart = app.descendants(matching: .any)["edit-chart"]
        XCTAssertTrue(chart.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["edit-merge-next"].exists)
        let start = app.descendants(matching: .any)["edit-handle-start"]
        for _ in 0..<3 {
            start.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.1, thenDragTo: chart.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5)), withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        XCTAssertEqual(start.label, "Start, 17:05")
        let end = app.descendants(matching: .any)["edit-handle-end"]
        for _ in 0..<3 {
            end.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.1, thenDragTo: chart.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)), withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        XCTAssertEqual(end.label, "End, 19:35")
        XCTAssertEqual(app.staticTexts["edit-value-duration"].label, "2:30")
        capture("edit-limits-odd-handles", app: app)
        let notes = app.descendants(matching: .any)["edit-notes"]
        reveal(notes, in: app)
        notes.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        notes.typeText(" Good session today.")
        let cappedNote = "Sparring, 6 rounds of 3 minutes. Good se"
        let capped = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", cappedNote), object: notes)
        XCTAssertEqual(XCTWaiter.wait(for: [capped], timeout: 5), .completed)
        XCTAssertEqual((notes.value as? String)?.unicodeScalars.count, 40)
        XCTAssertEqual(notes.value as? String, cappedNote)
        let notesLimit = app.staticTexts["edit-notes-limit"]
        XCTAssertTrue(notesLimit.waitForExistence(timeout: 5))
        if app.keyboards.firstMatch.exists { app.scrollViews.firstMatch.swipeDown() }
        reveal(notesLimit, in: app)
        XCTAssertEqual(notesLimit.label, "Notes can hold up to 40 characters.")
        capture("edit-limits-odd-sheet", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "old", "-GHealthEditLimits", "odd"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["edit-button"].exists)
        let horizon = app.staticTexts["workout-edit-horizon"]
        reveal(horizon, in: app)
        XCTAssertEqual(horizon.label, "Only activities from the last 3 days can be edited.")
        capture("edit-limits-odd-old", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "add", "-GHealthEditLimits", "odd"]
        app.launch()
        XCTAssertTrue(app.buttons["add-commit"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["add-day-2026-03-09"].exists)
        for day in ["10", "11", "12"] { XCTAssertTrue(app.buttons["add-day-2026-03-\(day)"].exists) }
        capture("edit-limits-odd-past", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "edit", "-GHealthEditLimits", "none"]
        app.launch()
        XCTAssertTrue(chart.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["edit-merge-next"].exists)
        capture("edit-limits-none-sheet", app: app)
        app.terminate()

        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "old", "-GHealthEditLimits", "none"]
        app.launch()
        XCTAssertTrue(app.buttons["edit-button"].waitForExistence(timeout: 15))
        XCTAssertFalse(horizon.exists)
        app.terminate()
    }

    @MainActor func testNotesStopAtTheMacsLimit() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "edit", "-GHealthEditLimits", "odd"]
        app.launch()
        let notes = app.descendants(matching: .any)["edit-notes"]
        XCTAssertTrue(notes.waitForExistence(timeout: 15))
        reveal(notes, in: app)
        let fixtureNote = "Sparring, 6 rounds of 3 minutes.", fullNote = "Sparring, 6 rounds of 3 minutes. Good se"
        XCTAssertEqual(notes.value as? String, fixtureNote)
        notes.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        notes.typeText(" Good se")
        XCTAssertEqual(notes.value as? String, fullNote)
        XCTAssertTrue(app.staticTexts["edit-notes-limit"].waitForExistence(timeout: 5))

        notes.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)).tap()
        notes.typeText("X")
        let unchanged = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", fullNote), object: notes)
        XCTAssertEqual(XCTWaiter.wait(for: [unchanged], timeout: 2), .completed, "typing into a full note changed it: \(notes.value as? String ?? "")")
        XCTAssertEqual(notes.value as? String, fullNote)

        app.terminate()
        app.launch()
        XCTAssertTrue(notes.waitForExistence(timeout: 15))
        reveal(notes, in: app)
        XCTAssertEqual(notes.value as? String, fixtureNote)
        UIPasteboard.general.string = "Boxing. Good session today. "
        notes.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 1)
        notes.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)).tap()
        let paste = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Paste")).firstMatch
        XCTAssertTrue(paste.waitForExistence(timeout: 5))
        paste.tap()
        XCTAssertEqual(notes.value as? String, "Boxing. Sparring, 6 rounds of 3 minutes.")
        XCTAssertTrue(app.staticTexts["edit-notes-limit"].waitForExistence(timeout: 5))
        capture("edit-notes-full", app: app)
        app.terminate()
    }

    @MainActor func testEditMergeDeleteUndo() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "detail"]
        app.launch()
        XCTAssertTrue(app.buttons["edit-button"].waitForExistence(timeout: 15))
        app.buttons["edit-button"].tap()
        reveal(app.buttons["edit-merge-next"], in: app)
        app.buttons["edit-merge-next"].tap()
        XCTAssertTrue(app.buttons["edit-merge-commit"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["edit-handle-start"].exists)
        app.buttons["edit-merge-commit"].tap()
        XCTAssertTrue(app.buttons["edit-merge-commit"].waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "17:56 to 19:38 · Edited")).firstMatch.waitForExistence(timeout: 8))
        capture("edit-flow-merged", app: app)
        app.buttons["edit-button"].tap()
        reveal(app.buttons["edit-delete"], in: app)
        app.buttons["edit-delete"].tap()
        app.alerts["Delete this activity?"].buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["edit-close"].exists)
        app.buttons["edit-delete"].tap()
        app.alerts["Delete this activity?"].buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["activity-undo"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Boxing deleted."].exists)
        XCTAssertTrue(app.buttons["back-button"].waitForNonExistence(timeout: 5))
        capture("edit-flow-deleted", app: app)
        app.buttons["activity-undo"].tap()
        XCTAssertFalse(app.buttons["activity-undo"].exists)
        let restored = app.buttons["workout-link-7300000000000000101"]
        reveal(restored, in: app)
        XCTAssertTrue(restored.label.contains("19:38"))
        XCTAssertFalse(app.buttons["workout-link-7300000000000000102"].exists)
        capture("edit-flow-undone", app: app)
        app.terminate()
    }

    @MainActor func testNameEffortAndAddPast() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "effort"]
        app.launch()
        XCTAssertTrue(app.buttons["edit-button"].waitForExistence(timeout: 15))
        app.buttons["edit-button"].tap()
        XCTAssertTrue(app.buttons["edit-sport-RUNNING"].waitForExistence(timeout: 5))
        app.buttons["edit-sport-RUNNING"].tap()
        app.buttons["edit-sport-use"].tap()
        XCTAssertEqual(app.buttons["edit-save"].label, "Save Running")
        app.buttons["edit-save"].tap()
        XCTAssertTrue(app.buttons["edit-save"].waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "07:10 to 07:41 · Added in ghoops")).firstMatch.waitForExistence(timeout: 8))
        capture("edit-flow-named", app: app)
        app.buttons["back-button"].tap()
        XCTAssertFalse(app.buttons["back-button"].exists)
        XCTAssertTrue(app.buttons["tab-home"].exists)
        reveal(app.buttons["activity-open-add"], in: app)
        app.buttons["activity-open-add"].tap()
        XCTAssertTrue(app.buttons["add-day-2026-03-11"].waitForExistence(timeout: 5))
        app.buttons["add-day-2026-03-11"].tap()
        XCTAssertTrue(app.buttons["add-effort-row"].label.contains("18:04 to 19:04"))
        app.buttons["add-effort-row"].tap()
        XCTAssertTrue(app.buttons["add-effort-use"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["add-effort-use"].isEnabled)
        app.buttons["add-effort-use"].tap()
        XCTAssertTrue(app.buttons["add-effort-row"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["add-effort-row"].label.contains("18:04 to 19:04"))
        XCTAssertEqual(app.buttons["add-commit"].label, "Add activity")
        XCTAssertFalse(app.buttons["add-commit"].isEnabled)
        app.buttons["add-sport-row"].tap()
        app.buttons["add-sport-BOXING"].tap()
        app.buttons["add-sport-use"].tap()
        XCTAssertEqual(app.buttons["add-commit"].label, "Add Boxing")
        app.buttons["add-commit"].tap()
        XCTAssertTrue(app.buttons["add-commit"].waitForNonExistence(timeout: 8))
        closeRatingAsk(app, required: true)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "18:04 to 19:04 · Added in ghoops")).firstMatch.waitForExistence(timeout: 8))
        capture("edit-flow-added", app: app)
        app.terminate()
    }

    /// After END or ADD the new session's page asks once for a rating (effort-rating-spec.md §3.3); a flow that tests something else closes it.
    @MainActor private func closeRatingAsk(_ app: XCUIApplication, required: Bool = false) {
        let sheet = app.descendants(matching: .any)["rating-sheet"]
        guard sheet.waitForExistence(timeout: required ? 8 : 3) else {
            if required { XCTFail("The rating sheet did not open") }
            return
        }
        app.buttons["rating-close"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
    }

    @MainActor private func ratingApp(_ key: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", key] + extra
        app.launch()
        return app
    }

    @MainActor func testRatingRow() {
        continueAfterFailure = false
        let app = ratingApp("rated")
        let row = app.buttons["workout-rating-row"]
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        XCTAssertEqual(row.label, "How hard it felt, 7, very hard")
        XCTAssertTrue(app.staticTexts["7 · Very hard"].exists)
        capture("rating-rated", app: app)
        app.terminate()
        let unrated = ratingApp("detail")
        XCTAssertTrue(unrated.buttons["edit-button"].waitForExistence(timeout: 15))
        XCTAssertEqual(unrated.buttons["workout-rating-row"].label, "How hard it felt, not rated")
        unrated.terminate()
        let effort = ratingApp("effort")
        XCTAssertTrue(effort.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 15))
        XCTAssertTrue(effort.buttons["edit-button"].waitForExistence(timeout: 5))
        XCTAssertFalse(effort.descendants(matching: .any)["workout-rating-row"].exists)
        effort.terminate()
    }

    /// The point over step `step` of the effort meter (effort-rating-spec.md §14.2, direction 2).
    @MainActor private func meterStep(_ step: Int, in app: XCUIApplication, dy: CGFloat = 0.5) -> XCUICoordinate {
        app.descendants(matching: .any)["rating-meter"].coordinate(withNormalizedOffset: CGVector(dx: (CGFloat(step) + 0.5) / 11, dy: dy))
    }

    @MainActor private func openRatingSheet(_ app: XCUIApplication) -> XCUIElement {
        let row = app.buttons["workout-rating-row"]
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        row.tap()
        let sheet = app.descendants(matching: .any)["rating-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        return sheet
    }

    @MainActor func testRatingSheet() {
        continueAfterFailure = false
        let app = ratingApp("rated")
        let sheet = openRatingSheet(app)
        let meter = app.descendants(matching: .any)["rating-meter"]
        XCTAssertEqual(meter.label, "How hard it felt")
        XCTAssertEqual(meter.value as? String, "7, very hard")
        XCTAssertFalse(app.buttons["rating-save"].exists)
        XCTAssertTrue(app.staticTexts["Your rating stays on Studio. It doesn't change Strain."].exists)
        XCTAssertLessThanOrEqual(sheet.frame.height, app.frame.height / 2)
        meterStep(5, in: app).tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["workout-rating-row"].waitForLabel(containing: "5, hard", timeout: 8))
        app.terminate()
    }

    @MainActor func testRatingSlide() {
        continueAfterFailure = false
        let app = ratingApp("rated")
        let sheet = openRatingSheet(app)
        meterStep(2, in: app).press(forDuration: 0.2, thenDragTo: meterStep(6, in: app))
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["workout-rating-row"].waitForLabel(containing: "How hard it felt, 6", timeout: 8))
        let reopened = openRatingSheet(app)
        meterStep(3, in: app).press(forDuration: 0.2, thenDragTo: meterStep(3, in: app, dy: 3))
        _ = reopened.waitForNonExistence(timeout: 3)
        XCTAssertTrue(app.buttons["workout-rating-row"].waitForLabel(containing: "How hard it felt, 6", timeout: 3))
        XCTAssertFalse(app.buttons["workout-rating-row"].label.contains("3"))
        app.terminate()
    }

    /// The meter's states on Night ridge's echo and on Classic, for docs/goop/screenshots/effort-rating/ (spec §14.2,
    /// direction 2). `-GHealthRatingValue` holds the value a finger would show mid-slide, unsaved.
    @MainActor func testRatingMeterTour() {
        continueAfterFailure = false
        for style in ["ridge", "classic"] {
            let ask = ratingApp("ask", extra: ["-GHealthBackground", style])
            XCTAssertTrue(ask.descendants(matching: .any)["rating-sheet"].waitForExistence(timeout: 15))
            sleep(1)
            capture("rating-meter-\(style)-open", app: ask)
            ask.terminate()
            for value in [3, 7, 10] {
                let app = ratingApp("rated", extra: ["-GHealthBackground", style, "-GHealthRatingValue", "\(value)"])
                _ = openRatingSheet(app)
                XCTAssertEqual(app.descendants(matching: .any)["rating-meter"].value as? String, ["3, moderate", "7, very hard", "10, maximal"][[3, 7, 10].firstIndex(of: value) ?? 0])
                sleep(1)
                capture("rating-meter-\(style)-\(value)", app: app)
                app.terminate()
            }
            let app = ratingApp("rated", extra: ["-GHealthBackground", style])
            let sheet = openRatingSheet(app)
            meterStep(5, in: app).tap()
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 8))
            XCTAssertTrue(app.buttons["workout-rating-row"].waitForLabel(containing: "5, hard", timeout: 8))
            sleep(1)
            capture("rating-meter-\(style)-saved", app: app)
            app.terminate()
        }
    }

    @MainActor func testRatingTapStored() {
        continueAfterFailure = false
        let app = ratingApp("rated", extra: ["-GHealthMutationMode", "offline"])
        let sheet = openRatingSheet(app)
        meterStep(7, in: app).tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 8))
        XCTAssertFalse(app.descendants(matching: .any)["change-waiting-banner"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["workout-rating-row"].label, "How hard it felt, 7, very hard")
        app.terminate()
    }

    @MainActor func testRatingAsk() {
        continueAfterFailure = false
        let app = ratingApp("ask")
        XCTAssertTrue(app.descendants(matching: .any)["rating-sheet"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["rating-save"].exists)
        XCTAssertEqual(app.descendants(matching: .any)["rating-meter"].value as? String, "Not rated")
        capture("rating-ask", app: app)
        app.buttons["rating-close"].tap()
        let row = app.buttons["workout-rating-row"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(row.label, "How hard it felt, not rated")
        capture("rating-unrated", app: app)
        app.buttons["back-button"].tap()
        let link = app.buttons["workout-link-7300000000000000102"]
        reveal(link, in: app)
        link.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["rating-sheet"].waitForExistence(timeout: 2))
        app.terminate()
    }

    @MainActor func testRatingWaitingAndRefused() {
        continueAfterFailure = false
        let waiting = ratingApp("rated", extra: ["-GHealthMutationMode", "offline"])
        XCTAssertTrue(waiting.buttons["workout-rating-row"].waitForExistence(timeout: 15))
        waiting.buttons["workout-rating-row"].tap()
        XCTAssertTrue(waiting.descendants(matching: .any)["rating-meter"].waitForExistence(timeout: 5))
        meterStep(4, in: waiting).tap()
        XCTAssertTrue(waiting.descendants(matching: .any)["change-waiting-banner"].waitForExistence(timeout: 8))
        XCTAssertTrue(waiting.descendants(matching: .any)["workout-rating-row"].waitForLabel(containing: "4, somewhat hard", timeout: 5))
        capture("rating-waiting", app: waiting)
        waiting.terminate()
        let refused = ratingApp("rated", extra: ["-GHealthMutationMode", "reject-400"])
        XCTAssertTrue(refused.buttons["workout-rating-row"].waitForExistence(timeout: 15))
        refused.buttons["workout-rating-row"].tap()
        XCTAssertTrue(refused.descendants(matching: .any)["rating-meter"].waitForExistence(timeout: 5))
        meterStep(2, in: refused).tap()
        let banner = refused.descendants(matching: .any)["change-rollback-banner"]
        XCTAssertTrue(banner.waitForExistence(timeout: 8))
        XCTAssertTrue(refused.staticTexts["Studio couldn't save your rating for Boxing. It's back as it was."].exists)
        XCTAssertTrue(refused.descendants(matching: .any)["workout-rating-row"].waitForLabel(containing: "7, very hard", timeout: 5))
        capture("rating-refused", app: refused)
        refused.terminate()
    }

    /// background-spec.md §15.8: every inner screen and one sheet on each style and Classic, then a low, a no-data
    /// and a stale day. Captures are named `inner-<style>-<screen>`; the contrast script reads them.
    @MainActor func testInnerScreensEchoTour() throws {
        for style in ["ridge", "contour", "aurora", "currents", "glow", "classic"] {
            try innerTour(style: style, fixture: "fresh", prefix: "inner-\(style)", full: true)
        }
        try innerTour(style: "glow", fixture: "background_low", prefix: "inner-glow-low", full: false)
        try innerTour(style: "ridge", fixture: "background_low", prefix: "inner-ridge-low", full: false)
        try innerTour(style: "ridge", fixture: "no_sleep", prefix: "inner-ridge-nodata", full: false)
        try innerTour(style: "currents", fixture: "background_no_hrv", prefix: "inner-currents-nodata", full: false)
        try innerTour(style: "ridge", fixture: "stale", prefix: "inner-ridge-stale", full: false)
        try innerTour(style: "aurora", fixture: "stale", prefix: "inner-aurora-stale", full: false)
        try innerTour(style: "ridge", fixture: "fresh", prefix: "inner-ridge-rt", full: false, extra: ["-GHealthReduceTransparency"])
    }

    /// background-spec.md §15.9: a task sheet's commit bar and notes field take the glass on art and keep their slate on
    /// Classic; Aurora keeps its tint on inner screens when values are stale.
    @MainActor func testInnerTaskSheetAndAuroraStale() throws {
        let app = XCUIApplication()
        for style in ["ridge", "classic"] {
            app.launchArguments = ["-GHealthFixture", "edit", "-GHealthEditFixture", "edit", "-GHealthBackground", style]
            app.launch()
            XCTAssertTrue(app.buttons["edit-save"].waitForExistence(timeout: 15))
            Thread.sleep(forTimeInterval: 1.0)
            innerCapture("inner-\(style)-edit-sheet", app: app)
            let save = app.buttons["edit-save"].frame
            let probe = CGPoint(x: 6, y: save.minY - 4)
            let shot = try XCTUnwrap(app.screenshot().image.cgImage)
            let scale = CGFloat(shot.width) / app.frame.width
            let bar = try Self.pixel(shot, at: probe, scale: scale)
            if style == "classic" {
                // sheetBottom #151A1D, unchanged.
                XCTAssertEqual(bar.red * 255, 0x15, accuracy: 1.5)
                XCTAssertEqual(bar.green * 255, 0x1A, accuracy: 1.5)
                XCTAssertEqual(bar.blue * 255, 0x1D, accuracy: 1.5)
            } else {
                // The edit fixture has no sleep, so Night ridge draws its grey no-data look and the bar its neutral glass.
                XCTAssertLessThan(max(bar.red, bar.green, bar.blue) - min(bar.red, bar.green, bar.blue), 0.04,
                                  "No sleep: the commit bar is the grey no-data glass")
            }
            reveal(app.descendants(matching: .any)["edit-notes"], in: app)
            Thread.sleep(forTimeInterval: 0.5)
            innerCapture("inner-\(style)-edit-sheet-2", app: app)
            // Opaque: the form scrolled under the bar, and the bar reads the same.
            let after = try Self.pixel(try XCTUnwrap(app.screenshot().image.cgImage), at: probe, scale: scale)
            XCTAssertEqual(after.red, bar.red, accuracy: 1.5 / 255, "The commit bar hides the form scrolling under it")
            XCTAssertEqual(after.green, bar.green, accuracy: 1.5 / 255)
            XCTAssertEqual(after.blue, bar.blue, accuracy: 1.5 / 255)
            app.terminate()
        }
        try innerTour(style: "aurora", fixture: "stale", prefix: "inner-aurora-stale", full: false)
        app.launchArguments = ["-GHealthFixture", "stale", "-GHealthBackground", "aurora"]
        app.launch()
        XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 10))
        app.buttons["recovery-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["recovery-screen"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1.5)
        let shot = try XCTUnwrap(app.screenshot().image.cgImage)
        let scale = CGFloat(shot.width) / app.frame.width
        let echo = try Self.pixel(shot, at: CGPoint(x: 8, y: 120), scale: scale)
        XCTAssertGreaterThan(max(echo.green, echo.blue) - echo.red, 0.01, "Aurora's stale echo keeps its tint, not grey")
        app.terminate()
    }

    @MainActor private func innerTour(style: String, fixture: String, prefix: String, full: Bool, extra: [String] = []) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-GHealthFixture", fixture, "-GHealthBackground", style] + extra
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["recovery-link"].waitForExistence(timeout: 10))
        app.buttons["recovery-link"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["recovery-screen"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1.0)
        innerCapture("\(prefix)-recovery", app: app)
        scrollPage(app, up: true)
        innerCapture("\(prefix)-recovery-2", app: app)
        if app.buttons["insight-action"].exists {
            app.buttons["insight-action"].tap()
            XCTAssertTrue(app.buttons["sheet-close"].waitForExistence(timeout: 5))
            Thread.sleep(forTimeInterval: 0.8)
            innerCapture("\(prefix)-sheet", app: app)
            app.buttons["sheet-close"].tap()
        }
        app.buttons["back-button"].tap()
        guard full else {
            app.buttons["tab-trends"].tap()
            Thread.sleep(forTimeInterval: 1.0)
            innerCapture("\(prefix)-trends", app: app)
            return
        }
        for (link, screen) in [("sleep-link", "sleep"), ("strain-link", "strain")] {
            XCTAssertTrue(app.buttons[link].waitForExistence(timeout: 5))
            app.buttons[link].tap()
            XCTAssertTrue(app.descendants(matching: .any)["\(screen)-screen"].waitForExistence(timeout: 5))
            Thread.sleep(forTimeInterval: 0.6)
            innerCapture("\(prefix)-\(screen)", app: app)
            scrollPage(app, up: true)
            innerCapture("\(prefix)-\(screen)-2", app: app)
            if screen == "sleep" {
                scrollPage(app, up: true)
                innerCapture("\(prefix)-sleep-3", app: app)
                for _ in 0..<3 { scrollPage(app, up: false) }
                app.buttons["info-button"].tap()
                XCTAssertTrue(app.buttons["sheet-close"].waitForExistence(timeout: 5))
                Thread.sleep(forTimeInterval: 0.8)
                innerCapture("\(prefix)-sleep-sheet", app: app)
                app.buttons["sheet-close"].tap()
            }
            app.buttons["back-button"].tap()
        }
        let workout = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "workout-link-")).firstMatch
        reveal(workout, in: app)
        workout.tap()
        XCTAssertTrue(app.descendants(matching: .any)["workout-screen"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 0.6)
        innerCapture("\(prefix)-workout", app: app)
        scrollPage(app, up: true)
        innerCapture("\(prefix)-workout-2", app: app)
        app.buttons["back-button"].tap()
        app.buttons["tab-health"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["health-status"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 0.6)
        innerCapture("\(prefix)-health", app: app)
        scrollPage(app, up: true)
        innerCapture("\(prefix)-health-2", app: app)
        app.buttons["tab-trends"].tap()
        XCTAssertTrue(app.buttons["metric-picker"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 0.6)
        innerCapture("\(prefix)-trends", app: app)
        app.buttons["metric-picker"].tap()
        XCTAssertTrue(app.buttons["metric-hrv"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 0.6)
        innerCapture("\(prefix)-metric-sheet", app: app)
        app.buttons["metric-hrv"].tap()
        Thread.sleep(forTimeInterval: 0.8)
        innerCapture("\(prefix)-trends-hrv", app: app)
        scrollPage(app, up: true)
        innerCapture("\(prefix)-trends-hrv-2", app: app)
        app.buttons["tab-more"].tap()
        Thread.sleep(forTimeInterval: 0.6)
        innerCapture("\(prefix)-more", app: app)
        for _ in 0..<3 { scrollPage(app, up: true) }
        innerCapture("\(prefix)-more-2", app: app)
    }

    /// A capture plus the frames of every labelled element on screen, for the §12 contrast measurement.
    @MainActor private func innerCapture(_ name: String, app: XCUIApplication) {
        capture(name, app: app)
        guard let root = try? app.snapshot() else { return }
        var items: [[String: Any]] = []
        func walk(_ node: XCUIElementSnapshot) {
            let frame = node.frame
            if !frame.isEmpty, frame.width < app.frame.width * 0.95 || frame.height < 80,
               [.staticText, .image, .button, .other, .cell].contains(node.elementType), !(node.label.isEmpty && node.identifier.isEmpty) {
                items.append(["type": node.elementType.rawValue, "label": node.label, "id": node.identifier,
                              "x": frame.minX, "y": frame.minY, "w": frame.width, "h": frame.height])
            }
            node.children.forEach(walk)
        }
        walk(root)
        let payload: [String: Any] = ["width": app.frame.width, "height": app.frame.height, "items": items]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return }
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = name + ".json"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: Profile sheet (onboarding-spec §7 UI, panels in docs/goop/screenshots/onboarding-v2/)

    /// VO2 max step 3 (vo2max-spec §6.2–§6.4, §10.1): the card, the Cardio Fitness screen on W, M, 6M and Y, and the sheet.
    @MainActor func testCardioFitness() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let card = app.buttons["cardio-fitness-card"]
        let screen = app.descendants(matching: .any)["cardio-fitness-screen"]
        let chart = app.descendants(matching: .any)["trend-chart"]
        func openCard(_ set: String, _ extra: [String] = []) {
            app.launchArguments = ["-GHealthFixture", set] + extra
            app.launch()
            XCTAssertTrue(app.buttons["tab-health"].waitForExistence(timeout: 15))
            app.buttons["tab-health"].tap()
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            reveal(card, in: app)
        }
        func openScreen() {
            card.tap()
            XCTAssertTrue(screen.waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["CARDIO FITNESS"].exists)
        }
        func openSheet() {
            app.buttons["info-button"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["vo2-sheet"].waitForExistence(timeout: 5))
        }
        func closeSheet() {
            app.buttons["sheet-close"].tap()
            XCTAssertTrue(screen.waitForExistence(timeout: 5))
        }

        // The estimate, High for men 30–39.
        openCard("default")
        XCTAssertEqual(card.label, "Cardio fitness, 51.1 millilitres per kilogram per minute, high, ghoops estimate")
        capture("vo2-card", app: app)
        openScreen()
        XCTAssertTrue(app.buttons["range-W"].isSelected)
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["High for men 30–39."].exists)
        XCTAssertTrue(app.staticTexts["HIGH"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["High"].exists, "the chart key names the shaded level")
        capture("vo2-screen-w", app: app)
        for range in ["M", "6M", "Y"] {
            app.buttons["range-\(range)"].tap()
            XCTAssertTrue(app.buttons["range-\(range)"].isSelected)
            XCTAssertTrue(chart.waitForExistence(timeout: 5) || app.staticTexts["No estimate in this range"].exists)
            capture("vo2-screen-\(range.lowercased())", app: app)
        }
        app.buttons["range-W"].tap()
        let levels = app.descendants(matching: .any)["vo2-levels-scale"]
        reveal(levels, in: app)
        XCTAssertTrue(app.staticTexts["STAY HIGH"].exists)
        XCTAssertTrue(levels.label.contains("Above Average 39.7–49.9"))
        XCTAssertTrue(app.staticTexts["Compared with lab tests of men 30–39 (FRIEND registry, 2022)."].exists)
        capture("vo2-screen-levels", app: app)
        let how = app.buttons["vo2-how-estimated"]
        reveal(how, in: app)
        XCTAssertTrue(app.buttons["vo2-when-fitbit"].exists)
        how.tap()
        XCTAssertTrue(app.descendants(matching: .any)["vo2-sheet"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["THE ESTIMATE"].exists)
        XCTAssertEqual(app.descendants(matching: .any)["vo2-max-hr"].value as? String, "187 bpm")
        XCTAssertEqual(app.descendants(matching: .any)["vo2-resting-hr"].label, "Resting heart rate, Middle value of 14 of 14 days")
        XCTAssertEqual(app.descendants(matching: .any)["vo2-factor"].label, "Factor, Uth and others", "the note names no year (§10.4)")
        XCTAssertEqual(app.descendants(matching: .any)["vo2-estimate-total"].value as? String, "51.1")
        capture("vo2-sheet", app: app)
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["vo2-sheet-scale"].exists)
        XCTAssertTrue(app.staticTexts["Men 30–39, from the FRIEND registry's treadmill tests (2022)."].exists)
        capture("vo2-sheet-levels", app: app)
        app.terminate()

        // Fitbit's value: Above average with a gap, and the ghoops estimate kept in the sheet.
        openCard("vo2_google")
        XCTAssertEqual(card.label, "Cardio fitness, 44.5 millilitres per kilogram per minute, above average, From Fitbit")
        openScreen()
        XCTAssertTrue(app.staticTexts["Above average for men 30–39. 5.5 more reaches High."].waitForExistence(timeout: 5))
        capture("vo2-google-screen", app: app)
        let reach = app.descendants(matching: .any)["vo2-reach"]
        reveal(reach, in: app)
        XCTAssertTrue(app.staticTexts["TO REACH HIGH"].exists)
        capture("vo2-google-reach", app: app)
        openSheet()
        XCTAssertTrue(app.staticTexts["GHOOPS'S ESTIMATE"].exists)
        capture("vo2-google-sheet", app: app)
        closeSheet()
        app.terminate()

        // No sex for baselines: the value and trend stay, levels go, and the nudge opens PROFILE (§10.4).
        openCard("vo2_nosex")
        let cardNudge = app.buttons["vo2-card-note"]
        XCTAssertEqual(cardNudge.label, "Levels need your sex for baselines. Set it in More, Profile.")
        XCTAssertFalse(app.descendants(matching: .any)["vo2-card-scale"].exists)
        capture("vo2-nosex-card", app: app)
        let profileSheet = app.descendants(matching: .any)["profile-sheet"]
        cardNudge.tap()
        XCTAssertTrue(profileSheet.waitForExistence(timeout: 5), "the card's nudge opens the PROFILE sheet")
        XCTAssertTrue(app.staticTexts["PROFILE"].exists)
        XCTAssertFalse(screen.exists, "the nudge opens PROFILE, not Cardio Fitness")
        capture("vo2-nosex-card-profile", app: app)
        app.buttons["profile-close"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        openScreen()
        let screenNudge = app.buttons["vo2-sentence"]
        XCTAssertTrue(screenNudge.waitForExistence(timeout: 5))
        XCTAssertEqual(screenNudge.label, "Levels need your sex for baselines. Set it in More, Profile.")
        XCTAssertTrue(app.staticTexts["LATEST"].exists)
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["vo2-levels-scale"].exists)
        capture("vo2-nosex-screen", app: app)
        openSheet()
        XCTAssertTrue(app.staticTexts["Levels need your sex for baselines."].exists)
        capture("vo2-nosex-sheet", app: app)
        closeSheet()
        screenNudge.tap()
        XCTAssertTrue(profileSheet.waitForExistence(timeout: 5), "the screen's nudge opens the PROFILE sheet")
        capture("vo2-nosex-screen-profile", app: app)
        app.buttons["profile-close"].tap()
        XCTAssertTrue(screen.waitForExistence(timeout: 5))
        app.terminate()

        // Not enough resting heart rate: a dash, the count bar and no chart.
        openCard("vo2_building")
        XCTAssertEqual(app.staticTexts["vo2-card-note"].label, "Needs resting heart rate on 7 of 14 days")
        XCTAssertTrue(app.staticTexts["4 of 7 days so far"].exists)
        capture("vo2-building-card", app: app)
        openScreen()
        XCTAssertTrue(app.descendants(matching: .any)["vo2-resting"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["No estimate yet"].exists)
        XCTAssertTrue(app.staticTexts["No estimate in this range"].waitForExistence(timeout: 5))
        XCTAssertFalse(chart.exists)
        capture("vo2-building-screen", app: app)
        app.terminate()

        // Accessibility 5: the summary stacks above the range controls, and nothing is cut off.
        openCard("default", ["-GHealthAccessibility5", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        capture("vo2-card-ax5", app: app)
        openScreen()
        XCTAssertGreaterThan(app.buttons["range-W"].frame.minY, app.descendants(matching: .any)["vo2-summary"].frame.maxY)
        capture("vo2-screen-ax5", app: app)
        app.terminate()
    }

    @MainActor private func launchProfile(_ app: XCUIApplication, set: String, health: String? = nil, save: String? = nil, reset: Bool = true) {
        app.launchArguments = ["-GHealthFixture", set] + (reset ? ["-GHealthProfileReset"] : [])
            + (health.map { ["-GHealthAppleHealth", $0] } ?? []) + (save.map { ["-GHealthProfileSave", $0] } ?? [])
        app.launch()
    }

    /// A text longer than XCUITest's 128-character identifier limit, matched by label.
    @MainActor private func text(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    @MainActor private func profileValue(_ app: XCUIApplication, _ id: String) -> String {
        app.buttons[id].value as? String ?? ""
    }

    /// Opens a sub-step from the main sheet, chooses its wheel row and turns the wheel.
    @MainActor private func chooseOnWheel(_ app: XCUIApplication, row: String, choice: String, value: String) {
        app.buttons[row].tap()
        XCTAssertTrue(app.buttons[choice].waitForExistence(timeout: 5))
        app.buttons[choice].tap()
        let wheel = app.pickerWheels.firstMatch
        XCTAssertTrue(wheel.waitForExistence(timeout: 5), "\(choice) shows its wheel")
        wheel.adjust(toPickerWheelValue: value)
        XCTAssertTrue(wheel.waitForValue(value, timeout: 5))
    }

    @MainActor private func openMoreProfileRow(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["tab-more"].tap()
        let row = app.buttons["profile-row"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        reveal(row, in: app)
        return row
    }

    @MainActor func testProfileFirstRun() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchProfile(app, set: "profile_new", health: "female")
        let sheet = app.descendants(matching: .any)["profile-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 15), "the sheet opens over Home by itself")
        XCTAssertTrue(app.staticTexts["Two things about you. Studio works out the rest."].exists)
        XCTAssertEqual(profileValue(app, "profile-sex"), "Not set, Until you choose, Strain is scored as for men")
        XCTAssertEqual(profileValue(app, "profile-year"), "Not set, Using age 30 from your Fitbit profile")
        XCTAssertEqual(profileValue(app, "profile-max"), "187 bpm, Estimated from age 30")
        XCTAssertEqual(profileValue(app, "profile-sleep"), "7:30, Default")
        capture("after-b-first-run", app: app)

        app.buttons["profile-health"].tap()
        XCTAssertTrue(app.staticTexts["Filled in from Apple Health. ghoops only read them."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["profile-health"].exists)
        XCTAssertEqual(profileValue(app, "profile-sex"), "Female, From Apple Health")
        XCTAssertEqual(profileValue(app, "profile-year"), "1991, From Apple Health")
        XCTAssertEqual(profileValue(app, "profile-max"), "Not known, Studio works this out when you save")
        capture("after-b-health", app: app)

        app.buttons["profile-save"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5), "the sheet closes on 200")
        let row = openMoreProfileRow(app)
        XCTAssertEqual(row.value as? String, "Female · born 1991 · max 184 bpm · sleep need 7:30", "the fixture host applied the body it was sent")
        XCTAssertFalse(app.staticTexts["profile-caption"].exists)
    }

    @MainActor func testProfileDeclined() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchProfile(app, set: "profile_new", health: "empty")
        let sheet = app.descendants(matching: .any)["profile-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 15))
        app.buttons["profile-health"].tap()
        XCTAssertTrue(app.staticTexts["Apple Health shared nothing. Choose them above."].waitForExistence(timeout: 5))
        XCTAssertEqual(profileValue(app, "profile-sex"), "Not set, Until you choose, Strain is scored as for men")
        app.buttons["profile-close"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))

        app.terminate()
        launchProfile(app, set: "profile_new", health: "empty", reset: false)
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 15))
        XCTAssertFalse(sheet.waitForExistence(timeout: 3), "a declined sheet doesn't open by itself again")
        let row = openMoreProfileRow(app)
        XCTAssertEqual(row.value as? String, "Sex not set · age 30 · max 187 bpm · sleep need 7:30", "× wrote nothing")
        XCTAssertEqual(app.staticTexts["profile-caption"].label, "Not confirmed yet. Studio is using these.")
    }

    @MainActor func testProfileNoMaximum() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchProfile(app, set: "profile_no_max", health: "empty")
        let sheet = app.descendants(matching: .any)["profile-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 15))
        XCTAssertEqual(profileValue(app, "profile-year"), "Not set, Needed to score Strain")
        XCTAssertEqual(profileValue(app, "profile-max"), "Not known, Not known until you add your year of birth")
        app.buttons["profile-health"].tap()
        XCTAssertTrue(app.staticTexts["Apple Health shared nothing. Choose them above."].waitForExistence(timeout: 5))
        capture("after-b-no-data", app: app)

        chooseOnWheel(app, row: "profile-year", choice: "profile-year-choose", value: "1991")
        XCTAssertFalse(app.buttons["profile-year-health"].exists)
        XCTAssertFalse(app.buttons["profile-year-fitbit"].exists, "no Fitbit age, no Fitbit row")
        app.buttons["profile-use"].tap()
        XCTAssertEqual(profileValue(app, "profile-year"), "1991, Chosen on this iPhone")
        XCTAssertEqual(profileValue(app, "profile-max"), "Not known, Studio works this out when you save")
        app.buttons["profile-save"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))

        let row = openMoreProfileRow(app)
        XCTAssertEqual(row.value as? String, "Sex not set · born 1991 · max 184 bpm · sleep need 7:30")
        row.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        XCTAssertEqual(profileValue(app, "profile-year"), "1991, Chosen on this iPhone")
        XCTAssertEqual(profileValue(app, "profile-max"), "184 bpm, Estimated from age 35")
    }

    @MainActor func testProfileSubSteps() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchProfile(app, set: "profile_new", health: "female")
        XCTAssertTrue(app.descendants(matching: .any)["profile-sheet"].waitForExistence(timeout: 15))
        app.buttons["profile-health"].tap()
        XCTAssertTrue(app.staticTexts["Filled in from Apple Health. ghoops only read them."].waitForExistence(timeout: 5))

        app.buttons["profile-sex"].tap()
        for option in ["female", "male", "not_stated"] { XCTAssertTrue(app.buttons["profile-sex-\(option)"].waitForExistence(timeout: 5)) }
        XCTAssertTrue(app.buttons["profile-sex-female"].isSelected)
        XCTAssertTrue(app.buttons["profile-sex-female"].label.contains("Apple Health"))
        XCTAssertTrue(text(app, "Studio uses this only to pick baselines, such as the formula behind Strain. Prefer not to say scores Strain as for men and shows VO2 max without fitness levels.").exists)
        capture("after-a-sex", app: app)
        app.buttons["profile-sex-not_stated"].tap()
        app.buttons["profile-use"].tap()
        XCTAssertEqual(profileValue(app, "profile-sex"), "Prefer not to say, Strain is scored as for men")

        chooseOnWheel(app, row: "profile-year", choice: "profile-year-choose", value: "1992")
        XCTAssertTrue(app.buttons["profile-year-health"].label.contains("1991"))
        XCTAssertTrue(app.buttons["profile-year-fitbit"].label.contains("Age 30"))
        XCTAssertTrue(app.staticTexts["Studio keeps only the year, so your age never goes stale."].exists)
        capture("after-b-year", app: app)
        app.buttons["sheet-back"].tap()
        XCTAssertEqual(profileValue(app, "profile-year"), "1991, From Apple Health", "back discards the sub-step's choice")

        chooseOnWheel(app, row: "profile-max", choice: "profile-max-measured", value: "192 bpm")
        XCTAssertTrue(app.buttons["profile-max-estimate"].label.contains("—"), "the year changed, so only the host can estimate")
        XCTAssertTrue(text(app, "Studio estimates your maximum from your year of birth and raises it when a workout goes higher. Use a measured maximum only if a test gave you one.").exists)
        capture("after-b-max-hr", app: app)
        app.buttons["profile-use"].tap()
        XCTAssertEqual(profileValue(app, "profile-max"), "192 bpm, Your measured maximum", "a measured maximum shows on the main row at once")

        chooseOnWheel(app, row: "profile-sleep", choice: "profile-sleep-own", value: "8:00")
        XCTAssertTrue(app.buttons["profile-sleep-default"].label.contains("7:30"))
        XCTAssertTrue(app.staticTexts["Each night's need starts here. Studio adds time after a hard day or short nights, and takes off naps."].exists)
        capture("after-sleep-need", app: app)
        app.buttons["profile-use"].tap()
        XCTAssertEqual(profileValue(app, "profile-sleep"), "8:00, Chosen on this iPhone")
    }

    @MainActor func testProfileSaveFails() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchProfile(app, set: "profile_new", health: "female", save: "offline")
        let sheet = app.descendants(matching: .any)["profile-sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 15))
        app.buttons["profile-health"].tap()
        XCTAssertTrue(app.staticTexts["Filled in from Apple Health. ghoops only read them."].waitForExistence(timeout: 5))
        chooseOnWheel(app, row: "profile-sleep", choice: "profile-sleep-own", value: "8:00")
        app.buttons["profile-use"].tap()
        app.buttons["profile-save"].tap()
        let banner = app.descendants(matching: .any)["profile-not-saved"]
        XCTAssertTrue(banner.waitForExistence(timeout: 5))
        XCTAssertTrue(banner.label.contains("NOT SAVED"))
        XCTAssertTrue(banner.label.contains("ghoops couldn't reach Studio, so your profile isn't saved. Your choices are kept; save again when Studio is back."))
        XCTAssertTrue(sheet.exists, "the sheet stays open")
        XCTAssertEqual(profileValue(app, "profile-sex"), "Female, From Apple Health", "the draft stays")
        XCTAssertEqual(profileValue(app, "profile-sleep"), "8:00, Chosen on this iPhone")
        capture("after-b-error", app: app)

        app.terminate()
        launchProfile(app, set: "profile_new", health: "female", save: "reject-birth_year")
        XCTAssertTrue(sheet.waitForExistence(timeout: 15))
        app.buttons["profile-health"].tap()
        XCTAssertTrue(app.staticTexts["Filled in from Apple Health. ghoops only read them."].waitForExistence(timeout: 5))
        app.buttons["profile-save"].tap()
        XCTAssertTrue(banner.waitForExistence(timeout: 5))
        XCTAssertTrue(banner.label.contains("Studio didn't accept your profile. Your choices are kept; check the marked row and save again."))
        XCTAssertEqual(profileValue(app, "profile-year"), "1991, Studio didn't accept this year. Choose again.")
        XCTAssertEqual(profileValue(app, "profile-sex"), "Female, From Apple Health", "only the named row is marked")
        chooseOnWheel(app, row: "profile-year", choice: "profile-year-choose", value: "1990")
        app.buttons["profile-use"].tap()
        XCTAssertEqual(profileValue(app, "profile-year"), "1990, Chosen on this iPhone", "changing the row clears its mark")
    }

    @MainActor func testProfileReopen() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchProfile(app, set: "profile_set", health: "female")
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 15))
        let sheet = app.descendants(matching: .any)["profile-sheet"]
        XCTAssertFalse(sheet.waitForExistence(timeout: 3), "a confirmed profile doesn't open by itself")
        let row = openMoreProfileRow(app)
        XCTAssertEqual(row.value as? String, "Female · born 1991 · max 184 bpm · sleep need 8:00")
        XCTAssertFalse(app.staticTexts["profile-caption"].exists)
        for gone in ["MAX HR OVERRIDE", "SLEEP BASE NEED", "TRIMP PROFILE"] { XCTAssertFalse(app.staticTexts[gone].exists, gone) }
        XCTAssertTrue(app.staticTexts["SCORE VERSION"].exists)
        // Scroll the row near the top, where the b-more panel shows it.
        if row.frame.minY > app.frame.height * 0.3 { scrollPage(app, up: true, distance: (row.frame.minY - app.frame.height * 0.15) / app.frame.height) }
        XCTAssertTrue(row.isHittable)
        capture("after-b-more", app: app)
        row.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["profile-health"].exists, "sex and year are set, so Apple Health isn't offered")
        XCTAssertEqual(profileValue(app, "profile-sex"), "Female, From Apple Health")
        XCTAssertEqual(profileValue(app, "profile-max"), "184 bpm, Estimated from age 35")
        XCTAssertEqual(profileValue(app, "profile-sleep"), "8:00, Chosen on this iPhone")
        capture("after-b-reopen", app: app)
    }

    @MainActor func testProfileOlderHost() {
        continueAfterFailure = false
        let app = XCUIApplication()
        launchProfile(app, set: "profile_older_host")
        XCTAssertTrue(app.buttons["tab-more"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.descendants(matching: .any)["profile-sheet"].waitForExistence(timeout: 3))
        app.buttons["tab-more"].tap()
        let trimp = app.staticTexts["TRIMP PROFILE"]
        reveal(trimp, in: app)
        XCTAssertTrue(app.staticTexts["MAX HR OVERRIDE"].exists && app.staticTexts["SLEEP BASE NEED"].exists)
        XCTAssertFalse(app.buttons["profile-row"].exists)
        XCTAssertFalse(app.staticTexts["YOU"].exists)
    }

    @MainActor private func scrollPage(_ app: XCUIApplication, up: Bool, distance: CGFloat = 0.5) {
        let lower = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        let upper = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8 - distance))
        (up ? lower : upper).press(forDuration: 0.05, thenDragTo: up ? upper : lower,
                                  withVelocity: .slow, thenHoldForDuration: 0.4)
        _ = app.wait(for: .runningForeground, timeout: 5)
    }

    @MainActor private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 {
            let bottom = ["tab-home", "edit-save", "edit-merge-commit", "edit-sport-use", "add-commit", "activity-start"].map { app.buttons[$0] }.filter { $0.exists && !$0.frame.isEmpty && app.frame.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }.map { $0.frame.minY }.min() ?? app.frame.maxY
            if element.isHittable && element.frame.maxY < bottom - 12 { return }
            scrollPage(app, up: true)
        }
        XCTFail("Control did not become visible above the fixed controls: \(element.identifier)")
    }

    @MainActor private func capture(_ name: String, app: XCUIApplication) {
        Thread.sleep(forTimeInterval: 0.3)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name + ".png"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

private extension XCUIElement {
    func waitForValue(_ value: String, timeout: TimeInterval) -> Bool {
        XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: self)], timeout: timeout) == .completed
    }
    func waitForLabel(prefix: String, timeout: TimeInterval) -> Bool {
        XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "label BEGINSWITH %@", prefix), object: self)], timeout: timeout) == .completed
    }
    func waitForLabel(containing text: String, timeout: TimeInterval) -> Bool {
        XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", text), object: self)], timeout: timeout) == .completed
    }
}
