import SwiftUI
import Charts

// MARK: - 多读：书架 / 生成 / 统计

struct TadokuView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @ObservedObject private var shelf = TadokuShelf.shared

    @State private var open: (story: TadokuStory, pass: Int)?
    @State private var showMined = false
    @State private var lv = 0

    var filteredBuiltinStories: [TadokuStory] {
        lv == 0 ? Tadoku.builtinStories : Tadoku.builtinStories.filter { Tadoku.jlptLevel($0.level) == lv }
    }

    var log: [TadokuRecord] { store.state.tadokuLog }
    var firstPasses: [TadokuRecord] { log.filter { $0.pass == 1 } }

    var body: some View {
        if let o = open {
            TadokuReaderView(story: o.story, pass: o.pass) { next in
                if let next { open = (o.story, next) } else { open = nil }
            }
            .id("\(o.story.id)-\(o.pass)")
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        PageTitle(.tadoku, L10n.tr("tadoku.5ca9b59a", "多読"))
                        Text(L10n.tr("tadoku.bfaff191", "读轻松有趣的故事，不查词典、不回读、看不懂就跳过。读得多，速度和语感自然会上来。"))
                            .foregroundStyle(.secondary)
                            .readableShadow()
                    }
                    statsRow
                    if firstPasses.count >= 2 { speedChart }
                    generateCard
                    if !shelf.stories.isEmpty { bookshelf }
                    if !Tadoku.builtinStories.isEmpty { builtinShelf }
                    minedCard
                }
                .pagePadding()
                .frame(maxWidth: 900, alignment: .leading)
            }
        }
    }

    // MARK: 统计

    var statsRow: some View {
        let total = log.reduce(0) { $0 + $1.chars }
        let recent = firstPasses.suffix(5)
        let avg = recent.isEmpty ? 0 : recent.reduce(0) { $0 + $1.charsPerMinute } / Double(recent.count)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: Device.isPhone ? 2 : 4), spacing: 12) {
            tile(L10n.tr("tadoku.8b153962", "累计已读"), total >= 10000 ? String(format: L10n.tr("tadoku.37c6a571", "%.1f 万字"), Double(total) / 10000) : L10n.tr("library.fc414889", "{0} 字", total))
            tile(L10n.tr("tadoku.085c6ddb", "读完篇数"), L10n.tr("tadoku.articlesCount", "{0} 篇", firstPasses.count))
            tile(L10n.tr("tadoku.29b7d0d5", "近期速度"), avg > 0 ? L10n.tr("tadoku.a5402d9c", "{0} 字/分", Int(avg)) : "—")
            tile(L10n.tr("tadoku.e3fbfdda", "当前难度"), Tadoku.levelName(store.state.tadokuLevel))
        }
    }

    func tile(_ t: String, _ v: String) -> some View {
        CardBox {
            VStack(alignment: .leading, spacing: 4) {
                Text(t).font(.caption).foregroundStyle(.secondary)
                Text(v).font(.title3.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    var speedChart: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("tadoku.27b86cda", "阅读速度变化（第一遍）")).font(.headline)
                Chart(Array(firstPasses.suffix(30).enumerated()), id: \.offset) { i, r in
                    LineMark(x: .value("篇", i + 1), y: .value(L10n.tr("practice.c45030ef", "字/分"), r.charsPerMinute))
                        .foregroundStyle(Theme.accent)
                    PointMark(x: .value("篇", i + 1), y: .value(L10n.tr("practice.c45030ef", "字/分"), r.charsPerMinute))
                        .foregroundStyle(Theme.accent)
                }
                .chartXAxisLabel(L10n.tr("tadoku.092d8395", "第几篇"))
                .chartYAxisLabel(L10n.tr("practice.c45030ef", "字/分"))
                .frame(height: 160)
            }
        }
    }

    // MARK: 生成

    var generateCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.tr("tadoku.123909bf", "读一篇新故事")).font(.headline)
                Text(L10n.tr("tadoku.f9ea6280", "已内置 {0} 篇分段故事（带逐句中文翻译），离线也能直接读。", Tadoku.builtinStories.count))
                    .font(.callout).foregroundStyle(.secondary)
                Button(L10n.tr("tadoku.f17c2056", "随机读一篇精选故事")) {
                    let pool = filteredBuiltinStories.isEmpty ? Tadoku.builtinStories : filteredBuiltinStories
                    if !pool.isEmpty {
                        let unread = pool.filter { s in !log.contains { $0.storyID == s.id } }
                        let cands = unread.isEmpty ? pool : unread
                        let target = store.state.tadokuLevel
                        let near = lv == 0 ? cands.filter { abs($0.level - target) <= 1.0 } : cands
                        if let s = (near.isEmpty ? cands : near).randomElement() { open = (s, 1) }
                    } else {
                        let rpool = ContentLibrary.shared.readings.filter { $0.kind == "長文" && Planner.sceneOK($0.week) }
                        if let p = rpool.randomElement() { open = (Tadoku.fromReading(p), 1) }
                    }
                }.buttonStyle(.game).tint(Theme.accent)
            }
        }
    }

    // MARK: 书架

    var bookshelf: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("tadoku.f7d77d7d", "书架")).font(.headline).readableShadow()
            ForEach(shelf.stories) { s in
                let rs = log.filter { $0.storyID == s.id }
                let best = rs.map(\.charsPerMinute).max() ?? 0
                CardBox(padding: 12) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.title).font(.custom(Theme.jpFont, size: 17).bold())
                            HStack(spacing: 6) {
                                Pill(text: s.theme)
                                Pill(text: Tadoku.levelName(s.level), color: Theme.matcha)
                                Text(L10n.tr("library.fc414889", "{0} 字", s.chars)).font(.caption).foregroundStyle(.secondary)
                                if !rs.isEmpty {
                                    Text(L10n.tr("tadoku.f54b7195", "· 读过 {0} 遍 · 最快 {1} 字/分", rs.count, Int(best))).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        Spacer()
                        Button(rs.isEmpty ? L10n.tr("userData.aac0ef6c", "阅读") : L10n.tr("tadoku.c9fd6629", "再读一遍")) { open = (s, (rs.map(\.pass).max() ?? 0) + 1) }
                            .buttonStyle(.gameSecondary)
                        Button(role: .destructive) { shelf.remove(s.id) } label: { Image(systemName: "trash") }
                            .buttonStyle(.gameLink).help(L10n.tr("tadoku.2403285c", "从书架移除（阅读记录保留）"))
                    }
                }
            }
        }
    }

    var builtinShelf: some View {
        let list = filteredBuiltinStories
        return VStack(alignment: .leading, spacing: 10) {
            AdaptiveRow {
                Text(L10n.tr("tadoku.82beea66", "内置精选故事（{0} 篇）", list.count)).font(.headline).readableShadow()
                Spacer()
                LevelFilter(level: $lv)
            }
            ForEach(list) { s in
                let rs = log.filter { $0.storyID == s.id }
                let best = rs.map(\.charsPerMinute).max() ?? 0
                CardBox(padding: 12) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.title).font(.custom(Theme.jpFont, size: 17).bold())
                            HStack(spacing: 6) {
                                LevelPill(level: Tadoku.jlptLevel(s.level))
                                Pill(text: s.theme)
                                Text(L10n.tr("tadoku.4292598f", "{0} 字 · {1} 段", s.chars, s.paragraphs.count)).font(.caption).foregroundStyle(.secondary)
                                if !rs.isEmpty {
                                    Text(L10n.tr("tadoku.f54b7195", "· 读过 {0} 遍 · 最快 {1} 字/分", rs.count, Int(best))).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        Spacer()
                        Button(rs.isEmpty ? L10n.tr("userData.aac0ef6c", "阅读") : L10n.tr("tadoku.c9fd6629", "再读一遍")) { open = (s, (rs.map(\.pass).max() ?? 0) + 1) }
                            .buttonStyle(.gameSecondary)
                    }
                }
            }
        }
    }

    // MARK: 摘句

    var minedCard: some View {
        let mined = store.state.mined
        let due = mined.filter { (store.state.cards[$0.key]?.due ?? .distantFuture) <= Date() }.count
        return CardBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L10n.tr("tadoku.c07eb82b", "⭐️ 我的摘句")).font(.headline)
                    Text(L10n.tr("tadoku.87d176e5", "{0} 句 · 今天到期 {1} 句", mined.count, due)).foregroundStyle(.secondary)
                    Spacer()
                    if !mined.isEmpty {
                        Button(showMined ? L10n.tr("home.5d581564", "收起") : L10n.tr("tadoku.ed2172fd", "查看全部")) { showMined.toggle() }.buttonStyle(.gameLink)
                        Button(L10n.tr("tadoku.b59900b2", "复习摘句")) { reviewMined() }.buttonStyle(.game).tint(Theme.gold)
                    }
                }
                Text(mined.isEmpty ? L10n.tr("tadoku.8ecddb34", "阅读时点一下句子，再点「摘句」，就能收藏下来。摘下的句子会加入每日复习。")
                                   : L10n.tr("tadoku.01511c68", "摘下的句子会和单词、语法一起出现在每日复习里。"))
                    .font(.callout).foregroundStyle(.secondary)
                if showMined {
                    ForEach(mined) { m in
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.ja).font(.custom(Theme.jpFont, size: 16)).textSelection(.enabled)
                                if !m.zh.isEmpty { Text(m.zh).font(.callout).foregroundStyle(.secondary) }
                                Text(L10n.tr("tadoku.ee64faed", "出处：{0}", m.source)).font(.caption2).foregroundStyle(.tertiary)
                            }
                            Spacer()
                            SpeakButton(text: m.ja)
                            Button(role: .destructive) { Tadoku.unmine(m) } label: { Image(systemName: "trash") }.buttonStyle(.gameLink)
                        }
                        Divider()
                    }
                }
            }
        }
    }

    func reviewMined() {
        router.start(.practice(L10n.tr("tadoku.23ecf105", "摘句复习")), L10n.tr("tadoku.23ecf105", "摘句复习")) {
            let st = UserStore.shared.state
            let due = st.mined.filter { (st.cards[$0.key]?.due ?? .distantFuture) <= Date() }
            let rest = st.mined.filter { m in !due.contains(m) }.shuffled()
            return (due + rest).prefix(15).compactMap { Planner.question(for: $0.key) }.map { .question($0) }
        }
    }
}

