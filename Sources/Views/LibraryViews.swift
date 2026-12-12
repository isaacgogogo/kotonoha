import SwiftUI

// MARK: - 通用分页栏

private struct PaginationBar: View {
    @Binding var page: Int
    let totalPages: Int
    let totalItems: Int
    let unit: String
    var compactLayout: Bool = false

    var body: some View {
        let cur = min(max(1, page), max(1, totalPages))
        HStack(spacing: compactLayout ? 6 : 10) {
            if !compactLayout {
                Text(L10n.tr("library.totalWithUnit", "共 {0} {1}", totalItems, unit))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .readableShadow()
            }
            Spacer(minLength: 0)
            Button {
                if cur > 1 { page = cur - 1 }
            } label: {
                Label(compactLayout ? L10n.tr("library.91bb7b0d", "上页") : L10n.tr("library.b41561d8", "上一页"), systemImage: "chevron.left")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.gameSecondary)
            .controlSize(.small)
            .disabled(cur <= 1)

            Text("\(cur) / \(max(1, totalPages))")
                .font(.caption.weight(.heavy).monospacedDigit())
                .foregroundStyle(GameColors.ink)
                .readableShadow()
                .frame(minWidth: compactLayout ? 48 : 58)

            Button {
                if cur < totalPages { page = cur + 1 }
            } label: {
                HStack(spacing: 4) {
                    Text(compactLayout ? L10n.tr("library.717b3f43", "下页") : L10n.tr("library.67a246a3", "下一页"))
                    Image(systemName: "chevron.right")
                }
                .font(.caption.weight(.bold))
            }
            .buttonStyle(.gameSecondary)
            .controlSize(.small)
            .disabled(cur >= totalPages)
            if compactLayout {
                Spacer(minLength: 0)
            }
        }
        .padding(.top, 2)
    }
}

// MARK: - 词汇本

