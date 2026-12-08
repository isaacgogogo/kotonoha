import SwiftUI
import Charts

// MARK: - NPC 对话

struct ChatView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var ai: ClaudeService
    @EnvironmentObject var speech: SpeechService
    @State private var areaWeek = 1
    @State private var history: [(role: String, text: String, zh: String, fix: String)] = []
    @State private var input = ""
    @State private var busy = false
    @State private var achieved = false
    @State private var err = ""

    var area: TownArea? { ContentLibrary.shared.area(week: areaWeek) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AdaptiveRow {
                Text("💬 NPC 对话").font(.largeTitle.weight(.heavy))
                Spacer()
                Picker("场景", selection: $areaWeek) {
                    ForEach(ContentLibrary.shared.areas) { a in Text("\(a.emoji) \(a.nameJa)").tag(a.week) }
                }.adaptiveWidth(220)
                Button("重新开始") { restart() }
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
                Text("NPC 对话需要 AI。请在设置中填写 Claude API Key。").foregroundStyle(.orange)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(history.enumerated()), id: \.offset) { i, m in
                            HStack(alignment: .top) {
                                if m.role == "user" { Spacer(minLength: 80) }
                                VStack(alignment: m.role == "user" ? .trailing : .leading, spacing: 4) {
                                    HStack(alignment: .top) {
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
                .onChange(of: history.count) { _, n in withAnimation { proxy.scrollTo(n - 1, anchor: .bottom) } }
            }
            if !err.isEmpty { Text(err).foregroundStyle(.red).font(.caption) }
            HStack {
                TextField("用日语回复…（⏎ 发送）", text: $input).textFieldStyle(GameTextFieldStyle()).font(.custom(Theme.jpFont, size: 17))
                    .onSubmit { send() }.disabled(!ai.available || busy)
                Button("发送") { send() }.buttonStyle(.game).disabled(input.isEmpty || busy)
            }
        }
        .pagePadding()
        .onAppear { areaWeek = min(Planner.currentWeek, ContentLibrary.shared.areas.count); if history.isEmpty { restart() } }
        .onChange(of: areaWeek) { _, _ in restart() }
    }

    func restart() {
        history = []; achieved = false; err = ""
        guard ai.available, let a = area else { return }
        busy = true
        Task {
            do {
                let t = try await ai.chat(area: a, history: [])
                history.append(("assistant", t.reply, t.replyZh, ""))
            } catch { err = error.localizedDescription }
            busy = false
        }
    }

    func send() {
        let text = input.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, let a = area else { return }
        input = ""
        history.append(("user", text, "", ""))
        busy = true
        Task {
            do {
                let t = try await ai.chat(area: a, history: history.map { ($0.role, $0.text) })
                if !t.correction.isEmpty, let i = history.lastIndex(where: { $0.role == "user" }) { history[i].fix = t.correction }
                history.append(("assistant", t.reply, t.replyZh, ""))
                store.record(skill: .translation, ok: t.correction.isEmpty)
                store.gainXP(6)
                store.markStudied()
                if t.goalAchieved && !achieved {
                    achieved = true; store.gainXP(50); SFX.fanfare()
                    store.update { if !$0.chatsDone.contains(a.week) { $0.chatsDone.append(a.week) } }
                }
            } catch { err = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - 周作文

struct EssayView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var ai: ClaudeService
    @State private var topic = ""
    @State private var text = ""
    @State private var busy = false
    @State private var result: ClaudeService.EssayGrade?
    @State private var err = ""

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text("📝 场景作文").font(.largeTitle.weight(.heavy))
                Picker("题目", selection: $topic) {
                    ForEach(ContentLibrary.shared.areas) { a in Text(a.essayTopic).tag(a.essayTopic) }
                }
                Text("要求：300–400 字，文体统一，尽量使用这个场景学过的语法。").font(.callout).foregroundStyle(.secondary)
                TextEditor(text: $text)
                    .font(.custom(Theme.jpFont, size: 17))
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.3)))
                HStack {
                    Text("\(JapaneseText.charCount(text)) 字").monospacedDigit().foregroundStyle(JapaneseText.charCount(text) >= 300 ? .green : .secondary)
                    Spacer()
                    if busy { ProgressView().controlSize(.small); Text("AI 批改中…") }
                    Button("提交批改") { grade() }.buttonStyle(.game).tint(Theme.accent)
                        .disabled(!ai.available || busy || JapaneseText.charCount(text) < 50)
                }
                if !ai.available { Text("作文批改需要 Claude API Key（设置 → AI）").foregroundStyle(.orange).font(.caption) }
                if !err.isEmpty { Text(err).foregroundStyle(.red).font(.caption) }
            }
            .frame(minWidth: 380)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let r = result {
                        HStack { Text("得分").font(.headline); Text("\(r.score)").font(.largeTitle.weight(.heavy)).foregroundStyle(r.score >= 75 ? .green : .orange) }
                        Text(r.feedback)
                        if !r.goodPoints.isEmpty {
                            Text("👍 亮点").font(.headline)
                            ForEach(r.goodPoints, id: \.self) { Text("· " + $0).font(.callout) }
                        }
                        if !r.mistakes.isEmpty {
                            Text("🔧 需要改进").font(.headline)
                            ForEach(r.mistakes, id: \.self) { Text("· " + $0).font(.callout).textSelection(.enabled) }
                        }
                        Text("✨ 修改后").font(.headline)
                        JPText(text: r.corrected, size: 16)
                    } else {
                        Text("历史作文").font(.headline)
                        ForEach(store.state.essays.reversed()) { e in
                            CardBox {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack { Text(e.topic).bold(); Spacer(); Text("\(e.score) 分") }
                                    Text(e.date.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(.secondary)
                                    Text(e.feedback).font(.caption).lineLimit(3)
                                }
                            }
                        }
                        if store.state.essays.isEmpty { Text("还没有写过作文。").foregroundStyle(.secondary) }
                    }
                }
            }
            .frame(minWidth: 340)
        }
        .pagePadding()
        .onAppear { if topic.isEmpty { topic = ContentLibrary.shared.area(week: Planner.currentWeek)?.essayTopic ?? "" } }
    }

    func grade() {
        busy = true; err = ""
        Task {
            do {
                let r = try await ai.gradeEssay(topic: topic, text: text)
                result = r
                store.update { $0.essays.append(EssayRecord(date: Date(), topic: topic, text: text, score: r.score, feedback: r.feedback)) }
                store.record(skill: .translation, ok: r.score >= 75)
                store.gainXP(60 + r.score / 2)
                store.markStudied()
            } catch { err = error.localizedDescription }
            busy = false
        }
    }
}

