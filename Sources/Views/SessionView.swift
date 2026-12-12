import SwiftUI

struct SessionView: View {
    let session: ActiveSession
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var speech: SpeechService
    @Environment(\.isCompact) private var compact

    @State private var index = 0
    @State private var combo = 0
    @State private var correct = 0
    @State private var answered = 0
    @State private var xpGained = 0
    @State private var newItems = 0
    @State private var sealed: [String] = []
    @State private var results: [(key: String?, level: Int?, kind: QKind, ok: Bool)] = []
    @State private var placementStoppedLevel: Int? = nil
    @State private var start = Date()
    @State private var lastTick = Date()
    @State private var frozenSeconds: Int? = nil
    @State private var finished = false
    @State private var readinessBefore = 0.0
    @State private var bossHP = 0
    @State private var playerHP = 5
    @State private var comboFlash = false
    @State private var maxCombo = 0
    @State private var xpPop: (Int, Int)?
    @State private var wrongStreak = 0
    @State private var confirmQuit = false
    // 闯关
    @State private var stars = 0
    @State private var events = MotivationEvents()
    @State private var streakBefore = 0
    @State private var streakExtended = false
    @State private var milestone = false
    @State private var rankBefore = 0
    @State private var rankAfter = 0
    @State private var nextLesson: Lesson?
    @State private var dayDone = false
    @State private var cheer: (Townie, Expr, Line)?
    @State private var affinityUp: Int?
    @State private var cheerID = 0
    @State private var burst: (combo: Int, id: Int)?
    // 错题重做：本关做错的题，关末再做一遍，直到做对
    @State private var extraSteps: [SessionStep] = []
    @State private var pendingRetry: [Question] = []
    @State private var retryIDs: Set<UUID> = []
    // 关内玩法：波次 / 金色题 / 守关妖怪 / 闪电挑战
    @State private var waveStarts: [Int] = []
    @State private var golden: Set<UUID> = []
    @State private var guardian: (name: String, emoji: String)?
    @State private var guardianHP = 0
    @State private var guardianMax = 0
    @State private var hearts = 3
    @State private var guardianFled = false
    @State private var banner: WaveBannerInfo?
    @State private var loot: [String] = []
    @State private var cameo: CameoEvent? = nil
    @State private var activeCameo: CameoEvent? = nil
    @State private var pendingAfterCameo: (() -> Void)? = nil
    @State private var lightning: [VocabItem] = []
    @State private var inLightning = false
    @State private var lightningDone = false
    @State private var pendingSeconds = 0
    // 剧场题顶栏桥接：把题型/收藏/提示/答案合并进顶部 header
    @State private var questionHintTrigger = 0
    @State private var questionRevealTrigger = 0
    @State private var currentQuestionAnswered = false

    private var activeTheaterQuestion: Question? {
        guard !finished, !inLightning, activeCameo == nil,
              !store.state.settings.focusMode,
              steps.indices.contains(index),
              case .question(let q) = steps[index],
              QuestionView.supportsTheater(q) else { return nil }
        return q
    }

    var steps: [SessionStep] { session.steps + extraSteps }
    /// 每日练习（闯关 / 每日课程）才有错题重做
    var retriesWrong: Bool {
        switch session.mode {
        case .lesson, .daily: return true
        default: return false
        }
    }
    var isBoss: Bool { if case .boss = session.mode { return true }; return false }
    var questionCount: Int { session.steps.filter(\.isQuestion).count }

    /// 这一关的主持角色：闯关按关卡类型，其他练习按第一道题的技能
    /// 主持角色跟着当前题目所在的场景走：学校的题由白石老师出，便利店的题由ハル出……
    var host: Townie { Cast.host(scene: currentScene) }
    /// 答题窗口的动态主题色：随当前题目所属场景的 NPC 实时切换
    var sessionAccent: Color { Theme.sceneColor(for: currentScene) }

    /// 当前这一步属于哪个场景；本步看不出来（如摘句、故事）就沿用前面最近一题的场景，再不行用当前学习场景
    var currentScene: Int {
        if case .boss(let w) = session.mode { return w }
        if !Planner.autoScene && session.mode != .placement { return Planner.currentWeek }
        guard !steps.isEmpty else { return Planner.currentWeek }
        let i = min(max(index, 0), steps.count - 1)
        if let w = Self.scene(of: steps[i]) { return w }
        if case .lesson(let k) = session.mode {
            return steps.lazy.compactMap(Self.scene(of:)).first ?? Cast.scene(of: Cast.host(for: k))
        }
        for j in stride(from: i, through: 0, by: -1) { if let w = Self.scene(of: steps[j]) { return w } }
        for j in i..<steps.count { if let w = Self.scene(of: steps[j]) { return w } }
        return Planner.currentWeek
    }

    static func scene(of step: SessionStep) -> Int? {
        let w: Int?
        switch step {
        case .question(let q):
            w = q.sceneWeek
        case .card(let c):
            switch c {
            case .vocab(let v): w = v.week
            case .kanji(let k): w = k.week
            case .grammar(let g): w = g.week
            case .contrast(let g, _): w = g.week
            }
        case .reading(let p): w = p.week
        case .story(let ep):
            w = ep.week
        default: w = nil
        }
        guard let w, (1...Planner.sceneCount).contains(w) else { return nil }
        return w
    }

    /// 波次 / 守关妖怪 / 闪电挑战已移除：每关就是一组场景题
    var wavesOn: Bool { false }
    var waveCount: Int { waveStarts.count + 1 }
    /// 当前第几波（关末的错题重做算最后一波）
    var currentWave: Int { 1 + waveStarts.filter { index >= $0 }.count }
    var inGuardianWave: Bool { guardian != nil && currentWave == waveCount }
    var isGolden: Bool { if !finished, !inLightning, steps.indices.contains(index), case .question(let q) = steps[index] { return golden.contains(q.id) }; return false }

