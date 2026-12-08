import SwiftUI
import GHealthCore

/// The Ridge Lock Screen Live Activity (widgets-redesign-spec §6.1): heart rate and status, the trail, then the three stats.
struct RidgeLiveActivityView: View {
    var attributes: GoopActivityAttributes
    var state: GoopActivityAttributes.ContentState
    var isStale = false
    var identifier = "live-activity-view"

    /// The ground behind the activity: `ridgeSky1` to `ridgeSky0` at 96 %.
    static var ground: LinearGradient {
        LinearGradient(colors: [Goop.Color.ridgeSky1.opacity(0.96), Goop.Color.ridgeSky0.opacity(0.96)], startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        let readout = state.readout(isStale: isStale)
        let ended = readout.heart == .ended
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                if ended {
                    HStack(spacing: 10) {
                        Image(systemName: ActivitySport.sport(attributes.exerciseType).symbol).font(.system(size: 22))
                        Text(attributes.displayName.uppercased()).goop(.labelWorkoutTitle).lineLimit(1).minimumScaleFactor(0.75)
                    }.foregroundStyle(Goop.Color.text1)
                        .accessibilityElement(children: .ignore).accessibilityLabel(attributes.displayName)
                        .accessibilityIdentifier("live-activity-sport")
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "heart.fill").font(.system(size: 20)).foregroundStyle(readout.heartColor)
                            Text(readout.value).goop(.valueLiveActivityHR).foregroundStyle(readout.valueColor)
                            if readout.showsUnit { Text("bpm").goop(.legend).foregroundStyle(Goop.Color.iconMuted) }
                        }.opacity(readout.opacity)
                            .accessibilityElement(children: .ignore).accessibilityLabel(readout.spoken)
                            .accessibilityIdentifier("live-activity-bpm")
                            .privacySensitive()
                        Text(readout.statusText).goop(.labelTiny).foregroundStyle(readout.statusColor).lineLimit(1).fixedSize()
                            .padding(.leading, 12)
                            .accessibilityLabel(readout.statusSpoken).accessibilityIdentifier("live-activity-status")
                            .privacySensitive()
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 1) {
                    HStack(spacing: 7) {
                        Image(systemName: "stopwatch").font(.system(size: 16)).foregroundStyle(Goop.Color.strainLight)
                        GoopActivityTimer(attributes: attributes, state: state).goop(.valueLiveStat).fixedSize()
                    }
                    if ended {
                        Text(readout.statusText).goop(.labelTimerPill)
                            .accessibilityLabel(readout.statusSpoken).accessibilityIdentifier("live-activity-status")
                    } else if state.isPaused {
                        Text("PAUSED").goop(.labelTimerPill)
                    }
                }
            }.frame(height: 40)
            Group {
                if ended {
                    Text(state.endedNote ?? "").goop(.bodySmall).foregroundStyle(Goop.Color.textSoft)
                        .multilineTextAlignment(.leading).lineLimit(2).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("live-activity-note")
                } else if let trail = state.hrTrail {
                    GoopHRTrail(trail: trail, zones: state.hrTrailZones, readout: readout)
                        .accessibilityElement().accessibilityLabel("Heart rate, last \(Int(Double(HRTrail.count) * HRTrail.width / 60)) minutes").accessibilityIdentifier("live-activity-trail")
                        .privacySensitive()
                } else {
                    ActivityZoneMeter(zone: readout.zone, marker: true).opacity(readout.opacity)
                        .accessibilityIdentifier("live-activity-zone-meter").privacySensitive()
                }
            }.frame(height: 36).padding(.top, 4)
            RidgeLiveStats(state: state, ended: ended).padding(.top, 8)
        }.padding(.horizontal, 16).padding(.vertical, 12).foregroundStyle(.white)
            .background { RidgeLiveHeightProbe() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(identifier)
    }
}

/// Debug builds report the Lock Screen view's laid-out height to UI tests, which check it stays at or under 160 pt
/// (widgets-redesign-spec D9). Release builds draw nothing here.
private struct RidgeLiveHeightProbe: View {
    var body: some View {
        #if DEBUG
        GeometryReader { proxy in
            Color.clear.accessibilityElement().accessibilityLabel(String(format: "%.1f", proxy.size.height))
                .accessibilityIdentifier("live-activity-height")
        }
        #else
        EmptyView()
        #endif
    }
}

/// The three-stat row (D3): labels sit under their values because beside them the row would need about 366 pt of 339.
struct RidgeLiveStats: View {
    var state: GoopActivityAttributes.ContentState
    var ended: Bool

