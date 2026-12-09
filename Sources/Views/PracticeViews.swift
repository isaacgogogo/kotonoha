import SwiftUI
import Charts

// MARK: - NPC 对话

struct ChatView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var ai: ClaudeService
    @EnvironmentObject var speech: SpeechService
    @State private var areaWeek = 1
    @State private var history: [ChatMessage] = []
    @State private var input = ""
    @State private var busy = false
    @State private var achieved = false
    @State private var err = ""
    @State private var confirmRestart = false
    @State private var loaded = false

    var area: TownArea? { ContentLibrary.shared.area(week: areaWeek) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AdaptiveRow {
                PageTitle(.chat, "场景对话")
                Spacer()
                Picker("场景", selection: $areaWeek) {
                    ForEach(ContentLibrary.shared.areas) { a in Text("\(a.emoji) \(a.nameJa)").tag(a.week) }
                }.adaptiveWidth(220)
                Button("重新开始") {
                    if history.isEmpty { restart() } else { confirmRestart = true }
                }
                .disabled(busy)
            }
            if let a = area {
                CardBox {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("👤 \(a.npc)").font(.headline)
                        Text("任务：\(a.chatScenario)").font(.callout)
                        if achieved { Text("🎉 任务完成！+50 XP").foregroundStyle(.green).bold() }
                    }
                }
            }
            if !ai.available {
                Text("场景对话需要 AI。请在设置中填写 API Key。").foregroundStyle(.orange)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(history.enumerated()), id: \.element.id) { i, m in
                            HStack(alignment: .top) {
                                if m.role == "user" { Spacer(minLength: 80) }
                                VStack(alignment: m.role == "user" ? .trailing : .leading, spacing: 4) {
                                    HStack(alignment: .center, spacing: 8) {
                                        Text(m.text).font(.custom(Theme.jpFont, size: 17)).textSelection(.enabled)
                                        if m.role == "assistant" { SpeakButton(text: m.text, speaker: "F") }
                                    }
                                    .padding(10)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(m.role == "user" ? Theme.indigo.opacity(0.15) : Color.secondary.opacity(0.1)))
                                    if !m.zh.isEmpty { Text(m.zh).font(.caption).foregroundStyle(.secondary) }
                                    if !m.fix.isEmpty { Text("✏️ " + m.fix).font(.caption).foregroundStyle(.orange).textSelection(.enabled) }
                                }
                                if m.role != "user" { Spacer(minLength: 80) }
                            }.id(i)
                        }
                        if busy { ProgressView().controlSize(.small) }
                    }.padding(4)
                }
                .onChange(of: history.count) { _, n in
                    guard n > 0 else { return }
                    withAnimation { proxy.scrollTo(n - 1, anchor: .bottom) }
                }
            }
            if !err.isEmpty { Text(err).foregroundStyle(.red).font(.caption) }
            HStack {
                TextField("用日语回复…（⏎ 发送）", text: $input).textFieldStyle(GameTextFieldStyle()).font(.custom(Theme.jpFont, size: 17))
                    .onSubmit { send() }.disabled(!ai.available || busy)
                Button("发送") { send() }.buttonStyle(.game).disabled(input.isEmpty || busy)
            }
        }
        .pagePadding()
        .onAppear {
            if !loaded {
                loaded = true
                areaWeek = min(Planner.currentWeek, ContentLibrary.shared.areas.count)
            }
            loadScene(areaWeek)
        }
        .onChange(of: areaWeek) { _, w in loadScene(w) }
        .confirmationDialog("确定要清空当前场景的对话记录并重新开始吗？", isPresented: $confirmRestart) {
            Button("清空并重新开始", role: .destructive) { restart() }
        }
    }

    func loadScene(_ week: Int) {
        err = ""
        if let saved = store.state.chatLogs[String(week)], !saved.messages.isEmpty {
            history = saved.messages
            achieved = saved.achieved
            return
        }
        history = []
        achieved = false
        startOpening(for: week)
    }

    func persist(week: Int, messages: [ChatMessage], achieved: Bool) {
        store.update {
            $0.chatLogs[String(week)] = ChatSession(messages: messages, achieved: achieved, updatedAt: Date())
        }
    }

    func restart() {
        let week = areaWeek
        history = []
        achieved = false
        err = ""
        persist(week: week, messages: [], achieved: false)
        startOpening(for: week)
    }

    func startOpening(for week: Int) {
        guard ai.available, let a = ContentLibrary.shared.area(week: week) else { return }
        busy = true
        Task {
            do {
                let t = try await ai.chat(area: a, history: [])
                let msgs = [ChatMessage(role: "assistant", text: t.reply, zh: t.replyZh)]
                persist(week: week, messages: msgs, achieved: false)
                if areaWeek == week { history = msgs }
            } catch {
                if areaWeek == week { err = error.localizedDescription }
            }
            busy = false
        }
    }

    func send() {
        let text = input.trimmingCharacters(in: .whitespaces)
        let week = areaWeek
        guard !text.isEmpty, let a = ContentLibrary.shared.area(week: week) else { return }
        input = ""
        err = ""
        var current = history
        current.append(ChatMessage(role: "user", text: text))
        history = current
        persist(week: week, messages: current, achieved: achieved)
        busy = true
        Task {
            do {
                let t = try await ai.chat(area: a, history: current.map { ($0.role, $0.text) })
                if !t.correction.isEmpty, let i = current.lastIndex(where: { $0.role == "user" }) {
                    current[i].fix = t.correction
                }
                current.append(ChatMessage(role: "assistant", text: t.reply, zh: t.replyZh))
                var nowAchieved = achieved
                store.record(skill: .translation, ok: t.correction.isEmpty)
                store.gainXP(6)
                store.markStudied()
                if t.goalAchieved && !nowAchieved {
                    nowAchieved = true
                    store.gainXP(50)
                    SFX.fanfare()
                    store.update { if !$0.chatsDone.contains(a.week) { $0.chatsDone.append(a.week) } }
                }
                persist(week: week, messages: current, achieved: nowAchieved)
                if areaWeek == week {
                    history = current
                    achieved = nowAchieved
                }
            } catch {
                if areaWeek == week { err = error.localizedDescription }
            }
            busy = false
        }
    }
}

