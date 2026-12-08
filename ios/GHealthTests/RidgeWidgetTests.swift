import Testing
import WidgetKit
@testable import GHealth

/// widgets-redesign-spec §3.2: the provider draws art only for the Home Screen families.
@Suite struct RidgeWidgetTests {
    @Test func eachHomeScreenFamilyTakesItsSlice() {
        #expect(RidgeSlice.window(for: .systemSmall) == .small)
        #expect(RidgeSlice.window(for: .systemMedium) == .medium)
        #expect(RidgeSlice.window(for: .systemLarge) == .large)
    }

    @Test func lockScreenFamiliesDrawNoArt() {
        for family in [WidgetFamily.accessoryCircular, .accessoryRectangular, .accessoryInline] {
            #expect(RidgeSlice.window(for: family) == nil)
        }
    }

    @Test func aSliceRendersAtTheWidgetsPixelSize() throws {
        let image = try #require(RidgeSlice.render(night: nil, date: "2026-03-10", seed: 7, slice: .large, size: CGSize(width: 338, height: 354), scale: 3))
        #expect(image.width == 1014 && image.height == 1062)
    }
}
