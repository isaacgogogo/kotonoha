import SwiftUI

// MARK: - 词汇本

struct VocabLibraryView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var ai: ClaudeService
    @State private var search = ""
    @State private var week = 0
    @State private var filter = 0   // 0 全部 1 未学 2 学习中 3 已掌握
    @State private var genTheme = ""
    @State private var generating = false
    @State private var msg = ""
    @State private var lv = 0
    @Environment(\.isCompact) private var compact

    var all: [VocabItem] { ContentLibrary.shared.vocab.level(lv) }

    var items: [VocabItem] {
        all.filter { v in
            (week == 0 || v.week == week) &&
            (search.isEmpty || v.word.contains(search) || v.reading.contains(search) || v.meaning.contains(search)) &&
            {
                let c = store.state.cards[v.key]
                switch filter {
                case 1: return c == nil
                case 2: return c != nil && c!.isMastered == false
                case 3: return c?.isMastered == true
                default: return true
                }
            }()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AdaptiveRow {
                PageTitle(.vocab, "词汇本")
                Text("\(all.count) 词").foregroundStyle(.secondary)
                Spacer()
                Button("练习当前列表") {
                    router.start(.practice("vocab"), "词汇练习") {
                        let qs = items.shuffled().prefix(20).map { v in
                        QuestionFactory.vocab(v, mastery: store.state.cards[v.key]?.mastery ?? 0, listeningOK: SpeechService.shared.naturalAvailable)
                    }
                        return qs.map { .question($0) }
                    }
                }.disabled(items.isEmpty)
            }
            AdaptiveRow {
                TextField("搜索 単語 / よみ / 中文", text: $search).textFieldStyle(GameTextFieldStyle()).adaptiveWidth(240)
                LevelFilter(level: $lv)
                Picker("场景", selection: $week) {
                    Text("全部场景").tag(0)
                    ForEach(1...Planner.sceneCount, id: \.self) { Text(ContentLibrary.shared.sceneLabel($0)).tag($0) }
                }.adaptiveWidth(130)
                GameSegmented(selection: $filter, options: [("全部", 0), ("未学", 1), ("学习中", 2), ("已掌握", 3)])
                    .adaptiveWidth(290)
            }
            if ai.available {
                AdaptiveStack(spacing: 8, alignment: .center) {
                    TextField("AI 扩充词库：输入主题（如「金融」「環境問題」）", text: $genTheme).textFieldStyle(GameTextFieldStyle())
                    Button(generating ? "生成中…" : "生成 20 个 N2 词") {
                        generating = true; msg = ""
                        Task {
                            do { let n = try await ai.generateVocab(theme: genTheme, count: 20, week: Planner.currentWeek); msg = "已加入 \(n) 个新词，会出现在接下来的每日学习中" }
                            catch { msg = error.localizedDescription }
                            generating = false
                        }
                    }.disabled(genTheme.isEmpty || generating)
                }
                if !msg.isEmpty { Text(msg).font(.caption).foregroundStyle(.secondary) }
            }
            if compact {
                List(items) { v in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(v.word).font(.custom(Theme.jpFont, size: 18))
                                Text(v.reading).font(.caption).foregroundStyle(.secondary)
                                LevelPill(level: v.jlpt)
                            }
                            Text(v.meaning).font(.callout)
                            if !v.exJa.isEmpty {
                                Text(v.exJa).font(.custom(Theme.jpFont, size: 13)).foregroundStyle(.secondary).lineLimit(2)
                            }
                            masteryView(store.state.cards[v.key])
                        }
                        Spacer(minLength: 0)
                        SpeakButton(text: v.word)
                    }
                    .padding(.vertical, 2)
                }
                .listStyle(.plain)
                .gamePanelList()
            } else {
            Table(items) {
                TableColumn("単語") { v in Text(v.word).font(.custom(Theme.jpFont, size: 16)) }.width(min: 80, ideal: 110)
                TableColumn("読み") { v in Text(v.reading) }.width(min: 80, ideal: 120)
                TableColumn("中文") { v in Text(v.meaning) }.width(min: 100, ideal: 160)
                TableColumn("例句") { v in Text(v.exJa).font(.custom(Theme.jpFont, size: 13)).help(v.exZh) }
                TableColumn("级别") { v in LevelPill(level: v.jlpt) }.width(40)
                TableColumn("场景") { v in Text(ContentLibrary.shared.sceneLabel(v.week)) }.width(70)
                TableColumn("熟练度") { v in masteryView(store.state.cards[v.key]) }.width(90)
                TableColumn("") { v in SpeakButton(text: v.word) }.width(30)
            }
            .plainTableRows()
            .gamePanelList()
            }
        }
        .pagePadding()
    }
}