    var body: some View {
        VStack(spacing: 0) {
            header
                .background {
                    GlassShape(shape: Rectangle())
                        .ignoresSafeArea(edges: .top)
                }
                .zIndex(1)
            if !finished, !inLightning, activeCameo == nil,
               steps.indices.contains(index),
               case .question(let q) = steps[index],
               retryIDs.contains(q.id) {
                Label(L10n.tr("session.a0ae55f7", "错题重做 · 做对才算过关（还剩 {0} 题）", retryLeft), systemImage: "arrow.counterclockwise.circle.fill")
                    .font(.callout.bold()).foregroundStyle(.orange)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Capsule().fill(Color.orange.opacity(0.14)))
                    .padding(.top, 10)
                    .frame(maxWidth: .infinity)
            }
            GeometryReader { scrollGeo in
                let lowerAlignedStep: Bool = {
                    guard !finished, !inLightning, activeCameo == nil, steps.indices.contains(index) else { return false }
                    switch steps[index] {
                    case .question, .card: return true
                    default: return false
                    }
                }()
                ScrollView {
                    VStack(spacing: 0) {
                        if lowerAlignedStep {
                            Spacer(minLength: compact ? 20 : 44)
                            Spacer(minLength: 0)
                        }
                        Group {
                            if let cameoEvent = activeCameo {
                                StoryView(
                                    episode: cameoEvent.asStoryEpisode,
                                    embedded: true,
                                    onClose: { finishCameoPlayback() },
                                    done: { finishCameoPlayback() }
                                )
                                .id(cameoEvent.id)
                                .padding(.bottom, 5)
                            } else if (finished || steps.isEmpty), case .lesson(let k) = session.mode {
                                let theaterResult = !store.state.settings.focusMode
                                LessonResultView(kind: k, title: session.title, stars: stars, correct: correct, answered: answered,
                                                 xp: xpGained, bestCombo: maxCombo, sealed: sealed,
                                                 seconds: frozenSeconds ?? Int(Date().timeIntervalSince(start)),
                                                 next: nextLesson, dayDone: dayDone,
                                                 streakExtended: streakExtended, milestone: milestone,
                                                 rankBefore: rankBefore, rankAfter: rankAfter, events: events,
                                                 host: host, affinityUp: affinityUp, loot: loot, cameo: cameo,
                                                 close: { finishResultAndProceed { router.session = nil } },
                                                 startNext: { l in
                                                     finishResultAndProceed {
                                                         router.session = ActiveSession(mode: .lesson(l.kind), title: l.title, steps: l.steps)
                                                     }
                                                 })
                                .padding(theaterResult ? (compact ? 4 : 8) : (compact ? 16 : 26))
                                .background {
                                    if !theaterResult {
                                        GamePanelBackground(radius: 24)
                                    }
                                }
                                .padding(.bottom, 5)
                            } else if finished || steps.isEmpty {
                                let theaterResult = !store.state.settings.focusMode
                                SessionResultView(session: session, correct: correct, answered: answered, xp: xpGained,
                                                  newItems: newItems, sealed: sealed, seconds: frozenSeconds ?? Int(Date().timeIntervalSince(start)),
                                                  readinessBefore: readinessBefore, bossWon: isBoss ? bossWon : nil,
                                                  placementStoppedLevel: session.mode == .placement ? placementStoppedLevel : nil,
                                                  host: host) {
                                    router.session = nil
                                }
                                .padding(theaterResult ? (compact ? 4 : 8) : (compact ? 16 : 26))
                                .background {
                                    if !theaterResult {
                                        GamePanelBackground(radius: 24)
                                    }
                                }
                                .padding(.bottom, 5)
                            } else if inLightning {
                                LightningRound(pool: lightning) { c, t, b in lightningEnded(c, t, b) }
                                    .padding(26)
                                    .background(GamePanelBackground(radius: 24))
                                    .padding(.bottom, 5)
                            } else {
                                let theaterStep: Bool = {
                                    guard !store.state.settings.focusMode, steps.indices.contains(index) else { return false }
                                    switch steps[index] {
                                    case .question(let q): return QuestionView.supportsTheater(q)
                                    case .card: return true
                                    default: return false
                                    }
                                }()
                                VStack(alignment: .leading, spacing: 12) {
                                    if inGuardianWave, let g = guardian {
                                        GuardianBar(name: g.name, emoji: g.emoji, hp: guardianHP, maxHP: guardianMax, hearts: hearts, fled: guardianFled)
                                    }
                                    if isGolden {
                                        Label(L10n.tr("session.9f1c8d80", "金色题 · 答对经验 ×3"), systemImage: "sparkles")
                                            .font(.callout.weight(.heavy)).foregroundStyle(Color(red: 0.6, green: 0.4, blue: 0))
                                            .padding(.horizontal, 12).padding(.vertical, 6)
                                            .background(Capsule().fill(Theme.gold.opacity(0.3)))
                                    }
                                    stepView(steps[index]).id(steps[index].id)
                                        .environment(\.host, host)
                                }
                                .padding(theaterStep ? (compact ? 4 : 8) : (compact ? 16 : 26))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background {
                                    if !theaterStep {
                                        GamePanelBackground(radius: 24)
                                    }
                                }
                                .overlay {
                                    if isGolden {
                                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                                            .strokeBorder(LinearGradient(colors: [Color(red: 1, green: 0.9, blue: 0.5), Theme.gold, Color(red: 0.8, green: 0.5, blue: 0.1)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 4)
                                            .shadow(color: Theme.gold.opacity(0.6), radius: 8)
                                            .allowsHitTesting(false)
                                    }
                                }
                                .padding(.bottom, 5)
                            }
                        }
                        .pagePadding(28)
                        .frame(maxWidth: 820)
                        .frame(maxWidth: .infinity)
                        if lowerAlignedStep {
                            Spacer(minLength: compact ? 8 : 16)
                        }
                    }
                    .frame(minHeight: lowerAlignedStep ? scrollGeo.size.height : nil)
                }
                .scrollIndicators(.never)
            }
        }
        .background {
            let theaterStep: Bool = {
                guard !finished, !inLightning, !store.state.settings.focusMode, steps.indices.contains(index) else { return false }
                switch steps[index] {
                case .question(let q): return QuestionView.supportsTheater(q)
                case .card: return true
                default: return false
                }
            }()
            let theaterResult = (finished || steps.isEmpty) && activeCameo == nil && !store.state.settings.focusMode
            ZStack(alignment: .bottomLeading) {
                SceneBackdrop(scene: activeCameo?.scene ?? currentScene)
                if theaterStep || theaterResult {
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.38),
                            Color.black.opacity(0.16),
                            Color.black.opacity(0.58)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                }
                // 宽窗口时，非剧场题由场景 NPC 站在画面左下角陪伴
                GeometryReader { g in
                    if g.size.width > 1180, !finished, !theaterStep {
                        TownieAvatar(t: host, expr: .neutral, size: 170, animated: false)
                            .position(x: 120, y: g.size.height - 130)
                            .transition(.opacity)
                            .id(host.id)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.35), value: currentScene)
        }
        .onAppear {
            readinessBefore = Readiness.report().overall
            streakBefore = store.state.lastStudyDay == UserStore.todayKey ? store.state.streak : -1
            bossHP = questionCount
            start = Date(); lastTick = Date()
            SFX.play(.start)
            setupWaves()
        }
        .overlay {
            if let b = banner { WaveBanner(info: b).id(b.id).transition(.opacity) }
        }
        .overlay(alignment: .bottomTrailing) {
            if let c = cheer, !finished, !store.state.settings.focusMode {
                TownieSays(t: c.0, expr: c.1, line: c.2, size: 72, speakOnTap: false)
                    .frame(maxWidth: 380, alignment: .trailing)
                    .padding(16)
                    .background(GamePanelBackground(radius: 20).shadow(color: .black.opacity(0.2), radius: 8, y: 3))
                    .pagePadding()
                .transition(.move(edge: .trailing).combined(with: .opacity))
                .id(cheerID)
            }
        }
        .overlay {
            if let b = burst, !store.state.settings.focusMode {
                ComboBurst(combo: b.combo).id(b.id).transition(.opacity)
            }
        }
        .tint(sessionAccent)
        .environment(\.sceneAccent, sessionAccent)
        .environment(\.sceneErrorAccent, Theme.sceneErrorColor(for: currentScene))
        .animation(.easeInOut(duration: 0.35), value: currentScene)
        .onChange(of: index) { _, _ in currentQuestionAnswered = false }
        .onDisappear { tick(force: true); speech.stop(); TownieVoice.shared.stop() }
        .confirmationDialog(L10n.tr("session.d33a2d91", "确定退出吗？已完成的部分会保存。"), isPresented: $confirmQuit) {
            Button(L10n.tr("session.feecb1e6", "退出"), role: .destructive) { tick(force: true); router.session = nil }
        }
    }

    var bossWon: Bool { answered > 0 && Double(correct) / Double(answered) >= 0.7 && playerHP > 0 }

    private func finishResultAndProceed(_ action: @escaping () -> Void) {
        TownieVoice.shared.stop()
        if let c = cameo {
            cameo = nil
            pendingAfterCameo = action
            withAnimation(.easeInOut(duration: 0.25)) {
                activeCameo = c
            }
        } else {
            action()
        }
    }

    private func finishCameoPlayback() {
        TownieVoice.shared.stop()
        SpeechService.shared.stop()
        let act = pendingAfterCameo
        pendingAfterCameo = nil
        activeCameo = nil
        if let act {
            act()
        } else {
            router.session = nil
        }
    }

    // MARK: 顶栏

    var header: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    if activeCameo != nil {
                        finishCameoPlayback()
                    } else if finished {
                        router.session = nil
                    } else {
                        confirmQuit = true
                    }
                } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .black)) }
                    .buttonStyle(.gameSecondary).controlSize(.small).keyboardShortcut(.escape, modifiers: [])
                if !compact {
                    Text(session.title)
                        .font(.custom(Theme.jpFont, size: 16).weight(.heavy))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    if let q = activeTheaterQuestion {
                        headerQuestionBadge(q)
                    }
                }
                if isBoss && !finished {
                    HStack(spacing: 4) {
                        Text(store.state.settings.focusMode ? "" : "🎓")
                        ProgressView(value: Double(bossHP), total: Double(max(1, questionCount))).tint(.red).frame(width: 120)
                        Text("❤️ \(playerHP)").monospacedDigit()
                    }
                } else if inLightning {
                    Text("⚡️ BONUS").font(.headline.weight(.heavy)).foregroundStyle(.orange)
                    Spacer()
                } else {
                    FatProgressBar(value: Double(min(index, steps.count)) / Double(max(1, steps.count)), onFire: combo >= 5)
                        .frame(minWidth: compact ? 60 : 90)
                    if wavesOn && !waveStarts.isEmpty && !finished {
                        Text("WAVE \(min(currentWave, waveCount))/\(waveCount)")
                            .font(.caption.weight(.heavy).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(inGuardianWave ? Color.red : sessionAccent))
                    }
                }
                if combo >= 3 && !store.state.settings.focusMode {
                    HStack(spacing: 3) {
                        AnimatedFlame(size: 13, hot: combo >= 10)
                        Text("\(combo)x")
                            .font(.system(size: 13, weight: .black, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: combo >= 10 ? [.red, .orange] : [sessionAccent, .orange],
                                startPoint: .leading, endPoint: .trailing
                            )
                        )
                    )
                    .shadow(color: (combo >= 10 ? Color.red : Color.orange).opacity(0.45), radius: comboFlash ? 7 : 3)
                    .scaleEffect(comboFlash ? 1.22 : 1.0)
                    .rotationEffect(.degrees(comboFlash ? -4 : 0))
                    .animation(.spring(response: 0.24, dampingFraction: 0.45), value: comboFlash)
                }
                if !compact, let q = activeTheaterQuestion {
                    headerQuestionActions(q)
                }
                Text("✓ \(correct)/\(answered)").monospacedDigit().foregroundStyle(.secondary)
                    .fixedSize(horizontal: true, vertical: false)
                Text("+\(xpGained) XP").monospacedDigit().foregroundStyle(Theme.gold)
                    .fixedSize(horizontal: true, vertical: false)
                    .overlay(alignment: .top) {
                        if let p = xpPop {
                            Text("+\(p.0)").font(.title3.bold().monospacedDigit()).foregroundStyle(Theme.gold)
                                .id(p.1)
                                .transition(.asymmetric(insertion: .offset(y: 24).combined(with: .opacity).combined(with: .scale(scale: 0.5)),
                                                        removal: .offset(y: -26).combined(with: .opacity)))
                                .offset(y: 26)
                        }
                    }
            }
            if compact, let q = activeTheaterQuestion {
                HStack(spacing: 8) {
                    headerQuestionBadge(q)
                    Spacer(minLength: 4)
                    headerQuestionActions(q)
                }
            }
        }
        #if os(macOS)
        .padding(.leading, 84).padding(.trailing, 20).padding(.vertical, 12)
        #else
        .padding(.horizontal, 20).padding(.vertical, 10)
        #endif
    }

    private func headerQuestionBadge(_ q: Question) -> some View {
        HStack(spacing: 5) {
            Text(q.title)
                .font(.system(size: compact ? 11.5 : 12.5, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.skillColor(q.skill))
                .lineLimit(1)
            if let t = q.levelTag {
                LevelPill(text: t)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(Theme.skillColor(q.skill).opacity(0.14)))
        .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder private func headerQuestionActions(_ q: Question) -> some View {
        HStack(spacing: 6) {
            if let bk = QuestionView.bookmarkableKey(for: q) {
                BookmarkButton(itemKey: bk)
            }
            if !currentQuestionAnswered {
                if !q.hint.isEmpty {
                    Button {
                        SFX.play(.tap)
                        questionHintTrigger += 1
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "lightbulb.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(.orange)
                            Text(L10n.tr("question.32eacc54", "提示"))
                                .font(.system(size: 11.5, weight: .heavy))
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.primary.opacity(0.08)))
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("/", modifiers: .command)
                }
                Button {
                    questionRevealTrigger += 1
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "eye")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(L10n.tr("question.8784e21f", "答案"))
                            .font(.system(size: 11.5, weight: .heavy))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(L10n.tr("question.d9958f70", "直接看答案，本题记为答错"))
                .keyboardShortcut("e", modifiers: .command)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    // MARK: 步骤

    @ViewBuilder func stepView(_ step: SessionStep) -> some View {
        switch step {
        case .section(let t, let e, let d):
            SectionIntro(title: t, emoji: e, detail: d) { next() }
        case .card(let c):
            StudyCardView(card: c) { learned(c) }
        case .question(let q):
            let externalBar = !store.state.settings.focusMode && QuestionView.supportsTheater(q)
            QuestionView(
                q: q,
                onFinish: { v, ans in answer(q, v, ans) },
                logsMistakes: session.mode != .placement,
                externalHeaderBar: externalBar,
                hintTrigger: questionHintTrigger,
                revealTrigger: questionRevealTrigger,
                onAnsweredChange: { currentQuestionAnswered = $0 }
            )
        case .reading(let p):
            ReadingStepView(passage: p) { ok, total, cpm in readingDone(p, ok, total, cpm) }
        case .story(let ep):
            StoryView(episode: ep) {
                store.update {
                    let k = String(ep.week)
                    $0.storyProgress[k] = max($0.storyProgress[k] ?? 0, ep.ep)
                    $0.storyUnlocked = $0.totalStoriesUnlocked
                    $0.storySeenToday = UserStore.todayKey
                }
                next()
            }
        }
    }

    /// 重做队列里还剩几题（含当前这题）
    var retryLeft: Int {
        let rest = steps.indices.filter { $0 >= index }.filter { i in
            if case .question(let q) = steps[i] { return retryIDs.contains(q.id) } else { return false }
        }.count
        return rest + pendingRetry.count
    }

    private func shouldSkipSnoozed(_ step: SessionStep) -> Bool {
        guard case .question(let q) = step else { return false }
        if (q.kind == .listen || q.kind == .dictation) && Listening.isSnoozed && session.mode != .practice("listen") {
            return true
        }
        if q.kind == .speak && Speaking.snoozedUntil > Date() {
            return true
        }
        return false
    }

    func next() {
        tick()
        TownieVoice.shared.stop()
        withAnimation(.easeInOut(duration: 0.2)) {
            var nextIdx = index + 1
            while nextIdx < steps.count && shouldSkipSnoozed(steps[nextIdx]) {
                nextIdx += 1
            }
            if nextIdx >= steps.count {
                if !pendingRetry.isEmpty {
                    let filtered = pendingRetry.filter { !shouldSkipSnoozed(.question($0)) }
                    pendingRetry = []
                    if filtered.isEmpty {
                        endMain()
                        return
                    }
                    // 到关末了：把做错的题接到后面再做一轮
                    if !extraSteps.contains(where: { if case .section = $0 { return true } else { return false } }) {
                        extraSteps.append(.section(title: L10n.tr("home.16bfa933", "错题重做"), emoji: "🔁", detail: L10n.tr("session.dea9573a", "刚才做错的 {0} 个知识点换个题型再考一次，做对才算过关", filtered.count)))
                    }
                    extraSteps += filtered.map { .question($0) }
                    index = steps.count - filtered.count
                } else { endMain() }
            } else { index = nextIdx }
        }
        if wavesOn, waveStarts.contains(index) { waveCleared(currentWave - 1) }
    }

    /// 主线（含错题重做）做完：有闪电挑战就先玩一轮，再结算
    func endMain() {
        if wavesOn && !lightning.isEmpty && !lightningDone { inLightning = true } else { finish() }
    }

    func lightningEnded(_ c: Int, _ t: Int, _ best: Int) {
        lightningDone = true
        if t > 0 {
            let g = store.gainXP(c * 4 + (best >= 10 ? 20 : 0))
            xpGained += g
            loot.append(L10n.tr("session.8fc343e7", "⚡️ 闪电挑战 {0}/{1} · +{2} XP", c, t, g))
            store.markStudied()
        }
        inLightning = false
        finish()
    }

    // MARK: 波次 / 金色题 / 守关妖怪

    func setupWaves() {
        guard wavesOn else { return }
        let s = session.steps
        lightning = Planner.lightningPool(extra: s.compactMap { if case .card(.vocab(let v)) = $0 { return v }; return nil })
        let qIdx = s.indices.filter { s[$0].isQuestion }
        guard qIdx.count >= 6 else { return }
        let n = qIdx.count
        let waves = n >= 9 ? 3 : 2
        // 只在「上一步是题目」的地方分波，不把学习卡和它后面的练习拆开
        let cands = s.indices.filter { i in
            guard i > 0, s[i - 1].isQuestion else { return false }
            if case .section = s[i] { return false }
            return true
        }
        var starts: [Int] = []
        for w in 1..<waves {
            let target = qIdx[n * w / waves]
            if let b = cands.filter({ $0 > (starts.last ?? 0) }).min(by: { abs($0 - target) < abs($1 - target) }) { starts.append(b) }
        }
        waveStarts = starts
        guard !starts.isEmpty else { return }
        // 每波随机一道金色题
        let bounds = [0] + starts + [s.count]
        for w in 0..<(bounds.count - 1) {
            let qs = qIdx.filter { $0 >= bounds[w] && $0 < bounds[w + 1] }
            if let p = qs.randomElement(), case .question(let q) = s[p], q.kind != .speak { golden.insert(q.id) }
        }
        // 最后一波由守关妖怪把守：它由这一波里的某个词化成
        let last = qIdx.filter { $0 >= starts.last! }
        let key = last.compactMap { i -> String? in if case .question(let q) = s[i] { return q.itemKey }; return nil }.randomElement()
            ?? "guardian:\(session.title)"
        let g = YokaiNamer.make(for: key)
        guardian = (g.0, g.1)
        guardianHP = last.count; guardianMax = last.count
        showBanner(WaveBannerInfo(title: "WAVE 1", next: L10n.tr("session.282a7812", "共 {0} 波 · 最后一波有难点检验", waveCount)), after: 0.4)
    }

    func showBanner(_ b: WaveBannerInfo, after: Double = 0, hold: Double = 2.0) {
        guard !store.state.settings.focusMode else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + after) {
            withAnimation(.spring(response: 0.35)) { banner = b }
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) {
                if banner?.id == b.id { withAnimation(.easeOut(duration: 0.3)) { banner = nil } }
            }
        }
    }

    func waveCleared(_ w: Int) {
        let l = LessonLoot.roll()
        xpGained += l.xp
        loot.append(L10n.tr("session.3b515f6c", "{0} 第 {1} 波宝箱 · {2}", l.emoji, w, l.text))
        SFX.play(.coin)
        let lastNext = w + 1 == waveCount
        showBanner(WaveBannerInfo(title: "WAVE \(w) CLEAR!", sub: "🎁 \(l.emoji) \(l.text)",
                                  next: lastNext ? L10n.tr("session.33f13eea", "📌 难点检验「{0}」开始！", guardian?.name ?? "") : "WAVE \(w + 1) START",
                                  color: lastNext ? .red : sessionAccent), hold: 2.2)
    }

    /// 难点检验：答对推进，答错扣一颗红心
    func guardianHit(_ ok: Bool) {
        guard inGuardianWave, !guardianFled, guardianHP > 0, let g = guardian else { return }
        if ok {
            guardianHP -= 1
            SFX.play(.bosshit)
            if guardianHP == 0 {
                let got = store.gainXP(30)
                xpGained += got
                loot.append(L10n.tr("session.1c146125", "{0} 攻克「{1}」 · +{2} XP", g.emoji, g.name, got))
                SFX.play(.victory)
                showBanner(WaveBannerInfo(title: L10n.tr("session.f2849df1", "攻克成功！"), sub: "\(g.emoji) \(g.name) · +\(got) XP", color: Theme.gold), hold: 1.8)
            }
        } else {
            hearts -= 1
            if hearts <= 0 {
                guardianFled = true
                showBanner(WaveBannerInfo(title: L10n.tr("session.dffca379", "难点暂未攻克"), sub: L10n.tr("session.056d7acf", "红心用完了，下次再来挑战"), color: .gray), hold: 1.8)
            }
        }
    }

    /// 把做错的题放进重做队列：尽量换个题型考同一个知识点（练规则，而不是记住这道题的答案）
    func queueRetry(_ q: Question) {
        guard retriesWrong, !isBoss, q.kind != .speak else { return }
        var r = q
        if let key = q.itemKey, !q.title.hasPrefix(L10n.tr("planner.b633603b", "問題")), q.kind != .listen {
            for _ in 0..<8 {
                guard let nq = Planner.question(for: key) else { break }
                if nq.kind != q.kind || nq.title != q.title, nq.kind != .speak { r = nq; break }
            }
        }
        r.id = UUID()
        r.choices.shuffle()
        retryIDs.insert(r.id)
        pendingRetry.append(r)
    }

    func tick(force: Bool = false) {
        if !finished {
            let now = Date()
            let s = Int(now.timeIntervalSince(lastTick))
            lastTick = now
            // 超过 3 分钟没操作视为离开，不计时
            if s > 0 && s < 180 { pendingSeconds += s }
        }
        if pendingSeconds > 0 && (force || pendingSeconds >= 60) {
            store.addTime(pendingSeconds)
            pendingSeconds = 0
        }
    }

    func learned(_ c: StudyCard) {
        SFX.play(.flip)
        if case .contrast = c { next(); return }
        let key = c.key
        if store.state.cards[key] == nil {
            store.update { $0.cards[key] = SRSCard() }
            newItems += 1
            var d = store.today; d.newItems += 1; store.today = d
        }
        next()
    }

    func answer(_ q: Question, _ v: Verdict, _ ans: String) {
        RecentQuestions.note(q)
        if !v.ok { queueRetry(q) }
        if retryIDs.contains(q.id) {
            // 重做的题：不再计入正确率、不再改记忆曲线，只给一点经验
            if v.ok { combo += 1; comboFlash.toggle(); maxCombo = max(maxCombo, combo); if combo == 3 || combo % 5 == 0 { showBurst() } } else { combo = 0 }
            reactToAnswer(v.ok)
            guardianHit(v.ok)
            if v.ok { xpGained += store.gainXP(max(2, q.xp / 3)) }
            store.markStudied()
            next()
            return
        }
        answered += 1
        if v.ok { correct += 1; combo += 1; comboFlash.toggle(); if combo >= 5 && combo % 5 == 0 { SFX.play(.combo) } } else { combo = 0 }
        if v.ok && (combo == 3 || combo % 5 == 0) { showBurst() }
        maxCombo = max(maxCombo, combo)
        reactToAnswer(v.ok)
        store.state.bestCombo = max(store.state.bestCombo, combo)
        let mult = (combo >= 10 ? 1.5 : 1.0) * (golden.contains(q.id) && v.ok ? 3 : 1)
        guardianHit(v.ok)
        if golden.contains(q.id) && v.ok { SFX.play(.coin) }
        let gain = store.gainXP(v.ok ? Int(Double(q.xp) * mult) : 2)
        xpGained += gain
        store.noteCombo(combo)
        store.record(skill: q.skill, ok: v.ok)
        if v.ok {
            let pid = (xpPop?.1 ?? 0) + 1
            withAnimation(.spring(response: 0.3)) { xpPop = (gain, pid) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                if xpPop?.1 == pid { withAnimation(.easeOut(duration: 0.4)) { xpPop = nil } }
            }
        }

        if session.mode == .placement {
            let lv = q.level ?? ContentLibrary.shared.level(forKey: q.itemKey)
            results.append((q.itemKey, lv, q.kind, v.ok))
            if let lv {
                let levelQs: [Question] = session.steps.compactMap {
                    if case .question(let sq) = $0,
                       (sq.level ?? ContentLibrary.shared.level(forKey: sq.itemKey)) == lv {
                        return sq
                    }
                    return nil
                }
                let totalWeight = levelQs.reduce(0.0) { $0 + Planner.placementWeight(for: $1.kind) }
                let lvResults = results.filter { $0.level == lv }
                let wrongResults = lvResults.filter { !$0.ok }
                let wrongWeight = wrongResults.reduce(0.0) { $0 + Planner.placementWeight(for: $1.kind) }
                let okWeight = lvResults.filter(\.ok).reduce(0.0) { $0 + Planner.placementWeight(for: $1.kind) }
                // 1) 当前级别错题权重达到 40% 且错满 2 题以上：立刻提前结束
                // 2) 当前级别题目全部做完但加权得分未达 75%：不再继续测更高级别
                let failEarly = wrongResults.count >= 2 && totalWeight > 0 && wrongWeight >= totalWeight * 0.4
                let failLevel = !levelQs.isEmpty && lvResults.count >= levelQs.count && totalWeight > 0 && (okWeight / totalWeight) < 0.75
                if failEarly || failLevel {
                    placementStoppedLevel = lv
                    store.markStudied()
                    finish()
                    return
                }
            }
        } else if let key = q.itemKey {
            let wasNew = StudyLoad.apply(q, v, answer: ans)
            if wasNew { newItems += 1; var d = store.today; d.newItems += 1; store.today = d }
            else { var d = store.today; d.reviews += 1; store.today = d }
            if v.ok {
                if store.hitYokai(key) { sealed.append(store.state.yokai[key]?.name ?? key); SFX.play(.seal) }
            } else {
                store.spawnYokai(for: key, wrongAnswer: ans)
            }
        }
        if isBoss {
            if v.ok { bossHP -= 1; SFX.play(.bosshit) } else { playerHP -= 1 }
            if playerHP <= 0 { finish(); return }
        }
        store.markStudied()
        next()
    }

    func showBurst() {
        if combo == 3 { SFX.play(.combo) }
        let id = (burst?.id ?? 0) + 1
        burst = (combo, id)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
            if burst?.id == id { withAnimation(.easeOut(duration: 0.3)) { burst = nil } }
        }
    }

    /// コトネ 的即时反应：连对时夸奖，连错时安慰（多邻国式陪伴感）
    func reactToAnswer(_ ok: Bool) {
        // 主持角色按自己的性格说话（台词在 Cast.swift）
        let h = host
        var line: (Expr, Line)?
        if ok {
            wrongStreak = 0
            switch combo {
            case 3, 5, 8: if let l = h.combo.randomElement() { line = (.excited, Line("\(combo)連続！" + l.ja, L10n.tr("session.e1493d37", "连对 {0} 题！", combo) + l.zh)) }
            case 10: if let l = h.combo.randomElement() { line = (.excited, Line("10連続！" + l.ja, L10n.tr("session.4a19c3f1", "连对 10 题！进入认真模式，XP×1.5"))) }
            case 15, 20, 30: if let l = h.combo.randomElement() { line = (.excited, Line("\(combo)連続！" + l.ja, L10n.tr("session.e1493d37", "连对 {0} 题！", combo) + l.zh)) }
            default: break
            }
        } else {
            wrongStreak += 1
            if wrongStreak == 3, let l = h.wrong.randomElement() { line = (.sad, l) }
        }
        guard let l = line else { return }
        cheerID += 1
        let my = cheerID
        withAnimation(.spring(response: 0.35)) { cheer = (h, l.0, l.1) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            if cheerID == my { withAnimation(.easeOut(duration: 0.3)) { cheer = nil } }
        }
    }

    func readingDone(_ p: ReadingPassage, _ ok: Int, _ total: Int, _ cpm: Double) {
        answered += total; correct += ok
        // 读到的已学词算一次隐性复习
        let seen = StudyLoad.passiveExposure(p.text)
        if seen > 0 { loot.append(L10n.tr("session.701adcd1", "📖 文中遇到 {0} 个已学词 · 复习时间顺延", seen)) }
        let gain = store.gainXP(ok * 18 + 10)
        xpGained += gain
        for i in 0..<total { store.record(skill: .reading, ok: i < ok) }
        store.update {
            if !$0.readingDone.contains(p.id) { $0.readingDone.append(p.id) }
            if cpm > 30 && cpm < 2000 {
                $0.readingRecords.append(ReadingRecord(date: Date(), charsPerMinute: cpm, accuracy: total == 0 ? 0 : Double(ok) / Double(total)))
            }
        }
        store.markStudied()
        next()
    }

    func finish() {
        tick(force: true)
        if frozenSeconds == nil { frozenSeconds = Int(Date().timeIntervalSince(start)) }
        finished = true
        // 标记听力完成（提前结束时只标记已做到的步骤）
        for s in steps.prefix(index + 1) {
            if case .question(let q) = s, q.kind == .listen,
               let item = ContentLibrary.shared.listening.first(where: { $0.id == q.audioSeed }) {
                store.update { if !$0.listeningDone.contains(item.id) { $0.listeningDone.append(item.id) } }
            }
        }
        switch session.mode {
        case .placement:
            Planner.applyPlacement(results: results)
        case .lesson(let k):
            stars = Stars.of(correct: correct, total: answered)
            xpGained += store.gainXP(stars * 10)
            store.markStudied()
            var d = store.today
            let wasComplete = d.completedSession
            d.lessons = d.lessonList + [LessonRecord(kind: k.rawValue, title: session.title, stars: stars,
                                                      xp: xpGained, correct: correct, total: answered)]
            store.today = d
            if k == .tower {
                let todayFloors = d.lessonList.filter { $0.kind == LessonKind.tower.rawValue }.count
                if todayFloors > store.state.bestTowerFloor {
                    store.update { $0.bestTowerFloor = todayFloors }
                    loot.append(L10n.tr("session.towerNewBest", "🗼 試練の塔 新纪录！最高登顶 {0}F", todayFloors))
                }
            }
            LessonPlan.shared.rebuildNow()
            nextLesson = LessonPlan.shared.next
            dayDone = nextLesson == nil && !wasComplete
            // 今日关卡打完了：下一关就是试炼之塔的下一层
            if nextLesson == nil { nextLesson = Planner.towerLesson() }
            if dayDone { xpGained += 50 }   // 全部通关奖励已在 rebuildNow 里发放
            // 连胜：本次学习让连胜 +1
            streakExtended = streakBefore != store.state.streak && store.state.lastStudyDay == UserStore.todayKey
            if streakExtended { milestone = StreakInfo.reward(streak: store.state.streak) }
            // 言の葉手账票根解锁 + 跨场景串门彩蛋
            for t in TownLife.syncTickets() {
                loot.append(L10n.tr("session.04e8ddd7", "🎫 手账新收录：{0} {1}", t.emoji, t.titleZh))
            }
            cameo = TownLife.pickCameo(scene: currentScene)
            SFX.play(dayDone ? .victory : .levelup)
        case .daily:
            var d = store.today; d.completedSession = true; d.readinessAfter = Readiness.report().overall; store.today = d
            store.gainXP(50)
            TownLife.syncTickets()
            SFX.play(.victory)
        case .boss(let w):
            if bossWon {
                store.update { if !$0.bossCleared.contains(w) { $0.bossCleared.append(w) } }
                TownLife.syncTickets()
                xpGained += store.gainXP(200)
                SFX.fanfare()
            }
        default: break
        }
    }
}

// MARK: - 环节开场

struct SectionIntro: View {
    let title: String, emoji: String, detail: String
    let go: () -> Void
    @Environment(\.sceneAccent) private var envAccent
    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 60)
            Text(emoji).font(.system(size: 72))
            Text(title).font(.custom(Theme.jpFont, size: 36).bold())
            Text(detail).font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button { go() } label: { Text(L10n.tr("lesson.b9a24b2e", "开始 ⏎")).frame(width: 140) }
                .buttonStyle(.game).tint(envAccent ?? Theme.accent).controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 学习卡

struct StudyCardView: View {
    let card: StudyCard
    let done: () -> Void
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var speech: SpeechService
    @Environment(\.isCompact) private var compact
    @Environment(\.sceneAccent) private var envAccent

    private var theaterMode: Bool { !store.state.settings.focusMode }
    private var cardWeek: Int {
        switch card {
        case .vocab(let v): return v.week
        case .kanji(let k): return k.week
        case .grammar(let g): return g.week
        case .contrast(let g, _): return g.week
        }
    }
    private var cardHost: Townie { Planner.autoScene ? Cast.host(scene: cardWeek) : Planner.sceneHost }
    private var accent: Color { envAccent ?? cardHost.nameColor }

    private var cardBadge: (text: String, color: Color, level: Int?) {
        switch card {
        case .vocab(let v):
            let leech = store.state.cards[v.key]?.isLeech == true
            return (leech ? L10n.tr("session.21effc01", "难点重学 · {0}", v.pos) : L10n.tr("session.635d2ebd", "新词 · {0}", v.pos),
                    leech ? .orange : accent, v.jlpt)
        case .kanji(let k):
            return (L10n.tr("session.248d2018", "汉字卡牌"), .orange, k.jlpt)
        case .grammar(let g):
            return (L10n.tr("session.6a85e9ca", "新语法 · {0}", g.group), accent, g.jlpt)
        case .contrast(let g, _):
            return (L10n.tr("session.3944f36c", "难点 · 易混辨析"), .orange, g.jlpt)
        }
    }

    var body: some View {
        Group {
            if theaterMode {
                theaterBody
            } else {
                classicBody
            }
        }
        .onAppear {
            if case .vocab(let v) = card, speech.naturalAvailable {
                let npc = Cast.host(scene: v.week)
                speech.speak(v.word, speaker: npc.voiceSpeaker, voice: npc.id, seed: v.id)
            }
        }
    }

    // MARK: - 逆转裁判剧场风学习卡

    private var theaterBody: some View {
        let avatarSize: CGFloat = compact ? 176 : 214
        let badge = cardBadge
        return VStack(alignment: .leading, spacing: compact ? 12 : 16) {
            // 1. 当前场景 NPC 半身立绘紧贴深蓝裁判学习框
            VStack(spacing: 0) {
                TownieAvatar(t: cardHost, expr: .happy, size: avatarSize, fullBody: false)
                    .clipped()
                    .background {
                        RadialGradient(
                            colors: [cardHost.nameColor.opacity(0.32), .clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: avatarSize * 0.72
                        )
                        .frame(width: avatarSize * 1.45, height: avatarSize * 1.15)
                    }
                    .allowsHitTesting(false)
                    .padding(.bottom, compact ? -28 : -31)
                    .zIndex(0)

                VStack(alignment: .leading, spacing: -1) {
                    // 顶部名牌 + 词条类型/级别/场景标签
                    HStack(alignment: .bottom, spacing: 6) {
                        HStack(spacing: 6) {
                            Text(cardHost.name)
                                .font(.custom(Theme.jpFont, size: compact ? 13.5 : 15).weight(.heavy))
                                .foregroundStyle(.white)
                            if !compact {
                                Text(cardHost.role)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.84))
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5.5)
                        .background(
                            UnevenRoundedRectangle(
                                topLeadingRadius: 10, bottomLeadingRadius: 0,
                                bottomTrailingRadius: 0, topTrailingRadius: 10, style: .continuous
                            )
                            .fill(LinearGradient(colors: [cardHost.nameColor, cardHost.nameColor.opacity(0.82)], startPoint: .top, endPoint: .bottom))
                        )
                        .overlay(
                            UnevenRoundedRectangle(
                                topLeadingRadius: 10, bottomLeadingRadius: 0,
                                bottomTrailingRadius: 0, topTrailingRadius: 10, style: .continuous
                            )
                            .strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
                        )

                        Spacer(minLength: 4)

                        HStack(spacing: 5) {
                            Text(badge.text)
                                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(badge.color.opacity(0.88)))
                            if let lv = badge.level {
                                LevelPill(level: lv)
                            }
                            if !compact {
                                Text(ContentLibrary.shared.sceneLabel(cardWeek))
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.88))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color(platform: Color.hex(0x10162A)).opacity(0.84)))
                                    .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))
                            }
                            BookmarkButton(itemKey: card.key, lightOnDark: true)
                        }
                        .padding(.bottom, 4)
                    }
                    .zIndex(2)

                    // 深蓝裁判主学习文本框
                    VStack(alignment: .leading, spacing: 12) {
                        switch card {
                        case .vocab(let v): theaterVocab(v)
                        case .kanji(let k): theaterKanji(k)
                        case .grammar(let g): theaterGrammar(g)
                        case .contrast(let g, let o): theaterContrast(g, o)
                        }
                    }
                    .padding(.horizontal, compact ? 15 : 22)
                    .padding(.vertical, compact ? 15 : 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 0, bottomLeadingRadius: 16,
                            bottomTrailingRadius: 16, topTrailingRadius: 16, style: .continuous
                        )
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(platform: Color.hex(0x161E38)).opacity(0.94),
                                    Color(platform: Color.hex(0x0D1224)).opacity(0.96)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    )
                    .overlay(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 0, bottomLeadingRadius: 16,
                            bottomTrailingRadius: 16, topTrailingRadius: 16, style: .continuous
                        )
                        .strokeBorder(accent.opacity(0.82), lineWidth: 2)
                    )
                    .overlay(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 0, bottomLeadingRadius: 14,
                            bottomTrailingRadius: 14, topTrailingRadius: 14, style: .continuous
                        )
                        .strokeBorder(.white.opacity(0.16), lineWidth: 1)
                        .padding(2)
                    )
                    .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
                }
                .zIndex(1)
            }

            HStack {
                Spacer()
                Button { done() } label: {
                    Text(L10n.tr("session.44a55e7a", "记住了 ⏎"))
                        .frame(minWidth: compact ? 140 : 150)
                }
                .buttonStyle(ChunkyButtonStyle(color: accent))
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private func theaterVocab(_ v: VocabItem) -> some View {
        let npc = Cast.host(scene: v.week)
        return VStack(alignment: .leading, spacing: 10) {
            if !v.reading.isEmpty {
                Text(v.reading)
                    .font(.system(size: compact ? 15 : 17, weight: .semibold))
                    .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
            }
            HStack(alignment: .center, spacing: 12) {
                JPText(text: v.word, size: compact ? 38 : 48)
                    .foregroundStyle(.white)
                SpeakButton(text: v.word, speaker: npc.voiceSpeaker, voice: npc.id)
                    .font(.title2)
            }
            Text(v.meaning)
                .font(.system(size: compact ? 18 : 21, weight: .bold))
                .foregroundStyle(.white.opacity(0.95))
                .fixedSize(horizontal: false, vertical: true)
            if !v.exJa.isEmpty {
                Rectangle()
                    .fill(.white.opacity(0.14))
                    .frame(height: 1)
                    .padding(.vertical, 2)
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        JPText(text: v.exJa, size: compact ? 16.5 : 19)
                            .foregroundStyle(.white.opacity(0.95))
                        Text(v.exZh)
                            .font(.system(size: compact ? 13 : 14.5, weight: .medium))
                            .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    SpeakButton(text: v.exJa, speaker: npc.voiceSpeaker, voice: npc.id)
                }
            }
        }
    }

    private func theaterKanji(_ k: KanjiItem) -> some View {
        let npc = Cast.host(scene: k.week)
        return AdaptiveStack(spacing: compact ? 14 : 26, alignment: .top) {
            VStack(spacing: 6) {
                Text(k.char)
                    .font(.custom(Theme.jpFont, size: compact ? 76 : 108).weight(.bold))
                    .foregroundStyle(.white)
                    .shadow(color: accent.opacity(0.45), radius: 8, y: 2)
            }
            .frame(maxWidth: compact ? .infinity : nil)
            VStack(alignment: .leading, spacing: 8) {
                Text(k.meaning)
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                theaterMetaRow(L10n.tr("session.b2c06877", "音读"), k.on.isEmpty ? L10n.tr("session.7e87c663", "—（国字）") : k.on)
                theaterMetaRow(L10n.tr("session.ac4b9638", "训读"), k.kun.isEmpty ? "—" : k.kun)
                if !k.parts.isEmpty {
                    theaterMetaRow(L10n.tr("session.85b4a3ec", "部件"), k.parts)
                }
                if !k.story.isEmpty {
                    Text("💡 " + k.story)
                        .font(.callout)
                        .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Rectangle().fill(.white.opacity(0.14)).frame(height: 1).padding(.vertical, 2)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(k.words, id: \.word) { w in
                        HStack(alignment: .center, spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    JPText(text: w.word, size: 17)
                                        .foregroundStyle(.white)
                                    Text(w.reading)
                                        .font(.callout)
                                        .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                                }
                                Text(w.meaning)
                                    .font(.callout)
                                    .foregroundStyle(.white.opacity(0.84))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 4)
                            SpeakButton(text: w.word, speaker: npc.voiceSpeaker, voice: npc.id)
                        }
                    }
                }
            }
        }
    }

    private func theaterGrammar(_ g: GrammarItem) -> some View {
        let npc = Cast.host(scene: g.week)
        return VStack(alignment: .leading, spacing: 10) {
            JPText(text: g.pattern, size: compact ? 30 : 36)
                .foregroundStyle(.white)
            Text(g.meaning)
                .font(.system(size: compact ? 18 : 21, weight: .bold))
                .foregroundStyle(.white.opacity(0.95))
            theaterMetaRow(L10n.tr("session.58aaebd0", "接续"), g.connection)
            if !g.nuance.isEmpty {
                Text(g.nuance)
                    .font(.callout)
                    .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Rectangle().fill(.white.opacity(0.14)).frame(height: 1).padding(.vertical, 2)
            ForEach(g.examples, id: \.ja) { e in
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        HighlightText(text: e.ja, hit: e.hit, size: compact ? 16.5 : 18.5)
                            .foregroundStyle(.white)
                        Text(e.zh)
                            .font(.callout)
                            .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    SpeakButton(text: e.ja, speaker: npc.voiceSpeaker, voice: npc.id)
                }
                .padding(.vertical, 2)
            }
            if !similar(g).isEmpty {
                Rectangle().fill(.white.opacity(0.14)).frame(height: 1).padding(.vertical, 2)
                Text(L10n.tr("session.be0935ca", "容易混淆：") + similar(g).map { "\($0.pattern)（\($0.meaning)）" }.joined(separator: "　"))
                    .font(.callout)
                    .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
            }
        }
    }

    private func theaterContrast(_ g: GrammarItem, _ others: [GrammarItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr("session.21056216", "「{0}」已经错了好几次。和同组容易混的放在一起，看清区别再做题。", g.pattern))
                .font(.callout)
                .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                .fixedSize(horizontal: false, vertical: true)
            ForEach([g] + others, id: \.id) { x in
                let isTarget = x.id == g.id
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        JPText(text: x.pattern, size: isTarget ? 22 : 19)
                            .foregroundStyle(.white)
                        Text(x.meaning)
                            .font(.headline)
                            .foregroundStyle(.white.opacity(0.94))
                        if isTarget {
                            Pill(text: L10n.tr("session.d50b33c1", "本题"), color: .orange)
                        }
                    }
                    Text(L10n.tr("questions.84975bd0", "接续：{0}", x.connection))
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.86))
                    if !x.nuance.isEmpty {
                        Text(x.nuance)
                            .font(.callout)
                            .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                    }
                    if let ex = x.examples.first {
                        let npc = Cast.host(scene: x.week)
                        HStack(alignment: .center, spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                JPText(text: ex.ja, size: 16.5)
                                    .foregroundStyle(.white.opacity(0.95))
                                Text(ex.zh)
                                    .font(.callout)
                                    .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                            }
                            Spacer(minLength: 4)
                            SpeakButton(text: ex.ja, speaker: npc.voiceSpeaker, voice: npc.id)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(isTarget ? Color.orange.opacity(0.16) : Color.white.opacity(0.06)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(isTarget ? Color.orange.opacity(0.7) : Color.white.opacity(0.14), lineWidth: isTarget ? 1.6 : 1))
            }
        }
    }

    private func theaterMetaRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.caption.weight(.heavy))
                .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(.white.opacity(0.10)))
            Text(value)
                .font(.callout.weight(.semibold))
                .foregroundStyle(.white.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 经典学习卡（专注模式保留）

    private var classicBody: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch card {
            case .vocab(let v): vocab(v)
            case .kanji(let k): kanji(k)
            case .grammar(let g): grammar(g)
            case .contrast(let g, let o): contrast(g, o)
            }
            HStack {
                Spacer()
                Button { done() } label: { Text(L10n.tr("session.44a55e7a", "记住了 ⏎")).frame(width: 120) }
                    .buttonStyle(.game).tint(envAccent ?? Theme.accent).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    func vocab(_ v: VocabItem) -> some View {
        let npc = Cast.host(scene: v.week)
        return CardBox(padding: 24) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    if UserStore.shared.state.cards[v.key]?.isLeech == true { Pill(text: L10n.tr("session.21effc01", "难点重学 · {0}", v.pos), color: .orange) }
                    else { Pill(text: L10n.tr("session.635d2ebd", "新词 · {0}", v.pos)) }
                    LevelPill(level: v.jlpt); Spacer(); Pill(text: ContentLibrary.shared.sceneLabel(v.week), color: .secondary)
                    BookmarkButton(itemKey: v.key)
                }
                Text(v.reading).font(.title3).foregroundStyle(.secondary)
                HStack(alignment: .center, spacing: 12) {
                    JPText(text: v.word, size: 52)
                    SpeakButton(text: v.word, speaker: npc.voiceSpeaker, voice: npc.id).font(.title2)
                }
                Text(v.meaning).font(.title2)
                if !v.exJa.isEmpty {
                    Divider()
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            JPText(text: v.exJa, size: 19)
                            Text(v.exZh).foregroundStyle(.secondary)
                        }
                        Spacer()
                        SpeakButton(text: v.exJa, speaker: npc.voiceSpeaker, voice: npc.id)
                    }
                }
            }
        }
    }

    /// 易混对比卡：老是错的语法和同组的几个并排看
    func contrast(_ g: GrammarItem, _ others: [GrammarItem]) -> some View {
        CardBox(padding: 24) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Pill(text: L10n.tr("session.3944f36c", "难点 · 易混辨析"), color: .orange)
                    Pill(text: g.group, color: .secondary)
                    Spacer()
                    BookmarkButton(itemKey: g.key)
                }
                Text(L10n.tr("session.21056216", "「{0}」已经错了好几次。和同组容易混的放在一起，看清区别再做题。", g.pattern))
                    .font(.callout).foregroundStyle(.secondary)
                ForEach([g] + others, id: \.id) { x in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            JPText(text: x.pattern, size: x.id == g.id ? 24 : 20)
                            Text(x.meaning).font(.headline)
                            if x.id == g.id { Pill(text: L10n.tr("session.d50b33c1", "本题"), color: .orange) }
                        }
                        Text(L10n.tr("questions.84975bd0", "接续：{0}", x.connection)).font(.callout)
                        if !x.nuance.isEmpty { Text(x.nuance).font(.callout).foregroundStyle(.secondary) }
                        if let ex = x.examples.first {
                            let npc = Cast.host(scene: x.week)
                            HStack(alignment: .center) {
                                VStack(alignment: .leading, spacing: 2) {
                                    JPText(text: ex.ja, size: 17)
                                    Text(ex.zh).font(.callout).foregroundStyle(.secondary)
                                }
                                Spacer()
                                SpeakButton(text: ex.ja, speaker: npc.voiceSpeaker, voice: npc.id)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(x.id == g.id ? Color.orange.opacity(0.10) : Color.secondary.opacity(0.07)))
                }
            }
        }
    }

    func kanji(_ k: KanjiItem) -> some View {
        CardBox(padding: compact ? 18 : 24) {
            AdaptiveStack(spacing: compact ? 14 : 30, alignment: .top) {
                VStack(spacing: 6) {
                    Text(k.char).font(.custom(Theme.jpFont, size: compact ? 84 : 120))
                    HStack(spacing: 6) { Pill(text: L10n.tr("session.248d2018", "汉字卡牌"), color: .orange); LevelPill(level: k.jlpt) }
                }
                .frame(maxWidth: compact ? .infinity : nil)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center) {
                        Text(k.meaning).font(.title2.bold())
                        Spacer()
                        BookmarkButton(itemKey: k.key)
                    }
                    LabeledContent(L10n.tr("session.b2c06877", "音读"), value: k.on.isEmpty ? L10n.tr("session.7e87c663", "—（国字）") : k.on)
                    LabeledContent(L10n.tr("session.ac4b9638", "训读"), value: k.kun.isEmpty ? "—" : k.kun)
                    if !k.parts.isEmpty { LabeledContent(L10n.tr("session.85b4a3ec", "部件"), value: k.parts) }
                    if !k.story.isEmpty { Text("💡 " + k.story).font(.callout).foregroundStyle(.secondary) }
                    Divider()
                    let npc = Cast.host(scene: k.week)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(k.words, id: \.word) { w in
                            HStack(alignment: .center, spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        JPText(text: w.word, size: 18)
                                        Text(w.reading).font(.callout).foregroundStyle(.secondary)
                                    }
                                    Text(w.meaning).font(.callout).foregroundStyle(.primary.opacity(0.85))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 4)
                                SpeakButton(text: w.word, speaker: npc.voiceSpeaker, voice: npc.id)
                            }
                        }
                    }
                }
            }
        }
    }

    func grammar(_ g: GrammarItem) -> some View {
        CardBox(padding: 24) {
            VStack(alignment: .leading, spacing: 12) {
                HStack { Pill(text: L10n.tr("session.6a85e9ca", "新语法 · {0}", g.group)); LevelPill(level: g.jlpt); Spacer(); Pill(text: ContentLibrary.shared.sceneLabel(g.week), color: .secondary); BookmarkButton(itemKey: g.key) }
                JPText(text: g.pattern, size: 38)
                Text(g.meaning).font(.title2)
                LabeledContent(L10n.tr("session.58aaebd0", "接续"), value: g.connection)
                Text(g.nuance).foregroundStyle(.secondary)
                Divider()
                let npc = Cast.host(scene: g.week)
                ForEach(g.examples, id: \.ja) { e in
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 3) {
                            HighlightText(text: e.ja, hit: e.hit)
                            Text(e.zh).foregroundStyle(.secondary)
                        }
                        Spacer()
                        SpeakButton(text: e.ja, speaker: npc.voiceSpeaker, voice: npc.id)
                    }
                    .padding(.vertical, 2)
                }
                if !similar(g).isEmpty {
                    Divider()
                    Text(L10n.tr("session.be0935ca", "容易混淆：") + similar(g).map { "\($0.pattern)（\($0.meaning)）" }.joined(separator: "　"))
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }

    func similar(_ g: GrammarItem) -> [GrammarItem] {
        ContentLibrary.shared.grammarSet(g).filter { $0.group == g.group && $0.id != g.id }.prefix(3).map { $0 }
    }
}

