import SwiftUI
import GHealthCore

/// The PROFILE task sheet (onboarding-spec §4.2 to §4.5, direction B). ABOUT YOU holds what a person knows; SCORING holds
/// what the host works out, with an override. Every value, default and range comes from `status.profile` (The Profile Rule).
struct ProfileSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProfileDraft
    @State private var step = Step.main
    @State private var saving = false
    @State private var reading = false
    @State private var failure: String?
    @State private var rejected: ProfileField?
    @AccessibilityFocusState private var bannerFocused: Bool
    @State private var sexChoice: String?
    @State private var yearRow: YearRow?
    @State private var wheelYear = 0
    @State private var maxRow = MaxRow.estimate
    @State private var wheelMax = 0
    @State private var sleepRow = SleepRow.hostDefault
    @State private var wheelSleep = 0

    enum Step { case main, sex, year, max, sleep }
    /// The selected row of a sub-step; a wheel row's number lives in its wheel until USE.
    enum YearRow { case appleHealth, fitbit, choose }
    enum MaxRow { case estimate, measured }
    enum SleepRow { case hostDefault, own }

    init(profile: Profile) { _draft = State(initialValue: ProfileDraft(profile: profile)) }

    private var host: HostName { model.hostName }

    var body: some View {
        GoopTaskSheet(title: title, back: step == .main ? nil : { step = .main }, closeIdentifier: "profile-close", commit: commit) {
            switch step {
            case .main: main
            case .sex: sexStep
            case .year: yearStep
            case .max: maxStep
            case .sleep: sleepStep
            }
        }
        .interactiveDismissDisabled(saving)
        .accessibilityElement(children: .contain).accessibilityIdentifier("profile-sheet")
    }

    private var title: String {
        switch step {
        case .main: "PROFILE"
        case .sex: "SEX"
        case .year: "YEAR OF BIRTH"
        case .max: "MAX HEART RATE"
        case .sleep: "BASE SLEEP NEED"
        }
    }

    private var commit: GoopCommit {
        switch step {
        case .main: GoopCommit(title: "SAVE PROFILE", symbol: "checkmark", identifier: "profile-save", busy: saving, action: save)
        case .sex: use(enabled: sexChoice != nil) { if let sexChoice { draft.chooseSex(sexChoice) }; done(.sex) }
        case .year: use(enabled: yearRow != nil) {
            switch yearRow {
            case .appleHealth?: draft.choose(.appleHealth)
            case .fitbit?: draft.choose(.fitbit)
            case .choose?: draft.choose(.chosen(wheelYear))
            case nil: break
            }
            done(.birthYear)
        }
        case .max: use { draft.choose(maxRow == .estimate ? .estimate : .measured(wheelMax)); done(.maxHrOverrideBpm) }
        case .sleep: use { draft.choose(sleepRow == .hostDefault ? .hostDefault : .own(wheelSleep)); done(.sleepBaseNeedMinutes) }
        }
    }

    private func use(enabled: Bool = true, _ action: @escaping () -> Void) -> GoopCommit {
        GoopCommit(title: "USE", symbol: "checkmark", identifier: "profile-use", enabled: enabled, action: action)
    }

    /// USE copies the choice into the draft and returns to the main sheet; changing a marked row clears its mark (§4.5).
    private func done(_ field: ProfileField) {
        if rejected == field { rejected = nil }
        step = .main
    }

    // MARK: Main sheet

    private var main: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let failure {
                GoopBanner(text: failure, title: ProfileText.notSaved, symbol: "exclamationmark.triangle", tone: .caution)
                    .accessibilityElement(children: .combine).accessibilityFocused($bannerFocused)
                    .accessibilityIdentifier("profile-not-saved").padding(.bottom, 8)
            }
            Text(ProfileText.lead(host: host)).goop(.bodyMid).foregroundStyle(Goop.Color.legendText)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 12)
            GoopSectionLabel(title: "ABOUT YOU").padding(.bottom, 2)
            row("SEX (FOR BASELINES)", spoken: "Sex (for baselines)", field: .sex, note: ProfileText.sexNote(draft, host: host),
                text: ProfileText.sexValue(draft.sex), id: "profile-sex", to: .sex) {
                GoopRowValue(text: ProfileText.sexValue(draft.sex))
            }
            row("YEAR OF BIRTH", spoken: "Year of birth", field: .birthYear, note: ProfileText.yearNote(draft, host: host),
                text: ProfileText.yearValue(draft) ?? "Not set", id: "profile-year", to: .year) {
                if let year = ProfileText.yearValue(draft) { Text(year).goop(.valueMid) }
                else { GoopRowValue(text: "Not set") }
            }
            health
            GoopSectionLabel(title: "SCORING").padding(.top, 16).padding(.bottom, 2)
            let max = ProfileText.maxRow(draft, host: host)
            row("MAX HEART RATE", spoken: "Max heart rate", field: .maxHrOverrideBpm, note: max.note,
                text: max.value.map(ProfileText.bpm) ?? "—", id: "profile-max", to: .max) {
                if let value = max.value {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(value)").goop(.valueMid)
                        Text("bpm").goop(.unitSmall).foregroundStyle(Goop.Color.text2)
                    }
                } else { Text("—").goop(.valueMid).foregroundStyle(Goop.Color.text2) }
            }
            row("BASE SLEEP NEED", spoken: "Base sleep need", field: .sleepBaseNeedMinutes, note: ProfileText.sleepNote(draft, host: host),
                text: ProfileText.sleepValue(draft), id: "profile-sleep", to: .sleep) {
                Text(ProfileText.sleepValue(draft)).goop(.valueMid)
            }
            VStack(alignment: .leading, spacing: 18) {
                ForEach(ProfileText.footnotes(host: host), id: \.self) { GoopFootnote(text: $0) }
            }.padding(.top, 2)
        }
        .disabled(saving)
    }

    /// FILL FROM APPLE HEALTH while sex or year is unset and the sheet hasn't read it; after a read, the footnote (§4.2 item 4).
    @ViewBuilder private var health: some View {
        if let fill = draft.healthFill {
            GoopFootnote(text: ProfileText.healthFootnote(fill)).accessibilityIdentifier("profile-health-note").padding(.top, 2)
        } else if draft.offersHealth, model.healthReader.isAvailable {
            GoopButton(title: ProfileText.healthButton, busy: reading, identifier: "profile-health") { readHealth() }
                .disabled(reading).padding(.top, 4)
        }
    }

    private func row<Value: View>(_ label: String, spoken: String, field: ProfileField, note: String?, text: String, id: String,
                                  to target: Step, @ViewBuilder value: @escaping () -> Value) -> some View {
        let marked = rejected == field
        let shownNote = marked ? ProfileText.rejectionNote(field, host: host) : note
        return Button { open(target) } label: {
            GoopRow(label, note: shownNote, noteTone: marked ? .caution : .normal, disclosure: .push, alignment: .center, trailing: value)
        }
        .accessibilityLabel(spoken)
        .accessibilityValue([ProfileText.spoken(text), shownNote].compactMap { $0 }.joined(separator: ", "))
        .accessibilityIdentifier(id)
    }

    private func readHealth() {
        reading = true
        Task {
            let read = await model.healthReader.read()
            let before = draft
            draft.fill(from: read)
            if rejected == .sex, draft.sex != before.sex { rejected = nil }
            if rejected == .birthYear, draft.birthYear != before.birthYear { rejected = nil }
            reading = false
        }
    }

    private func open(_ target: Step) {
        sexChoice = draft.sex
        yearRow = switch draft.yearChoice {
        case .appleHealth?: .appleHealth
        case .fitbit?: .fitbit
        case .chosen?: .choose
        case nil: nil
        }
        wheelYear = draft.birthYear.flatMap { draft.yearWheel.contains($0) ? $0 : nil } ?? draft.yearWheelStart
        maxRow = draft.maxChoice == .estimate ? .estimate : .measured
        wheelMax = draft.maxHrOverride.flatMap { draft.maxWheel.contains($0) ? $0 : nil } ?? draft.maxWheelStart
        sleepRow = draft.sleepChoice == .hostDefault ? .hostDefault : .own
        wheelSleep = draft.sleepWheelStart
        step = target
    }

    private func save() {
        saving = true
        rejected = nil
        Task {
            defer { saving = false }
            do {
                _ = try await model.saveProfile(draft.request())
                dismiss()
            } catch is CancellationError {
            } catch {
                failure = ProfileText.saveFailure(error, host: host)
                if let rejection = error as? ProfileRejection {
                    rejected = rejection.field
                    await model.refreshAfterProfileRejection()
                    if let profile = model.profile { draft.rebase(onto: profile) }
                }
                bannerFocused = true
            }
        }
    }

    // MARK: Sub-steps (§4.4)

    private var sexStep: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(draft.stored.sex.options, id: \.self) { option in
                GoopChoiceRow(symbol: option == "not_stated" ? "hand.raised" : "person", title: ProfileText.sexOptionTitle(option),
                              note: option == draft.health?.sex ? ProfileText.healthRowNote : nil, selected: sexChoice == option,
                              identifier: "profile-sex-\(option)") { sexChoice = option }
            }
            GoopFootnote(text: ProfileText.sexFootnote(draft.stored, host: host)).padding(.top, 6)
        }.padding(.top, 8)
    }

    private var yearStep: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let year = draft.health?.birthYear {
                GoopChoiceRow(symbol: "heart.text.clipboard", title: "APPLE HEALTH", note: String(year), selected: yearRow == .appleHealth,
                              identifier: "profile-year-health") { yearRow = .appleHealth }
            }
            if let age = draft.stored.fitbitAge {
                GoopChoiceRow(symbol: "person.crop.circle", title: "FITBIT PROFILE", note: ProfileText.fitbitAgeNote(age), selected: yearRow == .fitbit,
                              identifier: "profile-year-fitbit") { yearRow = .fitbit }
            }
            let choosing = yearRow == .choose
            GoopChoiceRow(symbol: "calendar", title: "CHOOSE A YEAR", note: choosing ? String(wheelYear) : ProfileText.choose, selected: choosing,
                          identifier: "profile-year-choose") { yearRow = .choose }
            if choosing {
                wheel("Year of birth", selection: $wheelYear, values: draft.yearWheel, text: { String($0) }, id: "profile-year-wheel")
            }
            GoopFootnote(text: ProfileText.yearFootnote(host: host)).padding(.top, 6)
        }.padding(.top, 8)
    }

    private var maxStep: some View {
        VStack(alignment: .leading, spacing: 8) {
            GoopChoiceRow(symbol: "heart", title: "ESTIMATE FROM AGE", note: ProfileText.estimateNote(draft), selected: maxRow == .estimate,
                          identifier: "profile-max-estimate") { maxRow = .estimate }
            let measuring = maxRow == .measured
            GoopChoiceRow(symbol: "waveform.path.ecg", title: "MEASURED MAXIMUM",
                          note: measuring ? ProfileText.bpm(wheelMax) : draft.maxHrOverride.map(ProfileText.bpm) ?? ProfileText.choose,
                          selected: measuring, identifier: "profile-max-measured") { maxRow = .measured }
            if measuring {
                wheel("Measured maximum", selection: $wheelMax, values: draft.maxWheel, text: ProfileText.bpm, id: "profile-max-wheel")
            }
            GoopFootnote(text: ProfileText.maxFootnote(host: host)).padding(.top, 6)
        }.padding(.top, 8)
    }

    private var sleepStep: some View {
        VStack(alignment: .leading, spacing: 8) {
            GoopChoiceRow(symbol: "moon", title: "DEFAULT", note: GoopFormat.duration(draft.stored.sleepBaseNeedMinutes.default),
                          selected: sleepRow == .hostDefault, identifier: "profile-sleep-default") { sleepRow = .hostDefault }
            let own = sleepRow == .own
            GoopChoiceRow(symbol: "slider.horizontal.3", title: "YOUR OWN",
                          note: own ? GoopFormat.duration(wheelSleep) : draft.sleepChoice == .hostDefault ? ProfileText.choose : GoopFormat.duration(draft.sleepNeed),
                          selected: own, identifier: "profile-sleep-own") { sleepRow = .own }
            if own {
                wheel("Base sleep need", selection: $wheelSleep, values: draft.sleepWheel, text: { GoopFormat.duration($0) }, id: "profile-sleep-wheel")
            }
            GoopFootnote(text: ProfileText.sleepFootnote(host: host)).padding(.top, 6)
        }.padding(.top, 8)
    }

    /// The app's number input: a system wheel tinted `strain`, bounded by the host's range (DESIGN.md, Form rows and pickers).
    private func wheel(_ label: String, selection: Binding<Int>, values: [Int], text: @escaping (Int) -> String, id: String) -> some View {
        Picker(label, selection: selection) {
            ForEach(values, id: \.self) { Text(text($0)).tag($0) }
        }
        .pickerStyle(.wheel).tint(Goop.Color.strain).frame(maxWidth: .infinity).frame(height: 180).clipped().accessibilityIdentifier(id)
    }
}
