import SwiftUI
import Charts

// MARK: - 多读：书架 / 生成 / 统计

struct TadokuView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var ai: ClaudeService
    @EnvironmentObject var router: Router
    @ObservedObject private var shelf = TadokuShelf.shared

    @State private var open: (story: TadokuStory, pass: Int)?
    @State private var theme = Tadoku.themes[0]
    @State private var custom = ""
    @State private var lengthIdx = 1
    @State private var generating = false
    @State private var err = ""
    @State private var showMined = false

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
                        PageTitle(.tadoku, "多読")
                        Text("读轻松有趣的故事，不查词典、不回读、看不懂就跳过。读得多，速度和语感自然会上来。")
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
            tile("累计已读", total >= 10000 ? String(format: "%.1f 万字", Double(total) / 10000) : "\(total) 字")
            tile("读完篇数", "\(firstPasses.count) 篇")
            tile("近期速度", avg > 0 ? "\(Int(avg)) 字/分" : "—")
            tile("当前难度", Tadoku.levelName(store.state.tadokuLevel))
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
                Text("阅读速度变化（第一遍）").font(.headline)
                Chart(Array(firstPasses.suffix(30).enumerated()), id: \.offset) { i, r in
                    LineMark(x: .value("篇", i + 1), y: .value("字/分", r.charsPerMinute))
                        .foregroundStyle(Theme.matcha)
                    PointMark(x: .value("篇", i + 1), y: .value("字/分", r.charsPerMinute))
                        .foregroundStyle(Theme.matcha)
                }
                .chartXAxisLabel("第几篇")
                .chartYAxisLabel("字/分")
                .frame(height: 160)
            }
        }
    }

    // MARK: 生成

    var generateCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                Text("读一篇新故事").font(.headline)
                if ai.available {
                    WrapLayout(spacing: 8) {
                        ForEach(Tadoku.themes, id: \.self) { t in
                            Button { theme = t; custom = "" } label: {
                                Text(t).padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(Capsule().fill(theme == t && custom.isEmpty ? Theme.matcha.opacity(0.25) : Color.secondary.opacity(0.1)))
                            }.buttonStyle(.gamePlain)
                        }
                    }
                    TextField("或者自己写题材，比如：猫咪侦探、便利店的夜班……", text: $custom).textFieldStyle(GameTextFieldStyle())
                    AdaptiveRow(spacing: 14) {
                        GameSegmented(label: "长度", selection: $lengthIdx, options: Tadoku.lengths.indices.map { (Tadoku.lengths[$0].label, $0) })
                            .adaptiveWidth(330)
                        HStack(spacing: 4) {
                            Text("难度：\(Tadoku.levelName(store.state.tadokuLevel))").monospacedDigit()
                            Stepper("", value: Binding(get: { store.state.tadokuLevel.rounded() },
                                                       set: { v in store.update { $0.tadokuLevel = v } }), in: 1...5).labelsHidden()
                        }
                        .help("读完后根据你的感受自动调整，也可以手动改")
                        Spacer()
                        if generating { ProgressView().controlSize(.small) }
                        Button(generating ? "正在写故事…" : "生成并开始读") { generate() }
                            .buttonStyle(.game).tint(Theme.matcha).disabled(generating)
                    }
                    if generating { Text("AI 正在按你的水平写故事，大约需要半分钟到一分钟。").font(.caption).foregroundStyle(.secondary) }
                } else {
                    Text("已内置 \(Tadoku.builtinStories.count) 篇分段故事（带逐句中文翻译），离线也能直接读。填写 AI API Key 后还可按你的水平无限生成新故事。")
                        .font(.callout).foregroundStyle(.secondary)
                    Button("随机读一篇精选故事") {
                        let pool = Tadoku.builtinStories
                        if !pool.isEmpty {
                            let unread = pool.filter { s in !log.contains { $0.storyID == s.id } }
                            let cands = unread.isEmpty ? pool : unread
                            let lv = store.state.tadokuLevel
                            let near = cands.filter { abs($0.level - lv) <= 1.0 }
                            if let s = (near.isEmpty ? cands : near).randomElement() { open = (s, 1) }
                        } else {
                            let rpool = ContentLibrary.shared.readings.filter { $0.kind == "長文" }
                            if let p = rpool.randomElement() { open = (Tadoku.fromReading(p), 1) }
                        }
                    }.buttonStyle(.game).tint(Theme.matcha)
                }
                if !err.isEmpty { Text(err).font(.callout).foregroundStyle(.red) }
            }
        }
    }

    func generate() {
        let t = custom.trimmingCharacters(in: .whitespaces).isEmpty ? theme : custom
        generating = true; err = ""
        Task {
            do {
                let s = try await ai.generateTadoku(theme: t, chars: Tadoku.lengths[lengthIdx].chars, level: store.state.tadokuLevel)
                shelf.add(s)
                generating = false
                open = (s, 1)
            } catch {
                generating = false
                err = "生成失败：\(error.localizedDescription)"
            }
        }
    }

    // MARK: 书架

    var bookshelf: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("书架").font(.headline).readableShadow()
            ForEach(shelf.stories) { s in
                let rs = log.filter { $0.storyID == s.id }
                let best = rs.map(\.charsPerMinute).max() ?? 0
                CardBox(padding: 12) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.title).font(.custom(Theme.jpFont, size: 17).bold())
                            HStack(spacing: 6) {
                                Pill(text: s.theme, color: Theme.indigo)
                                Pill(text: Tadoku.levelName(s.level), color: Theme.matcha)
                                Text("\(s.chars) 字").font(.caption).foregroundStyle(.secondary)
                                if !rs.isEmpty {
                                    Text("· 读过 \(rs.count) 遍 · 最快 \(Int(best)) 字/分").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        Spacer()
                        Button(rs.isEmpty ? "阅读" : "再读一遍") { open = (s, (rs.map(\.pass).max() ?? 0) + 1) }
                            .buttonStyle(.gameSecondary)
                        Button(role: .destructive) { shelf.remove(s.id) } label: { Image(systemName: "trash") }
                            .buttonStyle(.gameLink).help("从书架移除（阅读记录保留）")
                    }
                }
            }
        }
    }

    var builtinShelf: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("内置精选故事（\(Tadoku.builtinStories.count) 篇）").font(.headline).readableShadow()
            ForEach(Tadoku.builtinStories) { s in
                let rs = log.filter { $0.storyID == s.id }
                let best = rs.map(\.charsPerMinute).max() ?? 0
                CardBox(padding: 12) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.title).font(.custom(Theme.jpFont, size: 17).bold())
                            HStack(spacing: 6) {
                                Pill(text: s.theme, color: Theme.indigo)
                                Pill(text: Tadoku.levelName(s.level), color: Theme.matcha)
                                Text("\(s.chars) 字 · \(s.paragraphs.count) 段").font(.caption).foregroundStyle(.secondary)
                                if !rs.isEmpty {
                                    Text("· 读过 \(rs.count) 遍 · 最快 \(Int(best)) 字/分").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        Spacer()
                        Button(rs.isEmpty ? "阅读" : "再读一遍") { open = (s, (rs.map(\.pass).max() ?? 0) + 1) }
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
                    Text("⭐️ 我的摘句").font(.headline)
                    Text("\(mined.count) 句 · 今天到期 \(due) 句").foregroundStyle(.secondary)
                    Spacer()
                    if !mined.isEmpty {
                        Button(showMined ? "收起" : "查看全部") { showMined.toggle() }.buttonStyle(.gameLink)
                        Button("复习摘句") { reviewMined() }.buttonStyle(.game).tint(Theme.gold)
                    }
                }
                Text(mined.isEmpty ? "阅读时点一下句子，再点「摘句」，就能收藏下来。摘下的句子会加入每日复习。"
                                   : "摘下的句子会和单词、语法一起出现在每日复习里。")
                    .font(.callout).foregroundStyle(.secondary)
                if showMined {
                    ForEach(mined) { m in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.ja).font(.custom(Theme.jpFont, size: 16)).textSelection(.enabled)
                                if !m.zh.isEmpty { Text(m.zh).font(.callout).foregroundStyle(.secondary) }
                                Text("出处：\(m.source)").font(.caption2).foregroundStyle(.tertiary)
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
        router.start(.practice("摘句复习"), "摘句复习") {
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
        return TadokuStory(id: "rd-\(p.id)", title: p.title, theme: "内置文章", level: 4, paragraphs: paras)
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
            Button { speech.stop(); close(nil) } label: { Label("书架", systemImage: "chevron.left") }
                .buttonStyle(.gameLink)
            Text(story.title).font(.custom(Theme.jpFont, size: 18).bold()).lineLimit(1)
            Pill(text: Tadoku.levelName(story.level), color: Theme.matcha)
            if pass > 1 { Pill(text: "第 \(pass) 遍", color: Theme.gold) }
            Spacer()
            if !finished {
                if showTimer {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(timeText(Int(Date().timeIntervalSince(start)))).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                Button { showTimer.toggle() } label: { Image(systemName: showTimer ? "timer" : "timer.circle") }
                    .buttonStyle(.gameLink).help(showTimer ? "隐藏计时（仍会记录用时）" : "显示计时")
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
                        Text(paragraph(p))
                            .font(.custom(Theme.jpFont, size: fontSize))
                            .lineSpacing(fontSize * 0.55)
                            .tint(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                            .environment(\.openURL, OpenURLAction { url in
                                if let i = Int(url.lastPathComponent) { selected = selected == i ? nil : i }
                                return .handled
                            })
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
                a.backgroundColor = Theme.matcha.opacity(0.22)
            } else if Tadoku.isMined(s.ja) {
                a.backgroundColor = Theme.gold.opacity(0.18)
            }
            out += a
        }
        return out
    }

    @ViewBuilder var bottomBar: some View {
        HStack(alignment: .top, spacing: 12) {
            if let i = selected, let s = sentences[safe: i] {
                VStack(alignment: .leading, spacing: 4) {
                    if showReading.contains(i) {
                        Text(JapaneseText.reading(of: s.ja)).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    if showZh.contains(i) {
                        Text(s.zh).font(.callout).textSelection(.enabled)
                    }
                    if !showReading.contains(i) && !showZh.contains(i) {
                        Text("尽量靠上下文猜，实在卡住再看提示").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                Button("读音") { showReading.insert(i) }.disabled(showReading.contains(i))
                Button("翻译") { showZh.insert(i) }.disabled(s.zh.isEmpty || showZh.contains(i))
                SpeakButton(text: s.ja)
                let mined = Tadoku.isMined(s.ja)
                Button {
                    if mined, let m = store.state.mined.first(where: { $0.ja == s.ja }) { Tadoku.unmine(m) }
                    else { Tadoku.mine(s, source: story.title) }
                } label: { Label(mined ? "已摘" : "摘句", systemImage: mined ? "star.fill" : "star") }
                    .tint(Theme.gold)
            } else {
                Text("点一下句子可以朗读、摘句，或查看读音和翻译。").font(.callout).foregroundStyle(.secondary)
                Spacer()
            }
            Button("读完了") { finish() }
                .buttonStyle(.game).tint(Theme.matcha)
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
                Text(pass == 1 ? "🎉 读完了！" : "🎉 第 \(pass) 遍读完了！").font(.largeTitle.weight(.heavy))
                HStack(spacing: 12) {
                    stat("字数", "\(story.chars) 字")
                    stat("用时", timeText(seconds))
                    stat("速度", "\(Int(cpm)) 字/分")
                    stat("查看提示", "\(lookups) 句")
                }
                if let prev = previous, prev.charsPerMinute > 0 {
                    let d = (cpm - prev.charsPerMinute) / prev.charsPerMinute * 100
                    Text(d >= 0 ? String(format: "比上一遍快了 %.0f%%（%d → %d 字/分）", d, Int(prev.charsPerMinute), Int(cpm))
                                : String(format: "比上一遍慢了 %.0f%%，没关系，重读时细看也是收获", -d))
                        .font(.headline).foregroundStyle(d >= 0 ? Theme.matcha : .secondary)
                }
                if pass == 1 {
                    CardBox {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("这篇读起来感觉怎么样？").font(.headline)
                            HStack(spacing: 10) {
                                rateButton(0, "😌 轻松")
                                rateButton(1, "🙂 刚好")
                                rateButton(2, "😵 吃力")
                            }
                            if rated != nil {
                                Text("下一篇难度：\(Tadoku.levelName(store.state.tadokuLevel))").font(.callout).foregroundStyle(.secondary)
                            } else {
                                Text("会根据你的感受调整下一篇的难度。").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                let mined = store.state.mined.filter { $0.source == story.title }
                if !mined.isEmpty {
                    CardBox {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("⭐️ 本篇摘句 \(mined.count) 句，明天开始出现在复习里").font(.headline)
                            ForEach(mined) { m in
                                Text(m.ja).font(.custom(Theme.jpFont, size: 15))
                            }
                        }
                    }
                }
                HStack {
                    Button("再读一遍") { close(pass + 1) }.buttonStyle(.gameSecondary)
                    Button("回到书架") { close(nil) }.buttonStyle(.game).tint(Theme.matcha)
                        .disabled(pass == 1 && rated == nil)
                    if pass == 1 && rated == nil { Text("先选一下感受").font(.caption).foregroundStyle(.secondary) }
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
            .tint(rated == v ? Theme.matcha : nil)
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