func masteryView(_ c: SRSCard?) -> some View {
    let labels = ["认识", "会读", "会写", "会用"]
    return Group {
        if let c {
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2).fill(i <= c.mastery ? Theme.matcha : Color.secondary.opacity(0.2)).frame(width: 12, height: 8)
                }
                Text(labels[c.mastery]).font(.caption2).foregroundStyle(.secondary)
            }
        } else { Text("未学").font(.caption).foregroundStyle(.tertiary) }
    }
}

// MARK: - 语法辞典

struct GrammarDictView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var search = ""
    @State private var sel: GrammarItem.ID?
    @State private var lv = 0
    @State private var sheetItem: GrammarItem?
    @Environment(\.isCompact) private var compact

    var all: [GrammarItem] { ContentLibrary.shared.grammar.level(lv) }

    var groups: [(String, [GrammarItem])] {
        let items = all.filter {
            search.isEmpty || $0.pattern.contains(search) || $0.meaning.contains(search)
        }
        let d = Dictionary(grouping: items, by: { "N\($0.jlpt) · \($0.group)" })
        return d.keys.sorted { (-d[$0]!.first!.jlpt, d[$0]!.first!.week, $0) < (-d[$1]!.first!.jlpt, d[$1]!.first!.week, $1) }.map { ($0, d[$0]!.sorted { $0.id < $1.id }) }
    }

    var body: some View {
        if compact {
            // 手机：只显示列表，点一项弹出详情
            listPane
                .pagePadding()
                .sheet(item: $sheetItem) { g in
                    NavigationStack {
                        ScrollView { detail(g) }
                            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { sheetItem = nil } } }
                    }
                }
        } else {
            SplitPane {
                listPane
                    .frame(minWidth: 240, maxWidth: 320)
                    .padding(12)
                ScrollView {
                    if let id = sel, let g = ContentLibrary.shared.grammar.first(where: { $0.id == id }) {
                        detail(g)
                    } else {
                        Text("← 选择一个语法").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity).padding(60)
                    }
                }
            }
        }
    }

    func row(_ item: GrammarItem) -> some View {
        HStack {
            Text(item.pattern).font(.custom(Theme.jpFont, size: 15))
            Spacer()
            if let c = store.state.cards[item.key] {
                Circle().fill(c.isMastered ? Theme.matcha : Theme.gold).frame(width: 8, height: 8)
            }
        }
    }

    var listPane: some View {
        VStack(alignment: .leading) {
            TextField("搜索语法", text: $search).textFieldStyle(GameTextFieldStyle())
            LevelFilter(level: $lv)
            List(selection: $sel) {
                ForEach(groups, id: \.0) { g in
                    Section(g.0) {
                        ForEach(g.1) { item in
                            if compact {
                                Button { sheetItem = item } label: { row(item).contentShape(Rectangle()) }
                                    .buttonStyle(.plain)
                            } else {
                                row(item).tag(item.id)
                            }
                        }
                    }
                }
            }
            .gamePanelList()
            Text("共 \(all.count) 项").font(.caption).foregroundStyle(.secondary)
        }
    }

    func detail(_ g: GrammarItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            StudyCardView(card: .grammar(g)) {
                let go = {
                    router.start(.practice("grammar"), "语法练习：\(g.pattern)") {
                        let qs = (0..<4).map { QuestionFactory.grammar(g, mastery: $0) }
                        return qs.map { .question($0) }
                    }
                }
                // 手机上先关掉详情页再开练习，两个弹窗不能同时切换
                if sheetItem != nil {
                    sheetItem = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { go() }
                } else { go() }
            }
            Text("点击「记住了」开始针对这个语法的 4 道练习").font(.caption).foregroundStyle(.secondary)
            if let m = g.mistake {
                CardBox {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("⚠️ 常见错误").font(.headline)
                        Text("✗ " + m.wrong).strikethrough().foregroundStyle(.red)
                        Text("○ " + m.right).foregroundStyle(.green)
                        Text(m.note).font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
        }.pagePadding()
    }
}

