#if DEBUG
import SwiftUI
import GHealthCore
import WidgetKit

struct WidgetPreviewHost: View {
    @Environment(AppModel.self) private var model
    private var data: WidgetData { WidgetData(cached: model.cached, paired: model.paired, date: model.now) }
    var body: some View {
        if let live = model.livePreview { LiveActivityPreview(preview: live, host: model.hostName) }
        else { ridge }
    }

    /// widgets-redesign-spec §12: the Ridge views at their real point sizes, in the spec's order.
    private var ridge: some View {
        let ridge = data.ridge
        let seed = GoopBackgroundSeed.day(ridge.artDate, base: GoopBackgroundSeed.phone)
        func art(_ slice: RidgeSlice.Window, _ size: CGSize) -> RidgeArt? {
            RidgeSlice.render(night: ridge.night, date: ridge.artDate, seed: seed, slice: slice, size: size, scale: RidgeSlice.scale).map(RidgeArt.init)
        }
        let small = CGSize(width: 158, height: 158), medium = CGSize(width: 338, height: 158), large = CGSize(width: 338, height: 354)
        let smallArt = art(.small, small), mediumArt = art(.medium, medium), largeArt = art(.large, large)
        return ScrollView {
            VStack(spacing: 18) {
                Text("Widgets · \(model.fixtureSet?.rawValue ?? "fresh")").goop(.heading)
                HStack(spacing: 14) {
                    ridgeHome(ridge, .small(.recovery), art: smallArt, size: small).accessibilityIdentifier("widget-ridge-small")
                    ridgeHome(ridge, .small(.all), art: smallArt, size: small).accessibilityIdentifier("widget-ridge-small-all")
                }
                HStack(spacing: 14) {
                    ridgeHome(ridge, .small(.strain), art: smallArt, size: small).accessibilityIdentifier("widget-ridge-small-strain")
                    ridgeHome(ridge, .small(.sleep), art: smallArt, size: small)
                }
                ridgeHome(ridge, .medium, art: mediumArt, size: medium).accessibilityIdentifier("widget-ridge-medium")
                ridgeHome(ridge, .large, art: largeArt, size: large).accessibilityIdentifier("widget-ridge-large")
                Text("9:41").font(Font(GoopFont.nunito(64, weight: 600))).foregroundStyle(.white.opacity(0.88)).padding(.top, 6) // goop-lint: allow rawfont: simulated Lock Screen clock
                VStack(spacing: 18) {
                    HStack(spacing: 14) {
                        ridgeHome(ridge, .small(.hrv), art: smallArt, size: small).accessibilityIdentifier("widget-hrv-small")
                        RidgeLockView(model: ridge, family: .accessoryRectangular, line: .none).frame(width: 160, height: 72)
                            .accessibilityElement(children: .contain).accessibilityIdentifier("widget-lock-rect")
                    }
                    HStack(spacing: 14) {
                        RidgeLockView(model: ridge, family: .accessoryRectangular, line: .bedtime).frame(width: 160, height: 72)
                            .accessibilityElement(children: .contain).accessibilityIdentifier("widget-lock-rect-bedtime")
                        RidgeLockView(model: ridge, family: .accessoryRectangular, line: .hrv).frame(width: 160, height: 72)
                            .accessibilityElement(children: .contain).accessibilityIdentifier("widget-lock-rect-hrv")
                    }
                    HStack(spacing: 12) {
                        ForEach([ScoreMetric.sleep, .recovery, .strain, .hrv], id: \.self) { metric in
                            RidgeLockView(model: ridge, family: .accessoryCircular, metric: metric).frame(width: 72, height: 72)
                                .background(.white.opacity(0.12), in: Circle())
                                .accessibilityIdentifier(metric == .hrv ? "widget-lock-hrv" : "widget-lock-\(metric.rawValue)")
                        }
                    }
                    RidgeLockView(model: ridge, family: .accessoryInline).frame(width: 257, height: 26).accessibilityIdentifier("widget-lock-inline")
                }.accessibilityElement(children: .contain).accessibilityIdentifier("widget-parity")
                Text("STANDBY").goop(.labelCard).padding(.top, 6)
                HStack(spacing: 14) {
                    RidgeHomeView(model: ridge, layout: .small(.recovery)).frame(width: small.width, height: small.height).background(.black)
                    RidgeHomeView(model: ridge, layout: .small(.all)).frame(width: small.width, height: small.height).background(.black)
                }.accessibilityElement(children: .contain).accessibilityIdentifier("widget-ridge-standby")
                Text(GoopFont.check).goop(.bodySmall).accessibilityIdentifier("font-check")
            }.padding(.horizontal, 18).padding(.top, 24).padding(.bottom, 40).frame(maxWidth: .infinity)
        }.background(Goop.Gradient.widgetWallpaper.ignoresSafeArea()).foregroundStyle(.white).dynamicTypeSize(.large).accessibilityIdentifier("widget-preview")
    }

    private func ridgeHome(_ ridge: RidgeWidgetModel, _ layout: RidgeHomeLayout, art: RidgeArt?, size: CGSize) -> some View {
        RidgeHomeView(model: ridge, layout: layout).frame(width: size.width, height: size.height)
            .background { RidgeWidgetBackground(art: art, veil: layout.veil, glass: ridge.sheen) }
            .clipShape(RoundedRectangle(cornerRadius: 22)) // goop-lint: allow radius: simulated system widget corner
            .containerShape(RoundedRectangle(cornerRadius: 22)) // goop-lint: allow radius: simulated system widget corner
            .accessibilityElement(children: .contain)
    }
}
#endif