// MARK: - 模考中心

struct MockExamView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var running: MockRunner.Exam?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("🎓 模考中心").font(.largeTitle.weight(.heavy))
            Text("仿 JLPT N2 结构：言語知識（文字・語彙・文法）+ 読解 + 聴解，各 60 分，总分 180。合格线：总分 ≥ 90 且每科 ≥ 19。")
                .foregroundStyle(.secondary)
            HStack {
                Button { router.load("正在组卷…", build: { MockRunner.build(full: false) }) { running = $0 } } label: { Label("迷你模考（约 25 分钟）", systemImage: "timer") }
                    .buttonStyle(.gameSecondary).controlSize(.large)
                Button { router.load("正在组卷…", build: { MockRunner.build(full: true) }) { running = $0 } } label: { Label("完整模考（约 70 分钟）", systemImage: "graduationcap.fill") }
                    .buttonStyle(.game).tint(Theme.indigo).controlSize(.large)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("📝 整套仿真试卷").font(.title3.bold())
                    Text("按 N2 官方题型编排的原创整卷，每回题目固定、互不重复").font(.callout).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                    ForEach(1...MockPaper.count, id: \.self) { n in
                        let best = store.state.paperResults[String(n)]
                        Button { router.load("正在生成第\(n)回试卷…", build: { MockPaper.build(n) }) { running = $0 } } label: {
                            VStack(spacing: 4) {
                                Text("第\(n)回").font(.headline)
                                if let best {
                                    Text("最佳 \(best)/180").font(.caption).monospacedDigit()
                                        .foregroundStyle(best >= 90 ? .green : .orange)
                                } else {
                                    Text("未作答").font(.caption).foregroundStyle(.secondary)
                                }
                            }.frame(maxWidth: .infinity).padding(.vertical, 8)
                        }.buttonStyle(.gameSecondary)
                    }
                }
                Text("※ JLPT 历年真题由日本国际交流基金会等持有版权，不能收录；这里的整卷均为原创题，题型与题量比例参照真题：漢字読み・表記・文脈規定・語彙・文法形式・文の組み立て / 読解（短文・中文・統合理解・長文・情報検索）/ 聴解（課題理解・ポイント理解・概要理解・即時応答）。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if !SpeechService.shared.naturalAvailable {
                Text("⚠️ 未配置自然语音，聴解部分将跳过，总分按另两科折算，合格只看言語知識与読解。").font(.callout).foregroundStyle(.orange)
            }
            if !store.state.mocks.isEmpty {
                Chart(store.state.mocks.filter { $0.jlpt == 2 }) { m in
                    BarMark(x: .value("日期", m.date, unit: .day), y: .value("分", m.language)).foregroundStyle(by: .value("科目", "言語知識"))
                    BarMark(x: .value("日期", m.date, unit: .day), y: .value("分", m.reading)).foregroundStyle(by: .value("科目", "読解"))
                    BarMark(x: .value("日期", m.date, unit: .day), y: .value("分", m.listening)).foregroundStyle(by: .value("科目", "聴解"))
                    RuleMark(y: .value("合格", 90)).foregroundStyle(.red).lineStyle(StrokeStyle(dash: [4]))
                }.frame(height: 220)
                List(store.state.mocks.reversed()) { m in
                    HStack {
                        Text(m.date.formatted(date: .abbreviated, time: .shortened))
                        LevelPill(level: m.jlpt)
                        if let p = m.paper { Pill(text: "第\(p)回", color: Theme.indigo) }
                        Spacer()
                        Text("言語 \(m.language) · 読解 \(m.reading) · 聴解 \(m.skipped ? "跳过" : String(m.listening))").monospacedDigit()
                        Text("\(m.total)/180").bold().monospacedDigit()
                        Pill(text: m.passed ? "合格" : "不合格", color: m.passed ? .green : .red)
                    }
                }
                .gamePanelList()
            } else { Spacer() }
        }
        .pagePadding()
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
}