extension Tadoku {
    /// 没有 API Key 时：把内置阅读文章当作多读材料
    static func fromReading(_ p: ReadingPassage) -> TadokuStory {
        var paras = p.text.components(separatedBy: "\n")
            .map { JapaneseText.splitSentences($0).map { TadokuSentence(ja: $0, zh: "") } }
            .filter { !$0.isEmpty }
        if paras.count == 1, paras[0].count >= 4 {
            let all = paras[0]
            paras = stride(from: 0, to: all.count, by: 3).map { Array(all[$0..<min($0 + 3, all.count)]) }
        }
        return TadokuStory(id: "rd-\(p.id)", title: p.title, theme: L10n.tr("tadoku.1ef929be", "内置文章"), level: 4, paragraphs: paras)
    }

    @MainActor
    static func isMined(_ ja: String) -> Bool { UserStore.shared.state.mined.contains { $0.ja == ja } }

    /// 摘句：加入复习卡片，明天第一次出现
    @MainActor
    static func mine(_ s: TadokuSentence, source: String) {
        guard !isMined(s.ja) else { return }
        let m = MinedSentence(id: String(Int(Date().timeIntervalSince1970 * 1000)), ja: QuestionFactory.minedText(s.ja), zh: s.zh, source: source)
        var c = SRSCard()
        c.due = Date().addingTimeInterval(86400)
        UserStore.shared.update { st in
            st.mined.insert(m, at: 0)
            st.cards[m.key] = c
        }
        SFX.play(.flip)
    }