struct VocabLibraryView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var search = ""
    @State private var week = 0
    @State private var filter = 0   // 0 全部 1 未学 2 学习中 3 已掌握
    @State private var lv = 0
    @State private var page = 1
    @Environment(\.isCompact) private var compact

    private let pageSize = 50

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
        let filtered = items
        let totalPages = max(1, (filtered.count + pageSize - 1) / pageSize)
        let curPage = min(max(1, page), totalPages)
        let startIdx = (curPage - 1) * pageSize
        let endIdx = min(startIdx + pageSize, filtered.count)
        let pageItems = startIdx < endIdx ? Array(filtered[startIdx..<endIdx]) : []

        VStack(alignment: .leading, spacing: 12) {
            AdaptiveRow {
                PageTitle(.vocab, L10n.tr("library.3a54411e", "词汇本"))
                Text(L10n.tr("library.4963705f", "{0} 词", filtered.count)).foregroundStyle(.secondary).readableShadow()
                Spacer()
                Button(L10n.tr("library.f8af9c19", "练习当前列表")) {
                    router.start(.practice("vocab"), L10n.tr("library.88b47df2", "词汇练习")) {
                        let qs = filtered.shuffled().prefix(20).map { v in
                        QuestionFactory.vocab(v, mastery: store.state.cards[v.key]?.mastery ?? 0, listeningOK: SpeechService.shared.naturalAvailable)
                    }
                        return qs.map { .question($0) }
                    }
                }.disabled(filtered.isEmpty)
            }
            AdaptiveRow {
                TextField(L10n.tr("library.0fd1717e", "搜索 単語 / よみ / 中文"), text: $search).textFieldStyle(GameTextFieldStyle()).adaptiveWidth(240)
                LevelFilter(level: $lv)
                Picker(L10n.tr("library.625b392c", "场景"), selection: $week) {
                    Text(L10n.tr("library.048b1ef6", "全部场景")).tag(0)
                    ForEach(1...Planner.sceneCount, id: \.self) { Text(ContentLibrary.shared.sceneLabel($0)).tag($0) }
                }.adaptiveWidth(130)
                GameSegmented(selection: $filter, options: [(L10n.tr("kotonohaApp.778fc8f9", "全部"), 0), (L10n.tr("library.b0e72e91", "未学"), 1), (L10n.tr("cast.1bbbc951", "学习中"), 2), (L10n.tr("library.7c844894", "已掌握"), 3)])
                    .adaptiveWidth(290)
            }
            if compact {
                List(pageItems) { v in
                    HStack(alignment: .center, spacing: 10) {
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
                        let npc = Cast.host(scene: v.week)
                        HStack(spacing: 12) {
                            BookmarkButton(itemKey: v.key)
                            SpeakButton(text: v.word, speaker: npc.voiceSpeaker, voice: npc.id)
                        }
                    }
                    .padding(.vertical, 2)
                    .listRowBackground(Color.clear)
                }
                .id(curPage)
                .listStyle(.plain)
                .gamePanelList()
            } else {
                Table(pageItems) {
                    TableColumn(L10n.tr("library.270ee44c", "単語")) { v in Text(v.word).font(.custom(Theme.jpFont, size: 16)) }.width(min: 80, ideal: 110)
                    TableColumn("読み") { v in Text(v.reading) }.width(min: 80, ideal: 120)
                    TableColumn("中文") { v in Text(v.meaning) }.width(min: 100, ideal: 160)
                    TableColumn(L10n.tr("library.d9706409", "例句")) { v in Text(v.exJa).font(.custom(Theme.jpFont, size: 13)).help(v.exZh) }
                    TableColumn(L10n.tr("library.25484992", "级别")) { v in LevelPill(level: v.jlpt) }.width(40)
                    TableColumn(L10n.tr("library.625b392c", "场景")) { v in Text(ContentLibrary.shared.sceneLabel(v.week)) }.width(70)
                    TableColumn(L10n.tr("library.3c937221", "熟练度")) { v in masteryView(store.state.cards[v.key]) }.width(90)
                    TableColumn("") { v in
                        let npc = Cast.host(scene: v.week)
                        HStack(spacing: 10) {
                            BookmarkButton(itemKey: v.key)
                            SpeakButton(text: v.word, speaker: npc.voiceSpeaker, voice: npc.id)
                        }
                    }.width(64)
                }
                .id(curPage)
                .plainTableRows()
                .gamePanelList()
            }
            PaginationBar(page: $page, totalPages: totalPages, totalItems: filtered.count, unit: L10n.tr("library.df99cc79", "词"), compactLayout: compact)
        }
        .pagePadding()
        .onChange(of: search) { _, _ in page = 1 }
        .onChange(of: week) { _, _ in page = 1 }
        .onChange(of: filter) { _, _ in page = 1 }
        .onChange(of: lv) { _, _ in page = 1 }
    }
}

func masteryView(_ c: SRSCard?) -> some View {
    let labels = [L10n.tr("library.b79cb26e", "认识"), L10n.tr("library.cdc8e3f5", "会读"), L10n.tr("library.ef0437f3", "会写"), L10n.tr("library.7278b852", "会用")]
    return Group {
        if let c {
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2).fill(i <= c.mastery ? Theme.matcha : Color.secondary.opacity(0.2)).frame(width: 12, height: 8)
                }
                Text(labels[c.mastery]).font(.caption2).foregroundStyle(.secondary)
            }
        } else { Text(L10n.tr("library.b0e72e91", "未学")).font(.caption).foregroundStyle(.tertiary) }
    }
}

// MARK: - 语法辞典