// MARK: - 阅读文库

struct ReadingLibraryView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var ai: ClaudeService
    @State private var open: ReadingPassage?
    @State private var genKind = "中文"
    @State private var generating = false
    @State private var err = ""
    @State private var kindFilter = "全部"
    @State private var unreadOnly = false
    @State private var lv = 0

    static let kinds = ["全部", "短文", "中文", "長文", "統合理解", "情報検索"]
    static let kindNote: [String: String] = [
        "短文": "問題10：约 200 字的说明文/通知，抓住作者主张",
        "中文": "問題11：约 500 字的评论/随笔，理解因果与观点",
        "長文": "問題13：约 900 字的长篇，把握全文主旨",
        "統合理解": "問題12：对比 A、B 两篇意见的异同",
        "情報検索": "問題14：从通知、广告中快速找出需要的信息",
    ]

    var filtered: [ReadingPassage] {
        ContentLibrary.shared.readings.level(lv)
            .filter { kindFilter == "全部" || $0.kind == kindFilter }
            .filter { !unreadOnly || !store.state.readingDone.contains($0.id) }
            .sorted { ($0.week, $0.id.count, $0.id) < ($1.week, $1.id.count, $1.id) }
    }

    var body: some View {
        let lib = ContentLibrary.shared
        VStack(alignment: .leading, spacing: 12) {
            AdaptiveRow {
                PageTitle(.readingLib, "阅读训练")
                Text("共 \(lib.readings.count) 篇 · \(lib.readings.reduce(0) { $0 + $1.questions.count }) 题 · 已读 \(store.state.readingDone.count)").foregroundStyle(.secondary)
                Spacer()
                if ai.available {
                    GameSegmented(selection: $genKind, options: ["短文", "中文", "長文"].map { ($0, $0) })
                        .adaptiveWidth(200)
                    Button(generating ? "AI 出题中…" : "AI 生成新文章") { generate() }.disabled(generating)
                }
            }
            AdaptiveRow {
                GameSegmented(selection: $kindFilter, options: Self.kinds.map { k in
                    (k == "全部" ? k : "\(k) \(lib.readings.filter { $0.kind == k }.count)", k)
                })
                .frame(maxWidth: 600)
                LevelFilter(level: $lv)
                Toggle("只看未读", isOn: $unreadOnly)
                Spacer()
                Button {
                    let pool = filtered.filter { !store.state.readingDone.contains($0.id) }
                    open = (pool.isEmpty ? filtered : pool).randomElement()
                } label: { Label("随机一篇", systemImage: "shuffle") }
                    .buttonStyle(.game).tint(Theme.matcha).disabled(filtered.isEmpty)
            }
            if let note = Self.kindNote[kindFilter] { Text(note).font(.callout).foregroundStyle(.secondary) }
            if !err.isEmpty { Text(err).foregroundStyle(.red).font(.caption) }
            let recs = store.state.readingRecords
            if !recs.isEmpty {
                Text(String(format: "已读 %d 篇 · 平均速度 %.0f 字/分 · 平均正确率 %.0f%%（N2 目标：约 400 字/分、80%%）",
                            recs.count, recs.map(\.charsPerMinute).reduce(0, +) / Double(recs.count),
                            recs.map(\.accuracy).reduce(0, +) / Double(recs.count) * 100))
                    .foregroundStyle(.secondary)
            }
            List(filtered) { p in
                Button { open = p } label: {
                    HStack {
                        Pill(text: p.kind, color: Theme.matcha)
                        LevelPill(level: p.jlpt)
                        Text(p.title).font(.custom(Theme.jpFont, size: 16))
                        Text("\(JapaneseText.charCount(p.text)) 字").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Text(ContentLibrary.shared.sceneLabel(p.week)).font(.caption).foregroundStyle(.secondary)
                        if store.state.readingDone.contains(p.id) { Image(systemName: "checkmark.seal.fill").foregroundStyle(.green) }
                    }
                }.buttonStyle(.gamePlain)
            }
            .gamePanelList()
        }
        .pagePadding()
        .sheet(item: $open) { p in
            ScrollView {
                ReadingStepView(passage: p, withSummary: true) { ok, total, cpm in
                    store.update {
                        if !$0.readingDone.contains(p.id) { $0.readingDone.append(p.id) }
                        if cpm > 30 && cpm < 2000 { $0.readingRecords.append(ReadingRecord(date: Date(), charsPerMinute: cpm, accuracy: total == 0 ? 0 : Double(ok) / Double(total))) }
                    }
                    for i in 0..<total { store.record(skill: .reading, ok: i < ok) }
                    store.gainXP(ok * 18 + 10); store.markStudied()
                    open = nil
                }
                .pagePadding()
            }
            .sheetFrame(width: 820, height: 680)
            .overlay(alignment: .topTrailing) { Button("关闭") { open = nil }.padding(8).keyboardShortcut(.escape, modifiers: []) }
        }
    }

    func generate() {
        generating = true; err = ""
        let area = ContentLibrary.shared.area(week: Planner.currentWeek)
        Task {
            do { open = try await ai.generateReading(theme: area?.theme ?? "社会", kind: genKind, week: Planner.currentWeek) }
            catch { err = error.localizedDescription }
            generating = false
        }
    }
}

