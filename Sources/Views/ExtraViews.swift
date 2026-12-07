import SwiftUI

// MARK: - 格助词训练

struct ParticleDrillView: View {
    @EnvironmentObject var router: Router
    @State private var count = 10

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("🔣 格助词").font(.largeTitle.bold())
                Text("从词汇和语法的例句里挖掉一个格助词，练习「が・を・に・で・へ・と・から・まで・より」的区分。容易两者皆可的组合（に/へ、から/より 等）不会同时出现在选项里。")
                    .foregroundStyle(.secondary)

                CardBox(padding: 18) {
                    HStack {
                        Picker("题数", selection: $count) {
                            ForEach([10, 20, 30], id: \.self) { Text("\($0) 题").tag($0) }
                        }.pickerStyle(.segmented).frame(width: 240)
                        Spacer()
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 14)], spacing: 14) {
                    mode("🅰️", "格助词选择", "四选一，选出括号里该填的格助词") { ParticleDrill.drill(count: $0, input: false) }
                    mode("⌨️", "格助词填空", "不给选项，自己输入格助词（可用罗马字）") { ParticleDrill.drill(count: $0, input: true) }
                    mode("🔗", "复合格助词", "について・に対して・によって・として 等 N2 必考复合助词") { ParticleDrill.compoundDrill(count: $0) }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("📋 速查表").font(.title3.bold())
                    ForEach(ParticleDrill.particles, id: \.self) { p in
                        HStack(alignment: .top, spacing: 12) {
                            Text(p).font(.custom(Theme.jpFont, size: 22).bold()).frame(width: 56)
                            Text(ParticleDrill.notes[p] ?? "").font(.callout).textSelection(.enabled)
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.06)))
                    }
                }
            }
            .padding(24)
        }
    }

    func mode(_ e: String, _ t: String, _ d: String, make: @escaping (Int) -> [Question]) -> some View {
        Button {
            let n = count
            router.start(.practice(t), t) { make(n).map { .question($0) } }
        } label: {
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(e).font(.system(size: 28))
                    Text(t).font(.headline)
                    Text(d).font(.callout).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 小游戏

struct GamesView: View {
    @EnvironmentObject var store: UserStore
    @State private var game: String?

    var body: some View {
        Group {
            switch game {
            case "time": TimeAttackGame { game = nil }
            case "shiritori": ShiritoriGame { game = nil }
            case "memory": MemoryGame { game = nil }
            case "verbs": RoundGame(key: "verbs", title: "🔄 自他动词配对", rules: VerbPairRounds.rules, make: VerbPairRounds.make) { game = nil }
            case "ono": RoundGame(key: "ono", title: "🐾 拟声拟态词", rules: OnoRounds.rules, make: OnoRounds.make) { game = nil }
            default: menu
            }
        }
        .padding(24)
    }

    var menu: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("🎮 小游戏").font(.largeTitle.bold())
                Text("累了就玩一局。用的都是 N2 词汇，优先出你已经学过的词。").foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 14)], spacing: 14) {
                    card("time", "⏱️", "60 秒词义快答", "看日语选中文意思，答错扣 3 秒。连对有加成。", best: "最高 \(store.state.gameBest["time"] ?? 0) 题")
                    card("shiritori", "🔗", "单词接龙（しりとり）", "只看汉字，选出读音能接上上一个词尾的词。每步 10 秒。", best: "最长 \(store.state.gameBest["shiritori"] ?? 0) 连")
                    card("memory", "🃏", "翻牌配对", "12 张牌里藏着 6 组「单词 ⇄ 意思」，用最少的步数全部翻开。", best: store.state.gameBest["memory"].map { "最少 \($0) 步" } ?? "还没玩过")
                    card("verbs", "🔄", "自他动词配对", "\(ContentLibrary.shared.mini.verbPairs.count) 组自动词・他动词：找搭档、看助词选形式、判断自他。3 条命。", best: "最高 \(store.state.gameBest["verbs"] ?? 0) 分")
                    card("ono", "🐾", "拟声拟态词", "\(ContentLibrary.shared.mini.onomatopoeia.count) 个常考的「わくわく・ぐっすり」类词：猜意思、填例句。3 条命。", best: "最高 \(store.state.gameBest["ono"] ?? 0) 分")
                }
            }
        }
    }

    func card(_ id: String, _ e: String, _ t: String, _ d: String, best: String) -> some View {
        Button { game = id } label: {
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(e).font(.system(size: 34))
                    Text(t).font(.headline)
                    Text(d).font(.callout).foregroundStyle(.secondary)
                    Text("🏆 " + best).font(.caption.bold()).foregroundStyle(Theme.gold)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
    }

    /// 游戏用词：优先已学，不足时补上按学习顺序的前几百个
    static func wordPool(_ n: Int = 400) -> [VocabItem] {
        let lib = ContentLibrary.shared
        let st = UserStore.shared.state
        let all = lib.orderedVocabKeys.compactMap { lib.vocabItem($0) }.filter { !$0.word.contains("〜") && !$0.word.contains("～") }
        let learned = all.filter { st.cards[$0.key] != nil }
        return learned.count >= 60 ? learned : learned + all.filter { st.cards[$0.key] == nil }.prefix(max(0, n - learned.count))
    }
}

