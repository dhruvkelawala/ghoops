import SwiftUI
import GHealthCore

enum GoopRowDisclosure { case none, push }
enum GoopRowNoteTone { case normal, caution }

struct GoopRow<Trailing: View>: View {
    var label: String
    var note: String?
    var noteTone: GoopRowNoteTone
    var disclosure: GoopRowDisclosure = .none
    var alignment: VerticalAlignment = .firstTextBaseline
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dynamicTypeSize) private var typeSize
    init(_ label: String, note: String? = nil, noteTone: GoopRowNoteTone = .normal, disclosure: GoopRowDisclosure = .none,
         alignment: VerticalAlignment = .firstTextBaseline, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.label = label
        self.note = note
        self.noteTone = noteTone
        self.disclosure = disclosure
        self.alignment = alignment
        self.trailing = trailing
    }
    var body: some View {
        Group {
            if note == nil { plain }
            else { noted }
        }.padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 48)
            .background { GoopCardGround(kind: .row, radius: Goop.Metric.radiusPicker) }
            .overlay {
                if noteTone == .caution { RoundedRectangle(cornerRadius: Goop.Metric.radiusPicker).strokeBorder(Goop.Color.caution, lineWidth: 1) }
            }
    }
    private var plain: some View {
        HStack(alignment: alignment, spacing: 16) {
            Text(label).goop(.labelCard).layoutPriority(1)
            Spacer(minLength: 0)
            value
        }
    }
    /// A note sits under the label in `rowNote`, as `GoopSheetRow` draws it (onboarding-spec §4.8). At accessibility
    /// sizes the value moves under the label and note (DESIGN.md Layout).
    @ViewBuilder private var noted: some View {
        let label = VStack(alignment: .leading, spacing: 3) {
            Text(self.label).goop(.labelCard)
            if let note {
                Text(note).goop(.rowNote).foregroundStyle(noteTone == .caution ? Goop.Color.caution : Goop.Color.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) {
                label
                HStack { Spacer(minLength: 0); value }
            }
        } else {
            HStack(alignment: .center, spacing: 16) {
                label.layoutPriority(1)
                Spacer(minLength: 0)
                value
            }
        }
    }
    private var value: some View {
        HStack(alignment: alignment, spacing: 8) {
            trailing().multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
            switch disclosure {
            case .none: EmptyView()
            case .push: GoopSymbol(name: "chevron.right", size: 12, color: Goop.Color.textSoft)
            }
        }
    }
}

struct GoopRowValue: View {
    var text: String
    var body: some View { Text(text).goop(.bodySmall).foregroundStyle(Goop.Color.textSoft) }
}

extension GoopRow where Trailing == GoopRowValue {
    init(_ label: String, value: String, note: String? = nil, noteTone: GoopRowNoteTone = .normal, disclosure: GoopRowDisclosure = .none) {
        self.init(label, note: note, noteTone: noteTone, disclosure: disclosure) { GoopRowValue(text: value) }
    }
}

struct GoopTimeRow: View {
    var label: String
    @Binding var time: Date
    var range: ClosedRange<Date>
    var identifier: String
    var date: String?
    init(_ label: String, time: Binding<Date>, range: ClosedRange<Date>, identifier: String, date: String? = nil) {
        self.label = label
        self._time = time
        self.range = range
        self.identifier = identifier
        self.date = date
    }
    var body: some View {
        GoopRow(label, alignment: .center) {
            if let date {
                Text(date).goop(.bodySmall).foregroundStyle(Goop.Color.textSoft).accessibilityIdentifier("\(identifier)-date")
            }
            DatePicker(label, selection: $time, in: range, displayedComponents: .hourAndMinute)
                .datePickerStyle(.compact).labelsHidden().tint(Goop.Color.strain)
                .environment(\.timeZone, ReportingZone.current.timeZone).accessibilityIdentifier(identifier)
                .accessibilityLabel(date == nil ? label.capitalized : "\(label.capitalized), \(ActivityTime.spokenDate(time))")
        }
    }
}
