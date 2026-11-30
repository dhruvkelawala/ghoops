import SwiftUI
import GHealthCore

struct HomeScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AppStorage(GoopHomeStyle.preference) private var background = GoopHomeStyle.defaultStyle
    @State private var activities = false
    @State private var pendingActivity: GoopActivity?
    @State private var journalDefault: JournalText.HomeDay = .lastNight
    @State private var backdropState = GoopHomeBackdropState()
    @State private var dayContentTop: CGFloat = 0
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var reducesTransparency: Bool {
        if reduceTransparency { return true }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-GHealthReduceTransparency") { return true }
        #endif
        return false
    }

    private var style: GoopHomeStyle { GoopHomeStyle.visible(background, contrast: contrast) }
    private var homeIsVisible: Bool {
        scenePhase == .active && model.tab == .home && model.homePath.isEmpty
            && !activities && model.addDay == nil && !model.activity.pickerPresented && !model.activity.livePresented
    }

    var body: some View {
        if style == .classic {
            if model.cached == nil { GoopNoDataState() }
            else { scroll(artwork: nil) }
        } else {
            GeometryReader { viewport in
                let top = viewport.frame(in: .global).minY
                let screen = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.screen
                let size = screen?.bounds.size ?? CGSize(width: viewport.size.width, height: viewport.size.height + top + viewport.safeAreaInsets.bottom)
                let day = GoopHomeBackgroundDay(model: model)
                if model.cached == nil {
                    let artwork = GoopHomeArtwork(style: style, day: day, screenSize: size, startingAbove: top, isHomeVisible: homeIsVisible)
                    GoopNoDataState(classicBackground: false)
                        .background(alignment: .top) { artwork }
                        .background(artwork.top.ignoresSafeArea())
                } else {
                    scroll(artwork: GoopHomeArtwork(style: style, day: day, screenSize: size,
                                                   startingAbove: top + GoopHomeHeader.rowHeight + GoopHomeHeader.topPadding,
                                                   isHomeVisible: homeIsVisible,
                                                   backdropState: backdropState))
                }
            }
        }
    }

    private func backdrop(for artwork: GoopHomeArtwork?, coordinateSpace: String, artOriginY: CGFloat) -> GoopCardBackdrop? {
        guard let artwork else { return nil }
        let rendered = backdropState.rendered(for: artwork.style)
        return GoopCardBackdrop(
            artworkID: rendered?.id ?? "pending-\(artwork.style.rawValue)-\(artwork.day.date)",
            blurred: rendered?.blurred,
            glass: rendered?.glass ?? artwork.cardGlass,
            base: rendered?.base ?? artwork.base,
            artOrigin: CGPoint(x: 0, y: artOriginY),
            artSize: rendered?.artSize ?? artwork.artSize,
            coordinateSpace: coordinateSpace,
            animates: !(reduceMotion || lowPower),
            reduceTransparency: reducesTransparency
        )
    }

    private func scroll(artwork: GoopHomeArtwork?) -> some View {
        let bannerBackdrop = backdrop(for: artwork, coordinateSpace: GoopCardGround.scrollSpace,
                                      artOriginY: dayContentTop - (artwork?.startingAbove ?? 0))
        let contentBackdrop = backdrop(for: artwork, coordinateSpace: GoopCardGround.contentSpace,
                                       artOriginY: -(artwork?.startingAbove ?? 0))
        return ScrollView {
            VStack(spacing: 0) {
                GoopHomeHeader(date: model.selectedDate, defaultDate: model.defaultDate, oldestDate: model.oldestDate,
                               battery: model.cached.flatMap { BandBattery.visible($0.snapshot) },
                               avatarGround: artwork?.avatarGround, batteryGround: artwork?.batteryGround,
                               select: { model.selectedDate = $0 }, more: { model.tab = .more })
                Group {
                    if model.showsOldPairingLink {
                        OldPairingLinkBanner().padding(.horizontal, 16).padding(.top, 8)
                    }
                    GoopHomeBanners()
                    VStack(spacing: 8) {
                        if let undo = model.activityUndo {
                            GoopBanner(text: undo.text, symbol: "trash", symbolColor: Goop.Color.iconMuted,
                                       action: GoopBannerAction(title: "UNDO", identifier: "activity-undo", perform: model.undoActivity))
                                .accessibilityElement(children: .contain).accessibilityIdentifier("activity-undo-banner")
                        }
                        ForEach(Array(model.rollbacks.enumerated()), id: \.element.id) { index, notice in
                            GoopRollbackBanner(notice: notice).accessibilityIdentifier("change-rollback-banner-\(index)")
                        }
                        if waitingChanges > 0 {
                            GoopBanner(text: ChangeTiming.waitingText(count: waitingChanges), symbol: "arrow.triangle.2.circlepath", symbolColor: Goop.Color.caution)
                                .accessibilityIdentifier("pending-changes-banner")
                        }
                        if model.activity.tooShort { GoopBanner(text: "Too short to save.").accessibilityIdentifier("activity-too-short") }
                        if let error = model.activity.error { GoopBanner(text: error) }
                    }.padding(.horizontal, 16).padding(.top, hasChangeBanner ? 8 : 0)
                }
                .environment(\.goopCardBackdrop, bannerBackdrop)
                dayContent
                    .coordinateSpace(.named(GoopCardGround.contentSpace))
                    .environment(\.goopCardBackdrop, contentBackdrop)
                    .background(alignment: .top) { artwork }
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.frame(in: .named(GoopCardGround.scrollSpace)).minY
                    } action: { minY in
                        dayContentTop = minY
                    }
                    .zIndex(artwork == nil ? 0 : -1)
            }
            .coordinateSpace(.named(GoopCardGround.scrollSpace))
            .background { if let artwork { artwork.base } }
        }
        .contentMargins(.bottom, 84, for: .scrollContent)
        .background {
            if let artwork { artwork.top.ignoresSafeArea() }
            else { Goop.Gradient.homeBackground.ignoresSafeArea() }
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .contain).accessibilityIdentifier("today-screen").accessibilityLabel("ghoops")
        .refreshable { await model.refresh(); UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        .task(id: "\(model.bundleRevision)-\(model.selectedDate)") { await model.loadDay(model.selectedDate) }
        .onAppear(perform: chooseJournalDefault)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                chooseJournalDefault()
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onChange(of: style) { _, next in
            if next == .classic { backdropState.clear() }
        }
        .sheet(isPresented: $activities, onDismiss: {
            if let activity = pendingActivity { pendingActivity = nil; open(activity) }
        }) {
            GoopSheet(title: model.selectedDate == model.defaultDate ? "TODAY'S ACTIVITIES" : GoopFormat.dateControl(model.selectedDate, defaultDate: model.defaultDate)) {
                if case .loaded(let bundle) = model.bundles[model.selectedDate] {
                    VStack(spacing: 12) {
                        ForEach(model.activityRows(bundle.day)) { row in
                            GoopActivityRow(activity: row, dimmed: model.valuesOpacity < 1) { pendingActivity = row; activities = false }
                        }
                    }
                }
            }.accessibilityElement(children: .contain).accessibilityIdentifier("activities-sheet")
        }
    }
    private var hasChangeBanner: Bool {
        model.activityUndo != nil || !model.rollbacks.isEmpty || waitingChanges > 0 || model.activity.tooShort || model.activity.error != nil
    }
    private var waitingChanges: Int { model.pending.count { $0.state == .waiting && $0.kind != .journal } }
    private var journalDay: Binding<JournalText.HomeDay> {
        Binding(get: { model.journalDayChoice ?? journalDefault }, set: { model.journalDayChoice = $0 })
    }
    private func chooseJournalDefault() {
        journalDefault = JournalText.homeDay(at: model.isFixture ? model.now : .now)
    }
    @ViewBuilder private var dayContent: some View {
        switch model.bundles[model.selectedDate] {
        case .loaded(let bundle): content(bundle)
        case .failed:
            GoopFullState(title: "Needs a connection to your Mac", text: "Days other than today load from your Mac.",
                          button: "BACK TO TODAY", groundsArtwork: style != .classic) { model.selectedDate = model.defaultDate }
                .frame(minHeight: 500)
        case .loading, .none:
            VStack(spacing: 0) {
                wordmark
                GoopHomeDials(day: nil, fixture: true, wells: style != .classic) { _ in }
                GoopPair(spacing: 13) {
                    GoopMonitorCard(health: model.cached.map { model.healthState($0.snapshot.day) }, loading: true) {}
                } trailing: {
                    GoopMonitorCard(strain: nil, loading: true) {}
                }.padding(.horizontal, 16).padding(.top, 22)
                heading("My Day", top: 37)
                GoopActivitiesCard(rows: [], loading: true) { _ in }.padding(.horizontal, 16).padding(.top, 18)
                heading("My Dashboard", top: 34)
                VStack(spacing: 10) {
                    ForEach([TrendMetricKey.hrv, .sleepPerformance, .hours, .nonREMHR, .steps]) { metric in GoopMetricRow(metric: metric, value: nil, windowDays: nil, tile: true) { model.push(.trend(metric: metric, end: model.selectedDate)) } }
                }.padding(.horizontal, 16).padding(.top, 14)
            }
        }
    }
    private func content(_ bundle: DayBundle) -> some View {
        VStack(spacing: 0) {
            wordmark
            GoopHomeDials(pending: model.sleepScores(on: bundle.day.date), updating: model.sleepScores(on: bundle.day.date, delayed: true), day: bundle.day, fixture: model.isFixture, dimmed: model.valuesOpacity < 1, wells: style != .classic) { score in
                model.push(score == .sleep ? .sleep : score == .recovery ? .recovery : .strain)
            }
            GoopPair(spacing: 13) {
                GoopMonitorCard(health: model.healthState(bundle.day), constants: bundle.day.scoreConstants, dimmed: model.valuesOpacity < 1) { model.tab = .health }
            } trailing: {
                GoopMonitorCard(strain: bundle.day.strain, dimmed: model.valuesOpacity < 1) { model.push(.strain) }
            }.padding(.horizontal, 16).padding(.top, 22)
            heading("My Day", top: 37)
            VStack(spacing: 12) {
                if model.selectedDate == model.defaultDate, let journal = model.journal {
                    JournalCard(journal: journal, day: journalDay, status: model.journalStatus(on:), tap: model.tapJournal(_:key:))
                }
                activitiesCard(bundle)
            }.padding(.horizontal, 16).padding(.top, 18)
            heading("My Dashboard", top: 34).padding(.bottom, 4)
            VStack(spacing: 10) {
                tile(.hrv, value: bundle.day.vitals.metrics.hrvRmssd, day: bundle.day)
                let scores = model.sleepScores(on: bundle.day.date)
                tile(.sleepPerformance, value: scores.contains("sleep") ? nil : bundle.day.sleep.performance.value.map(Double.init),
                     status: scores.contains("sleep") && model.sleepScores(on: bundle.day.date, delayed: true).contains("sleep") ? "UPDATING" : nil,
                     day: bundle.day)
                tile(.hours, value: bundle.day.sleep.asleepMinutes.map(Double.init), day: bundle.day)
                tile(.nonREMHR, value: bundle.day.vitals.metrics.nonRemHr, day: bundle.day)
                tile(.steps, value: bundle.day.activity.steps.status == .available ? bundle.day.activity.steps.value : nil, hint: bundle.day.activity.steps.status == .available ? "" : ReasonText.metric(bundle.day.activity.steps.status), day: bundle.day)
            }.padding(.horizontal, 16).padding(.top, 10)
        }
    }
    private var wordmark: some View {
        GoopWordmark(size: 26, color: Goop.Color.bodyText)
            .frame(width: GoopHomeDialLayout.wordmarkWidth, height: GoopHomeDialLayout.wordmarkHeight)
            .background {
                if style == .ridge {
                    Capsule().fill(Goop.Color.dialWell.opacity(0.27))
                        .frame(width: 108, height: 34).blur(radius: 8)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .padding(.top, GoopHomeDialLayout.wordmarkTop).padding(.bottom, GoopHomeDialLayout.wordmarkBottom)
    }
    private func activitiesCard(_ bundle: DayBundle) -> some View {
        let today = model.selectedDate == model.defaultDate
        let start: (() -> Void)? = today ? { model.openActivityPicker() } : nil
        let canAdd = today || AddDraft.days(defaultDate: model.defaultDate, limits: model.editLimits).contains(model.selectedDate)
        let add: (() -> Void)? = canAdd && model.activity.session == nil ? { model.openAddActivity(day: model.selectedDate) } : nil
        return GoopActivitiesCard(rows: model.activityRows(bundle.day), title: today ? "TODAY'S ACTIVITIES" : "ACTIVITIES", limit: 3, dimmed: model.valuesOpacity < 1, expand: { activities = true }, live: today ? model.activity : nil, start: start, add: add, action: open)
    }
    private func heading(_ text: String, top: CGFloat) -> some View {
        Text(text).goop(.heading).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, top).accessibilityAddTraits(.isHeader)
    }
    private func tile(_ metric: TrendMetricKey, value: VitalMetric, day: Day) -> some View {
        tile(metric, value: value.status == .available ? value.value : nil, hint: value.status == .available ? "" : ReasonText.metric(value.status), day: day)
    }
    private func tile(_ metric: TrendMetricKey, value: Double?, hint: String = "", status: String? = nil, day: Day) -> some View {
        GoopMetricRow(metric: metric, value: value, reference: model.comparison(for: metric.comparisonKey, day: day), windowDays: day.comparison?.windowDays, tile: true, hint: hint, status: status, dimmed: model.valuesOpacity < 1) {
            model.push(.trend(metric: metric, end: model.selectedDate))
        }
    }
    private func open(_ activity: GoopActivity) {
        switch activity.kind {
        case .sleep: model.push(.sleep)
        case .workout(let workout): model.push(.workout(id: workout.id, date: model.selectedDate))
        case .nap: break
        }
    }
}