struct GameHeader: View {
    let title: String
    let back: () -> Void
    var body: some View {
        HStack {
            Button { back() } label: { Label("返回", systemImage: "chevron.left") }
            Text(title).font(.title.bold())
            Spacer()
        }
    }
}

// MARK: 60 秒快答

struct TimeAttackGame: View {
    let back: () -> Void
    @EnvironmentObject var store: UserStore
    @State private var pool: [VocabItem] = []
    @State private var cur: VocabItem?
    @State private var choices: [String] = []
    @State private var timeLeft: Double = 60
    @State private var score = 0
    @State private var combo = 0
    @State private var running = false
    @State private var over = false
    @State private var flash: Bool?
    @State private var misses: [VocabItem] = []
    @State private var newBest = false
    let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GameHeader(title: "⏱️ 60 秒词义快答", back: back)
            if over { result }
            else if !running {
                Text("看到日语单词，尽快选出中文意思（也可以按数字键 1–4）。答错扣 3 秒，连对 5 题以上每题 +1 秒。").foregroundStyle(.secondary)
                Button("开始") { start() }.buttonStyle(.borderedProminent).tint(Theme.accent).controlSize(.large).keyboardShortcut(.defaultAction)
            } else if let v = cur {
                HStack {
                    ProgressView(value: max(0, timeLeft), total: 60).tint(timeLeft < 10 ? .red : Theme.matcha)
                    Text(String(format: "%.0f s", max(0, timeLeft))).monospacedDigit().frame(width: 50)
                    Text("得分 \(score)").font(.headline.monospacedDigit())
                    if combo >= 3 { Text("🔥\(combo)").foregroundStyle(.orange) }
                }
                Text(v.word).font(.custom(Theme.jpFont, size: 48).bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(RoundedRectangle(cornerRadius: 14).fill(flash == nil ? Color.secondary.opacity(0.06) : flash! ? Color.green.opacity(0.2) : Color.red.opacity(0.2)))
                ForEach(Array(choices.enumerated()), id: \.offset) { i, c in
                    Button { pick(c) } label: {
                        HStack { Text("\(i + 1)").font(.caption.bold()); Text(c); Spacer() }
                            .padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: [])
                }
            }
            Spacer()
        }
        .onReceive(timer) { _ in
            guard running && !over else { return }
            timeLeft -= 0.1
            if timeLeft <= 0 { end() }
        }
    }

    var result: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("时间到！共答对 \(score) 题").font(.title2.bold())
            if newBest { Text("🎉 新纪录！").font(.headline).foregroundStyle(Theme.gold) }
            if !misses.isEmpty {
                Text("答错的词：").font(.headline)
                ForEach(misses.uniqued(), id: \.id) { v in
                    Text("\(v.word)［\(v.reading)］\(v.meaning)").font(.custom(Theme.jpFont, size: 16))
                }
            }
            HStack {
                Button("再来一局") { start() }.buttonStyle(.borderedProminent).tint(Theme.accent).keyboardShortcut(.defaultAction)
                Button("返回") { back() }
            }
        }
    }

    func start() {
        pool = GamesView.wordPool().shuffled()
        score = 0; combo = 0; timeLeft = 60; misses = []; over = false; newBest = false; running = true
        next()
    }

    func next() {
        guard !pool.isEmpty else { end(); return }
        let v = pool.removeFirst()
        cur = v
        let ds = QuestionFactory.distractVocab(v, n: 3).map(\.meaning)
        choices = ([v.meaning] + ds).uniqued().shuffled()
    }

    func pick(_ c: String) {
        guard let v = cur, running else { return }
        if c == v.meaning {
            score += 1; combo += 1; flash = true; SFX.play(.tap)
            if combo >= 5 { timeLeft = min(60, timeLeft + 1) }
        } else {
            combo = 0; flash = false; timeLeft -= 3; misses.append(v); SFX.wrong()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { flash = nil }
        next()
    }

    func end() {
        running = false; over = true
        if score > (store.state.gameBest["time"] ?? 0) { newBest = true; store.update { $0.gameBest["time"] = score } }
        store.gainXP(score)
        store.markStudied()
    }
}