struct MockRunner: View {
    struct Item { let section: Int; let step: SessionStep }  // 0 言語 1 読解 2 聴解
    struct Exam: Identifiable { let id = UUID(); let items: [Item]; let counts: [Int]; var title = "模考"; var paper: Int? = nil; var level = 2 }

    let exam: Exam
    let done: (MockRecord?) -> Void
    @State private var i = 0
    @State private var right = [0, 0, 0]
    @State private var start = Date()
    @State private var finished = false
    /// 每道题的作答记录，交卷后逐题看对错和解析
    @State private var log: [MockAnswer] = []
    @State private var reviewing = false
    @State private var reviewIndex = 0

    static func build(full: Bool) -> Exam {
        let lib = ContentLibrary.shared
        var items: [Item] = []
        let nV = full ? 14 : 7, nG = full ? 14 : 7, nK = full ? 6 : 3
        for v in lib.vocab.filter({ $0.jlpt <= 2 }).shuffled().prefix(nV) {
            let q = Bool.random() && JapaneseText.containsKanji(v.word) ? QuestionFactory.readingChoice(v) : QuestionFactory.vocab(v, mastery: 0, listeningOK: false)
            items.append(Item(section: 0, step: .question(q)))
        }
        for k in lib.kanji(level: 2).shuffled().prefix(nK) { items.append(Item(section: 0, step: .question(QuestionFactory.kanji(k, mastery: 3)))) }
        for g in lib.grammar(level: 2).shuffled().prefix(nG) {
            var q = QuestionFactory.grammar(g, mastery: 0)
            for _ in 0..<6 where q.kind != .choice && q.kind != .reorder { q = QuestionFactory.grammar(g, mastery: 1) }
            items.append(Item(section: 0, step: .question(q)))
        }
        for p in lib.readings.filter({ $0.jlpt <= 2 }).shuffled().prefix(full ? 4 : 2) { items.append(Item(section: 1, step: .reading(p))) }
        if SpeechService.shared.naturalAvailable {
            for l in lib.listening.filter({ $0.jlpt <= 2 }).shuffled().prefix(full ? 8 : 4) { items.append(Item(section: 2, step: .question(QuestionFactory.listening(l)))) }
        }
        var counts = [0, 0, 0]
        for it in items {
            if case .reading(let p) = it.step { counts[1] += p.questions.count } else { counts[it.section] += 1 }
        }
        return Exam(items: items, counts: counts)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("🎓 \(exam.title)").font(.headline)
                Text(["言語知識", "読解", "聴解"][exam.items[safe: i]?.section ?? 2]).foregroundStyle(.secondary)
                ProgressView(value: Double(i), total: Double(exam.items.count))
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let s = Int(Date().timeIntervalSince(start))
                    Text(String(format: "%02d:%02d", s / 60, s % 60)).monospacedDigit()
                }
                Button("放弃") { done(nil) }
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