// MARK: - 模考中心

struct MockExamView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @Environment(\.isCompact) private var compact
    @State private var running: MockRunner.Exam?
    @AppStorage("mockLevel") private var level = 2

    static let about: [Int: String] = [
        5: "N5：能读懂用平假名、片假名和基础汉字写的日常短句，能听懂教室和身边场景里慢速的简短对话。",
        4: "N4：能读懂身边日常话题的文章，能基本听懂语速稍慢的日常会话。",
        3: "N3：能读懂日常话题的具体内容和报纸标题的大意，能听懂接近自然语速的日常会话。",
        2: "N2：能读懂报纸、杂志的评论和解说，能听懂自然语速的会话和新闻，把握要点和人物关系。",
        1: "N1：能读懂逻辑复杂、抽象度高的文章，能在各种场合听懂自然语速的会话、新闻和讲座。",
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PageTitle(.mock, "模考中心")
                Picker("等级", selection: $level) {
                    ForEach([5, 4, 3, 2, 1], id: \.self) { Text("N\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 420)
                Text(Self.about[level] ?? "").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Text(level >= 4
                     ? "结构：言語知識（文字・語彙・文法）・読解 合计 120 分 + 聴解 60 分，总分 180。合格：总分 ≥ \(MockRecord(date: .now, language: 0, reading: 0, listening: 0, level: level).passLine)，言語知識・読解 ≥ 38，聴解 ≥ 19。"
                     : "结构：言語知識（文字・語彙・文法）+ 読解 + 聴解，各 60 分，总分 180。合格：总分 ≥ \(MockRecord(date: .now, language: 0, reading: 0, listening: 0, level: level).passLine)，且每科 ≥ 19。")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack { buttons }
                    VStack(alignment: .leading) { buttons }
                }
                if level == 2 || level == 3 { papers }
                if !store.state.settings.voiceOn {
                    Text("🔇 当前已关闭语音，模考将跳过聴解部分，总分按另两科折算。").font(.callout).foregroundStyle(.orange)
                } else if !SpeechService.shared.hasVoiceSource {
                    Text("⚠️ 现在没有可用的语音，聴解部分会跳过，总分按另两科折算。").font(.callout).foregroundStyle(.orange)
                }
                history
            }
            .pagePadding()
        }
        .sessionCover(item: $running) { e in
            MockRunner(exam: e) { rec in
                if let rec {
                    store.update {
                        $0.mocks.append(rec)
                        if let p = rec.paper { let k = MockRecord.paperKey(p, level: rec.jlpt); $0.paperResults[k] = max($0.paperResults[k] ?? 0, rec.total) }
                    }
                }
                running = nil
            }.sheetMinFrame(minWidth: 860, minHeight: 680)
        }
    }

    @ViewBuilder var buttons: some View {
        let lv = level
        Button { router.load("正在组 N\(lv) 试卷…", build: { MockRunner.build(level: lv, full: false) }) { running = $0 } } label: { Label("N\(lv) 迷你模考（约 25 分钟）", systemImage: "timer") }
            .buttonStyle(.gameSecondary).controlSize(.large)
        Button { router.load("正在组 N\(lv) 试卷…", build: { MockRunner.build(level: lv, full: true) }) { running = $0 } } label: { Label("N\(lv) 完整模考（约 70 分钟）", systemImage: "graduationcap.fill") }
            .buttonStyle(.game).tint(Theme.indigo).controlSize(.large)
    }

    /// N2、N3 还有按官方题型编排的固定整卷
    var papers: some View {
        let lv = level
        return VStack(alignment: .leading, spacing: 8) {
            Text("📝 N\(lv) 整套仿真试卷").font(.title3.bold())
            Text("按官方题型编排的原创整卷，每回题目固定、互不重复").font(.callout).foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: compact ? 3 : 5), spacing: 10) {
                ForEach(1...(lv == 3 ? N3Mock.count : MockPaper.count), id: \.self) { n in
                    let best = store.state.paperResults[MockRecord.paperKey(n, level: lv)]
                    Button {
                        router.load("正在生成 N\(lv) 第\(n)回试卷…", build: { lv == 3 ? N3Mock.build(n) : MockPaper.build(n) }) { running = $0 }
                    } label: {
                        VStack(spacing: 4) {
                            Text("第\(n)回").font(.headline)
                            if let best {
                                Text("最佳 \(best)").font(.caption).monospacedDigit()
                                    .foregroundStyle(best >= (lv == 3 ? 95 : 90) ? .green : .orange)
                            } else {
                                Text("未作答").font(.caption).foregroundStyle(.secondary)
                            }
                        }.frame(maxWidth: .infinity).padding(.vertical, 8)
                    }.buttonStyle(.gameSecondary)
                }
            }
            Text("※ JLPT 历年真题有版权，不能收录；这里的整卷都是原创题，题型和题量比例参照真题。")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder var history: some View {
        let ms = store.state.mocks.filter { $0.jlpt == level }
        if !ms.isEmpty {
            Text("N\(level) 成绩记录").font(.title3.bold())
            Chart(ms) { m in
                BarMark(x: .value("日期", m.date, unit: .day), y: .value("分", m.language)).foregroundStyle(by: .value("科目", "言語知識"))
                BarMark(x: .value("日期", m.date, unit: .day), y: .value("分", m.reading)).foregroundStyle(by: .value("科目", "読解"))
                BarMark(x: .value("日期", m.date, unit: .day), y: .value("分", m.listening)).foregroundStyle(by: .value("科目", "聴解"))
                RuleMark(y: .value("合格", m.passLine)).foregroundStyle(.red).lineStyle(StrokeStyle(dash: [4]))
            }.frame(height: 200)
            VStack(spacing: 0) {
                ForEach(ms.reversed()) { m in
                    HStack {
                        Text(m.date.formatted(date: .abbreviated, time: .shortened)).font(.callout)
                        if let p = m.paper { Pill(text: "第\(p)回", color: Theme.indigo) }
                        Spacer()
                        if !compact {
                            Text("言語 \(m.language) · 読解 \(m.reading) · 聴解 \(m.skipped ? "跳过" : String(m.listening))").monospacedDigit().font(.callout)
                        }
                        Text("\(m.total)/180").bold().monospacedDigit()
                        Pill(text: m.passed ? "合格" : "不合格", color: m.passed ? .green : .red)
                    }
                    .padding(.vertical, 8)
                    Divider()
                }
            }
            .padding(.horizontal, 14)
            .background(GamePanelBackground(radius: 16))
        }
    }
}