// MARK: 单词接龙

struct ShiritoriGame: View {
    let back: () -> Void
    @EnvironmentObject var store: UserStore
    @State private var chain: [VocabItem] = []
    @State private var options: [VocabItem] = []
    @State private var timeLeft: Double = 10
    @State private var over = false
    @State private var started = false
    @State private var lastMsg = ""
    @State private var newBest = false
    let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    static func kana(_ v: VocabItem) -> String { JapaneseText.toHiragana(v.reading) }

    /// 词尾假名：长音取前一个，小写变大写
    static func tail(_ r: String) -> Character? {
        var cs = Array(r).filter { $0 != "ー" && $0 != "・" }
        while let l = cs.last, !JapaneseText.isKana(String(l)) { cs.removeLast() }
        guard let l = cs.last else { return nil }
        let small: [Character: Character] = ["ゃ": "や", "ゅ": "ゆ", "ょ": "よ", "ぁ": "あ", "ぃ": "い", "ぅ": "う", "ぇ": "え", "ぉ": "お", "っ": "つ", "ゎ": "わ"]
        return small[l] ?? l
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GameHeader(title: "🔗 单词接龙", back: back)
            if !started {
                Text("规则：上一个词的读音最后一个假名，就是下一个词读音的第一个假名（长音「ー」看前一个假名，小写「ゃ」按「や」算）。选项只显示汉字，要靠你认出读音。答错或超时游戏结束。").foregroundStyle(.secondary)
                Button("开始") { start() }.buttonStyle(.borderedProminent).tint(Theme.accent).controlSize(.large).keyboardShortcut(.defaultAction)
            } else {
                // 链条
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(chain.suffix(8).enumerated()), id: \.offset) { i, v in
                            if i > 0 { Image(systemName: "arrow.right").foregroundStyle(.secondary) }
                            VStack(spacing: 2) {
                                Text(v.word).font(.custom(Theme.jpFont, size: 18).bold())
                                Text(Self.kana(v)).font(.caption).foregroundStyle(.secondary)
                            }
                            .padding(8).background(RoundedRectangle(cornerRadius: 8).fill(Theme.matcha.opacity(0.15)))
                        }
                    }
                }
                HStack {
                    Text("已接 \(chain.count - 1) 个").font(.headline)
                    Spacer()
                    if !over {
                        ProgressView(value: max(0, timeLeft), total: 10).frame(width: 160).tint(timeLeft < 3 ? .red : Theme.matcha)
                    }
                }
                if let last = chain.last, let t = Self.tail(Self.kana(last)), !over {
                    Text("下一个词要以「\(String(t))」开头").font(.title3)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(Array(options.enumerated()), id: \.offset) { i, v in
                            Button { pick(v) } label: {
                                VStack(spacing: 4) {
                                    Text(v.word).font(.custom(Theme.jpFont, size: 26).bold())
                                    Text(v.meaning).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                .frame(maxWidth: .infinity).padding(14)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
                            }
                            .buttonStyle(.plain)
                            .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: [])
                        }
                    }
                }
                if over {
                    Text(lastMsg).font(.callout)
                    Text("本局接了 \(chain.count - 1) 个").font(.title2.bold())
                    if newBest { Text("🎉 新纪录！").foregroundStyle(Theme.gold).font(.headline) }
                    HStack {
                        Button("再来一局") { start() }.buttonStyle(.borderedProminent).tint(Theme.accent).keyboardShortcut(.defaultAction)
                        Button("返回") { back() }
                    }
                }
            }
            Spacer()
        }
        .onReceive(timer) { _ in
            guard started && !over else { return }
            timeLeft -= 0.1
            if timeLeft <= 0 { lose("⏰ 时间到！") }
        }
    }

    var words: [VocabItem] {
        GamesView.wordPool(800).filter { JapaneseText.containsKanji($0.word) && JapaneseText.isKana(Self.kana($0)) }
    }

    func start() {
        over = false; newBest = false; lastMsg = ""; started = true
        let ws = words
        let first = ws.shuffled().first { v in
            guard let t = Self.tail(Self.kana(v)), t != "ん" else { return false }
            return ws.contains { Self.kana($0).first == t }
        }
        chain = first.map { [$0] } ?? []
        makeOptions()
    }

    func makeOptions() {
        guard let last = chain.last, let t = Self.tail(Self.kana(last)) else { lose("没有词可以接了"); return }
        let used = Set(chain.map(\.id))
        let ws = words.filter { !used.contains($0.id) }
        let good = ws.filter { Self.kana($0).first == t }
        // 尽量选词尾不是「ん」的词，让链条能继续
        guard let ans = (good.filter { Self.tail(Self.kana($0)) != "ん" }.randomElement() ?? good.randomElement()) else {
            lose("🎉 「\(String(t))」开头的词用完了，你赢了这一轮！"); return
        }
        let bad = ws.filter { Self.kana($0).first != t }.shuffled().prefix(3)
        options = ([ans] + bad).shuffled()
        timeLeft = 10
    }

    func pick(_ v: VocabItem) {
        guard !over, let last = chain.last, let t = Self.tail(Self.kana(last)) else { return }
        if Self.kana(v).first == t {
            chain.append(v); SFX.play(.tap)
            if Self.tail(Self.kana(v)) == "ん" { lose("「\(v.word)（\(Self.kana(v))）」以「ん」结尾，接龙结束～"); return }
            makeOptions()
        } else {
            let right = options.first { Self.kana($0).first == t }
            lose("❌ 「\(v.word)」读作「\(Self.kana(v))」。正确的是「\(right?.word ?? "")（\(right.map(Self.kana) ?? "")）」。")
        }
    }

    func lose(_ msg: String) {
        guard !over else { return }
        over = true; lastMsg = msg
        let n = max(0, chain.count - 1)
        if n > (store.state.gameBest["shiritori"] ?? 0) { newBest = true; store.update { $0.gameBest["shiritori"] = n } }
        store.gainXP(n * 2)
        store.markStudied()
        if !msg.hasPrefix("🎉") { SFX.wrong() }
    }
}