struct HighlightText: View {
    let text: String, hit: String
    var size: CGFloat = 19
    @Environment(\.sceneAccent) private var envAccent
    var body: some View {
        if let r = text.range(of: hit), !hit.isEmpty {
            (Text(String(text[..<r.lowerBound]))
             + Text(String(text[r])).foregroundColor(envAccent ?? Theme.accent).bold()
             + Text(String(text[r.upperBound...])))
                .font(.custom(Theme.jpFont, size: size)).textSelection(.enabled)
        } else {
            JPText(text: text, size: size)
        }
    }
}

// MARK: - 剧情（逆转裁判风视觉小说舞台）

struct StoryView: View {
    let episode: StoryEpisode
    var embedded: Bool = true
    var onClose: (() -> Void)? = nil
    let done: () -> Void

    @ObservedObject private var store = UserStore.shared
    @Environment(\.sceneAccent) private var envAccent
    @Environment(\.isCompact) private var compact

    @State private var sceneIdx = 0
    @State private var showingReply = false
    @State private var showZh = false
    @State private var showLog = false
    @State private var pickedChoices: [Int: StoryChoice] = [:]

    // 打字机逐字揭示状态（仅在打字期间运行，打完立刻停止，零后台空转）
    @State private var tokens: [AceToken] = []
    @State private var revealedCount = 0
    @State private var typingTask: Task<Void, Never>?