struct MockRunner: View {
    struct Item { let section: Int; let step: SessionStep }  // 0 言語 1 読解 2 聴解
    struct Exam: Identifiable { let id = UUID(); let items: [Item]; let counts: [Int]; var title = "模考"; var paper: Int? = nil; var level = 2 }

    let exam: Exam
    let done: (MockRecord?) -> Void
    @State private var i = 0
    @State private var right = [0, 0, 0]
    @State private var start = Date()
    @State private var elapsedSeconds: Int? = nil
    @State private var finished = false
    /// 每道题的作答记录，交卷后逐题看对错和解析
    @State private var log: [MockAnswer] = []
    @State private var reviewing = false
    @State private var reviewIndex = 0

    /// 按等级随机组卷（N5〜N1）。某一级内容不够时，从相邻等级补
    static func build(level: Int, full: Bool) -> Exam {
        let lib = ContentLibrary.shared
        var items: [Item] = []
        func near<T>(_ all: [T], _ lv: (T) -> Int, _ k: Int) -> [T] {
            var out = all.filter { lv($0) == level }.shuffled()
            for d in [1, -1, 2, -2] where out.count < k {
                out += all.filter { lv($0) == level + d }.shuffled().prefix(k - out.count)
            }
            return Array(out.prefix(k))
        }
        let nV = full ? 14 : 7, nG = full ? 14 : 7, nK = full ? 6 : 3
        for v in near(lib.vocab, \.jlpt, nV) {
            let q = Bool.random() && JapaneseText.containsKanji(v.word) ? QuestionFactory.readingChoice(v) : QuestionFactory.vocab(v, mastery: 0, listeningOK: false)
            items.append(Item(section: 0, step: .question(q)))
        }
        let ks = lib.kanji(level: level)
        if ks.isEmpty {
            // 这一级没有单独的汉字表：改出汉字词的读音题
            for v in near(lib.vocab.filter { JapaneseText.containsKanji($0.word) }, \.jlpt, nV + nK).suffix(nK) {
                items.append(Item(section: 0, step: .question(QuestionFactory.readingChoice(v))))
            }
        } else {
            for k in ks.shuffled().prefix(nK) { items.append(Item(section: 0, step: .question(QuestionFactory.kanji(k, mastery: 3)))) }
        }
        for g in near(lib.grammar, \.jlpt, nG) {
            var q = QuestionFactory.grammar(g, mastery: 0)
            for _ in 0..<6 where q.kind != .choice && q.kind != .reorder { q = QuestionFactory.grammar(g, mastery: 1) }
            items.append(Item(section: 0, step: .question(q)))
        }
        for p in near(lib.readings, \.jlpt, full ? 4 : 2) { items.append(Item(section: 1, step: .reading(p))) }
        if SpeechService.shared.naturalAvailable {
            for l in near(lib.listening, \.jlpt, full ? 8 : 4) { items.append(Item(section: 2, step: .question(QuestionFactory.listening(l)))) }
        }
        var counts = [0, 0, 0]
        for it in items {
            if case .reading(let p) = it.step { counts[1] += p.questions.count } else { counts[it.section] += 1 }
        }
        return Exam(items: items, counts: counts, title: "N\(level) \(full ? "完整" : "迷你")模考", level: level)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("🎓 \(exam.title)").font(.headline)
                Text(finished ? (reviewing ? "答题复盘" : "考试结束") : ["言語知識", "読解", "聴解"][exam.items[safe: i]?.section ?? 2]).foregroundStyle(.secondary)
                ProgressView(value: Double(finished ? exam.items.count : i), total: Double(max(1, exam.items.count)))
                if let frozen = elapsedSeconds {
                    Text(String(format: "%02d:%02d", frozen / 60, frozen % 60)).monospacedDigit().foregroundStyle(.secondary)
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        let s = Int(Date().timeIntervalSince(start))
                        Text(String(format: "%02d:%02d", s / 60, s % 60)).monospacedDigit()
                    }
                }
                if finished {
                    if reviewing {
                        Button("返回成绩") { reviewing = false }
                    }
                    Button("关闭") { done(nil) }
                } else {
                    Button("放弃") { done(nil) }
                }
            }.padding(14)
            Divider()
            ScrollView {
                Group {
                    if finished { if reviewing { review } else { result } } else if let it = exam.items[safe: i] {
                        switch it.step {
                        case .question(let q):
                            QuestionView(q: q, examMode: true) { v, input in
                                if v.ok { right[it.section] += 1 }
                                log.append(MockAnswer(question: q, section: it.section, mine: input, verdict: v))
                                advance()
                            }.id(q.id)
                        case .reading(let p):
                            ReadingStepView(passage: p, examMode: true, onExamAnswer: { rq, pick in
                                log.append(MockAnswer(reading: rq, passage: p, pick: pick))
                            }) { ok, _, _ in right[1] += ok; advance() }.id(p.id)
                        default: EmptyView()
                        }
                    }
                }.padding(28).frame(maxWidth: 820).frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
        }
    }

    func advance() {
        if i + 1 >= exam.items.count {
            elapsedSeconds = Int(Date().timeIntervalSince(start))
            finished = true
        } else {
            i += 1
        }
    }

    func score(_ s: Int) -> Int { exam.counts[s] == 0 ? 0 : Int((Double(right[s]) / Double(exam.counts[s]) * 60).rounded()) }

    var record: MockRecord { MockRecord(date: Date(), language: score(0), reading: score(1), listening: score(2), listeningSkipped: SpeechService.shared.naturalAvailable ? nil : true, paper: exam.paper, level: exam.level == 2 ? nil : exam.level) }

    var result: some View {
        let r = record
        return VStack(spacing: 18) {
            Text(r.passed ? "🎊 合格ライン到達！" : "もう少し！").font(.largeTitle.weight(.heavy))
            HStack(spacing: Device.isPhone ? 12 : 30) {
                ForEach(0..<3, id: \.self) { s in
                    VStack {
                        Text("\(score(s))").font(.system(size: 40, weight: .bold).monospacedDigit())
                        Text(["言語知識", "読解", "聴解"][s] + " /60").foregroundStyle(.secondary)
                        Text("\(right[s])/\(exam.counts[s]) 题").font(.caption)
                    }
                }
                VStack {
                    Text("\(r.total)").font(.system(size: 48, weight: .heavy).monospacedDigit()).foregroundStyle(r.passed ? .green : .orange)
                    Text("总分 /180").foregroundStyle(.secondary)
                }
            }
            Text(r.combinedLanguage ? "合格基准（N\(exam.level)）：总分 \(r.passLine) 分以上，言語知識・読解合计不低于 38 分，聴解不低于 19 分。" : "合格基准（N\(exam.level)）：总分 \(r.passLine) 分以上，且各科不低于 19 分。").foregroundStyle(.secondary)
            HStack(spacing: 14) {
                Button { reviewIndex = log.firstIndex { !$0.ok } ?? 0; reviewing = true } label: {
                    Label("逐题看对错和解析", systemImage: "list.bullet.clipboard")
                }.disabled(log.isEmpty)
                Button("保存成绩") { done(r) }.buttonStyle(.game).keyboardShortcut(.defaultAction)
            }
        }
    }

    // MARK: 交卷后逐题复盘（一次看一题，不用滚动）

    var review: some View {
        let a = log[safe: reviewIndex]
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("📋 答题复盘").font(.title2.bold())
                Text("答对 \(log.filter(\.ok).count) / \(log.count)").foregroundStyle(.secondary)
                Spacer()
                Button("返回成绩") { reviewing = false }
                Button("保存成绩") { done(record) }.buttonStyle(.game)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 30, maximum: 30), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(log.indices, id: \.self) { n in
                    let e = log[n]
                    Button { reviewIndex = n } label: {
                        Text("\(n + 1)").font(.caption.bold().monospacedDigit())
                            .frame(width: 30, height: 30)
                            .background(Circle().fill((e.ok ? Color.green : Color.red).opacity(n == reviewIndex ? 0.85 : 0.2)))
                            .foregroundStyle(n == reviewIndex ? .white : (e.ok ? .green : .red))
                            .contentShape(Circle())
                    }.buttonStyle(.gamePlain).help(["言語知識", "読解", "聴解"][e.section])
                }
            }
            if let a {
                CardBox {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Pill(text: ["言語知識", "読解", "聴解"][a.section], color: Theme.matcha)
                            Text(a.title).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                            Spacer()
                            Label(a.ok ? "答对" : "答错", systemImage: a.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.headline).foregroundStyle(a.ok ? .green : .red)
                        }
                        if !a.prompt.isEmpty { JPText(text: a.prompt, size: 19) }
                        if !a.choices.isEmpty {
                            ForEach(a.choices.indices, id: \.self) { c in
                                let isAns = a.choices[c] == a.answer
                                let mine = a.choices[c] == a.mine
                                HStack {
                                    Text("\(c + 1)").font(.caption.bold())
                                    Text(a.choices[c]).font(.custom(Theme.jpFont, size: 16))
                                    Spacer()
                                    if mine { Text("你的选择").font(.caption).foregroundStyle(.secondary) }
                                    if isAns { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                                    else if mine { Image(systemName: "xmark.circle.fill").foregroundStyle(.red) }
                                }
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 10).fill(isAns ? Color.green.opacity(0.15) : mine ? Color.red.opacity(0.13) : Color.primary.opacity(0.04)))
                            }
                            if a.mine.isEmpty { Text("你没有作答").font(.callout).foregroundStyle(.red) }
                        } else {
                            Text("你的答案：\(a.mine.isEmpty ? "（未作答）" : a.mine)").font(.custom(Theme.jpFont, size: 16)).foregroundStyle(a.ok ? .green : .red)
                            if !a.answer.isEmpty { Text("正确答案：\(a.answer)").font(.custom(Theme.jpFont, size: 16)).foregroundStyle(.green) }
                        }
                        if !a.evidence.isEmpty {
                            Text("原文依据：\(a.evidence)").font(.custom(Theme.jpFont, size: 15)).padding(8)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.gold.opacity(0.12)))
                        }
                        if !a.explanation.isEmpty {
                            Text("解析：\(a.explanation)").font(.callout).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            HStack {
                Button("◀ 上一题") { reviewIndex -= 1 }.disabled(reviewIndex == 0).keyboardShortcut(.leftArrow, modifiers: [])
                Spacer()
                Button("下一道错题") { if let n = log.indices.first(where: { $0 > reviewIndex && !log[$0].ok }) { reviewIndex = n } }
                    .disabled(!log.indices.contains { $0 > reviewIndex && !log[$0].ok })
                Spacer()
                Button("下一题 ▶") { reviewIndex += 1 }.disabled(reviewIndex + 1 >= log.count).keyboardShortcut(.rightArrow, modifiers: [])
            }
        }
    }
}