// MARK: - 听力中心

struct ListeningCenterView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var speech: SpeechService
    @EnvironmentObject var router: Router
    @EnvironmentObject var ai: ClaudeService
    @State private var generating = false
    @State private var err = ""
    @State private var lv = 0
    @State private var showVoiceAlert = false
    @State private var pendingAction: (() -> Void)?

    var items: [ListeningItem] { ContentLibrary.shared.listening.level(lv) }

    func runListening(_ action: @escaping () -> Void) {
        if !store.state.settings.voiceOn {
            pendingAction = action
            showVoiceAlert = true
        } else {
            action()
        }
    }

    func enableVoice() {
        store.update { $0.settings.voiceOn = true }
        SpeechService.shared.objectWillChange.send()
        LessonPlan.shared.invalidate()
        LessonPlan.shared.rebuildNow()
    }

    var body: some View {
        let lib = ContentLibrary.shared
        let voiceOn = store.state.settings.voiceOn
        VStack(alignment: .leading, spacing: 12) {
            AdaptiveRow {
                PageTitle(.listening, "聴解ラジオ")
                Spacer()
                if ai.available && speech.hasVoiceSource {
                    Button(generating ? "AI 出题中…" : "AI 生成新对话") {
                        runListening {
                            generating = true; err = ""
                            Task {
                                do {
                                    let item = try await ai.generateListening(theme: lib.area(week: Planner.currentWeek)?.theme ?? "日常生活", week: Planner.currentWeek)
                                    router.session = ActiveSession(mode: .practice("listen"), title: "听力", steps: [.question(QuestionFactory.listening(item))])
                                } catch { err = error.localizedDescription }
                                generating = false
                            }
                        }
                    }.disabled(generating)
                }
                LevelFilter(level: $lv)
                Button("随机 5 题") {
                    runListening {
                        router.start(.practice("listen"), "听力训练") {
                            let qs = items.shuffled().prefix(5).map { QuestionFactory.listening($0) }
                            return qs.map { .question($0) }
                        }
                    }
                }.buttonStyle(.game).tint(.purple).disabled(!speech.hasVoiceSource)
            }
            if !err.isEmpty { Text(err).foregroundStyle(.red).font(.caption) }
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    if !voiceOn {
                        HStack(spacing: 10) {
                            Label("当前已关闭语音，无法播放听力。请先开启主界面顶部的语音开关。", systemImage: "speaker.slash.fill").foregroundStyle(.orange)
                            Spacer()
                            Button("开启语音") { enableVoice() }
                                .buttonStyle(.game).tint(Theme.matcha).controlSize(.small)
                        }
                    } else if speech.azureConfigured {
                        Label("使用 Azure 神经网络语音（男女多名真人声线），音频会缓存在本地。", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                    } else if speech.hasVoiceSource {
                        Label("使用系统语音：\(speech.systemVoiceQualityText)。可在「设置 → 语音」里为男声、女声、旁白分别挑选并试听。", systemImage: "info.circle")
                    } else {
                        Label("听力训练需要自然人声。请在设置 → 语音中填写 Azure 语音 Key，或允许使用系统 Premium 语音。", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        Button("打开设置") { router.nav = .settings }
                    }
                    if !speech.lastError.isEmpty { Text(speech.lastError).font(.caption).foregroundStyle(.red) }
                }
            }
            List(items) { l in
                HStack {
                    Pill(text: l.kind, color: .purple)
                    LevelPill(level: l.jlpt)
                    Text(l.title)
                    Spacer()
                    if !Device.isPhone { Text(ContentLibrary.shared.sceneLabel(l.week)).font(.caption).foregroundStyle(.secondary) }
                    if store.state.listeningDone.contains(l.id) { Image(systemName: "checkmark.seal.fill").foregroundStyle(.green) }
                    Button("练习") {
                        runListening {
                            router.session = ActiveSession(mode: .practice("listen"), title: "听力", steps: [.question(QuestionFactory.listening(l))])
                        }
                    }.disabled(!speech.hasVoiceSource).fixedSize()
                }
            }
            .gamePanelList()
        }
        .pagePadding()
        .alert("语音已关闭", isPresented: $showVoiceAlert) {
            Button("开启语音并继续") {
                enableVoice()
                let act = pendingAction; pendingAction = nil
                if speech.naturalAvailable { act?() }
            }
            Button("取消", role: .cancel) { pendingAction = nil }
        } message: {
            Text("当前处于静音模式，App 不会发出声音。进行听力训练需要先开启语音开关。")
        }
    }
}