    // 手机端「本句学习助手」状态（每次切台词时计算一次，打字期间零重算）
    @State private var studyItems: [StoryStudyItem] = []
    @State private var selectedStudyKey: String? = nil

    private var accent: Color { envAccent ?? Theme.sceneColor(for: episode.week) }

    private struct AceToken: Identifiable {
        let id: Int
        let text: String
        let ruby: String?
    }

    private enum StoryStudyItem: Identifiable, Equatable {
        case vocab(VocabItem)
        case kanji(KanjiItem)
        case grammar(GrammarItem)

        var id: String { key }
        var key: String {
            switch self {
            case .vocab(let v): return v.key
            case .kanji(let k): return k.key
            case .grammar(let g): return g.key
            }
        }
        var title: String {
            switch self {
            case .vocab(let v): return v.word
            case .kanji(let k): return k.char
            case .grammar(let g): return g.pattern
            }
        }
        var reading: String {
            switch self {
            case .vocab(let v): return v.reading
            case .kanji(let k): return [k.on, k.kun].filter { !$0.isEmpty }.joined(separator: " / ")
            case .grammar(let g): return g.connection
            }
        }
        var meaning: String {
            switch self {
            case .vocab(let v): return v.meaning
            case .kanji(let k): return k.meaning
            case .grammar(let g): return g.meaning
            }
        }
        var jlpt: Int {
            switch self {
            case .vocab(let v): return v.jlpt
            case .kanji(let k): return k.jlpt
            case .grammar(let g): return g.jlpt
            }
        }
        var badge: String {
            switch self {
            case .vocab(let v): return v.pos.isEmpty ? L10n.tr("userData.f36d707c", "词汇") : v.pos
            case .kanji: return L10n.tr("wordBank.c06ce2d7", "汉字")
            case .grammar: return L10n.tr("questions.b3e49bde", "语法")
            }
        }
        var speakText: String? {
            switch self {
            case .vocab(let v): return v.word
            case .kanji(let k): return k.words.first?.word
            case .grammar(let g): return g.examples.first?.ja
            }
        }
        var speakSeed: String {
            switch self {
            case .vocab(let v): return v.id
            case .kanji(let k): return k.words.first?.word ?? k.char
            case .grammar(let g): return g.examples.first?.ja ?? g.id
            }
        }
        var exampleJa: String? {
            switch self {
            case .vocab(let v): return v.exJa.isEmpty ? nil : v.exJa
            case .kanji(let k): return k.words.first.map { "\($0.word)（\($0.reading)）\($0.meaning)" }
            case .grammar(let g): return g.examples.first?.ja
            }
        }
        var exampleZh: String? {
            switch self {
            case .vocab(let v): return v.exZh.isEmpty ? nil : v.exZh
            case .kanji: return nil
            case .grammar(let g): return g.examples.first?.zh
            }
        }
    }

