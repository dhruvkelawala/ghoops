import WidgetKit
import GHealthCore
import SwiftUI

struct ScoresWidget: Widget {
    let kind = "ScoresWidget"
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: ScoresIntent.self, provider: ScoresProvider<ScoresIntent>()) { entry in
            HomeWidgetEntry(entry: entry).widgetURL(URL(string: "ghealth://today"))
        }.configurationDisplayName("ghoops scores").description("Recovery, strain and sleep from ghoops")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }
}
struct HomeWidgetEntry: View {
    let entry: ScoresEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        let layout = RidgeHomeLayout(family: family, metric: entry.metric)
        let model = entry.placeholder ? RidgeWidgetModel.placeholder(now: entry.date) : entry.data.ridge
        RidgeHomeView(model: model, layout: layout)
            .containerBackground(for: .widget) { RidgeWidgetBackground(art: entry.art, veil: layout.veil, glass: model.sheen) }
    }
}
struct LockScoresWidget: Widget {
    let kind = "LockScoresWidget"
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: LockScoresIntent.self, provider: ScoresProvider<LockScoresIntent>()) { entry in
            LockWidgetEntry(entry: entry).containerBackground(.clear, for: .widget).widgetURL(URL(string: "ghealth://today"))
        }.configurationDisplayName("ghoops Lock Screen scores").description("Recovery, strain and sleep at a glance")
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
struct LockWidgetEntry: View {
    let entry: ScoresEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        RidgeLockView(model: entry.placeholder ? RidgeWidgetModel.placeholder(now: entry.date) : entry.data.ridge,
                      family: family, metric: entry.metric, line: entry.line)
    }
}
@main
struct GHealthWidgets: WidgetBundle {
    var body: some Widget { ScoresWidget(); LockScoresWidget(); GoopActivityWidget() }
}