private struct GoopHomeBanners: View {
    @Environment(AppModel.self) private var model
    @State private var dismissed: Set<String> = []
    var body: some View {
        VStack(spacing: 8) {
            if let cached = model.cached {
                let snapshot = cached.snapshot
                ForEach(flags, id: \.code) { flag in banner(flag.message, id: flag.code, symbol: "heart") }
                if let error = model.error { banner(error, id: "network", symbol: "arrow.clockwise") }
                if model.now.timeIntervalSince(cached.meta.fetchedAt) > 2 * 3600 {
                    GoopBanner(text: "Updated \(Format.relative(cached.meta.fetchedAt, now: model.now))")
                }
                if snapshot.freshness.collectorStale {
                    banner("Your Mac last collected data \(Format.relative(snapshot.freshness.collectedAt, now: model.now))", id: "collector", symbol: "arrow.clockwise")
                }
                if snapshot.freshness.bandSyncStale {
                    banner("Your band last synced \(Format.relative(snapshot.freshness.deviceLastSyncAt, now: model.now)). Open the Fitbit app to sync.", id: "device", symbol: "arrow.clockwise")
                }
            }
        }.padding(.horizontal, 16).padding(.top, hasVisibleBanner ? 12 : 0)
    }
    private var flags: [HealthFlag] {
        guard case .loaded(let bundle) = model.bundles[model.selectedDate] else { return [] }
        return bundle.day.healthFlags.filter { $0.severity == "attention" }
    }
    private var hasVisibleBanner: Bool {
        guard let cached = model.cached else { return false }
        return flags.contains { !dismissed.contains($0.code) }
            || (model.error != nil && !dismissed.contains("network"))
            || model.now.timeIntervalSince(cached.meta.fetchedAt) > 2 * 3600
            || (cached.snapshot.freshness.collectorStale && !dismissed.contains("collector"))
            || (cached.snapshot.freshness.bandSyncStale && !dismissed.contains("device"))
    }
    @ViewBuilder private func banner(_ text: String, id: String, symbol: String) -> some View {
        if !dismissed.contains(id) { GoopBanner(text: text, symbol: symbol, dismiss: { dismissed.insert(id) }) }
    }
}
