import SwiftUI
import GHealthCore

struct GoopMoreScreen: View {
    @Environment(AppModel.self) private var model
    @AppStorage(GoopHomeStyle.preference) private var background = GoopHomeStyle.defaultStyle
    @AppStorage(GoopHomeMotion.preference) private var motion = GoopHomeMotion.still
    @State private var connection: String?
    @State private var testing = false
    @State private var confirmUnpair = false
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                GoopDetailHeader(title: "MORE")
                VStack(spacing: 0) {
                    section("HOST") {
                        GoopRow("NAME") {
                            Text(model.hostName.name ?? "—").goop(.bodySmall).foregroundStyle(Goop.Color.textSoft)
                                .lineLimit(1).truncationMode(.tail).accessibilityIdentifier("host-name-value")
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Name, \(model.hostName.name ?? "unknown")")
                        .accessibilityIdentifier("host-name")
                        GoopRow("ADDRESS", value: model.pairedAddress ?? "—").textSelection(.enabled)
                        if let snapshot = model.cached?.snapshot {
                            GoopRow("TIME ZONE", value: snapshot.timezone)
                                .accessibilityElement(children: .combine).accessibilityIdentifier("host-timezone")
                        }
                        GoopRow("LAST FETCH", value: model.cached.map { Format.relative($0.meta.fetchedAt, now: model.now) } ?? "never")
                        Button {
                            Task { testing = true; connection = await model.testConnection(); testing = false }
                        } label: {
                            GoopRow("TEST CONNECTION") {
                                if testing { ProgressView() }
                                if let connection { Text(connection).goop(.bodySmall).foregroundStyle(Goop.Color.textSoft).accessibilityIdentifier("connection-result") }
                            }
                        }.disabled(testing).accessibilityIdentifier("test-connection")
                        Button { model.openEnrolment() } label: {
                            GoopRow("PAIR AGAIN", value: "", disclosure: .push)
                        }.accessibilityIdentifier("pair-again")
                        if model.errorContext == .pair, let error = model.error { warning(error) }
                        if !model.activity.held.isEmpty {
                            Button { model.push(.unsent) } label: {
                                GoopRow("UNSENT ACTIVITIES", value: "\(model.activity.held.count)", disclosure: .push)
                            }.accessibilityIdentifier("unsent-row")
                        }
                        if let snapshot = model.cached?.snapshot,
                           let caution = ReportingZone(snapshot.timezone).caution(providerZone: snapshot.status.providerTimezone, host: model.hostName) {
                            warning(caution).accessibilityIdentifier("host-timezone-caution")
                        }
                    }
                    if let status = model.cached?.snapshot.status {
                        section("BAND") {
                            if status.device.status == "scope_missing" { warning("Band details need permission: run ghoops auth login on \(model.hostName.phrase)") }
                            else {
                                GoopRow("NAME", value: status.device.name ?? "Unavailable")
                                GoopRow("BATTERY", value: status.device.batteryLevel.map { "\($0)% · \(status.device.batteryStatus ?? "—")" } ?? "—")
                                GoopRow("LAST SYNCED", value: status.device.lastSyncAt.map { "Last synced to Fitbit \(Format.relative($0, now: model.now))" } ?? "Band sync time unavailable")
                            }
                        }
                        section("DATA COLLECTION") {
                            GoopRow("LAST COLLECTED", value: status.freshness.collectedAt.map { Format.relative($0, now: model.now) } ?? "never")
                            GoopRow("STATUS", value: status.freshness.lastCollectStatus)
                            GoopRow("SCHEDULE", value: status.collector.scheduleInstalled ? "Installed" : "Not installed")
                            GoopRow("CALIBRATION", value: status.calibration.status.capitalized)
                            if !status.auth.missingScopes.isEmpty { warning("Run ghoops auth login on \(model.hostName.phrase) to grant: " + status.auth.missingScopes.map(scope).joined(separator: ", ")) }
                        }
                        if let profile = model.profile {
                            section("YOU") {
                                Button { model.profilePresented = true } label: {
                                    GoopRow("PROFILE", note: ProfileText.moreSummary(profile), disclosure: .push) { EmptyView() }
                                }
                                .accessibilityLabel("Profile").accessibilityValue(ProfileText.moreSummary(profile))
                                .accessibilityIdentifier("profile-row")
                                if let note = ProfileText.moreCaption(profile, host: model.hostName) {
                                    caption(note).accessibilityIdentifier("profile-caption")
                                }
                            }
                        }
                        section("SCORES") {
                            GoopRow("SCORE VERSION", value: status.scoreVersion ?? "—")
                            if model.profile == nil {
                                GoopRow("MAX HR OVERRIDE", value: status.scoreConfig?.maxHrOverrideBpm.map { "\($0) bpm" } ?? "Default")
                                GoopRow("SLEEP BASE NEED", value: GoopFormat.duration(status.scoreConfig?.sleepBaseNeedMinutes))
                                GoopRow("TRIMP PROFILE", value: status.scoreConfig?.trimpProfile ?? "—")
                            }
                            GoopRow("STRAIN INTENT", value: strainIntent(status.scoreConfig?.strainIntent))
                            GoopRow("WAKE TARGET", value: status.scoreConfig?.wakeTarget ?? "Usual time")
                            GoopRow("SLEEP SCORE", value: "Composite")
                            caption("Change score settings with ghoops config set on \(model.hostName.phrase)")
                        }
                    }
                    section("APPEARANCE") {
                        Menu {
                            Picker("Background", selection: $background) {
                                ForEach(GoopHomeStyle.allCases) { style in Text(style.title).tag(style) }
                            }
                        } label: {
                            GoopRow("BACKGROUND") {
                                GoopRowValue(text: background.title)
                                GoopSymbol(name: "chevron.down", size: 11, color: Goop.Color.textSoft, weight: .semibold)
                            }
                        }
                        .accessibilityLabel("Background")
                        .accessibilityValue(background.title)
                        .accessibilityIdentifier("background-style")
                        caption("Night ridge draws last night's sleep. Classic is the slate gradient.")
                        Menu {
                            Picker("Motion", selection: $motion) {
                                ForEach(GoopHomeMotion.allCases) { choice in Text(choice.title).tag(choice) }
                            }
                        } label: {
                            GoopRow("MOTION") {
                                GoopRowValue(text: motion.title)
                                GoopSymbol(name: "chevron.down", size: 11, color: Goop.Color.textSoft, weight: .semibold)
                            }
                        }
                        .accessibilityLabel("Motion")
                        .accessibilityValue(motion.title)
                        .accessibilityIdentifier("background-motion")
                    }
                    section("REMINDERS") {
                        switchRow("BEDTIME REMINDER", accessibilityLabel: "Bedtime reminder", identifier: "bedtime-reminder-switch", isOn: bedtimeSwitch)
                        caption(BedtimeReminderText.caption(enabled: model.bedtime.enabled, notificationsDenied: model.bedtime.notificationsDenied,
                                                            decision: BedtimeReminder.decision(plan: model.sleepPlan, now: model.isFixture ? model.now : .now),
                                                            host: model.hostName))
                            .accessibilityIdentifier("bedtime-reminder-caption")
                        if model.bedtime.notificationsDenied {
                            Button {
                                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
                            } label: {
                                GoopRow("OPEN SETTINGS", value: "", disclosure: .push)
                            }.accessibilityIdentifier("bedtime-open-settings")
                        }
                    }
                    section("ABOUT") {
                        GoopRow("VERSION", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
                        caption(PairingCopy.backup(host: model.hostName))
                        caption("ghoops is not a medical device.")
                    }
                    if model.errorContext == .unpair, let error = model.error { warning(error) }
                    GoopButton(title: "UNPAIR", role: .destructive) { confirmUnpair = true }
                    #if DEBUG
                    section("DEVELOPER") {
                        Menu {
                            ForEach(FixtureSet.allCases, id: \.rawValue) { set in Button(set.rawValue) { model.useFixture(set) } }
                        } label: { GoopRow("FIXTURE MODE") { Text(model.fixtureSet?.rawValue ?? "Live").goop(.bodySmall).foregroundStyle(Goop.Color.textSoft) } }.accessibilityIdentifier("fixture-mode")
                    }
                    #endif
                }.padding(.horizontal, 16).padding(.bottom, 30)
            }
        }.contentMargins(.bottom, 84, for: .scrollContent)
            .goopInnerScene { Goop.Gradient.homeBackground.ignoresSafeArea() }.foregroundStyle(.white).buttonStyle(.plain)
            .accessibilityElement(children: .contain).accessibilityIdentifier("more-screen")
            .alert(PairingCopy.unpairTitle(host: model.hostName), isPresented: $confirmUnpair) {
                if model.activity.waitingForCurrentMac > 0 {
                    Button(PairingCopy.unpairKeep, role: .destructive) { Task { await model.unpair() } }
                    Button(PairingCopy.unpairDelete, role: .destructive) { Task { await model.unpair(deleteWorkouts: true) } }
                } else {
                    Button(PairingCopy.unpair, role: .destructive) { Task { await model.unpair() } }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(model.unpairMessage)
            }
    }
    /// A phone display or notification choice: a `GoopRow` holding a system `Toggle` tinted `strain` (DESIGN.md, Toggles).
    /// The whole row flips the switch, and VoiceOver reads it as one switch.
    private func switchRow(_ title: String, accessibilityLabel: String, identifier: String, isOn: Binding<Bool>) -> some View {
        GoopRow(title, alignment: .center) {
            Toggle(accessibilityLabel, isOn: isOn).labelsHidden().tint(Goop.Color.strain)
        }
        .contentShape(Rectangle())
        .onTapGesture { isOn.wrappedValue.toggle() }
        .accessibilityRepresentation { Toggle(accessibilityLabel, isOn: isOn) }
        .accessibilityIdentifier(identifier)
    }
    private var bedtimeSwitch: Binding<Bool> {
        Binding(get: { model.bedtime.enabled }, set: { on in Task { await model.setBedtimeReminder(on) } })
    }
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            GoopSectionLabel(title: title).padding(.top, 26).padding(.bottom, 10)
            VStack(spacing: 8, content: content)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func warning(_ text: String) -> some View { Text(text).goop(.bodyMid).foregroundStyle(Goop.Color.caution).frame(maxWidth: .infinity, alignment: .leading).padding(14).background { GoopCardRaisedGround(radius: Goop.Metric.radiusPicker, classic: Goop.Color.controlFill) } }
    private func caption(_ text: String) -> some View { Text(text).goop(.bodySmall).foregroundStyle(Goop.Color.text2).frame(maxWidth: .infinity, alignment: .leading) }
    private func strainIntent(_ intent: String?) -> String {
        switch intent {
        case "restore": "Restore"
        case "overreach": "Overreach"
        default: "Normal"
        }
    }
    private func scope(_ name: String) -> String {
        switch name { case "profile": "Profile"; case "settings": "Settings"; case "irn": "Irregular rhythm"; case "location": "Location"; default: name }
    }
}
