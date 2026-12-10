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
    @State private var lightning: [VocabItem] = []
    @State private var inLightning = false
    @State private var lightningDone = false

    let timer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()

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

    /// 当前这一步属于哪个场景；本步看不出来（如摘句、故事）就沿用前面最近一题的场景，再不行用当前学习场景
    var currentScene: Int {
        guard !steps.isEmpty else { return Planner.currentWeek }
        let i = min(max(index, 0), steps.count - 1)
        for j in stride(from: i, through: 0, by: -1) { if let w = Self.scene(of: steps[j]) { return w } }
        for j in i..<steps.count { if let w = Self.scene(of: steps[j]) { return w } }
        return Planner.currentWeek
    }

    static func scene(of step: SessionStep) -> Int? {
        let lib = ContentLibrary.shared
        let w: Int?
        switch step {
        case .question(let q):
            if let k = q.itemKey {
                w = lib.vocabItem(k)?.week ?? lib.grammarItem(k)?.week ?? lib.kanjiItem(k)?.week
            } else if let l = lib.listening.first(where: { $0.id == q.audioSeed }) {
                w = l.week
            } else if q.prompt.contains("社長") || q.prompt.contains("部長") || q.prompt.contains("課長") {
                w = 7
            } else if q.prompt.contains("医者") || q.prompt.contains("患者") {
                w = 9
            } else if q.prompt.contains("先生") {
                w = 3
            } else { w = nil }
        case .card(let c):
            switch c {
            case .vocab(let v): w = v.week
            case .kanji(let k): w = k.week
            case .grammar(let g): w = g.week
            case .contrast(let g, _): w = g.week
            }
        case .reading(let p): w = p.week
        case .story(let ep):
            w = ep.scenes.compactMap { Cast.byName($0.speaker) }.first.map { Cast.scene(of: $0) }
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
            ScrollView {
                Group {
                    if (finished || steps.isEmpty), case .lesson(let k) = session.mode {
                        LessonResultView(kind: k, title: session.title, stars: stars, correct: correct, answered: answered,
                                         xp: xpGained, bestCombo: maxCombo, sealed: sealed,
                                         seconds: frozenSeconds ?? Int(Date().timeIntervalSince(start)),
                                         next: nextLesson, dayDone: dayDone,
                                         streakExtended: streakExtended, milestone: milestone,
                                         rankBefore: rankBefore, rankAfter: rankAfter, events: events,
                                         host: host, affinityUp: affinityUp, loot: loot,
                                         close: { router.session = nil },
                                         startNext: { l in
                                             router.session = ActiveSession(mode: .lesson(l.kind), title: l.title, steps: l.steps)
                                         })
                        .padding(compact ? 16 : 26)
                        .background(GamePanelBackground(radius: 24))
                        .padding(.bottom, 5)
                    } else if finished || steps.isEmpty {
                        SessionResultView(session: session, correct: correct, answered: answered, xp: xpGained,
                                          newItems: newItems, sealed: sealed, seconds: frozenSeconds ?? Int(Date().timeIntervalSince(start)),
                                          readinessBefore: readinessBefore, bossWon: isBoss ? bossWon : nil,
                                          placementStoppedLevel: session.mode == .placement ? placementStoppedLevel : nil) {
                            router.session = nil
                        }
                        .padding(compact ? 16 : 26)
                        .background(GamePanelBackground(radius: 24))
                        .padding(.bottom, 5)
                    } else if inLightning {
                        LightningRound(pool: lightning) { c, t, b in lightningEnded(c, t, b) }
                            .padding(26)
                            .background(GamePanelBackground(radius: 24))
                            .padding(.bottom, 5)
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            if inGuardianWave, let g = guardian {
                                GuardianBar(name: g.name, emoji: g.emoji, hp: guardianHP, maxHP: guardianMax, hearts: hearts, fled: guardianFled)
                            }
                            if isGolden {
                                Label("金色题 · 答对经验 ×3", systemImage: "sparkles")
                                    .font(.callout.weight(.heavy)).foregroundStyle(Color(red: 0.6, green: 0.4, blue: 0))
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Capsule().fill(Theme.gold.opacity(0.3)))
                            }
                            if case .question(let q) = steps[index], retryIDs.contains(q.id) {
                                Label("错题重做 · 做对才算过关（还剩 \(retryLeft) 题）", systemImage: "arrow.counterclockwise.circle.fill")
                                    .font(.callout.bold()).foregroundStyle(.orange)
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Capsule().fill(Color.orange.opacity(0.14)))
                            }
                            stepView(steps[index]).id(steps[index].id)
                                .environment(\.host, host)
                        }
                        .padding(compact ? 16 : 26)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(GamePanelBackground(radius: 24))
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
            }
            .scrollIndicators(.never)
        }
        .background {
            ZStack(alignment: .bottomLeading) {
                SceneBackdrop(scene: currentScene)
                // 宽窗口时，场景 NPC 站在画面左下角，像真的在店里/教室里对话
                GeometryReader { g in
                    if g.size.width > 1180, !finished {
                        TownieAvatar(t: host, expr: .neutral, size: 170)
                            .shadow(color: .black.opacity(0.25), radius: 10, y: 6)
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
                TownieSays(t: c.0, expr: c.1, line: c.2, size: 72)
                    .frame(maxWidth: 380, alignment: .trailing)
                    .padding(16)
                    .background(GamePanelBackground(radius: 20).shadow(color: .black.opacity(0.2), radius: 8, y: 3))
                    .pagePadding()
                .transition(.move(edge: .trailing).combined(with: .opacity))
                .id(cheerID)
            }
        }
        .overlay {
            // 连对反馈：窗口四周发光 + 里程碑时中央爆出连击数
            if combo >= 3 && !finished && !store.state.settings.focusMode {
                ComboGlow(combo: combo).padding(2).transition(.opacity)
            }
        }
        .overlay {
            if let b = burst, !store.state.settings.focusMode {
                ComboBurst(combo: b.combo).id(b.id).transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: combo >= 3)
        .onReceive(timer) { _ in tick() }
        .onDisappear { tick(); speech.stop(); TownieVoice.shared.stop() }
        .confirmationDialog("确定退出吗？已完成的部分会保存。", isPresented: $confirmQuit) {
            Button("退出", role: .destructive) { tick(); router.session = nil }
        }
    }

    var bossWon: Bool { answered > 0 && Double(correct) / Double(answered) >= 0.7 && playerHP > 0 }

    // MARK: 顶栏

    var header: some View {
        HStack(spacing: 14) {
            Button { if finished { router.session = nil } else { confirmQuit = true } } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .black)) }
                .buttonStyle(.gameSecondary).controlSize(.small).keyboardShortcut(.escape, modifiers: [])
            if !compact {
                Text(session.title).font(.custom(Theme.jpFont, size: 16).weight(.heavy))
            }
            if isBoss && !finished {
                HStack(spacing: 4) {
                    Text(store.state.settings.focusMode ? "" : "👹")
                    ProgressView(value: Double(bossHP), total: Double(max(1, questionCount))).tint(.red).frame(width: 120)
                    Text("❤️ \(playerHP)").monospacedDigit()
                }
            } else if inLightning {
                Text("⚡️ BONUS").font(.headline.weight(.heavy)).foregroundStyle(.orange)
                Spacer()
            } else {
                FatProgressBar(value: Double(min(index, steps.count)) / Double(max(1, steps.count)), onFire: combo >= 5)
                if wavesOn && !waveStarts.isEmpty && !finished {
                    Text("WAVE \(min(currentWave, waveCount))/\(waveCount)")
                        .font(.caption.weight(.heavy).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(inGuardianWave ? Color.red : Theme.indigo))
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
                            colors: combo >= 10 ? [.red, .orange] : [Theme.accent, .orange],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )
                )
                .shadow(color: (combo >= 10 ? Color.red : Color.orange).opacity(0.45), radius: comboFlash ? 7 : 3)
                .scaleEffect(comboFlash ? 1.22 : 1.0)
                .rotationEffect(.degrees(comboFlash ? -4 : 0))
                .animation(.spring(response: 0.24, dampingFraction: 0.45), value: comboFlash)
            }
            Spacer()
            Text("✓ \(correct)/\(answered)").monospacedDigit().foregroundStyle(.secondary)
            Text("+\(xpGained) XP").monospacedDigit().foregroundStyle(Theme.gold)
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
        .padding(.horizontal, 20).padding(.vertical, 12)
    }

    // MARK: 步骤

    @ViewBuilder func stepView(_ step: SessionStep) -> some View {
        switch step {
        case .section(let t, let e, let d):
            SectionIntro(title: t, emoji: e, detail: d) { next() }
        case .card(let c):
            StudyCardView(card: c) { learned(c) }
        case .question(let q):
            QuestionView(q: q, onFinish: { v, ans in answer(q, v, ans) }, logsMistakes: session.mode != .placement)
        case .reading(let p):
            ReadingStepView(passage: p) { ok, total, cpm in readingDone(p, ok, total, cpm) }
        case .story(let ep):
            StoryView(episode: ep) {
                store.update { $0.storyUnlocked = max($0.storyUnlocked, ep.day); $0.storySeenToday = UserStore.todayKey }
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
                        extraSteps.append(.section(title: "错题重做", emoji: "🔁", detail: "刚才做错的 \(filtered.count) 个知识点换个题型再考一次，做对才算过关"))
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
            loot.append("⚡️ 闪电挑战 \(c)/\(t) · +\(g) XP")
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
        showBanner(WaveBannerInfo(title: "WAVE 1", next: "共 \(waveCount) 波 · 最后一波有守关妖怪", color: Theme.indigo), after: 0.4)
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
        loot.append("\(l.emoji) 第 \(w) 波宝箱 · \(l.text)")
        SFX.play(.coin)
        let lastNext = w + 1 == waveCount
        showBanner(WaveBannerInfo(title: "WAVE \(w) CLEAR!", sub: "🎁 \(l.emoji) \(l.text)",
                                  next: lastNext ? "⚠️ 守关妖怪 \(guardian?.emoji ?? "👹")「\(guardian?.name ?? "")」出现！" : "WAVE \(w + 1) START",
                                  color: lastNext ? .red : Theme.matcha), hold: 2.2)
    }

    /// 守关妖怪：答对砍一刀，答错被反击掉一颗心
    func guardianHit(_ ok: Bool) {
        guard inGuardianWave, !guardianFled, guardianHP > 0, let g = guardian else { return }
        if ok {
            guardianHP -= 1
            SFX.play(.bosshit)
            if guardianHP == 0 {
                let got = store.gainXP(30)
                xpGained += got
                loot.append("\(g.emoji) 讨伐「\(g.name)」 · +\(got) XP")
                SFX.play(.victory)
                showBanner(WaveBannerInfo(title: "討伐成功！", sub: "\(g.emoji) \(g.name) · +\(got) XP", color: Theme.gold), hold: 1.8)
            }
        } else {
            hearts -= 1
            if hearts <= 0 {
                guardianFled = true
                showBanner(WaveBannerInfo(title: "妖怪逃走了…", sub: "红心用完了，下次再讨伐它", color: .gray), hold: 1.8)
            }
        }
    }

    /// 把做错的题放进重做队列：尽量换个题型考同一个知识点（练规则，而不是记住这道题的答案）
    func queueRetry(_ q: Question) {
        guard retriesWrong, !isBoss, q.kind != .speak else { return }
        var r = q
        if let key = q.itemKey, !q.title.hasPrefix("問題"), q.kind != .listen {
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

    func tick() {
        guard !finished else { return }
        let now = Date()
        let s = Int(now.timeIntervalSince(lastTick))
        lastTick = now
        // 超过 3 分钟没操作视为离开，不计时
        if s > 0 && s < 180 { store.addTime(s) }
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
            case 3, 5, 8: if let l = h.combo.randomElement() { line = (.excited, Line("\(combo)連続！" + l.ja, "连对 \(combo) 题！" + l.zh)) }
            case 10: if let l = h.combo.randomElement() { line = (.excited, Line("10連続！" + l.ja, "连对 10 题！进入认真模式，XP×1.5")) }
            case 15, 20, 30: if let l = h.combo.randomElement() { line = (.excited, Line("\(combo)連続！" + l.ja, "连对 \(combo) 题！" + l.zh)) }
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
        if seen > 0 { loot.append("📖 文中遇到 \(seen) 个已学词 · 复习时间顺延") }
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
        tick()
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
            LessonPlan.shared.rebuildNow()
            nextLesson = LessonPlan.shared.next
            dayDone = nextLesson == nil && !wasComplete
            // 今日关卡打完了：下一关就是试炼之塔的下一层
            if nextLesson == nil { nextLesson = Planner.towerLesson() }
            if dayDone { xpGained += 50 }   // 全部通关奖励已在 rebuildNow 里发放
            // 连胜：本次学习让连胜 +1
            streakExtended = streakBefore != store.state.streak && store.state.lastStudyDay == UserStore.todayKey
            if streakExtended { milestone = StreakInfo.reward(streak: store.state.streak) }
            SFX.play(dayDone ? .victory : .levelup)
        case .daily:
            var d = store.today; d.completedSession = true; d.readinessAfter = Readiness.report().overall; store.today = d
            store.gainXP(50)
            SFX.play(.victory)
        case .boss(let w):
            if bossWon { store.update { if !$0.bossCleared.contains(w) { $0.bossCleared.append(w) } }; xpGained += store.gainXP(200); SFX.fanfare() }
        default: break
        }
    }
}

// MARK: - 环节开场

struct SectionIntro: View {
    let title: String, emoji: String, detail: String
    let go: () -> Void
    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 60)
            Text(emoji).font(.system(size: 72))
            Text(title).font(.custom(Theme.jpFont, size: 36).bold())
            Text(detail).font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button { go() } label: { Text("开始 ⏎").frame(width: 140) }
                .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 学习卡

struct StudyCardView: View {
    let card: StudyCard
    let done: () -> Void
    @EnvironmentObject var speech: SpeechService
    @Environment(\.isCompact) private var compact

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch card {
            case .vocab(let v): vocab(v)
            case .kanji(let k): kanji(k)
            case .grammar(let g): grammar(g)
            case .contrast(let g, let o): contrast(g, o)
            }
            HStack {
                Spacer()
                Button { done() } label: { Text("记住了 ⏎").frame(width: 120) }
                    .buttonStyle(.game).tint(Theme.matcha).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    func vocab(_ v: VocabItem) -> some View {
        CardBox(padding: 24) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    if UserStore.shared.state.cards[v.key]?.isLeech == true { Pill(text: "难点重学 · \(v.pos)", color: .orange) }
                    else { Pill(text: "新词 · \(v.pos)") }
                    LevelPill(level: v.jlpt); Spacer(); Pill(text: ContentLibrary.shared.sceneLabel(v.week), color: .secondary)
                }
                Text(v.reading).font(.title3).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline) {
                    JPText(text: v.word, size: 52)
                    SpeakButton(text: v.word).font(.title2)
                }
                Text(v.meaning).font(.title2)
                if !v.exJa.isEmpty {
                    Divider()
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            JPText(text: v.exJa, size: 19)
                            Text(v.exZh).foregroundStyle(.secondary)
                        }
                        Spacer()
                        SpeakButton(text: v.exJa)
                    }
                }
            }
        }
        .onAppear { if speech.naturalAvailable { speech.speak(v.word, seed: v.id) } }
    }

    /// 易混对比卡：老是错的语法和同组的几个并排看
    func contrast(_ g: GrammarItem, _ others: [GrammarItem]) -> some View {
        CardBox(padding: 24) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Pill(text: "难点 · 易混辨析", color: .orange)
                    Pill(text: g.group, color: .secondary)
                    Spacer()
                }
                Text("「\(g.pattern)」已经错了好几次。和同组容易混的放在一起，看清区别再做题。")
                    .font(.callout).foregroundStyle(.secondary)
                ForEach([g] + others, id: \.id) { x in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            JPText(text: x.pattern, size: x.id == g.id ? 24 : 20)
                            Text(x.meaning).font(.headline)
                            if x.id == g.id { Pill(text: "本题", color: .orange) }
                        }
                        Text("接续：\(x.connection)").font(.callout)
                        if !x.nuance.isEmpty { Text(x.nuance).font(.callout).foregroundStyle(.secondary) }
                        if let ex = x.examples.first {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    JPText(text: ex.ja, size: 17)
                                    Text(ex.zh).font(.callout).foregroundStyle(.secondary)
                                }
                                Spacer()
                                SpeakButton(text: ex.ja)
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
                    HStack(spacing: 6) { Pill(text: "汉字卡牌", color: .orange); LevelPill(level: k.jlpt) }
                }
                .frame(maxWidth: compact ? .infinity : nil)
                VStack(alignment: .leading, spacing: 10) {
                    Text(k.meaning).font(.title2.bold())
                    LabeledContent("音读", value: k.on.isEmpty ? "—（国字）" : k.on)
                    LabeledContent("训读", value: k.kun.isEmpty ? "—" : k.kun)
                    if !k.parts.isEmpty { LabeledContent("部件", value: k.parts) }
                    if !k.story.isEmpty { Text("💡 " + k.story).font(.callout).foregroundStyle(.secondary) }
                    Divider()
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
                                SpeakButton(text: w.word)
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
                HStack { Pill(text: "新语法 · \(g.group)", color: Theme.indigo); LevelPill(level: g.jlpt); Spacer(); Pill(text: ContentLibrary.shared.sceneLabel(g.week), color: .secondary) }
                JPText(text: g.pattern, size: 38)
                Text(g.meaning).font(.title2)
                LabeledContent("接续", value: g.connection)
                Text(g.nuance).foregroundStyle(.secondary)
                Divider()
                ForEach(g.examples, id: \.ja) { e in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            HighlightText(text: e.ja, hit: e.hit)
                            Text(e.zh).foregroundStyle(.secondary)
                        }
                        Spacer()
                        SpeakButton(text: e.ja)
                    }
                    .padding(.vertical, 2)
                }
                if !similar(g).isEmpty {
                    Divider()
                    Text("容易混淆：" + similar(g).map { "\($0.pattern)（\($0.meaning)）" }.joined(separator: "　"))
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
    var body: some View {
        if let r = text.range(of: hit), !hit.isEmpty {
            (Text(String(text[..<r.lowerBound]))
             + Text(String(text[r])).foregroundColor(Theme.accent).bold()
             + Text(String(text[r.upperBound...])))
                .font(.custom(Theme.jpFont, size: size)).textSelection(.enabled)
        } else {
            JPText(text: text, size: size)
        }
    }
}