/// 模考里一道题的作答记录
struct MockAnswer {
    var section: Int
    var title: String
    var prompt: String
    var choices: [String] = []
    var mine: String
    var answer: String
    var ok: Bool
    var explanation: String
    var evidence = ""

    init(question q: Question, section: Int, mine: String, verdict v: Verdict) {
        self.section = section
        title = q.title
        prompt = q.kind == .match ? q.pairs.map { "\($0.left) ＝ \($0.right)" }.joined(separator: "\n") : q.prompt
        choices = q.kind == .choice || q.kind == .listen ? q.choices : []
        self.mine = q.kind == .match ? v.feedback : mine
        answer = q.kind == .match ? "" : (q.answers.first ?? q.reference)
        ok = v.ok
        explanation = [q.explanation, v.ok || q.kind == .match ? "" : v.feedback].filter { !$0.isEmpty && $0 != mine }.joined(separator: "\n")
    }

    init(reading rq: ReadingQuestion, passage p: ReadingPassage, pick: Int?) {
        section = 1
        title = "読解：\(p.title)"
        prompt = rq.q
        choices = rq.choices
        mine = pick.flatMap { rq.choices[safe: $0] } ?? ""
        answer = rq.choices[safe: rq.answer] ?? ""
        ok = pick == rq.answer
        explanation = rq.explain
        if let e = rq.evidence { evidence = p.sentences[safe: e] ?? "" }
    }
}

