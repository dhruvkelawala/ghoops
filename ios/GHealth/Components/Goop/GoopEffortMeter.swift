import SwiftUI
import GHealthCore

/// The effort rating's 0 to 10 meter (effort-rating-spec.md §14.2, direction 2), the one scrubbed control in ghoops
/// (DESIGN.md, Task controls). Touching sets the step under the finger, sliding moves it, and letting go commits it.
/// A finger that travels more than 44 pt up or down cancels, so a swipe to dismiss the sheet never saves.
struct GoopEffortMeter: View {
    /// The value the meter shows; it follows the finger.
    @Binding var value: Int?
    /// The stored rating, shown again when a touch is cancelled.
    var stored: Int?
    var onCommit: (Int) -> Void
    @Environment(\.goopInnerCard) private var innerCard
    @State private var cancelled = false

    /// Each step's colour: the heart-rate zone ramp from the lowest step to the highest, in pairs that follow Foster's
    /// words (rest and very easy, easy and moderate, somewhat hard and hard, very hard, maximal). A fixed design
    /// mapping of the 0–10 scale, not an engine number (effort-rating-spec.md §14.8).
    static let stepColors: [Color] = [
        Goop.Color.zone1, Goop.Color.zone1,
        Goop.Color.zone2, Goop.Color.zone2,
        Goop.Color.zone3, Goop.Color.zone3,
        Goop.Color.zone4, Goop.Color.zone4, Goop.Color.zone4,
        Goop.Color.zone5, Goop.Color.zone5,
    ]
    static let spacing: CGFloat = 4
    static let cancelDistance: CGFloat = 44

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: Self.spacing) {
                    ForEach(EffortScale.values, id: \.self) { step in
                        RoundedRectangle(cornerRadius: Goop.Metric.radiusSegment)
                            .fill(lit(step) ? Self.stepColors[step] : GoopInnerFills(innerCard).segmentOff)
                            .frame(height: 14 + 4 * CGFloat(step))
                    }
                }.frame(height: 54, alignment: .bottom).padding(.top, 16)
                HStack(spacing: Self.spacing) {
                    ForEach(EffortScale.values, id: \.self) { step in
                        Text("\(step)").goop(.axis).foregroundStyle(step == value ? Goop.Color.text1 : Goop.Color.iconMuted)
                            .frame(maxWidth: .infinity)
                    }
                }.padding(.top, 10)
            }
            .frame(width: width)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                guard !cancelled else { return }
                if abs(drag.translation.height) > Self.cancelDistance { cancelled = true; value = stored; return }
                value = Self.step(at: drag.location.x, width: width)
            }.onEnded { drag in
                defer { cancelled = false }
                guard !cancelled, abs(drag.translation.height) <= Self.cancelDistance else { value = stored; return }
                let step = Self.step(at: drag.location.x, width: width)
                value = step
                onCommit(step)
            })
        }
        .frame(height: 16 + 54 + 10 + 14)
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement()
        .accessibilityLabel("How hard it felt")
        .accessibilityValue(value.map(EffortScale.spoken) ?? "Not rated")
        .accessibilityHint("Swipe up or down to choose, then double-tap to save.")
        .accessibilityIdentifier("rating-meter")
        .accessibilityAdjustableAction { direction in
            let current = value ?? (direction == .increment ? -1 : EffortScale.values.count)
            value = min(EffortScale.values.last ?? 0, max(EffortScale.values.first ?? 0, current + (direction == .increment ? 1 : -1)))
        }
        .accessibilityAction { if let value { onCommit(value) } }
    }

    private func lit(_ step: Int) -> Bool { value.map { step <= $0 } ?? false }

    /// The step under a point `x` across a meter `width` wide, clamped to the scale.
    static func step(at x: CGFloat, width: CGFloat) -> Int {
        let count = EffortScale.values.count
        let pitch = (width + spacing) / CGFloat(count)
        return min(count - 1, max(0, Int((x / max(1, pitch)).rounded(.down))))
    }
}