    var body: some View {
        HStack(spacing: 0) {
            if let low = state.targetLow, let high = state.targetHigh {
                cell(ended ? "STRAIN" : "EST. STRAIN", value: GoopFormat.number(state.strainEstimate, decimals: 1), color: Goop.Color.strainLight)
                rule
                cell("EST. DAY STRAIN", value: GoopFormat.number(state.dayStrain, decimals: 1))
                rule
                cell("TARGET", value: "\(GoopFormat.number(low, decimals: 1))–\(GoopFormat.number(high, decimals: 1))", reached: state.targetWithin == true)
            } else {
                cell(ended ? "STRAIN" : "EST. STRAIN", value: GoopFormat.number(state.strainEstimate, decimals: 1), color: Goop.Color.strainLight)
                rule
                cell("AVG HR", value: state.avgHR.map(String.init) ?? "—")
            }
        }
    }

    private var rule: some View { Rectangle().fill(Goop.Color.plotGrid).frame(width: 1, height: 23) }

    private func cell(_ label: String, value: String, color: Color = Goop.Color.text1, reached: Bool = false) -> some View {
        VStack(spacing: 0) {
            Text(value).goop(.valueLiveStat).foregroundStyle(value == "—" ? Goop.Color.text2 : color).lineLimit(1).minimumScaleFactor(0.8)
            HStack(spacing: 4) {
                if reached { Image(systemName: "checkmark").font(.system(size: 8, weight: .semibold)).foregroundStyle(Goop.Color.positive) }
                Text(label).goop(.labelMicro).foregroundStyle(Goop.Color.iconMuted)
            }
        }.frame(maxWidth: .infinity).privacySensitive()
    }
}

/// The minimal island (spec §6.3): the trail at 22 × 12 with no fill or dot; the sport symbol once ended.
struct RidgeIslandMinimal: View {
    var readout: LiveReadout
    var symbol: String
    var trail: [Int?]?
    var zones: [Int?]?

    var body: some View {
        Group {
            if readout.heart == .ended {
                Image(systemName: symbol).foregroundStyle(Goop.Color.text1)
            } else if let trail {
                GoopHRTrail(trail: trail, zones: zones, readout: readout, dot: false, fill: false, lineWidth: 1.4).frame(width: 22, height: 12)
            } else {
                Image(systemName: "heart.fill").foregroundStyle(readout.heartColor).opacity(readout.opacity)
            }
        }.accessibilityElement().accessibilityLabel(readout.chipSpoken).accessibilityIdentifier("live-island-minimal").privacySensitive()
    }
}

/// The expanded island's centre (spec §6.3): heart rate and timer, the trail, then status and the estimate.
struct RidgeIslandExpanded: View {
    var attributes: GoopActivityAttributes
    var state: GoopActivityAttributes.ContentState
    var isStale = false

    var body: some View {
        let readout = state.readout(isStale: isStale)
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                if readout.heart == .ended {
                    HStack(spacing: 8) {
                        Image(systemName: ActivitySport.sport(attributes.exerciseType).symbol)
                        Text(attributes.displayName.uppercased()).goop(.labelWorkoutTitle).lineLimit(1)
                    }.accessibilityElement(children: .ignore).accessibilityLabel(attributes.displayName)
                        .accessibilityIdentifier("live-activity-sport")
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "heart.fill").foregroundStyle(readout.heartColor)
                        Text(readout.value).goop(.valueIslandHR).foregroundStyle(readout.valueColor)
                        if readout.showsUnit { Text("bpm").goop(.legend).foregroundStyle(Goop.Color.iconMuted) }
                    }.opacity(readout.opacity).accessibilityElement(children: .ignore).accessibilityLabel(readout.spoken)
                        .accessibilityIdentifier("live-island-bpm").privacySensitive()
                }
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Image(systemName: "stopwatch").foregroundStyle(Goop.Color.strainLight)
                    GoopActivityTimer(attributes: attributes, state: state).goop(.valueLiveStat).fixedSize()
                }
            }
            Group {
                if readout.heart == .ended {
                    Color.clear
                } else if let trail = state.hrTrail {
                    GoopHRTrail(trail: trail, zones: state.hrTrailZones, readout: readout)
                } else {
                    ActivityZoneMeter(zone: readout.zone, marker: true).opacity(readout.opacity)
                }
            }.frame(height: 36)
            HStack(alignment: .firstTextBaseline) {
                Text(readout.statusText).goop(.labelTiny).foregroundStyle(readout.statusColor)
                    .accessibilityLabel(readout.statusSpoken).accessibilityIdentifier("live-activity-status").privacySensitive()
                Spacer(minLength: 8)
                RidgeLabelled(label: readout.heart == .ended ? "STRAIN" : "EST. STRAIN", style: .labelMicro) {
                    Text(GoopFormat.number(state.strainEstimate, decimals: 1)).goop(.valueIsland)
                        .foregroundStyle(state.strainEstimate == nil ? Goop.Color.text2 : Goop.Color.strainLight)
                }.privacySensitive()
            }
        }.padding(.horizontal, 22).padding(.top, 14).padding(.bottom, 16).foregroundStyle(.white)
            .accessibilityElement(children: .contain).accessibilityIdentifier("live-island-expanded")
    }
}