// MARK: 翻牌配对

struct MemoryGame: View {
    let back: () -> Void
    @EnvironmentObject var store: UserStore
    struct Tile: Identifiable { let id = UUID(); let pair: Int; let text: String; let jp: Bool }
    @State private var tiles: [Tile] = []
    @State private var open: [UUID] = []
    @State private var done: Set<Int> = []
    @State private var moves = 0
    @State private var words: [VocabItem] = []
    @State private var newBest = false

    var finished: Bool { !tiles.isEmpty && done.count * 2 == tiles.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GameHeader(title: "🃏 翻牌配对", back: back)
            HStack {
                Text("步数 \(moves)").font(.headline.monospacedDigit())
                Text("已配对 \(done.count)/6").foregroundStyle(.secondary)
                Spacer()
                Button("重新洗牌") { start() }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
                ForEach(tiles) { t in
                    let shown = open.contains(t.id) || done.contains(t.pair)
                    Button { flip(t) } label: {
                        Text(shown ? t.text : "？")
                            .font(t.jp ? .custom(Theme.jpFont, size: 22).bold() : .callout)
                            .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, minHeight: 80).padding(6)
                            .background(RoundedRectangle(cornerRadius: 10).fill(
                                done.contains(t.pair) ? Color.green.opacity(0.18) : shown ? Theme.accent.opacity(0.18) : Theme.indigo.opacity(0.25)))
                    }
                    .buttonStyle(.plain)
                    .disabled(shown)
                }
            }
            if finished {
                Text("全部配对！共 \(moves) 步").font(.title2.bold())
                if newBest { Text("🎉 新纪录！").foregroundStyle(Theme.gold).font(.headline) }
                ForEach(words, id: \.id) { v in Text("\(v.word)［\(v.reading)］\(v.meaning)").font(.custom(Theme.jpFont, size: 15)) }
                HStack {
                    Button("再来一局") { start() }.buttonStyle(.borderedProminent).tint(Theme.accent).keyboardShortcut(.defaultAction)
                    Button("返回") { back() }
                }
            }
            Spacer()
        }
        .onAppear { if tiles.isEmpty { start() } }
    }

    func start() {
        words = Array(GamesView.wordPool().shuffled().uniqued(by: \.meaning).prefix(6))
        tiles = words.enumerated().flatMap { i, v in [Tile(pair: i, text: v.word, jp: true), Tile(pair: i, text: v.meaning, jp: false)] }.shuffled()
        open = []; done = []; moves = 0; newBest = false
    }

    func flip(_ t: Tile) {
        if open.count == 2 { open = [] }
        open.append(t.id)
        guard open.count == 2 else { SFX.play(.tap); return }
        moves += 1
        let a = tiles.first { $0.id == open[0] }!, b = tiles.first { $0.id == open[1] }!
        if a.pair == b.pair {
            done.insert(a.pair); open = []; SFX.play(.match)
            if finished {
                let best = store.state.gameBest["memory"]
                if best == nil || moves < best! { newBest = true; store.update { $0.gameBest["memory"] = moves } }
                store.gainXP(12); store.markStudied()
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { if open.count == 2 { open = [] } }
        }
    }
}