    private struct LogEntry: Identifiable {
        let id: String
        let speaker: String
        let speakerColor: Color
        let text: String
        let zh: String
        let isPlayerLine: Bool
        let npc: Townie?
    }

    private var currentScene: StoryScene? {
        episode.scenes[safe: sceneIdx]
    }

    private func choiceKey(for idx: Int) -> String {
        "\(episode.week)-\(episode.ep)-\(idx)"
    }

    private func resolvedChoice(for idx: Int, scene: StoryScene, responder npc: Townie) -> StoryChoice? {
        if let picked = pickedChoices[idx] { return picked }
        if let savedIdx = store.state.storyChoices[choiceKey(for: idx)] {
            let options = StoryChoices.options(for: scene, episode: episode, sceneIndex: idx, responder: npc)
            return options[safe: savedIdx] ?? options.first
        }
        return nil
    }

    private var currentResponder: Townie {
        responder(for: sceneIdx)
    }

    private var currentChoice: StoryChoice? {
        guard let s = currentScene, isPlayer(s.speaker) else { return nil }
        return resolvedChoice(for: sceneIdx, scene: s, responder: currentResponder)
    }

    private var waitingForChoice: Bool {
        guard let s = currentScene, isPlayer(s.speaker) else { return false }
        return currentChoice == nil
    }

    /// 当前舞台中央展示的角色信息（半身立绘，保持全不透明）
    private var stageCharacter: (npc: Townie?, extraName: String?, expr: Expr) {
        guard let s = currentScene else {
            return (Cast.host(scene: episode.week), nil, .neutral)
        }
        if isPlayer(s.speaker) {
            let npc = currentResponder
            if waitingForChoice {
                return (npc, nil, .neutral)
            } else if showingReply {
                return (npc, nil, .excited)
            } else {
                return (npc, nil, .neutral)
            }
        }
        if let t = Cast.byName(s.speaker) {
            return (t, nil, .happy)
        }
        return (nil, s.speaker, .neutral)
    }

    /// 当前名牌文字与名牌底色
    private var nameplate: (name: String, role: String?, color: Color) {
        guard let s = currentScene else { return ("", nil, accent) }
        if isPlayer(s.speaker) {
            if waitingForChoice {
                return ("私", L10n.tr("session.701f79be", "選択中"), accent)
            } else if showingReply {
                let npc = currentResponder
                return (npc.name, npc.role, npc.nameColor)
            } else {
                return (s.speaker, nil, accent)
            }
        }
        if let t = Cast.byName(s.speaker) {
            return (t.name, t.role, t.nameColor)
        }
        return (s.speaker, nil, accent)
    }

    /// 当前对话框显示的日语原文与中文翻译
    private var currentLine: (ja: String, zh: String) {
        guard let s = currentScene else { return ("", "") }
        if isPlayer(s.speaker) {
            if let chosen = currentChoice {
                return showingReply ? (chosen.reply, chosen.replyZh) : (chosen.text, chosen.zh)
            }
            return ("", "")
        }
        return (s.text, s.zh)
    }

    private var isTyping: Bool {
        !waitingForChoice && revealedCount < tokens.count
    }

    private var canGoBack: Bool {
        sceneIdx > 0 || showingReply
    }

    private var isLastBeat: Bool {
        guard let s = currentScene else { return true }
        if sceneIdx < episode.scenes.count - 1 { return false }
        if isPlayer(s.speaker) {
            return showingReply
        }
        return true
    }

    private var currentBeatKey: String {
        "\(episode.week)-\(episode.ep)-\(sceneIdx)-\(showingReply)-\(currentChoice?.text ?? "wait")"
    }

    /// 当前是否允许重播语音（玩家「私」不播语音）
    private var canSpeakCurrent: Bool {
        guard store.state.settings.voiceOn, let s = currentScene, !waitingForChoice else { return false }
        if isPlayer(s.speaker) { return showingReply && currentChoice != nil }
        return true
    }