    func advance() { if i + 1 >= exam.items.count { finished = true } else { i += 1 } }

    func score(_ s: Int) -> Int { exam.counts[s] == 0 ? 0 : Int((Double(right[s]) / Double(exam.counts[s]) * 60).rounded()) }

    var record: MockRecord { MockRecord(date: Date(), language: score(0), reading: score(1), listening: score(2), listeningSkipped: SpeechService.shared.naturalAvailable ? nil : true, paper: exam.paper, level: exam.level == 3 ? 3 : nil) }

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
            Text("合格基准（N\(exam.level)）：总分 \(r.passLine) 分以上，且各科不低于 19 分。").foregroundStyle(.secondary)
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
                Text("📊 学习统计").font(.largeTitle.weight(.heavy))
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
                        Text("N2 就绪度 · \(rep.distanceText)").font(.headline)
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
                            Text("按每天 \(Planner.minutesText(store.state.settings.dailyMinutes))、每天约 \(Int(rep.pacePerDay)) 个新知识点的节奏，预计还需 \(rep.estimatedDays) 天。")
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
                            Text("就绪度变化").font(.headline)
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
                    Text("听力：\(speech.naturalAvailable ? "已启用 ✅" : "未启用")").font(.caption)
                    Spacer()
                    Text("缓存 \(speech.cacheSizeText())").font(.caption).foregroundStyle(.secondary)
                    Button("清除缓存") { speech.clearCache() }
                }
                if !speech.lastError.isEmpty { Text(speech.lastError).font(.caption).foregroundStyle(.red) }
            }
            Section("AI 老师（Claude）") {
                SecureField("Claude API Key", text: $store.claudeKey)
                Picker("模型", selection: Binding(get: { store.state.settings.claudeModel }, set: { v in store.update { $0.settings.claudeModel = v } })) {
                    Text("Claude Opus 5.5（最准确）").tag("claude-opus-5-5")
                    Text("Claude Sonnet 5.5（更快更省）").tag("claude-sonnet-5-5")
                    Text("Claude Haiku 5.5（最便宜）").tag("claude-haiku-5-5")
                }
                Text("用于翻译/作文批改、NPC 对话、错题追问、AI 生成文章和听力。Key 保存在钥匙串中。可在 console.anthropic.com 获取。").font(.caption).foregroundStyle(.secondary)
                HStack {
                    Button("测试连接") {
                        testMsg = "测试中…"
                        Task {
                            do { let r = try await ai.send(system: "简短回答。", messages: [["role": "user", "content": "用日语说一句“你好”。"]]); testMsg = "✅ " + r }
                            catch { testMsg = "❌ " + error.localizedDescription }
                        }
                    }.disabled(store.claudeKey.isEmpty)
                    Text(testMsg).font(.caption).lineLimit(2)
                }
            }
            Section("iCloud 同步") {
                Toggle("在我的所有设备间同步学习进度", isOn: $sync.enabled)
                Text(sync.statusText).font(.caption).foregroundStyle(.secondary)
                Text("同步复习进度、学习记录和设置。Claude / Azure 的 API Key 不会同步，需要在每台设备上分别填写。")
                    .font(.caption).foregroundStyle(.secondary)
                if sync.status == .ready {
                    Button("立即同步") { sync.pushNow(); sync.pull() }
                }
            }
            Section("数据") {
                Text("数据保存在：\(Persistence.dir.path)").font(.caption).textSelection(.enabled)
                HStack {
                    Button("重新做入学诊断") { store.update { $0.placementDone = false } }
                    Button("重置全部进度", role: .destructive) { confirmReset = true }
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .confirmationDialog("将清空所有学习记录，无法恢复。确定吗？", isPresented: $confirmReset) {
            Button("全部重置", role: .destructive) {
                store.resetAll()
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
            Toggle("场景 NPC 说话（内置语音，缺的部分用 Azure 神经语音补录）", isOn: $on)
            Toggle("出口语题（用麦克风跟读，Azure 发音评测打分）", isOn: Binding(get: { speakOn }, set: { speakOn = $0; Speaking.on = $0; if $0 { Speaking.snoozedUntil = .distantPast } }))
            if let p = voice.progress {
                ProgressView(value: Double(p.done), total: Double(max(p.total, 1))) {
                    Text("正在给伙伴们录台词… \(p.done)/\(p.total)").font(.caption)
                }
            }
        }
    }
}