extension Sequence {
    func uniqued<T: Hashable>(by key: (Element) -> T) -> [Element] {
        var seen = Set<T>()
        return filter { seen.insert(key($0)).inserted }
    }
}

// MARK: - 闯关式小游戏（3 条命，答到出错 3 次为止）

struct GameRound {
    var tag: String
    var prompt: String
    var sub: String = ""
    var choices: [String]
    var answer: String
    var explain: String
}

struct RoundGame: View {
    let key: String
    let title: String
    let rules: String
    let make: (Int) -> GameRound?
    let back: () -> Void
    @EnvironmentObject var store: UserStore
    @State private var round: GameRound?
    @State private var picked: String?
    @State private var score = 0
    @State private var lives = 3
    @State private var streak = 0
    @State private var n = 0
    @State private var started = false
    @State private var newBest = false
    @State private var misses: [GameRound] = []

    var over: Bool { started && lives <= 0 && picked == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GameHeader(title: title, back: back)
            if !started {
                Text(rules).foregroundStyle(.secondary)
                Button("开始") { start() }.buttonStyle(.borderedProminent).tint(Theme.accent).controlSize(.large).keyboardShortcut(.defaultAction)
            } else if over {
                resultView
            } else if let r = round {
                HStack {
                    Text(String(repeating: "❤️", count: max(0, lives)) + String(repeating: "🤍", count: max(0, 3 - lives)))
                    Text("得分 \(score)").font(.headline.monospacedDigit())
                    if streak >= 3 { Text("🔥\(streak) 连对").foregroundStyle(.orange) }
                    Spacer()
                    Pill(text: r.tag, color: Theme.indigo)
                }
                JPText(text: r.prompt, size: r.prompt.count <= 8 ? 40 : 22, furigana: false)
                if !r.sub.isEmpty { Text(r.sub).foregroundStyle(.secondary).textSelection(.enabled) }
                VStack(spacing: 10) {
                    ForEach(Array(r.choices.enumerated()), id: \.offset) { i, c in
                        Button { pick(c) } label: {
                            HStack {
                                Text("\(i + 1)").font(.caption.bold()).frame(width: 22)
                                Text(c).font(.custom(Theme.jpFont, size: 18)).multilineTextAlignment(.leading)
                                Spacer()
                                if picked != nil && c == r.answer { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                                if picked == c && c != r.answer { Image(systemName: "xmark.circle.fill").foregroundStyle(.red) }
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 10).fill(bg(c, r)))
                        }
                        .buttonStyle(.plain)
                        .disabled(picked != nil)
                        .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: [])
                    }
                }
                if picked != nil {
                    CardBox {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(r.explain).font(.callout).textSelection(.enabled)
                            HStack {
                                Spacer()
                                Button(lives <= 0 ? "查看结果 ⏎" : "下一题 ⏎") { advance() }
                                    .buttonStyle(.borderedProminent).tint(Theme.matcha).keyboardShortcut(.defaultAction)
                            }
                        }
                    }
                }
            }
            Spacer()
        }
    }

    func bg(_ c: String, _ r: GameRound) -> Color {
        guard let p = picked else { return Color.secondary.opacity(0.08) }
        if c == r.answer { return .green.opacity(0.18) }
        if c == p { return .red.opacity(0.15) }
        return Color.secondary.opacity(0.05)
    }

    var resultView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("游戏结束！得分 \(score)（共答 \(n) 题）").font(.title2.bold())
            if newBest { Text("🎉 新纪录！").font(.headline).foregroundStyle(Theme.gold) }
            if !misses.isEmpty {
                Text("答错的题：").font(.headline)
                ForEach(Array(misses.enumerated()), id: \.offset) { _, m in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(m.prompt).font(.custom(Theme.jpFont, size: 16))
                        Text(m.explain).font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.06)))
                }
            }
            HStack {
                Button("再来一局") { start() }.buttonStyle(.borderedProminent).tint(Theme.accent).keyboardShortcut(.defaultAction)
                Button("返回") { back() }
            }
        }
    }

    func start() {
        score = 0; lives = 3; streak = 0; n = 0; misses = []; newBest = false; picked = nil; started = true
        round = make(0)
    }

    func pick(_ c: String) {
        guard let r = round, picked == nil else { return }
        picked = c; n += 1
        if c == r.answer {
            streak += 1
            score += streak >= 5 ? 2 : 1
            SFX.play(.tap)
        } else {
            streak = 0; lives -= 1; misses.append(r); SFX.wrong()
        }
    }

    func advance() {
        picked = nil
        if lives <= 0 { finish(); return }
        round = make(n)
    }

    func finish() {
        if score > (store.state.gameBest[key] ?? 0) { newBest = true; store.update { $0.gameBest[key] = score } }
        store.gainXP(score * 2)
        store.markStudied()
    }
}

