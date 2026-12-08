import SwiftUI

struct SessionView: View {
    let session: ActiveSession
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var speech: SpeechService

    @State private var index = 0
    @State private var combo = 0
    @State private var correct = 0
    @State private var answered = 0
    @State private var xpGained = 0
    @State private var newItems = 0
    @State private var sealed: [String] = []
    @State private var results: [(key: String, ok: Bool)] = []
    @State private var start = Date()
    @State private var lastTick = Date()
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
    @State private var cheer: (Expr, Line)?
    @State private var affinityUp: Int?
    @State private var cheerID = 0
    @State private var burst: (combo: Int, id: Int)?
    // 错题重做：本关做错的题，关末再做一遍，直到做对
    @State private var extraSteps: [SessionStep] = []
    @State private var pendingRetry: [Question] = []
    @State private var retryIDs: Set<UUID> = []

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
    var host: Townie {
        if case .lesson(let k) = session.mode { return Cast.host(for: k) }
        for s in steps { if case .question(let q) = s { return Cast.host(for: q.skill) } }
        return Cast.kotone
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .background {
                    ZStack(alignment: .bottom) {
                        GameColors.panel
                        Rectangle().fill(GameColors.rim).frame(height: 2.5)
                    }
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                }
                .zIndex(1)
            ScrollView {
                Group {
                    if (finished || steps.isEmpty), case .lesson(let k) = session.mode {
                        LessonResultView(kind: k, title: session.title, stars: stars, correct: correct, answered: answered,
                                         xp: xpGained, bestCombo: maxCombo, sealed: sealed,
                                         seconds: Int(Date().timeIntervalSince(start)),
                                         next: nextLesson, dayDone: dayDone,
                                         streakExtended: streakExtended, milestone: milestone,
                                         rankBefore: rankBefore, rankAfter: rankAfter, events: events,
                                         host: host, affinityUp: affinityUp,
                                         close: { router.session = nil },
                                         startNext: { l in
                                             router.session = ActiveSession(mode: .lesson(l.kind), title: l.title, steps: l.steps)
                                         })
                    } else if finished || steps.isEmpty {
                        SessionResultView(session: session, correct: correct, answered: answered, xp: xpGained,
                                          newItems: newItems, sealed: sealed, seconds: Int(Date().timeIntervalSince(start)),
                                          readinessBefore: readinessBefore, bossWon: isBoss ? bossWon : nil) {
                            router.session = nil
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            if case .question(let q) = steps[index], retryIDs.contains(q.id) {
                                Label("错题重做 · 做对才算过关（还剩 \(retryLeft) 题）", systemImage: "arrow.counterclockwise.circle.fill")
                                    .font(.callout.bold()).foregroundStyle(.orange)
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Capsule().fill(Color.orange.opacity(0.14)))
                            }
                            stepView(steps[index]).id(steps[index].id)
                                .environment(\.host, host)
                        }
                        .padding(26)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(GamePanelBackground(radius: 24))
                        .padding(.bottom, 5)
                    }
                }
                .padding(28)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
        }
        .background(GameBackdrop())
        .onAppear {
            readinessBefore = Readiness.report().overall
            streakBefore = store.state.lastStudyDay == UserStore.todayKey ? store.state.streak : -1
            rankBefore = League.myRank()
            bossHP = questionCount
            start = Date(); lastTick = Date()
            SFX.play(.start)
        }
        .overlay(alignment: .bottomTrailing) {
            if let c = cheer, !finished, !store.state.settings.focusMode {
                TownieSays(t: host, expr: c.0, line: c.1, size: 72)
                    .frame(maxWidth: 380, alignment: .trailing)
                    .padding(16)
                    .background(GamePanelBackground(radius: 20).shadow(color: .black.opacity(0.2), radius: 8, y: 3))
                    .padding(24)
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
        .onDisappear { tick(); speech.stop() }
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
            Text(session.title).font(.custom(Theme.jpFont, size: 16).weight(.heavy))
            if isBoss && !finished {
                HStack(spacing: 4) {
                    Text(store.state.settings.focusMode ? "" : "👹")
                    ProgressView(value: Double(bossHP), total: Double(max(1, questionCount))).tint(.red).frame(width: 120)
                    Text("❤️ \(playerHP)").monospacedDigit()
                }
            } else {
                FatProgressBar(value: Double(min(index, steps.count)) / Double(max(1, steps.count)), onFire: combo >= 5)
            }
            if combo >= 3 && !store.state.settings.focusMode {
                Text("\(combo) COMBO\(combo >= 10 ? " 🔥本気" : "")")
                    .font(.headline.monospacedDigit()).foregroundStyle(combo >= 10 ? .orange : Theme.accent)
                    .scaleEffect(comboFlash ? 1.3 : 1).animation(.spring(response: 0.25), value: comboFlash)
            }
            Spacer()
            if store.boostActive {
                Text("⚡️2倍").font(.caption.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(Color.purple))
                    .help("双倍经验进行中")
            }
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

    func next() {
        tick()
        withAnimation(.easeInOut(duration: 0.2)) {
            if index + 1 >= steps.count {
                if !pendingRetry.isEmpty {
                    // 到关末了：把做错的题接到后面再做一轮
                    if !extraSteps.contains(where: { if case .section = $0 { return true } else { return false } }) {
                        extraSteps.append(.section(title: "错题重做", emoji: "🔁", detail: "刚才做错的 \(pendingRetry.count) 题再来一遍，做对才算过关"))
                    }
                    extraSteps += pendingRetry.map { .question($0) }
                    pendingRetry = []
                    index += 1
                } else { finish() }
            } else { index += 1 }
        }
    }

    /// 把做错的题放进重做队列（换个 id、打乱选项）
    func queueRetry(_ q: Question) {
        guard retriesWrong, !isBoss, q.kind != .speak else { return }
        var r = q
        r.id = UUID()
        r.choices.shuffle()
        retryIDs.insert(r.id)
        pendingRetry.append(r)
    }

    func tick() {
        let now = Date()
        let s = Int(now.timeIntervalSince(lastTick))
        lastTick = now
        // 超过 3 分钟没操作视为离开，不计时
        if s > 0 && s < 180 { store.addTime(s) }
    }

    func learned(_ c: StudyCard) {
        SFX.play(.flip)
        let key: String
        switch c {
        case .vocab(let v): key = v.key
        case .kanji(let k): key = k.key
        case .grammar(let g): key = g.key
        }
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
        let mult = combo >= 10 ? 1.5 : 1.0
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

        if let key = q.itemKey {
            results.append((key, v.ok))
            if session.mode != .placement {
                var card = store.state.cards[key] ?? SRSCard()
                let wasNew = store.state.cards[key] == nil
                var rating = v.rating
                if v.ok, let s = v.score, s >= 95, card.reps > 2 { rating = .easy }
                if v.ok, let s = v.score, s < 80 { rating = .hard }
                card = FSRS.review(card, rating: rating)
                store.update { $0.cards[key] = card }
                if wasNew { newItems += 1; var d = store.today; d.newItems += 1; store.today = d }
                else { var d = store.today; d.reviews += 1; store.today = d }
                if v.ok {
                    if store.hitYokai(key) { sealed.append(store.state.yokai[key]?.name ?? key); SFX.play(.seal) }
                } else {
                    store.spawnYokai(for: key, wrongAnswer: ans)
                }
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
        var voice: Line?      // 录好的原句（显示时会加上连击数）
        if ok {
            wrongStreak = 0
            switch combo {
            case 3, 5, 8: if let l = h.combo.randomElement() { line = (.excited, Line("\(combo)連続！" + l.ja, "连对 \(combo) 题！" + l.zh)); voice = l }
            case 10: if let l = h.combo.randomElement() { line = (.excited, Line("10連続！" + l.ja, "连对 10 题！进入认真模式，XP×1.5")); voice = l }
            case 15, 20, 30: if let l = h.combo.randomElement() { line = (.excited, Line("\(combo)連続！" + l.ja, "连对 \(combo) 题！" + l.zh)); voice = l }
            default: break
            }
        } else {
            wrongStreak += 1
            if wrongStreak == 3, let l = h.wrong.randomElement() { line = (.sad, l); voice = l }
        }
        guard let l = line else { return }
        // 题目反馈本身也会说话，连击鼓励晚一点再出声，免得两句叠在一起
        if let v = voice { DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { TownieVoice.shared.say(h, v) } }
        cheerID += 1
        let my = cheerID
        withAnimation(.spring(response: 0.35)) { cheer = l }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            if cheerID == my { withAnimation(.easeOut(duration: 0.3)) { cheer = nil } }
        }
    }

    func readingDone(_ p: ReadingPassage, _ ok: Int, _ total: Int, _ cpm: Double) {
        answered += total; correct += ok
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
        finished = true
        // 标记听力完成
        for s in steps {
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
            if dayDone { xpGained += store.boostActive ? 100 : 50 }   // 全部通关奖励已在 rebuildNow 里发放
            // 连胜：本次学习让连胜 +1
            streakExtended = streakBefore != store.state.streak && store.state.lastStudyDay == UserStore.todayKey
            if streakExtended { milestone = StreakInfo.reward(streak: store.state.streak) }
            Quests.claim(into: &events)
            Achievements.check(into: &events)
            rankAfter = League.myRank()
            affinityUp = store.addAffinity(host.id, xpGained)
            SFX.play(dayDone ? .victory : .levelup)
        case .daily:
            var d = store.today; d.completedSession = true; d.readinessAfter = Readiness.report().overall; store.today = d
            store.gainXP(50)
            SFX.play(.victory)
        case .boss(let w):
            if bossWon { store.update { if !$0.bossCleared.contains(w) { $0.bossCleared.append(w) } }; xpGained += store.gainXP(200); SFX.fanfare() }
        default: break
        }
        if case .lesson = session.mode {} else {
            // 其他练习也算每日任务和成就（不单独弹窗，首页会显示）
            _ = store.addAffinity(host.id, xpGained)
            var ev = MotivationEvents()
            Quests.claim(into: &ev)
            Achievements.check(into: &ev)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch card {
            case .vocab(let v): vocab(v)
            case .kanji(let k): kanji(k)
            case .grammar(let g): grammar(g)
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
                HStack { Pill(text: "新词 · \(v.pos)"); LevelPill(level: v.jlpt); Spacer(); Pill(text: "第 \(v.week) 周", color: .secondary) }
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

    func kanji(_ k: KanjiItem) -> some View {
        CardBox(padding: 24) {
            HStack(alignment: .top, spacing: 30) {
                VStack {
                    Text(k.char).font(.custom(Theme.jpFont, size: 120))
                    HStack { Pill(text: "汉字卡牌", color: .orange); LevelPill(level: k.jlpt) }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(k.meaning).font(.title2.bold())
                    LabeledContent("音读", value: k.on.isEmpty ? "—（国字）" : k.on)
                    LabeledContent("训读", value: k.kun.isEmpty ? "—" : k.kun)
                    if !k.parts.isEmpty { LabeledContent("部件", value: k.parts) }
                    if !k.story.isEmpty { Text("💡 " + k.story).font(.callout).foregroundStyle(.secondary) }
                    Divider()
                    ForEach(k.words, id: \.word) { w in
                        HStack {
                            JPText(text: w.word, size: 18)
                            Text(w.reading).foregroundStyle(.secondary)
                            Text(w.meaning)
                            SpeakButton(text: w.word)
                        }
                    }
                }
            }
        }
    }

    func grammar(_ g: GrammarItem) -> some View {
        CardBox(padding: 24) {
            VStack(alignment: .leading, spacing: 12) {
                HStack { Pill(text: "新语法 · \(g.group)", color: Theme.indigo); LevelPill(level: g.jlpt); Spacer(); Pill(text: "第 \(g.week) 周", color: .secondary) }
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
            HStack {
                Text("📜 今日の物語").font(.title2.bold())
                Text("第 \(episode.day) 話「\(episode.title)」").foregroundStyle(.secondary)
                Spacer()
                Toggle("显示中文", isOn: $showZh).toggleStyle(.switch)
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
                                Button { TownieVoice.shared.say(t, Line(s.text, s.zh)) } label: { Image(systemName: "speaker.wave.2.fill") }
                                    .buttonStyle(.gameLink).help("\(t.name)的语音")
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
    let close: () -> Void
    @EnvironmentObject var store: UserStore

    var body: some View {
        let rep = Readiness.report()
        VStack(spacing: 22) {
            if let won = bossWon {
                Text(won ? "🏆 Boss 討伐成功！" : "💀 Boss に敗北…").font(.largeTitle.weight(.heavy))
                Text(won ? "下一区域已解锁，额外获得 200 XP" : "正确率需要 ≥ 70%，复习一下再来挑战吧").foregroundStyle(.secondary)
            } else if session.mode == .placement {
                Text("🧭 诊断完成").font(.largeTitle.weight(.heavy))
                Text(String(format: "答对 %d/%d。已掌握的内容已直接加入复习队列。", correct, answered)).foregroundStyle(.secondary)
            } else {
                Text("🎉 お疲れさま！").font(.largeTitle.weight(.heavy))
            }
            HStack(spacing: 16) {
                stat("正确率", answered == 0 ? "—" : "\(correct * 100 / max(1, answered))%")
                stat("用时", "\(seconds / 60) 分")
                stat("新学", "\(newItems)")
                stat("经验", "+\(xp)")
                stat("连续打卡", "🔥\(store.state.streak)")
            }
            if !sealed.isEmpty {
                CardBox { Text("🧿 封印了妖怪：" + sealed.joined(separator: "、")).font(.headline) }
            }
            CardBox(padding: 20) {
                HStack(spacing: 24) {
                    ZStack {
                        RingView(value: rep.overall, lineWidth: 14)
                        VStack {
                            Text(String(format: "%.1f%%", rep.overall * 100)).font(.title2.bold().monospacedDigit())
                            Text("N2 就绪度").font(.caption).foregroundStyle(.secondary)
                        }
                    }.frame(width: 130, height: 130)
                    VStack(alignment: .leading, spacing: 8) {
                        let delta = (rep.overall - readinessBefore) * 100
                        Text(rep.distanceText).font(.title3.bold())
                        Text(String(format: "本次 %@%.2f%%", delta >= 0 ? "+" : "", delta)).foregroundStyle(delta >= 0 ? .green : .orange)
                        if rep.estimatedDays > 0 {
                            Text("按每天 \(Planner.minutesText(store.state.settings.dailyMinutes))，预计还需约 \(rep.estimatedDays) 天（\(rep.estimatedDays / 7) 周）")
                                .foregroundStyle(.secondary)
                        }
                        Text("还剩：词汇 \(rep.remainingVocab) · 汉字 \(rep.remainingKanji) · 语法 \(rep.remainingGrammar)")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
            Button { close() } label: { Text("回到小镇 ⏎").frame(width: 160) }
                .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
    }

    func stat(_ t: String, _ v: String) -> some View {
        VStack {
            Text(v).font(.title2.bold().monospacedDigit())
            Text(t).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity).padding(12)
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
                    Text("🔥").font(.system(size: 18)).offset(x: w - 14, y: -1)
                        .transition(.scale)
                }
            }
        }
        .frame(height: 16)
        .animation(.easeInOut(duration: 0.3), value: onFire)
    }
}