    var body: some View {
        ZStack {
            // 1. 当前 NPC 所属场景的全幅插画背景 + 电影级上下暗角
            SceneBackdrop(scene: episode.week)
            LinearGradient(
                colors: [
                    Color.black.opacity(0.45),
                    Color.black.opacity(0.08),
                    Color.black.opacity(0.22),
                    Color.black.opacity(compact ? 0.78 : 0.62)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            if compact {
                // 手机竖屏：上舞台（全身立绘）+ 中对话框 + 下「本句学习助手」，充分利用竖屏高度
                VStack(spacing: 0) {
                    topHUD
                    episodeProgressBar
                    Spacer(minLength: 4)
                    characterStage
                        .allowsHitTesting(false)
                        .padding(.bottom, -14)
                    dialogueArea
                    if !waitingForChoice {
                        studyAssistantPanel
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .zIndex(10)
            } else {
                // 桌面/宽屏：保留经典逆转裁判舞台构图
                VStack(spacing: 0) {
                    Spacer(minLength: 52)
                    characterStage
                    Spacer().frame(height: 130)
                }
                .allowsHitTesting(false)

                VStack(spacing: 0) {
                    topHUD
                    Spacer(minLength: 8)
                    dialogueArea
                }
                .zIndex(10)
            }

            // 3. 逆转裁判风居中堆叠选项条（轮到玩家回答且尚未选择时）
            if waitingForChoice && !showLog, let s = currentScene {
                choiceOverlay(scene: s, responder: currentResponder)
                    .zIndex(20)
            }

            // 5. 对话履历（履歴）浮层
            if showLog {
                backlogOverlay
                    .zIndex(40)
                    .transition(.opacity)
            }

            // 6. 键盘快捷键（Return / Space 推进台词；Esc 优先关履历再关弹窗）
            keyboardShortcuts
        }
        .frame(maxWidth: .infinity, maxHeight: embedded ? nil : .infinity)
        .frame(minHeight: embedded ? (compact ? 580 : 520) : nil)
        .clipShape(RoundedRectangle(cornerRadius: embedded ? 20 : 0, style: .continuous))
        .overlay {
            if embedded {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(accent.opacity(0.55), lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .shadow(color: embedded ? Color.black.opacity(0.24) : .clear, radius: embedded ? 14 : 0, y: embedded ? 6 : 0)
        .onAppear {
            startBeat(delayVoice: 0.18)
        }
        .onChange(of: currentBeatKey) { _, _ in
            startBeat(delayVoice: 0.0)
        }
        .onChange(of: store.state.settings.furigana) { _, _ in
            rebuildTokens(revealAll: !isTyping)
        }
        .onDisappear {
            typingTask?.cancel()
            typingTask = nil
            TownieVoice.shared.stop()
            SpeechService.shared.stop()
        }
    }

    // MARK: - 手机端顶部细进度条

    private var episodeProgressBar: some View {
        let total = max(1, episode.scenes.count)
        let progress = Double(min(sceneIdx + 1, total)) / Double(total)
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.16))
                Capsule()
                    .fill(LinearGradient(colors: [accent, accent.opacity(0.75)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(12, geo.size.width * progress))
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: progress)
            }
        }
        .frame(height: 4)
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    // MARK: - 手机端「本句学习助手」（自动提取本句生词/汉字/语法，可听发音、一键加复习）

    private var studyAssistantPanel: some View {
        let selected = studyItems.first { $0.key == selectedStudyKey } ?? studyItems.first
        let unmasteredCount = studyItems.filter { store.state.cards[$0.key]?.isMastered != true }.count
        let prevEntry: LogEntry? = backlogEntries.count >= 2 ? backlogEntries[backlogEntries.count - 2] : nil

        return VStack(alignment: .leading, spacing: 8) {
            // 标题栏
            HStack(spacing: 6) {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accent)
                Text(L10n.tr("session.studyHelper.title", "本句学习助手"))
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                if !studyItems.isEmpty {
                    Text(unmasteredCount > 0 ? L10n.tr("session.c4e2cace", "未掌握 {0}/{1}", unmasteredCount, studyItems.count) : L10n.tr("session.dded4894", "共 {0} 项 · 已掌握", studyItems.count))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(unmasteredCount > 0 ? Color.orange : Color.green)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill((unmasteredCount > 0 ? Color.orange : Color.green).opacity(0.18)))
                }
                Spacer(minLength: 4)
                if !studyItems.isEmpty {
                    Text(L10n.tr("session.0c9f9423", "点词查看"))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.48))
                }
            }

            if let item = selected {
                // 可横向滚动的词句胶囊列表
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(studyItems) { entry in
                            let isSel = entry.key == item.key
                            let mastered = store.state.cards[entry.key]?.isMastered == true
                            let inReview = store.state.cards[entry.key] != nil
                            Button {
                                SFX.play(.tap)
                                withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                                    selectedStudyKey = entry.key
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(mastered ? Color.green : (inReview ? accent : Color.orange))
                                        .frame(width: 6, height: 6)
                                    Text(entry.title)
                                        .font(.custom(Theme.jpFont, size: 12.5).weight(isSel ? .heavy : .semibold))
                                        .foregroundStyle(.white)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule().fill(isSel ? accent.opacity(0.88) : Color.white.opacity(0.10))
                                )
                                .overlay(
                                    Capsule().strokeBorder(isSel ? Color.white.opacity(0.75) : Color.white.opacity(0.18), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 1)
                }

                // 当前选中项的轻量学习卡
                studyItemDetailCard(item)
            } else if let prev = prevEntry {
                // 本句无词库匹配（如「はい！」「ありがとう！」）：显示上一句上下文回顾，保持竖屏节奏饱满
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(L10n.tr("session.9127a914", "上一句"))
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(.white.opacity(0.75))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(.white.opacity(0.14)))
                        Text(prev.speaker)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(prev.speakerColor)
                        Spacer()
                    }
                    Text(prev.text)
                        .font(.custom(Theme.jpFont, size: 13.5).weight(.semibold))
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(2)
                    if !prev.zh.isEmpty {
                        Text(prev.zh)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)).opacity(0.88))
                            .lineLimit(1)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.07)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 1))
            } else {
                // 首句且无词库匹配时的兜底提示
                HStack(spacing: 8) {
                    Text("✨")
                    Text(L10n.tr("session.6f01e320", "本句为日常口语表达，可点击右上角「中」对照译文，或点击对话框继续。"))
                        .font(.system(size: 12))
                        .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.07)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 1))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(platform: Color.hex(0x0D1326)).opacity(0.90))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 1)
        )
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
        .environment(\.colorScheme, .dark)
    }

    private func studyItemDetailCard(_ item: StoryStudyItem) -> some View {
        let card = store.state.cards[item.key]
        let inReview = card != nil
        let mastered = card?.isMastered == true
        let npc = Cast.host(scene: episode.week)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                Text(item.title)
                    .font(.custom(Theme.jpFont, size: 17).weight(.heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if !item.reading.isEmpty {
                    Text(item.reading)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                        .lineLimit(1)
                }
                Text("N\(item.jlpt)")
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(accent.opacity(0.75)))
                Text(item.badge)
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.white.opacity(0.12)))
                Spacer(minLength: 4)
                if let speakText = item.speakText, store.state.settings.voiceOn {
                    Button {
                        SpeechService.shared.speak(speakText, speaker: npc.voiceSpeaker, voice: npc.id, seed: item.speakSeed)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(accent.opacity(0.38)))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(alignment: .center, spacing: 8) {
                Text(item.meaning)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Button {
                    guard !inReview else { return }
                    SFX.play(.flip)
                    store.update { $0.cards[item.key] = SRSCard() }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: mastered ? "star.fill" : (inReview ? "checkmark.circle.fill" : "plus.circle.fill"))
                            .font(.system(size: 10.5, weight: .bold))
                        Text(mastered ? L10n.tr("library.7c844894", "已掌握") : (inReview ? L10n.tr("session.7300f66d", "已在复习") : L10n.tr("session.d082b98c", "加复习")))
                            .font(.system(size: 10.5, weight: .heavy))
                    }
                    .foregroundStyle(mastered ? Color.green : (inReview ? Color(platform: Color.hex(0xB8C7E8)) : .white))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        Capsule().fill(
                            mastered
                                ? Color.green.opacity(0.18)
                                : (inReview ? Color.white.opacity(0.10) : accent)
                        )
                    )
                }
                .buttonStyle(.plain)
                .disabled(inReview)
            }

            if let exJa = item.exampleJa {
                VStack(alignment: .leading, spacing: 1) {
                    Text(exJa)
                        .font(.custom(Theme.jpFont, size: 12))
                        .foregroundStyle(.white.opacity(0.76))
                        .lineLimit(1)
                    if let exZh = item.exampleZh, !exZh.isEmpty {
                        Text(exZh)
                            .font(.system(size: 11))
                            .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)).opacity(0.75))
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(accent.opacity(0.32), lineWidth: 1))
    }

    // MARK: - 舞台立绘（手机竖屏用全身像填满中景，桌面端保持半身像）

    private var characterStage: some View {
        let ch = stageCharacter
        let avatarSize: CGFloat = compact ? (embedded ? 168 : 196) : 276
        let useFullBody = compact
        return ZStack {
            // 角色背后柔和聚光
            RadialGradient(
                colors: [
                    (ch.npc?.nameColor ?? accent).opacity(0.28),
                    Color.clear
                ],
                center: .center,
                startRadius: 12,
                endRadius: avatarSize * (useFullBody ? 0.85 : 0.72)
            )
            .frame(width: avatarSize * 1.45, height: avatarSize * (useFullBody ? 1.45 : 1.15))

            if let npc = ch.npc {
                TownieAvatar(t: npc, expr: ch.expr, size: avatarSize, fullBody: useFullBody)
                    .id("\(npc.id)-\(ch.expr)")
                    .scaleEffect(showingReply ? 1.03 : 1.0)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else if let name = ch.extraName {
                ZStack {
                    Circle()
                        .fill(Color(platform: Color.hex(0x161D35)).opacity(0.88))
                        .frame(width: compact ? 118 : 142, height: compact ? 118 : 142)
                    Circle()
                        .strokeBorder(.white.opacity(0.55), lineWidth: 2.5)
                        .frame(width: compact ? 118 : 142, height: compact ? 118 : 142)
                    Text(avatar(name))
                        .font(.system(size: compact ? 58 : 72))
                }
                .shadow(color: .black.opacity(0.4), radius: 12, y: 6)
                .id(name)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.78), value: ch.npc?.id)
        .animation(.spring(response: 0.28, dampingFraction: 0.75), value: showingReply)
    }

    // MARK: - 顶部悬浮 HUD

    private var topHUD: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Text(episode.ep == 0 ? "✨" : "📜")
                    .font(.system(size: compact ? 14 : 16))
                VStack(alignment: .leading, spacing: 1) {
                    Text(episode.ep == 0
                         ? L10n.tr("session.3b9de967", "串門小劇場「{0}」", episode.title)
                         : L10n.tr("session.bd1a4f5a", "第 {0} 話「{1}」", episode.ep, episode.title))
                        .font(.custom(Theme.jpFont, size: compact ? 12.5 : 14).weight(.heavy))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(ContentLibrary.shared.sceneLabel(episode.week)) · \(min(sceneIdx + 1, max(1, episode.scenes.count)))/\(max(1, episode.scenes.count))")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.76))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(Color(platform: Color.hex(0x10162A)).opacity(0.78)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))

            Spacer(minLength: 6)

            // 履歴按钮
            Button {
                SFX.play(.tap)
                withAnimation(.easeInOut(duration: 0.2)) { showLog.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "text.alignleft")
                        .font(.system(size: 11, weight: .bold))
                    Text("履歴")
                        .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(showLog ? accent : Color(platform: Color.hex(0x10162A)).opacity(0.78)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.26), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help(L10n.tr("session.29ede93e", "查看对话记录"))

            // 日 / 中 字幕切换
            Button {
                SFX.play(.tap)
                withAnimation(.spring(response: 0.26, dampingFraction: 0.8)) { showZh.toggle() }
            } label: {
                HStack(spacing: 2) {
                    Text("日")
                        .font(.system(size: 11, weight: .heavy))
                        .padding(.horizontal, 7).padding(.vertical, 4)
                        .background(Capsule().fill(!showZh ? accent : Color.clear))
                        .foregroundStyle(!showZh ? .white : .white.opacity(0.65))
                    Text("中")
                        .font(.system(size: 11, weight: .heavy))
                        .padding(.horizontal, 7).padding(.vertical, 4)
                        .background(Capsule().fill(showZh ? accent : Color.clear))
                        .foregroundStyle(showZh ? .white : .white.opacity(0.65))
                }
                .padding(3)
                .background(Capsule().fill(Color(platform: Color.hex(0x10162A)).opacity(0.78)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.24), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help(showZh ? L10n.tr("session.2cff6d52", "隐藏中文翻译") : L10n.tr("session.f1b2cc53", "显示中文翻译"))

            if let onClose {
                Button { onClose() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11.5, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Color(platform: Color.hex(0x10162A)).opacity(0.82)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.28), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(L10n.tr("session.4417ebbc", "关闭 (Esc)"))
            }
        }
        .padding(.horizontal, compact ? 12 : 18)
        .padding(.top, compact ? 12 : 14)
    }

    // MARK: - 逆转裁判底部对话框（附带左上名牌 + 打字机台词 + 底部控制栏）

    private var dialogueArea: some View {
        let plate = nameplate
        let line = currentLine
        return VStack(alignment: .leading, spacing: -1) {
            // 左上角紧贴对话框的名牌标签
            HStack(spacing: 6) {
                Text(plate.name)
                    .font(.custom(Theme.jpFont, size: compact ? 13.5 : 15).weight(.heavy))
                    .foregroundStyle(.white)
                if let role = plate.role, !compact {
                    Text(role)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.white.opacity(0.82))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5.5)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 10,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 10,
                    style: .continuous
                )
                .fill(
                    LinearGradient(
                        colors: [plate.color, plate.color.opacity(0.82)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 10,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 10,
                    style: .continuous
                )
                .strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
            )
            .shadow(color: plate.color.opacity(0.45), radius: 6, y: -1)
            .zIndex(2)

            // 深蓝半透明逆转裁判主文本框
            VStack(alignment: .leading, spacing: 8) {
                if waitingForChoice {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(L10n.tr("session.e2edbddf", "💬 轮到你回答了 — 选一句回复 {0}", currentResponder.name))
                            .font(.custom(Theme.jpFont, size: compact ? 16 : 18).weight(.bold))
                            .foregroundStyle(.white)
                        Text(L10n.tr("session.f866feb5", "不同选项会触发不同回应，点击上方选项或按数字键 1 / 2 / 3 选择。"))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.72))
                    }
                    .frame(maxWidth: .infinity, minHeight: compact ? 64 : 74, alignment: .topLeading)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        typewriterTextView
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if showZh && !line.zh.isEmpty {
                            Text(line.zh)
                                .font(.system(size: compact ? 13 : 14.5, weight: .medium))
                                .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                                .fixedSize(horizontal: false, vertical: true)
                                .transition(.opacity)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: compact ? 68 : 78, alignment: .topLeading)
                }

                // 底部控制条：上一句 / 语音重播 / 进度 / 下一句指示
                HStack(spacing: 10) {
                    Button { stepBack() } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 10.5, weight: .black))
                            Text("前へ")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(.white.opacity(canGoBack ? 0.88 : 0.30))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(.white.opacity(canGoBack ? 0.12 : 0.05)))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canGoBack)
                    .help(L10n.tr("session.4e27a9d6", "返回上一句"))

                    if canSpeakCurrent {
                        Button { speakCurrentLine() } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.system(size: 15, weight: .bold))
                                Text("音声")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(.white.opacity(0.92))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(accent.opacity(0.32)))
                            .overlay(Capsule().strokeBorder(accent.opacity(0.65), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .help(L10n.tr("session.f1eaec44", "重播语音"))
                    }

                    Spacer(minLength: 4)

                    if !waitingForChoice {
                        HStack(spacing: 5) {
                            Text(isTyping ? L10n.tr("session.04bb7bed", "クリックで全文表示") : (isLastBeat ? (onClose != nil ? "閉じる" : "完了") : "次へ"))
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                            Image(systemName: isTyping ? "forward.fill" : (isLastBeat ? "checkmark.circle.fill" : "arrowtriangle.right.fill"))
                                .font(.system(size: 10, weight: .black))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5.5)
                        .background(
                            Capsule().fill(
                                isTyping
                                    ? Color.white.opacity(0.16)
                                    : (isLastBeat ? accent : accent.opacity(0.88))
                            )
                        )
                        .overlay(Capsule().strokeBorder(.white.opacity(0.4), lineWidth: 1))
                    }
                }
            }
            .padding(.horizontal, compact ? 14 : 20)
            .padding(.top, compact ? 12 : 15)
            .padding(.bottom, compact ? 11 : 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 14,
                    bottomTrailingRadius: 14,
                    topTrailingRadius: 14,
                    style: .continuous
                )
                .fill(
                    LinearGradient(
                        colors: [
                            Color(platform: Color.hex(0x161E38)).opacity(0.93),
                            Color(platform: Color.hex(0x0D1224)).opacity(0.95)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 14,
                    bottomTrailingRadius: 14,
                    topTrailingRadius: 14,
                    style: .continuous
                )
                .strokeBorder(accent.opacity(0.78), lineWidth: 2)
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 12,
                    bottomTrailingRadius: 12,
                    topTrailingRadius: 12,
                    style: .continuous
                )
                .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                .padding(2)
            )
            .shadow(color: .black.opacity(0.5), radius: 14, y: 6)
            .contentShape(Rectangle())
            .onTapGesture {
                handleAdvanceTap()
            }
        }
        .environment(\.colorScheme, .dark)
        .padding(.horizontal, compact ? 10 : 20)
        .padding(.bottom, compact ? 10 : 16)
    }

    // MARK: - 打字机日语渲染（预分词，零重排抖动，振假名清晰不闪烁）

    private var typewriterTextView: some View {
        let size: CGFloat = compact ? 18 : 21
        let hasAnyRuby = tokens.contains { $0.ruby != nil }
        let noStart: Set<Character> = Set("。、！？.,!?:;」』）】〕》〉・…ー〜っゃゅょぁぃぅぇぉッャュョァィゥェォ")
        let noEnd: Set<Character> = Set("「『（【〔《〈(")
        var clusters: [[AceToken]] = []
        var pendingPrefix: [AceToken] = []
        for tok in tokens {
            if tok.ruby == nil, tok.text.count == 1, let ch = tok.text.first {
                if noEnd.contains(ch) {
                    pendingPrefix.append(tok)
                    continue
                }
                if noStart.contains(ch), pendingPrefix.isEmpty, !clusters.isEmpty {
                    clusters[clusters.count - 1].append(tok)
                    continue
                }
            }
            if !pendingPrefix.isEmpty {
                clusters.append(pendingPrefix + [tok])
                pendingPrefix.removeAll(keepingCapacity: true)
            } else {
                clusters.append([tok])
            }
        }
        if !pendingPrefix.isEmpty {
            if !clusters.isEmpty {
                clusters[clusters.count - 1].append(contentsOf: pendingPrefix)
            } else {
                clusters.append(pendingPrefix)
            }
        }
        return WrapLayout(spacing: 0) {
            ForEach(Array(clusters.enumerated()), id: \.offset) { _, cluster in
                HStack(spacing: 0) {
                    ForEach(cluster) { tok in
                        let visible = tok.id < revealedCount
                        if hasAnyRuby {
                            VStack(spacing: 0) {
                                Text(tok.ruby ?? " ")
                                    .font(.system(size: max(9, size * 0.42)))
                                    .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                                    .lineLimit(1)
                                    .fixedSize()
                                Text(tok.text)
                                    .font(.custom(Theme.jpFont, size: size))
                                    .foregroundStyle(.white)
                                    .fixedSize()
                            }
                            .opacity(visible ? 1 : 0)
                        } else {
                            Text(tok.text)
                                .font(.custom(Theme.jpFont, size: size))
                                .foregroundStyle(.white)
                                .fixedSize()
                                .opacity(visible ? 1 : 0)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 逆转裁判堆叠选项条

    private func choiceOverlay(scene: StoryScene, responder npc: Townie) -> some View {
        let options = StoryChoices.options(for: scene, episode: episode, sceneIndex: sceneIdx, responder: npc)
        return ZStack {
            Color.black.opacity(0.28)
                .allowsHitTesting(false)
            VStack(spacing: 10) {
                ForEach(Array(options.enumerated()), id: \.offset) { optIdx, opt in
                    AceChoiceBar(
                        index: optIdx + 1,
                        text: opt.text,
                        zh: showZh ? opt.zh : nil,
                        accent: accent
                    ) {
                        selectChoice(opt, optIdx: optIdx)
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(optIdx + 1)")), modifiers: [])
                }
            }
            .frame(maxWidth: 540)
            .padding(.horizontal, compact ? 16 : 36)
            .padding(.bottom, compact ? 130 : 148)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    // MARK: - 履歴（对话记录）浮层

    private var backlogEntries: [LogEntry] {
        var list: [LogEntry] = []
        let upper = min(sceneIdx, max(0, episode.scenes.count - 1))
        for i in 0...upper where episode.scenes.indices.contains(i) {
            let s = episode.scenes[i]
            if isPlayer(s.speaker) {
                let npc = responder(for: i)
                if let chosen = resolvedChoice(for: i, scene: s, responder: npc) {
                    list.append(LogEntry(
                        id: "\(i)-p",
                        speaker: s.speaker,
                        speakerColor: accent,
                        text: chosen.text,
                        zh: chosen.zh,
                        isPlayerLine: true,
                        npc: nil
                    ))
                    if i < sceneIdx || showingReply {
                        list.append(LogEntry(
                            id: "\(i)-r",
                            speaker: npc.name,
                            speakerColor: npc.nameColor,
                            text: chosen.reply,
                            zh: chosen.replyZh,
                            isPlayerLine: false,
                            npc: npc
                        ))
                    }
                }
            } else {
                let t = Cast.byName(s.speaker)
                list.append(LogEntry(
                    id: "\(i)-n",
                    speaker: s.speaker,
                    speakerColor: t?.nameColor ?? accent,
                    text: s.text,
                    zh: s.zh,
                    isPlayerLine: false,
                    npc: t
                ))
            }
        }
        return list
    }

    private var backlogOverlay: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L10n.tr("session.dd1ec732", "📜 会話履歴"))
                    .font(.custom(Theme.jpFont, size: 17).weight(.heavy))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showLog = false }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .black))
                        Text("戻る")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.white.opacity(0.16)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(Color.black.opacity(0.28))

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(backlogEntries) { item in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 8) {
                                Text(item.speaker)
                                    .font(.caption.weight(.heavy))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(item.speakerColor))
                                Spacer()
                                if !item.isPlayerLine && store.state.settings.voiceOn {
                                    Button {
                                        if let t = item.npc {
                                            TownieVoice.shared.say(t, Line(item.text, item.zh))
                                        } else {
                                            SpeechService.shared.speak(item.text, speaker: gender(item.speaker), seed: item.text)
                                        }
                                    } label: {
                                        Image(systemName: "speaker.wave.2.fill")
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundStyle(.white.opacity(0.85))
                                            .padding(8)
                                            .background(Circle().fill(.white.opacity(0.12)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            JPText(text: item.text, size: 17)
                                .foregroundStyle(.white)
                            if showZh && !item.zh.isEmpty {
                                Text(item.zh)
                                    .font(.callout)
                                    .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                            }
                        }
                        .padding(13)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.08)))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 1))
                    }
                }
                .padding(18)
            }
        }
        .background(Color(platform: Color.hex(0x0B1022)).opacity(0.94))
        .environment(\.colorScheme, .dark)
    }

    // MARK: - 键盘快捷键（隐藏按钮承载）

    private var keyboardShortcuts: some View {
        ZStack {
            if !showLog && !waitingForChoice {
                Button("") { handleAdvanceTap() }
                    .keyboardShortcut(.return, modifiers: [])
                Button("") { handleAdvanceTap() }
                    .keyboardShortcut(.space, modifiers: [])
            }
            if showLog {
                Button("") { withAnimation(.easeInOut(duration: 0.2)) { showLog = false } }
                    .keyboardShortcut(.escape, modifiers: [])
            } else if let onClose {
                Button("") { onClose() }
                    .keyboardShortcut(.escape, modifiers: [])
            }
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .allowsHitTesting(false)
    }

    // MARK: - 交互逻辑

    private func handleAdvanceTap() {
        guard !waitingForChoice, !showLog else { return }
        if isTyping {
            finishTyping()
            return
        }
        SFX.play(.tap)
        if let s = currentScene, isPlayer(s.speaker), !showingReply {
            // 玩家台词读完 -> 切换到 NPC 回应
            withAnimation(.easeInOut(duration: 0.2)) {
                showingReply = true
            }
            return
        }
        if sceneIdx + 1 < episode.scenes.count {
            withAnimation(.easeInOut(duration: 0.2)) {
                sceneIdx += 1
                showingReply = false
            }
        } else {
            done()
        }
    }

    private func stepBack() {
        guard canGoBack else { return }
        SFX.play(.tap)
        typingTask?.cancel()
        TownieVoice.shared.stop()
        SpeechService.shared.stop()
        withAnimation(.easeInOut(duration: 0.18)) {
            if showingReply {
                showingReply = false
            } else if sceneIdx > 0 {
                sceneIdx -= 1
                if let prev = episode.scenes[safe: sceneIdx],
                   isPlayer(prev.speaker),
                   resolvedChoice(for: sceneIdx, scene: prev, responder: responder(for: sceneIdx)) != nil {
                    showingReply = true
                } else {
                    showingReply = false
                }
            }
        }
    }

    private func selectChoice(_ opt: StoryChoice, optIdx: Int) {
        SFX.play(.tap)
        let k = choiceKey(for: sceneIdx)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            pickedChoices[sceneIdx] = opt
            showingReply = false
        }
        store.update { $0.storyChoices[k] = optIdx }
    }

    // MARK: - 打字机与语音

    private func startBeat(delayVoice: TimeInterval) {
        typingTask?.cancel()
        typingTask = nil
        TownieVoice.shared.stop()
        SpeechService.shared.stop()

        if waitingForChoice {
            tokens = []
            revealedCount = 0
            studyItems = []
            selectedStudyKey = nil
            return
        }

        rebuildTokens(revealAll: false)
        refreshStudyItems(for: currentLine.ja)
        speakCurrentLine(delay: delayVoice)

        let total = tokens.count
        guard total > 0 else { return }
        typingTask = Task { @MainActor in
            for i in 1...total {
                if Task.isCancelled { return }
                revealedCount = i
                try? await Task.sleep(nanoseconds: 28_000_000)
            }
            typingTask = nil
        }
    }

    private func finishTyping() {
        typingTask?.cancel()
        typingTask = nil
        revealedCount = tokens.count
    }

    private func rebuildTokens(revealAll: Bool) {
        let text = currentLine.ja
        let built = makeTokens(for: text)
        tokens = built
        if revealAll {
            revealedCount = built.count
        } else {
            revealedCount = min(revealedCount, built.count)
        }
    }

    private func makeTokens(for text: String) -> [AceToken] {
        guard !text.isEmpty else { return [] }
        let mode = store.state.settings.furigana
        let useRuby = mode != 2 && JapaneseText.containsKanji(text) && !JapaneseText.looksChinese(text)
        var result: [AceToken] = []
        var nextID = 0

        if !useRuby {
            for ch in text {
                result.append(AceToken(id: nextID, text: String(ch), ruby: nil))
                nextID += 1
            }
            return result
        }

        let segs = JapaneseText.rubySegments(text)
        for seg in segs {
            let showRuby: Bool = {
                guard seg.ruby != nil else { return false }
                if mode == 0 { return true }
                if let k = seg.key { return store.state.cards[k]?.isMastered != true }
                return seg.text.contains { ch in
                    let key = "k:\(ch)"
                    return ContentLibrary.shared.kanjiMap[key] != nil && store.state.cards[key]?.isMastered != true
                }
            }()

            if showRuby, let r = seg.ruby {
                result.append(AceToken(id: nextID, text: seg.text, ruby: r))
                nextID += 1
            } else {
                for ch in seg.text {
                    result.append(AceToken(id: nextID, text: String(ch), ruby: nil))
                    nextID += 1
                }
            }
        }
        return result
    }

    /// 为手机端「本句学习助手」提取当前台词里的词汇、语法与汉字（未掌握优先）
    private func refreshStudyItems(for text: String) {
        guard compact, !text.isEmpty else {
            studyItems = []
            selectedStudyKey = nil
            return
        }
        let lib = ContentLibrary.shared
        var seen: Set<String> = []
        var found: [StoryStudyItem] = []

        // 1. 从分词结果提取词库词汇
        for seg in JapaneseText.rubySegments(text) {
            if let k = seg.key, seen.insert(k).inserted, let v = lib.vocabItem(k) {
                found.append(.vocab(v))
            }
        }

        // 2. 匹配本句出现的语法（优先当前场景语法，最多 2 条）
        var grammarCount = 0
        let sceneGrammar = lib.grammar.filter { $0.week == episode.week }
        let otherGrammar = lib.grammar.filter { $0.week != episode.week }
        for g in sceneGrammar + otherGrammar {
            if grammarCount >= 2 { break }
            let matched = g.examples.contains { !$0.hit.isEmpty && $0.hit.count >= 2 && text.contains($0.hit) }
            if matched && seen.insert(g.key).inserted {
                found.append(.grammar(g))
                grammarCount += 1
            }
        }

        // 3. 若词汇+语法不足 3 项，补充句中出现在汉字库里的汉字
        if found.count < 3 {
            for ch in text where JapaneseText.containsKanji(String(ch)) {
                let k = "k:\(ch)"
                if seen.insert(k).inserted, let ki = lib.kanjiItem(k) {
                    found.append(.kanji(ki))
                    if found.count >= 4 { break }
                }
            }
        }

        // 未掌握的排前面，便于第一时间查生词
        let sorted = found.sorted { a, b in
            let am = store.state.cards[a.key]?.isMastered == true
            let bm = store.state.cards[b.key]?.isMastered == true
            if am != bm { return !am }
            return false
        }
        studyItems = Array(sorted.prefix(6))
        selectedStudyKey = studyItems.first?.key
    }

    private func speakCurrentLine(delay: TimeInterval = 0) {
        guard store.state.settings.voiceOn, let s = currentScene, !waitingForChoice else { return }
        if isPlayer(s.speaker) {
            guard showingReply, let chosen = currentChoice else { return }
            let npc = currentResponder
            if delay > 0 {
                TownieVoice.shared.sayAfter(delay, npc, Line(chosen.reply, chosen.replyZh))
            } else {
                TownieVoice.shared.say(npc, Line(chosen.reply, chosen.replyZh))
            }
            return
        }
        if let t = Cast.byName(s.speaker) {
            if delay > 0 {
                TownieVoice.shared.sayAfter(delay, t, Line(s.text, s.zh))
            } else {
                TownieVoice.shared.say(t, Line(s.text, s.zh))
            }
        } else {
            let text = s.text
            let sp = gender(s.speaker)
            if delay > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    guard UserStore.shared.state.settings.voiceOn else { return }
                    SpeechService.shared.speak(text, speaker: sp, seed: text)
                }
            } else {
                SpeechService.shared.speak(text, speaker: sp, seed: text)
            }
        }
    }

    private func isPlayer(_ speaker: String) -> Bool {
        speaker == "私" || speaker == "わたし"
    }

    /// 找到当前对话对象 NPC（优先取最近一位已登场的居民，否则取本场景主持 NPC）
    private func responder(for idx: Int) -> Townie {
        for j in stride(from: idx - 1, through: 0, by: -1) {
            if episode.scenes.indices.contains(j), let t = Cast.byName(episode.scenes[j].speaker) { return t }
        }
        for j in (idx + 1)..<episode.scenes.count {
            if let t = Cast.byName(episode.scenes[j].speaker) { return t }
        }
        return Cast.host(scene: episode.week)
    }

    private func avatar(_ s: String) -> String {
        switch s {
        case "コトネ": return "👧"
        default:
            let list = ["👩‍🦰", "👨‍🦳", "👩‍💼", "👨‍🍳", "👩‍⚕️", "🧓", "👮", "👩‍🏫", "🧑‍🎨", "👨‍💼"]
            return list[s.unicodeScalars.reduce(0) { $0 + Int($1.value) } % list.count]
        }
    }

    private func gender(_ s: String) -> String {
        ["部長", "課長", L10n.tr("session.49a9ef1b", "店長"), L10n.tr("session.7c6b99c2", "先輩"), "大家さん", "医者", L10n.tr("session.adb9e625", "記者"), L10n.tr("session.d4ea62c7", "教授"), L10n.tr("session.7eaa47dd", "館長"), L10n.tr("session.636e7702", "主人")].contains { s.contains($0) } ? "M" : "F"
    }
}