struct GrammarDictView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var search = ""
    @State private var sel: GrammarItem.ID?
    @State private var lv = 0
    @State private var page = 1
    @State private var sheetItem: GrammarItem?
    @Environment(\.isCompact) private var compact

    private let pageSize = 30

    var all: [GrammarItem] { ContentLibrary.shared.grammar.level(lv) }

    var filteredSorted: [GrammarItem] {
        all.filter {
            search.isEmpty || $0.pattern.contains(search) || $0.meaning.contains(search)
        }
        .sorted { (-$0.jlpt, $0.week, $0.group, $0.id) < (-$1.jlpt, $1.week, $1.group, $1.id) }
    }

    func grouped(_ slice: [GrammarItem]) -> [(String, [GrammarItem])] {
        var order: [String] = []
        var map: [String: [GrammarItem]] = [:]
        for item in slice {
            let key = "N\(item.jlpt) · \(item.group)"
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(item)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    var body: some View {
        if compact {
            // 手机：只显示列表，点一项弹出详情
            listPane
                .pagePadding()
                .sheet(item: $sheetItem) { g in
                    NavigationStack {
                        ScrollView { detail(g) }
                            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L10n.tr("library.33246f6a", "完成")) { sheetItem = nil } } }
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
                        Text(L10n.tr("library.a0cd1565", "← 选择一个语法")).foregroundStyle(.secondary).readableShadow().frame(maxWidth: .infinity, maxHeight: .infinity).padding(60)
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
        let filtered = filteredSorted
        let totalPages = max(1, (filtered.count + pageSize - 1) / pageSize)
        let curPage = min(max(1, page), totalPages)
        let startIdx = (curPage - 1) * pageSize
        let endIdx = min(startIdx + pageSize, filtered.count)
        let pageGroups = grouped(startIdx < endIdx ? Array(filtered[startIdx..<endIdx]) : [])

        return VStack(alignment: .leading) {
            TextField(L10n.tr("library.868fd16e", "搜索语法"), text: $search).textFieldStyle(GameTextFieldStyle())
            LevelFilter(level: $lv)
            List(selection: $sel) {
                ForEach(pageGroups, id: \.0) { g in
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
            .id(curPage)
            .gamePanelList()
            PaginationBar(page: $page, totalPages: totalPages, totalItems: filtered.count, unit: "项", compactLayout: true)
            Text(L10n.tr("library.69d24dcd", "共 {0} 项", filtered.count)).font(.caption).foregroundStyle(.secondary).readableShadow()
        }
        .onChange(of: search) { _, _ in page = 1 }
        .onChange(of: lv) { _, _ in page = 1 }
    }

    func detail(_ g: GrammarItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            StudyCardView(card: .grammar(g)) {
                let go = {
                    router.start(.practice("grammar"), L10n.tr("library.77137654", "语法练习：{0}", g.pattern)) {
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
            Text(L10n.tr("library.d05e8f45", "点击「记住了」开始针对这个语法的 4 道练习")).font(.caption).foregroundStyle(.secondary).readableShadow()
            if let m = g.mistake {
                CardBox {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.tr("library.36a2a17d", "⚠️ 常见错误")).font(.headline)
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
    @EnvironmentObject var router: Router
    @State private var kindFilter = L10n.tr("kotonohaApp.778fc8f9", "全部")
    @State private var unreadOnly = false
    @State private var lv = 0

    static let kinds = [L10n.tr("kotonohaApp.778fc8f9", "全部"), "短文", "中文", "長文", "統合理解", "情報検索"]
    static let kindNote: [String: String] = [
        "短文": L10n.tr("library.070006a9", "問題10：约 200 字的说明文/通知，抓住作者主张"),
        "中文": L10n.tr("library.15b6cd62", "問題11：约 500 字的评论/随笔，理解因果与观点"),
        "長文": L10n.tr("library.055121ee", "問題13：约 900 字的长篇，把握全文主旨"),
        "統合理解": L10n.tr("library.29c2f294", "問題12：对比 A、B 两篇意见的异同"),
        "情報検索": L10n.tr("library.f3ec9e6f", "問題14：从通知、广告中快速找出需要的信息"),
    ]

    static func levelTarget(_ lv: Int) -> String? {
        switch lv {
        case 5: return L10n.tr("library.targetN5", "（N5 目标：约 200 字/分、75%）")
        case 4: return L10n.tr("library.targetN4", "（N4 目标：约 260 字/分、75%）")
        case 3: return L10n.tr("library.targetN3", "（N3 目标：约 330 字/分、80%）")
        case 2: return L10n.tr("library.targetN2", "（N2 目标：约 400 字/分、80%）")
        case 1: return L10n.tr("library.targetN1", "（N1 目标：约 500 字/分、80%）")
        default: return nil
        }
    }

    var sceneReadings: [ReadingPassage] {
        ContentLibrary.shared.readings.filter { Planner.sceneOK($0.week) }
    }

    var filtered: [ReadingPassage] {
        sceneReadings.level(lv)
            .filter { kindFilter == L10n.tr("kotonohaApp.778fc8f9", "全部") || $0.kind == kindFilter }
            .filter { !unreadOnly || !store.state.readingDone.contains($0.id) }
            .sorted { ($0.week, $0.id.count, $0.id) < ($1.week, $1.id.count, $1.id) }
    }

    var body: some View {
        let allReadings = sceneReadings
        let doneCount = allReadings.filter { store.state.readingDone.contains($0.id) }.count
        VStack(alignment: .leading, spacing: 12) {
            AdaptiveRow {
                PageTitle(.readingLib, L10n.tr("library.bafdde9a", "阅读训练"))
                Text(L10n.tr("library.2ee8c2b4", "共 {0} 篇 · {1} 题 · 已读 {2}", allReadings.count, allReadings.reduce(0) { $0 + $1.questions.count }, doneCount)).foregroundStyle(.secondary).readableShadow()
                Spacer()
            }
            VStack(alignment: .leading, spacing: 8) {
                GameSegmented(selection: $kindFilter, options: Self.kinds.map { k in
                    (k == L10n.tr("kotonohaApp.778fc8f9", "全部") ? k : "\(ReadingPassage.displayKind(k)) \(allReadings.filter { $0.kind == k }.count)", k)
                })
                .frame(maxWidth: 680)
                AdaptiveRow {
                    LevelFilter(level: $lv)
                    Toggle(isOn: $unreadOnly) { Text(L10n.tr("library.e5038d19", "只看未读")).readableShadow() }
                    Spacer()
                    Button {
                        let pool = filtered.filter { !store.state.readingDone.contains($0.id) }
                        if let p = (pool.isEmpty ? filtered : pool).randomElement() { openPassage(p) }
                    } label: { Label(L10n.tr("library.56dad6a2", "随机一篇"), systemImage: "shuffle") }
                        .buttonStyle(.game).tint(Theme.accent).disabled(filtered.isEmpty)
                }
            }
            if let note = Self.kindNote[kindFilter] { Text(note).font(.callout).foregroundStyle(.secondary).readableShadow() }
            let recs = store.state.readingRecords
            if !recs.isEmpty {
                let base = String(format: L10n.tr("library.readingStatsBase", "已读 %d 篇 · 平均速度 %.0f 字/分 · 平均正确率 %.0f%%"),
                                  recs.count, recs.map(\.charsPerMinute).reduce(0, +) / Double(recs.count),
                                  recs.map(\.accuracy).reduce(0, +) / Double(recs.count) * 100)
                Text(base + (Self.levelTarget(lv) ?? ""))
                    .foregroundStyle(.secondary).readableShadow()
            }
            List(filtered) { p in
                Button { openPassage(p) } label: {
                    HStack {
                        Pill(text: p.displayKind)
                        LevelPill(level: p.jlpt)
                        Text(p.title).font(.custom(Theme.jpFont, size: 16))
                        Text(L10n.tr("library.fc414889", "{0} 字", JapaneseText.charCount(p.text))).font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Text(ContentLibrary.shared.sceneLabel(p.week)).font(.caption).foregroundStyle(.secondary)
                        if store.state.readingDone.contains(p.id) { Image(systemName: "checkmark.seal.fill").foregroundStyle(.green) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.gamePlain)
            }
            .gamePanelList()
        }
        .pagePadding()
    }

    func openPassage(_ p: ReadingPassage) {
        router.session = ActiveSession(mode: .practice("reading"), title: p.title, steps: [.reading(p)])
    }
}

// MARK: - 听力中心

struct ListeningCenterView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var speech: SpeechService
    @EnvironmentObject var router: Router
    @State private var lv = 0
    @State private var showVoiceAlert = false
    @State private var pendingAction: (() -> Void)?

    var items: [ListeningItem] { ContentLibrary.shared.listening.filter { Planner.sceneOK($0.week) }.level(lv) }

    func runListening(_ action: @escaping () -> Void) {
        if !store.state.settings.voiceOn {
            pendingAction = action
            showVoiceAlert = true
        } else {
            Listening.clearSnooze()
            action()
        }
    }

    func enableVoice() {
        Listening.clearSnooze()
        store.update { $0.settings.voiceOn = true }
        SpeechService.shared.objectWillChange.send()
        LessonPlan.shared.invalidate()
        LessonPlan.shared.rebuildNow()
    }

    var body: some View {
        let voiceOn = store.state.settings.voiceOn
        VStack(alignment: .leading, spacing: 12) {
            AdaptiveRow {
                PageTitle(.listening, L10n.tr("lessons.11142e0e", "聴解ラジオ"))
                Spacer()
                LevelFilter(level: $lv)
                Button(L10n.tr("library.97705bfe", "随机 5 题")) {
                    runListening {
                        router.start(.practice("listen"), L10n.tr("library.86107ccf", "听力训练")) {
                            let qs = items.shuffled().prefix(5).map { QuestionFactory.listening($0) }
                            return qs.map { .question($0) }
                        }
                    }
                }.buttonStyle(.game).tint(Theme.accent).disabled(!speech.hasVoiceSource)
            }
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    if !voiceOn {
                        HStack(spacing: 10) {
                            Label(L10n.tr("library.eebb0034", "当前已关闭语音，无法播放听力。请先开启主界面顶部的语音开关。"), systemImage: "speaker.slash.fill").foregroundStyle(.orange)
                            Spacer()
                            Button(L10n.tr("library.2627e9c3", "开启语音")) { enableVoice() }
                                .buttonStyle(.game).tint(Theme.accent).controlSize(.small)
                        }
                    } else if SpeechService.hasBundledSpeech {
                        Label(L10n.tr("library.fa651856", "已内置离线自然人声语音，未内置内容自动使用系统日语语音。"), systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                    } else if speech.hasVoiceSource {
                        Label(L10n.tr("library.79e0b33f", "使用系统语音：{0}。可在「设置 → 语音」里为男声、女声、旁白分别挑选并试听。", speech.systemVoiceQualityText), systemImage: "info.circle")
                    } else {
                        Label(L10n.tr("library.4c26d08e", "听力训练需要可用语音。请在「设置 → 语音」中开启系统日语语音。"), systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        Button(L10n.tr("home.857329ea", "打开设置")) { router.nav = .settings }
                    }
                    if !speech.lastError.isEmpty { Text(speech.lastError).font(.caption).foregroundStyle(.red) }
                }
            }
            List(items) { l in
                HStack {
                    Pill(text: l.kind)
                    LevelPill(level: l.jlpt)
                    Text(l.title)
                    Spacer()
                    if !Device.isPhone { Text(ContentLibrary.shared.sceneLabel(l.week)).font(.caption).foregroundStyle(.secondary) }
                    if store.state.listeningDone.contains(l.id) { Image(systemName: "checkmark.seal.fill").foregroundStyle(.green) }
                    Button(L10n.tr("library.5b7f21bb", "练习")) {
                        runListening {
                            router.session = ActiveSession(mode: .practice("listen"), title: L10n.tr("userData.111e5556", "听力"), steps: [.question(QuestionFactory.listening(l))])
                        }
                    }.disabled(!speech.hasVoiceSource).fixedSize()
                }
            }
            .gamePanelList()
        }
        .pagePadding()
        .alert(L10n.tr("drill.49045f44", "语音已关闭"), isPresented: $showVoiceAlert) {
            Button(L10n.tr("library.a610f600", "开启语音并继续")) {
                enableVoice()
                let act = pendingAction; pendingAction = nil
                if speech.naturalAvailable { act?() }
            }
            Button(L10n.tr("drill.4d0b4688", "取消"), role: .cancel) { pendingAction = nil }
        } message: {
            Text(L10n.tr("library.d894fa6d", "当前处于静音模式，App 不会发出声音。进行听力训练需要先开启语音开关。"))
        }
    }
}

// MARK: - 翻译工坊

struct TranslateWorkshopView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            PageTitle(.translate, L10n.tr("lessons.bbecdb2d", "翻訳工房"))
            Text(L10n.tr("library.95914779", "支持单词库点选或键盘输入，提交后自动与参考答案对比评分。"))
                .foregroundStyle(.secondary).readableShadow()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(230)), spacing: 14)], spacing: 14) {
                mode("🇨🇳→🇯🇵", L10n.tr("library.95be0129", "汉译日（指定语法）"), L10n.tr("library.1e71b26c", "用学过的语法把中文译成日语")) { learnedGrammar().compactMap { QuestionFactory.grammarZhJa($0) } }
                mode("🇯🇵→🇨🇳", L10n.tr("questions.7351aa6a", "日译汉"), L10n.tr("library.9d37bf12", "体会语法的细微语感")) { learnedGrammar().compactMap { QuestionFactory.grammarJaZh($0) } }
                mode("🔧", L10n.tr("questions.f8fdc246", "改错题"), L10n.tr("library.e47ce510", "找出并改正语法错误")) {
                    let all = ContentLibrary.shared.grammar.filter { $0.mistake != nil && Planner.sceneOK($0.week) }
                    let fit = all.filter { Planner.levelOK($0.jlpt) }
                    let pool = Planner.interleaveByLevel((fit.isEmpty ? all : fit).shuffled(), jlpt: \.jlpt)
                    return pool.prefix(8).compactMap { QuestionFactory.grammarErrorFix($0) }
                }
                mode("🙇", L10n.tr("questions.6357409d", "敬语转换"), L10n.tr("library.cda107c4", "尊敬语・谦让语・丁宁语")) {
                    let pool = Planner.autoScene ? ContentLibrary.shared.keigo : Planner.keigoPool(forWeek: Planner.currentWeek)
                    return Array(pool.shuffled().lazy.map { QuestionFactory.keigo($0) }.filter { Planner.questionSceneOK($0) }.prefix(10))
                }
                mode("📝", L10n.tr("library.153fedb8", "例句汉译日"), L10n.tr("library.0992261e", "用新学的词汇翻译句子")) { learnedVocab().compactMap { QuestionFactory.vocabZhJa($0) } }
            }
        }
        .pagePadding()
        }
    }

    func learnedGrammar() -> [GrammarItem] {
        let inScene = ContentLibrary.shared.grammar.filter { !$0.examples.isEmpty && Planner.sceneOK($0.week) }
        let fit = inScene.filter { Planner.levelOK($0.jlpt) }
        let base = fit.isEmpty ? inScene : fit
        let l = base.filter { store.state.cards[$0.key] != nil }
        let pool = l.isEmpty ? base : l
        return Array(Planner.interleaveByLevel(pool.shuffled(), jlpt: \.jlpt).prefix(8))
    }
    func learnedVocab() -> [VocabItem] {
        let inScene = ContentLibrary.shared.vocab.filter { !$0.exJa.isEmpty && !$0.exZh.isEmpty && Planner.sceneOK($0.week) }
        let fit = inScene.filter { Planner.levelOK($0.jlpt) }
        let base = fit.isEmpty ? inScene : fit
        let l = base.filter { store.state.cards[$0.key] != nil }
        let pool = l.isEmpty ? base : l
        return Array(Planner.interleaveByLevel(pool.shuffled(), jlpt: \.jlpt).prefix(8))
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