// MARK: - 剧情

struct StoryView: View {
    let episode: StoryEpisode
    let done: () -> Void
    @State private var shown = 1
    @State private var showZh = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("📜 今日の物語").font(.title3.bold())
                    Text("第 \(episode.day) 話「\(episode.title)」")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) { showZh.toggle() }
                } label: {
                    HStack(spacing: 2) {
                        Text("日")
                            .font(.caption.weight(.heavy))
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(Capsule().fill(!showZh ? Theme.indigo : Color.clear))
                            .foregroundStyle(!showZh ? .white : .secondary)
                        Text("中")
                            .font(.caption.weight(.heavy))
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(Capsule().fill(showZh ? Theme.accent : Color.clear))
                            .foregroundStyle(showZh ? .white : .secondary)
                    }
                    .padding(3)
                    .background(Capsule().fill(Color.secondary.opacity(0.14)))
                    .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.22), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(showZh ? "隐藏中文翻译" : "显示中文翻译")
            }
            ForEach(Array(episode.scenes.prefix(shown).enumerated()), id: \.offset) { _, s in
                HStack(alignment: .top, spacing: 12) {
                    if let t = Cast.byName(s.speaker) {
                        TownieAvatar(t: t, expr: .happy, size: 48)
                    } else {
                        Text(avatar(s.speaker)).font(.system(size: 36))
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(s.speaker).font(.caption.bold()).foregroundStyle(.secondary)
                        HStack(alignment: .top) {
                            JPText(text: s.text, size: 19)
                            if let t = Cast.byName(s.speaker) {
                                if UserStore.shared.state.settings.voiceOn {
                                    Button { TownieVoice.shared.say(t, Line(s.text, s.zh)) } label: { Image(systemName: "speaker.wave.2.fill") }
                                        .buttonStyle(.gameLink).help("\(t.name)的语音")
                                }
                            } else {
                                SpeakButton(text: s.text, speaker: gender(s.speaker))
                            }
                        }
                        if showZh { Text(s.zh).font(.callout).foregroundStyle(.secondary) }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.08)))
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            HStack {
                Spacer()
                if shown < episode.scenes.count {
                    Button("下一句 ⏎") { withAnimation { shown += 1 } }
                        .buttonStyle(.game).tint(Theme.indigo).keyboardShortcut(.defaultAction)
                } else {
                    Button("（明日へ続く）完成今日学习 ⏎") { done() }
                        .buttonStyle(.game).tint(Theme.accent).keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    func avatar(_ s: String) -> String {
        switch s {
        case "コトネ": return "👧"
        case "私", "わたし": return "🧑‍💼"
        default:
            let list = ["👩‍🦰", "👨‍🦳", "👩‍💼", "👨‍🍳", "👩‍⚕️", "🧓", "👮", "👩‍🏫", "🧑‍🎨", "👨‍💼"]
            return list[s.unicodeScalars.reduce(0) { $0 + Int($1.value) } % list.count]
        }
    }
    func gender(_ s: String) -> String {
        ["部長", "課長", "店長", "先輩", "大家さん", "医者", "記者", "教授", "館長", "主人"].contains { s.contains($0) } ? "M" : "F"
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
    let close: () -> Void
    @EnvironmentObject var store: UserStore
    @State private var shownScore: Double = 0

    var body: some View {
        let rep = Readiness.report()
        VStack(spacing: 22) {
            if let won = bossWon {
                Text(won ? "🎓 結業試験 合格！" : "📚 結業試験 不合格…").font(.largeTitle.weight(.heavy))
                Text(won ? "这个场景结业了，额外获得 200 XP" : "正确率需要 ≥ 70%，复习一下再来挑战吧").foregroundStyle(.secondary)
            } else if session.mode == .placement {
                Text("🧭 诊断完成").font(.largeTitle.weight(.heavy))
                if let stopped = placementStoppedLevel {
                    Text(stopped == 5
                         ? "在 N5 阶段错题较多，已提前结束诊断（答对 \(correct)/\(answered)）。判定当前水平在 N5 以下，会从 N5 开始打基础；答对的内容已直接加入复习。"
                         : "在 N\(stopped) 阶段错题较多，已提前结束诊断（答对 \(correct)/\(answered)）。判定当前水平在 N\(stopped) 以下，会从 N\(stopped) 开始学；答对的内容已直接加入复习。")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                } else {
                    Text(String(format: "答对 %d/%d。估计你的水平在 N%d 左右，会从这一级开始学；答对的内容已直接加入复习。", correct, answered, Planner.startLevel))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                CardBox {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("觉得不准？可以自己改起点（以后在设置里也能改）").font(.headline)
                        StartLevelPicker()
                    }
                }
            } else {
                Text("🎉 お疲れさま！").font(.largeTitle.weight(.heavy))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 12)], spacing: 12) {
                stat("正确率", answered == 0 ? "—" : "\(correct * 100 / max(1, answered))%")
                stat("用时", "\(seconds / 60) 分")
                stat("新学", "\(newItems)")
                stat("经验", "+\(xp)")
                stat("连续打卡", "🔥\(store.state.streak)")
            }
            if !sealed.isEmpty {
                CardBox { Text("✅ 掌握了错题：" + sealed.joined(separator: "、")).font(.headline) }
            }
            CardBox(padding: 20) {
                VStack(spacing: 16) {
                    ZStack {
                        RingView(value: rep.overall, lineWidth: 14)
                        VStack(spacing: 0) {
                            AnimatedPercentText(value: shownScore, size: 32, percentSize: 15)
                            Text("生活力").font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                        }
                    }.frame(width: 130, height: 130)
                    VStack(alignment: .leading, spacing: 8) {
                        let delta = (rep.overall - readinessBefore) * 100
                        Text("「\(LifeSkill.level(LifeSkill.score(rep)).ja)」· \(LifeSkill.level(LifeSkill.score(rep)).zh)").font(.title3.bold())
                        Text(String(format: "这次生活力 %@%.1f%%", delta >= 0 ? "+" : "", delta)).foregroundStyle(delta >= 0 ? .green : .orange)
                        if rep.estimatedDays > 0 {
                            Text("按每天 \(Planner.minutesText(store.state.settings.dailyMinutes))，约 \(rep.estimatedDays) 天（\(rep.estimatedDays / 7) 周）能学完所有生活场景")
                                .foregroundStyle(.secondary)
                        }
                        Text("还剩：词汇 \(rep.remainingVocab) · 汉字 \(rep.remainingKanji) · 语法 \(rep.remainingGrammar)")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onAppear {
                    shownScore = 0
                    withAnimation(.easeOut(duration: 0.95)) {
                        shownScore = Double(LifeSkill.score(rep))
                    }
                }
            }
            Button { close() } label: { Text("回到小镇 ⏎").frame(width: 160) }
                .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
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


/// 多邻国式粗进度条：带高光，连对 5 题以上变成火焰色
struct FatProgressBar: View {
    let value: Double
    var onFire = false
    var body: some View {
        GeometryReader { geo in
            let w = max(16, geo.size.width * min(1, max(0, value)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.18))
                Capsule()
                    .fill(onFire
                          ? AnyShapeStyle(LinearGradient(colors: [.orange, .red], startPoint: .leading, endPoint: .trailing))
                          : AnyShapeStyle(Theme.matcha))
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