// MARK: 自他动词

enum VerbPairRounds {
    static let rules = "自动词（〜が＋动词）描述事物自己的变化，他动词（〜を＋动词）描述有人去做。三种题随机出现：给出一个动词找它的搭档；看例句中的助词选出自动词还是他动词；判断一个动词是自动词还是他动词。答错 3 次结束，连对 5 题以上每题得 2 分。"

    static var pairs: [VerbPair] { ContentLibrary.shared.mini.verbPairs }

    static func make(_ i: Int) -> GameRound? {
        guard let p = pairs.randomElement() else { return nil }
        let both = "\(p.ji)（\(p.jiR)）自 ⇄ \(p.ta)（\(p.taR)）他　\(p.zh)\n例：\(p.jiEx)\n　　\(p.taEx)"
        switch Int.random(in: 0..<10) {
        case 0..<4:   // 找搭档
            let fromJi = Bool.random()
            let q = fromJi ? p.ji : p.ta, ans = fromJi ? p.ta : p.ji
            // 同一个词可能有多个搭档（起こす ⇄ 起きる/起こる），干扰项排除所有合法搭档
            let valid = Set(pairs.filter { $0.ji == q || $0.ta == q }.map { fromJi ? $0.ta : $0.ji })
            let pool = pairs.map { fromJi ? $0.ta : $0.ji }.filter { !valid.contains($0) && $0 != q }.uniqued()
            let ds = Array(pool.shuffled().prefix(3))
            return GameRound(tag: "找搭档", prompt: q, sub: "「\(q)」（\(fromJi ? p.jiR : p.taR)）是\(fromJi ? "自动词" : "他动词")，它对应的\(fromJi ? "他动词" : "自动词")是？",
                             choices: ([ans] + ds).shuffled(), answer: ans, explain: both)
        case 4..<8:   // 看助词选形式
            let useJi = Bool.random()
            let ex = useJi ? p.jiEx : p.taEx, verb = useJi ? p.ji : p.ta
            guard let r = ex.range(of: verb, options: .backwards) else { return nil }
            var blanked = ex; blanked.replaceSubrange(r, with: "（　　）")
            var note = ""
            if useJi && ex.contains("を") {
                note = "\n※ 这里的「を」表示离开或经过的场所（家を出る・道を渡る），动词仍是自动词。"
            }
            return GameRound(tag: "选形式", prompt: blanked, sub: "\(p.zh)：填自动词还是他动词？",
                             choices: [p.ji, p.ta].shuffled(), answer: verb, explain: both + note)
        default:      // 判断自他
            let useJi = Bool.random()
            let v = useJi ? p.ji : p.ta
            return GameRound(tag: "判断自他", prompt: v, sub: "（\(useJi ? p.jiR : p.taR)）\(p.zh)",
                             choices: ["自动词（〜が〜）", "他动词（〜を〜）"], answer: useJi ? "自动词（〜が〜）" : "他动词（〜を〜）", explain: both)
        }
    }
}

