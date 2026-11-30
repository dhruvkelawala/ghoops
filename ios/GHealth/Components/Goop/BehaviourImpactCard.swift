import SwiftUI
import GHealthCore

struct BehaviourImpactCard: View {
    let impact: JournalImpact
    let behaviours: [JournalBehaviour]
    let constants: JournalConstants?
    let updating: Bool

    var body: some View {
        let rows = behaviours.compactMap { behaviour in
            impact.behaviours.first { $0.key == behaviour.key }.map { (behaviour, $0) }
        }
        GoopCard {
            HStack(spacing: 8) {
                Text("BEHAVIOUR IMPACT").goop(.labelCard).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if updating {
                    Text("UPDATING").goop(.labelMicro).foregroundStyle(Goop.Color.text2)
                        .accessibilityIdentifier("journal-impact-updating")
                }
            }.frame(minHeight: 28)
            ForEach(rows.indices, id: \.self) { index in
                if index > 0 { GoopDivider() }
                let (behaviour, result) = rows[index]
                row(name: behaviour.name, result: result)
            }
            GoopFootnote(text: JournalText.impactFootnote(windowDays: constants?.windowDays))
                .padding(.top, 12)
                .accessibilityIdentifier("journal-impact-footnote")
        }.accessibilityElement(children: .contain).accessibilityIdentifier("journal-impact-card")
    }

    private func row(name: String, result: JournalImpactBehaviour) -> some View {
        let value = JournalText.impactValue(result)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name.uppercased()).goop(.labelCard)
                Text(JournalText.impactNote(result, minAnswers: constants?.minAnswers))
                    .goop(.rowNote).foregroundStyle(Goop.Color.text2).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                Text(value.text).goop(.valueMid).foregroundStyle(value.direction == nil ? Goop.Color.text2 : Goop.Color.text1)
                    .fixedSize()
                if let direction = value.direction { GoopComparison(direction: direction, metric: .recovery) }
            }
        }.padding(.vertical, 12)
    }
}