// MARK: - 统计

struct StatsView: View {
    @EnvironmentObject var store: UserStore

    struct DayPoint: Identifiable { let date: Date; let minutes: Double; let acc: Double; let readiness: Double?; var id: Date { date } }

    var points: [DayPoint] {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        return store.state.days.compactMap { k, v in
            guard let d = f.date(from: k) else { return nil }
            return DayPoint(date: d, minutes: Double(v.seconds) / 60, acc: v.total == 0 ? 0 : Double(v.correct) / Double(v.total), readiness: v.readinessAfter)
        }.sorted { $0.date < $1.date }.suffix(60).map { $0 }
    }

    /// 图表横轴：至少显示最近 14 天
    var dayDomain: ClosedRange<Date> {
        let cal = Calendar.current
        let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!
        let first = points.first?.date ?? end
        let start = min(first, cal.date(byAdding: .day, value: -14, to: end)!)
        return start...end
    }

    var body: some View {
        let rep = Readiness.report()
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageTitle(.stats, "学习统计")
                HStack(spacing: 12) {
                    tile("累计学习", "\(store.state.days.values.map(\.seconds).reduce(0, +) / 60) 分")
                    tile("学习天数", "\(store.state.days.values.filter { $0.seconds > 0 }.count) 天")
                    tile("最长连续", "\(store.state.bestStreak) 天")
                    tile("最高连击", "\(store.state.bestCombo)")
                    tile("已学知识点", "\(store.state.cards.count)")
                    tile("已掌握", "\(store.state.cards.values.filter(\.isMastered).count)")
                    tile("稳定掌握", "\(store.state.cards.values.filter(\.isStable).count)")
                }
                LoadDetailSection()
                CardBox {
                    VStack(alignment: .leading) {
                        Text(rep.lifeText).font(.headline)
                        Text("生活力由下面各项能力加权得出，决定你在 8 个生活场景里能做到什么。").font(.caption).foregroundStyle(.secondary)
                        VStack(spacing: 10) {
                            ForEach(rep.parts) { p in
                                HStack(spacing: 10) {
                                    Text(p.skill.label).font(.callout).frame(width: 64, alignment: .leading)
                                    GeometryReader { g in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(Color.secondary.opacity(0.12))
                                            Capsule().fill(Theme.skillColor(p.skill)).frame(width: max(4, g.size.width * p.value))
                                        }
                                    }
                                    .frame(height: 10)
                                    Text("\(Int(p.value * 100))%").font(.callout.monospacedDigit()).frame(width: 40, alignment: .trailing)
                                    Text(p.note).font(.caption).foregroundStyle(.secondary).frame(width: 170, alignment: .leading)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                        if rep.estimatedDays > 0 {
                            Text("按每天 \(Planner.minutesText(store.state.settings.dailyMinutes))、每天约 \(Int(rep.pacePerDay)) 个新知识点的节奏，约 \(rep.estimatedDays) 天学完全部生活场景。")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                }
                HStack(spacing: 16) {
                    CardBox {
                        VStack(alignment: .leading) {
                            Text("每日学习时长（分钟）").font(.headline)
                            Chart(points) { p in
                                BarMark(x: .value("日", p.date, unit: .day), y: .value("分钟", p.minutes)).foregroundStyle(Theme.accent)
                            }
                            .chartYScale(domain: 0...max(70, points.map(\.minutes).max() ?? 60))
                            .chartXScale(domain: dayDomain)
                            .chartXAxis { AxisMarks(values: .stride(by: .day, count: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.defaultDigits).day()) } }
                            .frame(height: 180)
                        }
                    }
                    CardBox {
                        VStack(alignment: .leading) {
                            Text("生活力变化").font(.headline)
                            Chart(points.filter { $0.readiness != nil }) { p in
                                LineMark(x: .value("日", p.date, unit: .day), y: .value("%", (p.readiness ?? 0) * 100))
                                    .foregroundStyle(Theme.indigo)
                                PointMark(x: .value("日", p.date, unit: .day), y: .value("%", (p.readiness ?? 0) * 100))
                            }
                            .chartYScale(domain: 0...100)
                            .chartXScale(domain: dayDomain)
                            .chartXAxis { AxisMarks(values: .stride(by: .day, count: 3)) { _ in AxisGridLine(); AxisValueLabel(format: .dateTime.month(.defaultDigits).day()) } }
                            .frame(height: 180)
                        }
                    }
                }
                CardBox {
                    VStack(alignment: .leading) {
                        Text("各题型近期正确率").font(.headline)
                        Chart(Skill.allCases) { s in
                            let st = store.skill(s)
                            BarMark(x: .value("能力", s.label), y: .value("正确率", st.recentRate * 100))
                                .foregroundStyle(Theme.skillColor(s))
                                .annotation { Text("\(st.total) 题").font(.caption2) }
                        }
                        .chartYScale(domain: 0...100)
                        .frame(height: 180)
                    }
                }
                if !store.state.readingRecords.isEmpty {
                    CardBox {
                        VStack(alignment: .leading) {
                            Text("阅读速度（字/分）").font(.headline)
                            Chart(Array(store.state.readingRecords.enumerated()), id: \.offset) { i, r in
                                LineMark(x: .value("次", i + 1), y: .value("字/分", r.charsPerMinute)).foregroundStyle(Theme.matcha)
                                RuleMark(y: .value("目标", 400)).foregroundStyle(.red.opacity(0.5)).lineStyle(StrokeStyle(dash: [4]))
                            }.frame(height: 160)
                        }
                    }
                }
            }
            .pagePadding()
        }
    }

    func tile(_ t: String, _ v: String) -> some View {
        VStack(spacing: 4) {
            Text(v).font(.title2.bold().monospacedDigit())
            Text(t).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(GameColors.tile))
    }
}

// MARK: - 设置

struct SettingsView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var speech: SpeechService
    @EnvironmentObject var ai: ClaudeService
    @State private var testMsg = ""
    @State private var confirmPlacement = false
    @State private var confirmReset = false
    @ObservedObject private var sync = CloudSync.shared