// MARK: 拟声拟态词

enum OnoRounds {
    static let rules = "日语里的「わくわく」「ぐっすり」这类词在 N2 的词汇和听力里经常出现。三种题随机出现：看词选意思、看意思选词、给例句填空。干扰项不会选意思相近的词（例如不会让「くたくた」和「へとへと」同时出现）。答错 3 次结束。"

    static var words: [Onomatopoeia] { ContentLibrary.shared.mini.onomatopoeia }

    static func make(_ i: Int) -> GameRound? {
        guard let o = words.randomElement() else { return nil }
        let others = words.filter { $0.g != o.g && $0.id != o.id }.shuffled().prefix(3)
        let explain = "\(o.w)：\(o.zh)\n例：\(o.ex)\n　　\(o.exZh)"
        switch Int.random(in: 0..<3) {
        case 0:
            return GameRound(tag: "猜意思", prompt: o.w, choices: ([o.zh] + others.map(\.zh)).shuffled(), answer: o.zh, explain: explain)
        case 1:
            return GameRound(tag: "选词", prompt: o.zh, sub: "哪个词是这个意思？", choices: ([o.w] + others.map(\.w)).shuffled(), answer: o.w, explain: explain)
        default:
            let blanked = o.ex.replacingOccurrences(of: o.w, with: "（　　）")
            return GameRound(tag: "填例句", prompt: blanked, sub: o.exZh, choices: ([o.w] + others.map(\.w)).shuffled(), answer: o.w, explain: explain)
        }
    }
}