/// 逆转裁判风居中堆叠选项条（支持悬停高亮与数字快捷键）
private struct AceChoiceBar: View {
    let index: Int
    let text: String
    let zh: String?
    let accent: Color
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                Text("\(index)")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(accent))
                    .overlay(Circle().strokeBorder(.white.opacity(0.65), lineWidth: 1.2))
                VStack(alignment: .leading, spacing: 3) {
                    Text(text)
                        .font(.custom(Theme.jpFont, size: 17).weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                    if let zh, !zh.isEmpty {
                        Text(zh)
                            .font(.caption)
                            .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: "play.fill")
                    .font(.system(size: 11, weight: .black))
                    .foregroundStyle(hover ? .white : accent)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: hover
                                ? [accent.opacity(0.92), Color(platform: Color.hex(0x1B2545)).opacity(0.95)]
                                : [Color(platform: Color.hex(0x16203D)).opacity(0.94), Color(platform: Color.hex(0x0E152B)).opacity(0.96)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(hover ? Color.white : accent.opacity(0.82), lineWidth: hover ? 2.2 : 1.8)
            )
            .shadow(color: (hover ? accent : Color.black).opacity(hover ? 0.55 : 0.42), radius: hover ? 12 : 8, y: 4)
            .scaleEffect(hover ? 1.02 : 1.0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) { hover = inside }
        }
    }
}

// MARK: - 结算

struct SessionResultView: View {
    let session: ActiveSession
    let correct: Int, answered: Int, xp: Int, newItems: Int
    let sealed: [String]
    let seconds: Int
    let readinessBefore: Double
    let bossWon: Bool?
    var placementStoppedLevel: Int? = nil
    var host: Townie = Cast.kotone
    let close: () -> Void
    @EnvironmentObject var store: UserStore
    @Environment(\.sceneAccent) private var envAccent
    @Environment(\.isCompact) private var compact
    @State private var shownScore: Double = 0
    @State private var hostLine: Line?