// MARK: - 翻译工坊

struct TranslateWorkshopView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var ai: ClaudeService

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            PageTitle(.translate, "翻訳工房")
            Text(ai.available ? "AI 老师逐句批改，给出分数、修改版本和点评。" : "当前为离线评估（与参考答案对比）。在设置中填写 Claude API Key 可获得 AI 批改。")
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(230)), spacing: 14)], spacing: 14) {
                mode("🇨🇳→🇯🇵", "汉译日（指定语法）", "用学过的 N2 语法把中文译成日语") { learnedGrammar().compactMap { QuestionFactory.grammarZhJa($0) } }
                mode("🇯🇵→🇨🇳", "日译汉", "体会 N2 语法的细微语感") { learnedGrammar().compactMap { QuestionFactory.grammarJaZh($0) } }
                mode("🔧", "改错题", "找出并改正语法错误") { ContentLibrary.shared.grammar.filter { $0.mistake != nil }.shuffled().prefix(8).compactMap { QuestionFactory.grammarErrorFix($0) } }
                mode("🙇", "敬语转换", "尊敬语・谦让语・丁宁语") { ContentLibrary.shared.keigo.shuffled().prefix(10).map { QuestionFactory.keigo($0) } }
                mode("📝", "例句汉译日", "用新学的词汇翻译句子") { learnedVocab().compactMap { QuestionFactory.vocabZhJa($0) } }
            }
        }
        .pagePadding()
        }
    }

    func learnedGrammar() -> [GrammarItem] {
        let l = ContentLibrary.shared.grammar.filter { store.state.cards[$0.key] != nil && !$0.examples.isEmpty }
        return Array((l.isEmpty ? ContentLibrary.shared.grammar.filter { $0.week <= 1 && !$0.examples.isEmpty } : l).shuffled().prefix(8))
    }
    func learnedVocab() -> [VocabItem] {
        let l = ContentLibrary.shared.vocab.filter { store.state.cards[$0.key] != nil && !$0.exJa.isEmpty && !$0.exZh.isEmpty }
        return Array((l.isEmpty ? ContentLibrary.shared.vocab.filter { $0.week <= 1 && !$0.exJa.isEmpty && !$0.exZh.isEmpty } : l).shuffled().prefix(8))
    }

    func mode(_ e: String, _ t: String, _ d: String, make: @escaping () -> [Question]) -> some View {
        Button {
            router.start(.practice(t), t) { make().map { .question($0) } }
        } label: {
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(e).font(.system(size: 30))
                    Text(t).font(.headline)
                    Text(d).font(.callout).foregroundStyle(.secondary)
                }
            }
        }.buttonStyle(.gamePlain)
    }
}