    var body: some View {
        Form {
            Section("学习节奏") {
                MinutesPicker(minutes: Binding(get: { store.state.settings.dailyMinutes }, set: { v in store.update { $0.settings.dailyMinutes = v } }))
                Picker("振假名", selection: Binding(get: { store.state.settings.furigana }, set: { v in store.update { $0.settings.furigana = v } })) {
                    Text("全部显示").tag(0); Text("仅未掌握的 N2 词").tag(1); Text("不显示").tag(2)
                }
                Toggle("专注模式（隐藏连击与游戏特效）", isOn: Binding(get: { store.state.settings.focusMode }, set: { v in store.update { $0.settings.focusMode = v } }))
                Toggle("音效（筝音）", isOn: Binding(get: { store.state.settings.soundOn }, set: { v in store.update { $0.settings.soundOn = v } }))
                if store.state.settings.soundOn {
                    HStack {
                        Text("音量")
                        Slider(value: Binding(get: { store.state.settings.sfxVolume }, set: { v in store.update { $0.settings.sfxVolume = v } }), in: 0.1...1) { e in if !e { SFX.play(.correct) } }
                        Button("试听") { SFX.play(.victory) }
                    }
                }
            }
            SRSSettingsSection()
            Section("每日提醒") {
                Toggle("开启提醒", isOn: Binding(get: { store.state.settings.remindersOn }, set: { v in store.update { $0.settings.remindersOn = v }; reschedule() }))
                DatePicker("时间", selection: Binding(get: {
                    Calendar.current.date(bySettingHour: store.state.settings.reminderHour, minute: store.state.settings.reminderMinute, second: 0, of: Date()) ?? Date()
                }, set: { d in
                    let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                    store.update { $0.settings.reminderHour = c.hour ?? 20; $0.settings.reminderMinute = c.minute ?? 0 }
                    reschedule()
                }), displayedComponents: .hourAndMinute)
            }
            Section("语音（听力）") {
                SecureField("Azure 语音 Key", text: $store.azureKey)
                TextField("Azure 区域", text: Binding(get: { store.state.settings.azureRegion }, set: { v in store.update { $0.settings.azureRegion = v } }))
                Text("推荐：Azure 神经网络语音（Nanami、Keita 等），发音接近真人。在 Azure 门户创建「语音服务」资源即可获得 Key，免费层每月 50 万字符。").font(.caption).foregroundStyle(.secondary)
                Toggle("使用 Mac 系统自带的高品质语音（未配置 Azure 时）", isOn: Binding(get: { store.state.settings.allowSystemVoice }, set: { v in store.update { $0.settings.allowSystemVoice = v } }))
                TownieVoiceSetting()
                Text("已安装：\(speech.systemVoiceQualityText)").font(.caption).foregroundStyle(.secondary)
                voicePicker("女声", \.voiceFemale, "F")
                voicePicker("男声", \.voiceMale, "M")
                voicePicker("旁白", \.voiceNarrator, "N")
                HStack {
                    Text("语速")
                    Slider(value: Binding(get: { store.state.settings.speechRate }, set: { v in store.update { $0.settings.speechRate = v } }), in: 0.38...0.6, step: 0.02)
                    Text(String(format: "%.0f%%", store.state.settings.speechRate / 0.5 * 100)).monospacedDigit().frame(width: 48)
                }
                Text("最自然的是「神经网络」语音（就是 Siri 用的「声1〜声4」）。下载方法：系统设置 → 辅助功能（アクセシビリティ）→ 朗读内容（読み上げコンテンツ）→ 系统声音旁的「i」→ 日语 → 勾选「声1〜声4」；或在「VoiceOverユーティリティ → スピーチ → 声 → カスタマイズ」里下载。装好后在上面选择即可。男声推荐 Otoya（拡張）或男声的「声」。").font(.caption).foregroundStyle(.secondary)
                HStack {
                    Button("试听") { speech.play([ListeningLine(speaker: "F", text: "いらっしゃいませ。本日はどのようなご用件でしょうか。"), ListeningLine(speaker: "M", text: "あ、すみません。予約の変更をお願いしたいんですが。")], seed: "test") }
                        .disabled(!store.state.settings.voiceOn)
                    Text("听力：\(!store.state.settings.voiceOn ? "已静音" : speech.hasVoiceSource ? "已启用 ✅" : "未启用")").font(.caption)
                    Spacer()
                    Text("缓存 \(speech.cacheSizeText())").font(.caption).foregroundStyle(.secondary)
                    Button("清除缓存") { speech.clearCache() }
                }
                if !speech.lastError.isEmpty { Text(speech.lastError).font(.caption).foregroundStyle(.red) }
            }
            Section("AI 老师") {
                let provider = store.currentAIProvider
                Picker("服务商", selection: Binding(get: { store.currentAIProvider }, set: { p in
                    testMsg = ""
                    store.update {
                        $0.settings.aiProvider = p.rawValue
                        $0.settings.aiModel = p == .claude ? $0.settings.claudeModel : p.defaultModel
                    }
                })) {
                    ForEach(AIProvider.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }
                SecureField("API Key", text: Binding(
                    get: { store.apiKey(for: provider) },
                    set: { store.setAPIKey($0, for: provider) }
                ))
                if !provider.models.isEmpty {
                    let curModel = store.state.settings.aiModel.isEmpty ? (provider == .claude ? store.state.settings.claudeModel : provider.defaultModel) : store.state.settings.aiModel
                    let activeTag = provider.models.contains(where: { $0.id == curModel }) ? curModel : provider.defaultModel
                    Picker("模型", selection: Binding(get: { activeTag }, set: { v in
                        store.update {
                            $0.settings.aiModel = v
                            if provider == .claude { $0.settings.claudeModel = v }
                        }
                    })) {
                        ForEach(provider.models, id: \.id) { m in
                            Text(m.name).tag(m.id)
                        }
                    }
                } else {
                    TextField("Base URL（如 https://api.example.com/v1）", text: Binding(
                        get: { store.state.settings.aiBaseURL },
                        set: { v in store.update { $0.settings.aiBaseURL = v } }
                    ))
                    TextField("模型名称", text: Binding(
                        get: { store.state.settings.aiModel },
                        set: { v in store.update { $0.settings.aiModel = v } }
                    ))
                }
                Text("用于翻译批改、场景对话、错题追问、AI 生成文章和听力。Key 保存在钥匙串中，可在 \(provider.portalHint) 获取。").font(.caption).foregroundStyle(.secondary)
                HStack {
                    Button("测试连接") {
                        testMsg = "测试中…"
                        Task {
                            do { let r = try await ai.send(system: "简短回答。", messages: [["role": "user", "content": "用日语说一句“你好”。"]]); testMsg = "✅ " + r }
                            catch { testMsg = "❌ " + error.localizedDescription }
                        }
                    }.disabled(store.activeAIKey.isEmpty)
                    Text(testMsg).font(.caption).lineLimit(2)
                }
            }
            Section("iCloud 同步") {
                Toggle("在我的所有设备间同步学习进度", isOn: $sync.enabled)
                Text(sync.statusText).font(.caption).foregroundStyle(.secondary)
                Text("同步复习进度、学习记录和设置。AI / Azure 的 API Key 不会同步，需要在每台设备上分别填写。")
                    .font(.caption).foregroundStyle(.secondary)
                if sync.status == .ready {
                    Button("立即同步") { sync.pushNow(); sync.pull() }
                }
            }
            Section("学习起点") {
                StartLevelPicker()
            }
            Section("数据") {
                Text("数据保存在：\(Persistence.dir.path)").font(.caption).textSelection(.enabled)
                HStack {
                    Button("重新做入学诊断") { confirmPlacement = true }
                    Button("重置全部进度", role: .destructive) { confirmReset = true }
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .confirmationDialog("确定要重新做入学诊断吗？确认后将返回首页开始诊断。", isPresented: $confirmPlacement) {
            Button("重新诊断") {
                store.update { $0.placementDone = false }
                LessonPlan.shared.invalidate()
                Router.shared.nav = .home
            }
        }
        .confirmationDialog("将清空所有学习记录，无法恢复。确定吗？", isPresented: $confirmReset) {
            Button("全部重置", role: .destructive) {
                store.resetAll()
                Planner.resetVocabOrder()
                LessonPlan.shared.invalidate()
                Router.shared.nav = .home
            }
        }
    }

    func reschedule() {
        let s = store.state.settings
        Reminders.schedule(hour: s.reminderHour, minute: s.reminderMinute, on: s.remindersOn)
    }

    func voicePicker(_ title: String, _ key: WritableKeyPath<AppSettings, String>, _ speaker: String) -> some View {
        HStack {
            Picker(title, selection: Binding(get: { store.state.settings[keyPath: key] }, set: { v in store.update { $0.settings[keyPath: key] = v } })) {
                Text("自动（最自然的）").tag("")
                ForEach(speech.japaneseVoices, id: \.identifier) { v in
                    Text(SpeechService.label(v)).tag(v.identifier)
                }
            }
            Button { speech.preview(store.state.settings[keyPath: key], speaker: speaker) } label: { Image(systemName: "play.circle") }
                .buttonStyle(.gameLink).help("试听")
        }
    }
}

// MARK: - 菜单栏快速复习

struct QuickReviewView: View {
    @EnvironmentObject var store: UserStore
    @State private var q: Question?
    @State private var count = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("言の葉 · 快速复习").font(.headline)
                Spacer()
                Text("🔥\(store.state.streak)  到期 \(Planner.dueKeys().count)").font(.caption).foregroundStyle(.secondary)
            }
            ProgressView(value: Double(min(store.today.seconds, store.state.settings.dailyMinutes * 60)), total: Double(store.state.settings.dailyMinutes * 60))
                .tint(Theme.matcha)
            if let q {
                QuestionView(q: q) { v, ans in
                    if let key = q.itemKey {
                        if !StudyLoad.apply(q, v, answer: ans) { var d = store.today; d.reviews += 1; store.today = d }
                        if v.ok { store.hitYokai(key) } else { store.spawnYokai(for: key, wrongAnswer: ans) }
                    }
                    store.record(skill: q.skill, ok: v.ok)
                    store.gainXP(v.ok ? q.xp : 2)
                    store.addTime(15)
                    store.markStudied()
                    count += 1
                    nextQ()
                }.id(q.id)
            } else {
                Text("没有到期的复习了 🎉").foregroundStyle(.secondary)
            }
            Text("本次已复习 \(count) 题").font(.caption).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 420)
        .onAppear { if q == nil { nextQ() } }
    }

    func nextQ() {
        let keys = StudyLoad.reviewQueue() + Planner.dueKeys()
        q = keys.first.flatMap { Planner.question(for: $0) }
            ?? store.state.cards.keys.randomElement().flatMap { Planner.question(for: $0) }
    }
}


/// 小镇伙伴语音开关 + 录音进度
struct TownieVoiceSetting: View {
    @ObservedObject var voice = TownieVoice.shared
    @AppStorage("townieVoiceOn") var on = true
    @AppStorage("speakQuestionsOn") var speakOn = true
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("人物说话时播放语音", isOn: $on)
            Toggle("出口语题（用麦克风跟读，Azure 发音评测打分）", isOn: Binding(get: { speakOn }, set: { speakOn = $0; Speaking.on = $0; if $0 { Speaking.snoozedUntil = .distantPast } }))
            if let p = voice.progress {
                ProgressView(value: Double(p.done), total: Double(max(p.total, 1))) {
                    Text("正在准备语音… \(p.done)/\(p.total)").font(.caption)
                }
            }
        }
    }
}