    private var theaterMode: Bool { !store.state.settings.focusMode }
    private var accent: Color { envAccent ?? host.nameColor }
    private var hostExpr: Expr {
        if let won = bossWon { return won ? .excited : .sad }
        return answered > 0 && Double(correct) / Double(max(1, answered)) >= 0.85 ? .excited : .happy
    }

    private var headlineText: String {
        if let won = bossWon {
            return won ? L10n.tr("session.145d3f0e", "🎓 結業試験 合格！") : L10n.tr("session.5813ac5b", "📚 結業試験 不合格…")
        } else if session.mode == .placement {
            return L10n.tr("session.332a17b3", "🧭 诊断完成")
        } else {
            return "🎉 お疲れさま！"
        }
    }

    private var subtitleText: String? {
        if let won = bossWon {
            return won ? L10n.tr("session.5cd6173b", "这个场景结业了，额外获得 200 XP") : L10n.tr("session.dbab82fd", "正确率需要 ≥ 70%，复习一下再来挑战吧")
        } else if session.mode == .placement {
            if let stopped = placementStoppedLevel {
                return stopped == 5
                    ? L10n.tr("session.3cd46acc", "在 N5 阶段错题较多，已提前结束诊断（答对 {0}/{1}）。判定当前水平在 N5 以下，会从 N5 开始打基础；答对的内容已直接加入复习。", correct, answered)
                    : L10n.tr("session.d6ceee3b", "在 N{0} 阶段错题较多，已提前结束诊断（答对 {1}/{2}）。判定当前水平在 N{3} 以下，会从 N{4} 开始学；答对的内容已直接加入复习。", stopped, correct, answered, stopped, stopped)
            } else {
                return String(format: L10n.tr("session.9eab3779", "答对 %d/%d。估计你的水平在 N%d 左右，会从这一级开始学；答对的内容已直接加入复习。"), correct, answered, Planner.startLevel)
            }
        }
        return nil
    }

    var body: some View {
        let rep = Readiness.report()
        Group {
            if theaterMode {
                theaterBody(rep: rep)
            } else {
                classicBody(rep: rep)
            }
        }
        .onAppear {
            shownScore = 0
            withAnimation(.easeOut(duration: 0.95)) {
                shownScore = Double(LifeSkill.score(rep))
            }
            if hostLine == nil && bossWon == nil && session.mode != .placement {
                let good = answered > 0 && Double(correct) / Double(max(1, answered)) >= 0.85
                hostLine = (good ? host.perfect : host.okay).randomElement()
                if let l = hostLine { let h = host; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { TownieVoice.shared.say(h, l) } }
            }
        }
    }

    private func theaterBody(rep: ReadinessReport) -> some View {
        let avatarSize: CGFloat = compact ? 176 : 214
        let delta = (rep.overall - readinessBefore) * 100
        return VStack(spacing: compact ? 12 : 16) {
            // 1. 当前场景 NPC 半身立绘紧贴深蓝裁判对话框
            VStack(spacing: 0) {
                TownieAvatar(t: host, expr: hostExpr, size: avatarSize, fullBody: false)
                    .clipped()
                    .background {
                        RadialGradient(
                            colors: [host.nameColor.opacity(0.32), .clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: avatarSize * 0.72
                        )
                        .frame(width: avatarSize * 1.45, height: avatarSize * 1.15)
                    }
                    .allowsHitTesting(false)
                    .padding(.bottom, compact ? -28 : -31)
                    .zIndex(0)

                VStack(alignment: .leading, spacing: -1) {
                    HStack(spacing: 6) {
                        Text(host.name)
                            .font(.custom(Theme.jpFont, size: compact ? 13.5 : 15).weight(.heavy))
                            .foregroundStyle(.white)
                        if !compact {
                            Text(host.role)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(.white.opacity(0.84))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5.5)
                    .background(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 10, bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0, topTrailingRadius: 10, style: .continuous
                        )
                        .fill(LinearGradient(colors: [host.nameColor, host.nameColor.opacity(0.82)], startPoint: .top, endPoint: .bottom))
                    )
                    .overlay(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 10, bottomLeadingRadius: 0,
                            bottomTrailingRadius: 0, topTrailingRadius: 10, style: .continuous
                        )
                        .strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
                    )
                    .zIndex(2)

                    VStack(alignment: .leading, spacing: 8) {
                        Text(headlineText)
                            .font(.custom(Theme.jpFont, size: compact ? 22 : 26).weight(.heavy))
                            .foregroundStyle(.white)
                        if let sub = subtitleText {
                            Text(sub)
                                .font(.system(size: compact ? 13 : 14.5, weight: .medium))
                                .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                                .fixedSize(horizontal: false, vertical: true)
                        } else if let l = hostLine {
                            HStack(alignment: .top, spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    JPText(text: l.ja, size: compact ? 16 : 18)
                                        .foregroundStyle(.white.opacity(0.96))
                                    Text(l.zh)
                                        .font(.system(size: compact ? 12.5 : 14, weight: .medium))
                                        .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                                }
                                Spacer(minLength: 4)
                                if store.state.settings.voiceOn {
                                    Button { TownieVoice.shared.say(host, l) } label: {
                                        Image(systemName: "speaker.wave.2.fill")
                                            .font(.system(size: 17, weight: .bold))
                                            .foregroundStyle(.white)
                                            .frame(width: 38, height: 38)
                                            .background(Circle().fill(accent.opacity(0.36)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, compact ? 15 : 22)
                    .padding(.vertical, compact ? 14 : 18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 0, bottomLeadingRadius: 16,
                            bottomTrailingRadius: 16, topTrailingRadius: 16, style: .continuous
                        )
                        .fill(LinearGradient(colors: [
                            Color(platform: Color.hex(0x161E38)).opacity(0.94),
                            Color(platform: Color.hex(0x0D1224)).opacity(0.96)
                        ], startPoint: .top, endPoint: .bottom))
                    )
                    .overlay(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 0, bottomLeadingRadius: 16,
                            bottomTrailingRadius: 16, topTrailingRadius: 16, style: .continuous
                        )
                        .strokeBorder(accent.opacity(0.82), lineWidth: 2)
                    )
                    .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
                }
                .zIndex(1)
            }

            if session.mode == .placement {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.tr("session.a06099cc", "觉得不准？可以自己改起点（以后在设置里也能改）"))
                        .font(.headline)
                        .foregroundStyle(.white)
                    StartLevelPicker()
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(platform: Color.hex(0x121930)).opacity(0.92)))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.18), lineWidth: 1.2))
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 10)], spacing: 10) {
                theaterStat(L10n.tr("practice.8dc15950", "正确率"), answered == 0 ? "—" : "\(correct * 100 / max(1, answered))%", .green)
                theaterStat(L10n.tr("result.e4b6477e", "用时"), L10n.tr("common.minutesCount", "{0} 分", seconds / 60), .blue)
                theaterStat(L10n.tr("session.102d81cd", "新学"), "\(newItems)", .cyan)
                theaterStat(L10n.tr("result.dd5a3ee9", "经验"), "+\(xp)", Theme.gold)
                theaterStat(L10n.tr("session.447117d0", "连续打卡"), "🔥\(store.state.streak)", .orange)
            }

            if !sealed.isEmpty {
                Text(L10n.tr("result.eba30146", "✅ 掌握了错题：") + sealed.joined(separator: "、"))
                    .font(.callout.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(platform: Color.hex(0x121930)).opacity(0.92)))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.green.opacity(0.55), lineWidth: 1.5))
            }

            VStack(spacing: 14) {
                ZStack {
                    RingView(value: rep.overall, lineWidth: 14)
                    VStack(spacing: 0) {
                        AnimatedPercentText(value: shownScore, size: 32, percentSize: 15)
                        Text(L10n.tr("session.3d97305b", "生活力")).font(.caption.weight(.heavy)).foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                    }
                }.frame(width: 124, height: 124)
                VStack(alignment: .leading, spacing: 6) {
                    Text("「\(LifeSkill.level(LifeSkill.score(rep)).ja)」· \(LifeSkill.level(LifeSkill.score(rep)).zh)")
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                    Text(L10n.tr("session.32b3f9c7", "这次生活力 {0}", String(format: "%@%.1f%%", delta >= 0 ? "+" : "", delta)))
                        .foregroundStyle(delta >= 0 ? .green : .orange)
                    if rep.estimatedDays > 0 {
                        Text(L10n.tr("session.004d2e80", "按每天 {0}，约 {1} 天（{2} 周）能学完所有生活场景", Planner.minutesText(store.state.settings.dailyMinutes), rep.estimatedDays, rep.estimatedDays / 7))
                            .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                    }
                    Text(L10n.tr("session.6bf0cf52", "还剩：词汇 {0} · 汉字 {1} · 语法 {2}", rep.remainingVocab, rep.remainingKanji, rep.remainingGrammar))
                        .font(.callout)
                        .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(platform: Color.hex(0x121930)).opacity(0.92)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(accent.opacity(0.5), lineWidth: 1.5))

            Button { close() } label: { Text(L10n.tr("session.2f848dfd", "回到小镇 ⏎")).frame(width: 160) }
                .buttonStyle(ChunkyButtonStyle(color: accent))
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
        .environment(\.colorScheme, .dark)
    }

    private func theaterStat(_ t: String, _ v: String, _ c: Color) -> some View {
        VStack(spacing: 4) {
            Text(t).font(.caption.weight(.heavy)).foregroundStyle(c.opacity(0.95)).lineLimit(1)
            Text(v).font(.system(size: 20, weight: .black, design: .rounded).monospacedDigit()).foregroundStyle(.white).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(platform: Color.hex(0x121930)).opacity(0.92)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(c.opacity(0.62), lineWidth: 1.6))
    }

    private func classicBody(rep: ReadinessReport) -> some View {
        VStack(spacing: 22) {
            Text(headlineText).font(.largeTitle.weight(.heavy))
            if let sub = subtitleText {
                Text(sub)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if session.mode == .placement {
                CardBox {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.tr("session.a06099cc", "觉得不准？可以自己改起点（以后在设置里也能改）")).font(.headline)
                        StartLevelPicker()
                    }
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 12)], spacing: 12) {
                stat(L10n.tr("practice.8dc15950", "正确率"), answered == 0 ? "—" : "\(correct * 100 / max(1, answered))%")
                stat(L10n.tr("result.e4b6477e", "用时"), L10n.tr("common.minutesCount", "{0} 分", seconds / 60))
                stat(L10n.tr("session.102d81cd", "新学"), "\(newItems)")
                stat(L10n.tr("result.dd5a3ee9", "经验"), "+\(xp)")
                stat(L10n.tr("session.447117d0", "连续打卡"), "🔥\(store.state.streak)")
            }
            if !sealed.isEmpty {
                CardBox { Text(L10n.tr("result.eba30146", "✅ 掌握了错题：") + sealed.joined(separator: "、")).font(.headline) }
            }
            CardBox(padding: 20) {
                VStack(spacing: 16) {
                    ZStack {
                        RingView(value: rep.overall, lineWidth: 14)
                        VStack(spacing: 0) {
                            AnimatedPercentText(value: shownScore, size: 32, percentSize: 15)
                            Text(L10n.tr("session.3d97305b", "生活力")).font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                        }
                    }.frame(width: 130, height: 130)
                    VStack(alignment: .leading, spacing: 8) {
                        let delta = (rep.overall - readinessBefore) * 100
                        Text("「\(LifeSkill.level(LifeSkill.score(rep)).ja)」· \(LifeSkill.level(LifeSkill.score(rep)).zh)").font(.title3.bold())
                        Text(L10n.tr("session.32b3f9c7", "这次生活力 {0}", String(format: "%@%.1f%%", delta >= 0 ? "+" : "", delta))).foregroundStyle(delta >= 0 ? .green : .orange)
                        if rep.estimatedDays > 0 {
                            Text(L10n.tr("session.004d2e80", "按每天 {0}，约 {1} 天（{2} 周）能学完所有生活场景", Planner.minutesText(store.state.settings.dailyMinutes), rep.estimatedDays, rep.estimatedDays / 7))
                                .foregroundStyle(.secondary)
                        }
                        Text(L10n.tr("session.6bf0cf52", "还剩：词汇 {0} · 汉字 {1} · 语法 {2}", rep.remainingVocab, rep.remainingKanji, rep.remainingGrammar))
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Button { close() } label: { Text(L10n.tr("session.2f848dfd", "回到小镇 ⏎")).frame(width: 160) }
                .buttonStyle(.game).tint(envAccent ?? Theme.accent).controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
    }

    func stat(_ t: String, _ v: String) -> some View {
        VStack(spacing: 4) {
            Text(v).font(.title2.bold().monospacedDigit()).lineLimit(1).fixedSize(horizontal: true, vertical: false)
            Text(t).font(.caption).foregroundStyle(.secondary).lineLimit(1).fixedSize(horizontal: true, vertical: false)
        }.frame(maxWidth: .infinity).padding(.horizontal, 12).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.08)))
    }
}

extension CameoEvent {
    /// 转为剧情模式剧集，用于在关卡结算完成后以逆转裁判剧场演出串门彩蛋
    var asStoryEpisode: StoryEpisode {
        StoryEpisode(
            day: 0,
            week: scene,
            ep: 0,
            title: title,
            scenes: lines.map { line in
                StoryScene(
                    speaker: Cast.by(line.speakerId)?.name ?? line.speakerId,
                    text: line.ja,
                    zh: line.zh,
                    choices: nil
                )
            }
        )
    }
}


/// 多邻国式粗进度条：带高光，连对 5 题以上变成火焰色
struct FatProgressBar: View {
    let value: Double
    var onFire = false
    @Environment(\.sceneAccent) private var envAccent
    var body: some View {
        GeometryReader { geo in
            let w = max(16, geo.size.width * min(1, max(0, value)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.18))
                Capsule()
                    .fill(onFire
                          ? AnyShapeStyle(LinearGradient(colors: [.orange, .red], startPoint: .leading, endPoint: .trailing))
                          : AnyShapeStyle(envAccent ?? Theme.accent))
                    .frame(width: w)
                    .overlay(alignment: .top) {
                        Capsule().fill(.white.opacity(0.35)).frame(height: 4).padding(.horizontal, 8).padding(.top, 3)
                    }
                    .shadow(color: onFire ? .orange.opacity(0.7) : .clear, radius: 6)
                    .animation(.spring(response: 0.5, dampingFraction: 0.7), value: value)
                if onFire {
                    AnimatedFlame(size: 16, hot: true).offset(x: w - 12, y: -1)
                        .transition(.scale)
                }
            }
        }
        .frame(height: 16)
        .animation(.easeInOut(duration: 0.3), value: onFire)
    }
}