    @MainActor
    static func unmine(_ m: MinedSentence) {
        UserStore.shared.update { st in
            st.mined.removeAll { $0.id == m.id }
            st.tombstones[m.key] = Date()
            st.cards[m.key] = nil
            st.yokai[m.key] = nil
        }
    }
}

// MARK: - 阅读器

struct TadokuReaderView: View {
    let story: TadokuStory
    let pass: Int
    /// 关闭阅读器：传入下一遍的遍数表示「再读一遍」，nil 表示回到书架
    let close: (Int?) -> Void

    @EnvironmentObject var store: UserStore
    @EnvironmentObject var speech: SpeechService
    @AppStorage("tadokuFontSize") private var fontSize: Double = 21
    @AppStorage("tadokuShowTimer") private var showTimer = false

    @State private var start = Date()
    @State private var selected: Int?
    @State private var showReading: Set<Int> = []
    @State private var showZh: Set<Int> = []
    @State private var finished = false
    @State private var seconds = 0
    @State private var recordID: UUID?
    @State private var rated: Int?

    var sentences: [TadokuSentence] { story.sentences }
    var offsets: [Int] {
        var o: [Int] = [], n = 0
        for p in story.paragraphs { o.append(n); n += p.count }
        return o
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            if finished { finishView } else { reader }
        }
    }

    var topBar: some View {
        HStack(spacing: 10) {
            Button { speech.stop(); close(nil) } label: { Label(L10n.tr("tadoku.f7d77d7d", "书架"), systemImage: "chevron.left") }
                .buttonStyle(.gameLink)
            Text(story.title).font(.custom(Theme.jpFont, size: 18).bold()).lineLimit(1)
            Pill(text: Tadoku.levelName(story.level), color: Theme.matcha)
            if pass > 1 { Pill(text: L10n.tr("tadoku.a144d279", "第 {0} 遍", pass), color: Theme.gold) }
            Spacer()
            if !finished {
                if showTimer {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(timeText(Int(Date().timeIntervalSince(start)))).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                Button { showTimer.toggle() } label: { Image(systemName: showTimer ? "timer" : "timer.circle") }
                    .buttonStyle(.gameLink).help(showTimer ? L10n.tr("tadoku.cb04c082", "隐藏计时（仍会记录用时）") : L10n.tr("tadoku.7d217174", "显示计时"))
                Button { fontSize = max(15, fontSize - 2) } label: { Image(systemName: "textformat.size.smaller") }.buttonStyle(.gameLink)
                Button { fontSize = min(34, fontSize + 2) } label: { Image(systemName: "textformat.size.larger") }.buttonStyle(.gameLink)
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 10)
        .background(GlassShape(shape: Rectangle()))
    }

    // MARK: 正文

    var reader: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: fontSize * 1.15) {
                    ForEach(story.paragraphs.indices, id: \.self) { p in
                        paragraphView(p)
                    }
                }
                .padding(Device.isPhone ? 20 : 32)
                .frame(maxWidth: 760, alignment: .leading)
                .background(GamePanelBackground(radius: 24))
                .padding(.horizontal, Device.isPhone ? 14 : 28)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity)
            }
            Divider()
            bottomBar
        }
    }

    private struct RubyUnit {
        let text: String
        let ruby: String?
        let sentenceIndex: Int?
        let isMined: Bool
    }

    @ViewBuilder
    private func paragraphView(_ p: Int) -> some View {
        let hasRuby = story.paragraphs[p].indices.contains { showReading.contains(offsets[p] + $0) }
        if !hasRuby {
            Text(paragraph(p))
                .font(.custom(Theme.jpFont, size: fontSize))
                .lineSpacing(fontSize * 0.55)
                .tint(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.openURL, OpenURLAction { url in
                    if let i = Int(url.lastPathComponent) { selected = selected == i ? nil : i }
                    return .handled
                })
        } else {
            let units = paragraphRubyUnits(p)
            let rubySize = max(9, fontSize * 0.42)
            WrapLayout(spacing: 0) {
                ForEach(Array(units.enumerated()), id: \.offset) { _, u in
                    VStack(spacing: 0) {
                        Text(u.ruby ?? " ")
                            .font(.system(size: rubySize))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize()
                        Text(u.text)
                            .font(.custom(Theme.jpFont, size: fontSize))
                            .foregroundStyle(.primary)
                            .fixedSize()
                    }
                    .padding(.bottom, fontSize * 0.22)
                    .background(unitBackground(u))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if let gi = u.sentenceIndex {
                            selected = selected == gi ? nil : gi
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func paragraphRubyUnits(_ p: Int) -> [RubyUnit] {
        var units: [RubyUnit] = []
        if let first = story.paragraphs[p].first?.ja, !first.hasPrefix("「"), !first.hasPrefix("『"), !first.hasPrefix("　") {
            units.append(RubyUnit(text: "　", ruby: nil, sentenceIndex: nil, isMined: false))
        }
        for (j, s) in story.paragraphs[p].enumerated() {
            let gi = offsets[p] + j
            let mined = Tadoku.isMined(s.ja)
            if showReading.contains(gi) {
                for seg in JapaneseText.rubySegments(s.ja) {
                    if let r = seg.ruby, !r.isEmpty {
                        units.append(RubyUnit(text: seg.text, ruby: r, sentenceIndex: gi, isMined: mined))
                    } else {
                        for ch in seg.text {
                            units.append(RubyUnit(text: String(ch), ruby: nil, sentenceIndex: gi, isMined: mined))
                        }
                    }
                }
            } else {
                for ch in s.ja {
                    units.append(RubyUnit(text: String(ch), ruby: nil, sentenceIndex: gi, isMined: mined))
                }
            }
        }
        return units
    }

    private func unitBackground(_ u: RubyUnit) -> Color {
        if let gi = u.sentenceIndex, selected == gi {
            return Theme.accent.opacity(0.22)
        }
        if u.isMined {
            return Theme.gold.opacity(0.18)
        }
        return .clear
    }

    func paragraph(_ p: Int) -> AttributedString {
        var out = AttributedString()
        if let first = story.paragraphs[p].first?.ja, !first.hasPrefix("「"), !first.hasPrefix("『"), !first.hasPrefix("　") {
            out += AttributedString("　")
        }
        for (j, s) in story.paragraphs[p].enumerated() {
            let gi = offsets[p] + j
            var a = AttributedString(s.ja)
            a.link = URL(string: "kotonoha-tadoku://s/\(gi)")
            a.foregroundColor = .primary
            if selected == gi {
                a.backgroundColor = Theme.accent.opacity(0.22)
            } else if Tadoku.isMined(s.ja) {
                a.backgroundColor = Theme.gold.opacity(0.18)
            }
            out += a
        }
        return out
    }

    @ViewBuilder var bottomBar: some View {
        HStack(alignment: .center, spacing: 12) {
            if let i = selected, let s = sentences[safe: i] {
                VStack(alignment: .leading, spacing: 4) {
                    if showZh.contains(i) {
                        Text(s.zh).font(.callout).textSelection(.enabled)
                    } else if showReading.contains(i) {
                        Text(L10n.tr("tadoku.rubyAnnotated", "已为该句汉字标上假名")).font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text(L10n.tr("tadoku.50abd00d", "尽量靠上下文猜，实在卡住再看提示")).font(.caption).foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                Button(L10n.tr("studyLoad.8cf7de9b", "读音")) { showReading.insert(i) }.disabled(showReading.contains(i))
                Button(L10n.tr("tadoku.23141370", "翻译")) { showZh.insert(i) }.disabled(s.zh.isEmpty || showZh.contains(i))
                SpeakButton(text: s.ja)
                let mined = Tadoku.isMined(s.ja)
                Button {
                    if mined, let m = store.state.mined.first(where: { $0.ja == s.ja }) { Tadoku.unmine(m) }
                    else { Tadoku.mine(s, source: story.title) }
                } label: { Label(mined ? L10n.tr("tadoku.c22110ba", "已摘") : L10n.tr("userData.010862b2", "摘句"), systemImage: mined ? "star.fill" : "star") }
                    .tint(Theme.gold)
            } else {
                Text(L10n.tr("tadoku.b647961c", "点一下句子可以朗读、摘句，或查看读音和翻译。")).font(.callout).foregroundStyle(.secondary)
                Spacer()
            }
            Button(L10n.tr("tadoku.7f3cdff9", "读完了")) { finish() }
                .buttonStyle(.game).tint(Theme.accent)
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(GlassShape(shape: Rectangle()))
    }

    // MARK: 读完

    var lookups: Int { showReading.union(showZh).count }
    var cpm: Double { seconds > 0 ? Double(story.chars) / Double(seconds) * 60 : 0 }
    var previous: TadokuRecord? {
        store.state.tadokuLog.filter { $0.storyID == story.id && $0.pass < pass }.max { $0.pass < $1.pass }
    }

    func finish() {
        speech.stop()
        seconds = max(10, Int(Date().timeIntervalSince(start)))
        let r = TadokuRecord(storyID: story.id, title: story.title, chars: story.chars, seconds: seconds,
                             pass: pass, lookups: lookups, level: story.level)
        recordID = r.id
        store.update { $0.tadokuLog.append(r) }
        StudyLoad.passiveExposure(story.text)   // 读到的已学词算一次隐性复习
        store.addTime(min(seconds, 3600))
        store.gainXP(max(5, story.chars / 60))
        store.markStudied()
        SFX.play(.flip)
        finished = true
    }

    func rate(_ v: Int) {
        rated = v
        store.update { st in
            if let id = recordID, let i = st.tadokuLog.firstIndex(where: { $0.id == id }) { st.tadokuLog[i].rating = v }
            st.tadokuLevel = Tadoku.adjusted(st.tadokuLevel, rating: v)
        }
    }

    var finishView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(pass == 1 ? L10n.tr("tadoku.9ee13097", "🎉 读完了！") : L10n.tr("tadoku.269e2c76", "🎉 第 {0} 遍读完了！", pass)).font(.largeTitle.weight(.heavy)).readableShadow()
                HStack(spacing: 12) {
                    stat(L10n.tr("tadoku.10f48e5a", "字数"), L10n.tr("library.fc414889", "{0} 字", story.chars))
                    stat(L10n.tr("result.e4b6477e", "用时"), timeText(seconds))
                    stat(L10n.tr("tadoku.f2fdffbb", "速度"), L10n.tr("tadoku.a5402d9c", "{0} 字/分", Int(cpm)))
                    stat(L10n.tr("tadoku.e1402801", "查看提示"), "\(lookups) 句")
                }
                if let prev = previous, prev.charsPerMinute > 0 {
                    let d = (cpm - prev.charsPerMinute) / prev.charsPerMinute * 100
                    Text(d >= 0 ? String(format: L10n.tr("tadoku.413fdd33", "比上一遍快了 %.0f%%（%d → %d 字/分）"), d, Int(prev.charsPerMinute), Int(cpm))
                                : String(format: L10n.tr("tadoku.11fa7726", "比上一遍慢了 %.0f%%，没关系，重读时细看也是收获"), -d))
                        .font(.headline).foregroundStyle(d >= 0 ? Theme.matcha : .secondary).readableShadow()
                }
                if pass == 1 {
                    CardBox {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L10n.tr("tadoku.ab526b34", "这篇读起来感觉怎么样？")).font(.headline)
                            HStack(spacing: 10) {
                                rateButton(0, L10n.tr("tadoku.e8ee4598", "😌 轻松"))
                                rateButton(1, L10n.tr("tadoku.3f6da91d", "🙂 刚好"))
                                rateButton(2, L10n.tr("tadoku.c2ed8342", "😵 吃力"))
                            }
                            if rated != nil {
                                Text(L10n.tr("tadoku.a64b8d81", "下一篇难度：{0}", Tadoku.levelName(store.state.tadokuLevel))).font(.callout).foregroundStyle(.secondary)
                            } else {
                                Text(L10n.tr("tadoku.08c41ddc", "会根据你的感受调整下一篇的难度。")).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                let mined = store.state.mined.filter { $0.source == story.title }
                if !mined.isEmpty {
                    CardBox {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.tr("tadoku.6a5a062f", "⭐️ 本篇摘句 {0} 句，明天开始出现在复习里", mined.count)).font(.headline)
                            ForEach(mined) { m in
                                Text(m.ja).font(.custom(Theme.jpFont, size: 15))
                            }
                        }
                    }
                }
                HStack {
                    Button(L10n.tr("tadoku.c9fd6629", "再读一遍")) { close(pass + 1) }.buttonStyle(.gameSecondary)
                    Button(L10n.tr("tadoku.da5dcfec", "回到书架")) { close(nil) }.buttonStyle(.game).tint(Theme.accent)
                        .disabled(pass == 1 && rated == nil)
                    if pass == 1 && rated == nil { Text(L10n.tr("tadoku.b9a254b6", "先选一下感受")).font(.caption).foregroundStyle(.secondary).readableShadow() }
                }
            }
            .padding(28)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    func rateButton(_ v: Int, _ t: String) -> some View {
        Button { rate(v) } label: { Text(t).frame(minWidth: 90) }
            .buttonStyle(.gameSecondary)
            .tint(rated == v ? Theme.accent : nil)
            .disabled(rated != nil)
    }

    func stat(_ t: String, _ v: String) -> some View {
        CardBox {
            VStack(alignment: .leading, spacing: 4) {
                Text(t).font(.caption).foregroundStyle(.secondary)
                Text(v).font(.title3.bold()).monospacedDigit()
            }
        }
    }

    func timeText(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }
}
