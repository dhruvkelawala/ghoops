import ActivityKit
import GHealthCore
import SwiftUI
import WidgetKit

struct GoopActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: GoopActivityAttributes.self) { context in
            GoopActivityLockView(attributes: context.attributes, state: context.state, isStale: context.isStale)
                .activitySystemActionForegroundColor(.white)
                .widgetURL(URL(string: "ghealth://activity"))
        } dynamicIsland: { context in
            let readout = context.state.readout(isStale: context.isStale)
            let symbol = ActivitySport.sport(context.attributes.exerciseType).symbol
            return DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    RidgeIslandExpanded(attributes: context.attributes, state: context.state, isStale: context.isStale)
                }
            } compactLeading: {
                GoopIslandLeading(readout: readout, symbol: symbol)
            } compactTrailing: {
                GoopActivityTimer(attributes: context.attributes, state: context.state).goop(.valueLock).frame(width: 58)
            } minimal: {
                RidgeIslandMinimal(readout: readout, symbol: symbol, trail: context.state.hrTrail, zones: context.state.hrTrailZones)
            }.keylineTint(Goop.Color.ridgeRim).widgetURL(URL(string: "ghealth://activity"))
        }
    }
}

/// The Lock Screen Live Activity: the Ridge layout on its night-sky ground.
struct GoopActivityLockView: View {
    var attributes: GoopActivityAttributes
    var state: GoopActivityAttributes.ContentState
    var isStale: Bool

    var body: some View {
        RidgeLiveActivityView(attributes: attributes, state: state, isStale: isStale)
            .background(RidgeLiveActivityView.ground)
            .overlay { RoundedRectangle(cornerRadius: Goop.Metric.radiusLiveActivity).strokeBorder(.white.opacity(0.08), lineWidth: 1) }
            .activityBackgroundTint(Goop.Color.ridgeSky0.opacity(0.96))
    }
}
