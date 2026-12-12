import Foundation

/// JLPT N3 官方题型（题号按 N3 试卷：文字・語彙 問題1–5，文法・読解 問題1–7，聴解 問題1–5）
enum N3Type: String, CaseIterable, Identifiable {
    case kanjiYomi, hyouki, bunmyaku, iikae, youhou
    case bunpou, star, bunshou
    case tanbun, chuubun, choubun, jouhou
    case kadai, point, gaiyou, hatsuwa, sokuji

    var id: String { rawValue }

    enum Section: String { case moji = "文字・語彙", bunpou = "文法", dokkai = "読解", choukai = "聴解" }

    var section: Section {
        switch self {
        case .kanjiYomi, .hyouki, .bunmyaku, .iikae, .youhou: return .moji
        case .bunpou, .star, .bunshou: return .bunpou
        case .tanbun, .chuubun, .choubun, .jouhou: return .dokkai
        default: return .choukai
        }
    }

    var title: String {
        switch self {
        case .kanjiYomi: return "問題1　漢字読み"
        case .hyouki: return L10n.tr("jLPTQuestions.fd855523", "問題2　表記")
        case .bunmyaku: return L10n.tr("n3.bdb36071", "問題3　文脈規定")
        case .iikae: return "問題4　言い換え類義"
        case .youhou: return L10n.tr("n3.e08871e2", "問題5　用法")
        case .bunpou: return "問題1　文法形式の判断"
        case .star: return "問題2　文の組み立て"
        case .bunshou: return "問題3　文章の文法"
        case .tanbun: return L10n.tr("n3.99529383", "問題4　内容理解（短篇）")
        case .chuubun: return L10n.tr("n3.9db17de8", "問題5　内容理解（中篇）")
        case .choubun: return L10n.tr("n3.1b42397e", "問題6　内容理解（长篇）")
        case .jouhou: return L10n.tr("n3.469d0311", "問題7　情報検索")
        case .kadai: return L10n.tr("n3.a3b5932f", "問題1　課題理解")
        case .point: return L10n.tr("n3.50e68100", "問題2　ポイント理解")
        case .gaiyou: return L10n.tr("n3.ea25e396", "問題3　概要理解")
        case .hatsuwa: return L10n.tr("n3.3ffdecaa", "問題4　発話表現")
        case .sokuji: return L10n.tr("n3.08ee5bc8", "問題5　即時応答")
        }
    }

    var detail: String {
        switch self {
        case .kanjiYomi: return L10n.tr("n3.19fd702a", "看汉字词，选出读音")
        case .hyouki: return L10n.tr("n3.8703b0e4", "看假名，选出汉字写法")
        case .bunmyaku: return L10n.tr("n3.7183e11e", "选出填入空格的词")
        case .iikae: return L10n.tr("n3.bb1ad89d", "选出意思最接近的说法")
        case .youhou: return L10n.tr("n3.2fd6ee3b", "选出用法正确的句子")
        case .bunpou: return L10n.tr("n3.fb97f8cc", "选出填入空格的语法")
        case .star: return L10n.tr("n3.23452ae1", "排序后选出 ★ 处的词")
        case .bunshou: return L10n.tr("n3.1d917ac7", "短篇里 5 个空，按上下文选")
        case .tanbun: return L10n.tr("n3.8cf8859a", "约 150–200 字的短篇")
        case .chuubun: return L10n.tr("n3.77958ca2", "约 350 字，因果与观点")
        case .choubun: return L10n.tr("n3.a0e95b65", "约 550 字，把握主旨")
        case .jouhou: return L10n.tr("n3.73509e51", "从通知、广告中找信息")
        case .kadai: return L10n.tr("n3.d1fb58cb", "听完说出接下来要做什么")
        case .point: return L10n.tr("n3.ab237cb3", "抓住理由、原因等要点")
        case .gaiyou: return L10n.tr("n3.6386c744", "听整体，理解说话人的意思")
        case .hatsuwa: return L10n.tr("n3.cb35f84c", "这种场合应该说什么")
        case .sokuji: return L10n.tr("n3.ae4eafab", "听一句话，选出合适的回答")
        }
    }

    /// 阅读/听力题型对应的内容 kind
    var kind: String? {
        switch self {
        case .tanbun: return "短文"
        case .chuubun: return "中文"
        case .choubun: return "長文"
        case .jouhou: return "情報検索"
        case .kadai: return "課題理解"
        case .point: return "ポイント理解"
        case .gaiyou: return "概要理解"
        case .hatsuwa: return L10n.tr("n3.766b668f", "発話表現")
        case .sokuji: return "即時応答"
        default: return nil
        }
    }

    var needsVoice: Bool { section == .choukai }
}

@MainActor
enum N3 {
    static var lib: ContentLibrary { .shared }
    static var pack: LevelPack { lib.n3 }
    static var store: UserStore { .shared }

    /// 给题目打上 N3 标题与级别
    static func tag(_ q: Question, _ t: N3Type) -> Question {
        var q = q; q.title = t.title; q.level = 3; return q
    }

    // MARK: 学习进度

    static func learned(_ keys: [String]) -> Int { keys.filter { store.state.cards[$0] != nil }.count }

    static var progress: (vocab: (Int, Int), kanji: (Int, Int), grammar: (Int, Int)) {
        ((learned(pack.orderedVocabKeys), pack.orderedVocabKeys.count),
         (learned(pack.orderedKanjiKeys), pack.orderedKanjiKeys.count),
         (learned(pack.orderedGrammarKeys), pack.orderedGrammarKeys.count))
    }

    /// N3 今日新内容：新词、新汉字、新语法，学完马上练
    static func lesson(vocab nv: Int = 15, kanji nk: Int = 4, grammar ng: Int = 3) -> [SessionStep] {
        let st = store.state
        let vs = pack.orderedVocabKeys.filter { st.cards[$0] == nil }.prefix(nv).compactMap { lib.vocabItem($0) }
        let ks = pack.orderedKanjiKeys.filter { st.cards[$0] == nil }.prefix(nk).compactMap { lib.kanjiItem($0) }
        let gs = pack.orderedGrammarKeys.filter { st.cards[$0] == nil }.prefix(ng).compactMap { lib.grammarItem($0) }
        var steps: [SessionStep] = []
        if !vs.isEmpty {
            steps.append(.section(title: "N3 の言葉", emoji: "📗", detail: L10n.tr("n3.969252e1", "N3 新词 {0} 个", vs.count)))
            for group in vs.chunked(5) {
                steps += group.map { .card(.vocab($0)) }
                steps += group.map { .question(QuestionFactory.vocab($0, mastery: 0, listeningOK: false)) }
                if group.count >= 4 { steps.append(.question(QuestionFactory.match(group))) }
            }
        }
        if !ks.isEmpty {
            steps.append(.section(title: "N3 の漢字", emoji: "🀄", detail: ks.map(\.char).joined(separator: "・")))
            for k in ks { steps.append(.card(.kanji(k))); steps.append(.question(QuestionFactory.kanji(k, mastery: 0))) }
        }
        if !gs.isEmpty {
            steps.append(.section(title: L10n.tr("n3.9a680433", "N3 文法"), emoji: "🥋", detail: gs.map(\.pattern).joined(separator: "、")))
            for g in gs {
                steps.append(.card(.grammar(g)))
                steps.append(.question(QuestionFactory.grammar(g, mastery: 0)))
                steps.append(.question(QuestionFactory.grammar(g, mastery: 1)))
            }
        }
        return steps
    }

    // MARK: 题型专项

    static func vocabPool(_ n: Int, where ok: (VocabItem) -> Bool) -> [VocabItem] {
        let st = store.state
        let all = pack.vocab.filter(ok)
        let learned = all.filter { st.cards[$0.key] != nil }.shuffled()
        let rest = pack.orderedVocabKeys.compactMap { lib.vocabItem($0) }.filter { ok($0) && st.cards[$0.key] == nil }
        return Array((learned + rest).prefix(n))
    }

    static func grammarPool(_ n: Int) -> [GrammarItem] {
        let st = store.state
        let learned = pack.grammar.filter { st.cards[$0.key] != nil && !$0.examples.isEmpty }.shuffled()
        let rest = pack.orderedGrammarKeys.compactMap { lib.grammarItem($0) }.filter { st.cards[$0.key] == nil && !$0.examples.isEmpty }
        return Array((learned + rest).prefix(n))
    }

    static func bunshouQuestions(_ b: BunshouItem) -> [Question] {
        b.blanks.enumerated().compactMap { i, bl in
            guard bl.choices.indices.contains(bl.answer) else { return nil }
            let mark = "（\(i + 1)）"
            let text = b.text.replacingOccurrences(of: mark, with: "【\(mark)】")
            let right = bl.choices[bl.answer]
            return Question(kind: .choice, skill: .grammar, title: N3Type.bunshou.title,
                            prompt: text, subPrompt: L10n.tr("n3.58b0bcad", "「{0}」{1}に入れるのに最もよいものを選びなさい。", b.title, mark),
                            choices: bl.choices.shuffled(), answers: [right],
                            explanation: "\(mark) \(right)\n\(bl.explain)", xp: 14, level: 3)
        }
    }

    /// 专项练习：n 为题数（阅读为篇数）
    static func drill(_ t: N3Type, count n: Int) -> [SessionStep] {
        var rng = SystemRandomNumberGenerator()
        let F = QuestionFactory.self
        let withKanjiInEx: (VocabItem) -> Bool = { JapaneseText.containsKanji($0.word) && $0.exJa.contains($0.word) }
        func qs(_ a: [Question]) -> [SessionStep] { a.map { .question(tag($0, t)) } }
        switch t {
        case .kanjiYomi: return qs(vocabPool(n, where: withKanjiInEx).map { F.kanjiYomi($0, &rng) })
        case .hyouki: return qs(vocabPool(n, where: withKanjiInEx).map { F.hyouki($0, &rng) })
        case .bunmyaku: return qs(vocabPool(n, where: { $0.exJa.contains($0.word) }).map { F.bunmyaku($0, &rng) })
        case .iikae: return qs(pack.jlpt.iikae.shuffled().prefix(n).map { F.iikae($0, &rng) })
        case .youhou: return qs(pack.jlpt.youhou.shuffled().prefix(n).map { F.youhou($0, &rng) })
        case .bunpou: return qs(grammarPool(n).map { F.bunpou($0, &rng) })
        case .star: return qs(grammarPool(n).map { F.star($0, &rng) })
        case .bunshou:
            return pack.jlpt.bunshou.shuffled().prefix(max(1, n / 5)).flatMap { bunshouQuestions($0) }.map { .question($0) }
        case .tanbun, .chuubun, .choubun, .jouhou:
            let done = Set(store.state.readingDone)
            let pool = pack.readings.filter { $0.kind == t.kind }
            let unread = pool.filter { !done.contains($0.id) }.shuffled()
            return Array((unread + pool.filter { done.contains($0.id) }.shuffled()).prefix(n)).map { .reading($0) }
        default:
            return qs(pack.listening.filter { $0.kind == t.kind }.shuffled().prefix(n).map { F.listening($0) })
        }
    }

    static func defaultCount(_ t: N3Type) -> Int {
        switch t.section {
        case .dokkai: return t == .tanbun ? 4 : 2
        case .choukai: return 6
        default: return t == .bunshou ? 10 : 12
        }
    }

    static func available(_ t: N3Type) -> Int {
        switch t {
        case .kanjiYomi, .hyouki, .bunmyaku: return pack.vocab.count
        case .iikae: return pack.jlpt.iikae.count
        case .youhou: return pack.jlpt.youhou.count
        case .bunpou, .star: return pack.grammar.count
        case .bunshou: return pack.jlpt.bunshou.count
        default: return (pack.readings.filter { $0.kind == t.kind }.count) + (pack.listening.filter { $0.kind == t.kind }.count)
        }
    }
}

// MARK: - N3 整套仿真试卷

@MainActor
enum N3Mock {
    static let count = 10
    static var pack: LevelPack { ContentLibrary.shared.n3 }

    static func share<T>(_ arr: [T], paper n: Int, salt: UInt64) -> [T] {
        var rng = SeededRNG(seed: 0x4E33_4D4F_434B_0000 &+ salt)
        return arr.shuffled(using: &rng).enumerated().filter { $0.offset % count == n - 1 }.map(\.element)
    }

    /// 按 N3 官方结构组卷：文字・語彙 35 / 文法 23 / 読解（短文4・中文2・長文1・情報検索1）/ 聴解
    static func build(_ n: Int) -> MockRunner.Exam {
        var rng = SeededRNG(seed: UInt64(n) &* 104_729)
        typealias Item = MockRunner.Item
        typealias F = QuestionFactory
        var items: [Item] = []
        func add(_ s: Int, _ q: Question, _ t: N3Type) { items.append(Item(section: s, step: .question(N3.tag(q, t)))) }

        // 文字・語彙
        let vs = share(pack.vocab, paper: n, salt: 1)
        let inEx = vs.filter { $0.exJa.contains($0.word) }
        var used = Set<String>()
        func pick(_ pool: [VocabItem], _ k: Int) -> [VocabItem] {
            let r = Array(pool.filter { !used.contains($0.id) }.prefix(k)); r.forEach { used.insert($0.id) }; return r
        }
        let kanjiInEx = inEx.filter { JapaneseText.containsKanji($0.word) }
        for v in pick(kanjiInEx, 8) { add(0, F.kanjiYomi(v, &rng), .kanjiYomi) }
        for v in pick(kanjiInEx, 6) { add(0, F.hyouki(v, &rng), .hyouki) }
        for v in pick(inEx, 11) { add(0, F.bunmyaku(v, &rng), .bunmyaku) }
        for it in share(pack.jlpt.iikae, paper: n, salt: 4).prefix(5) { add(0, F.iikae(it, &rng), .iikae) }
        for it in share(pack.jlpt.youhou, paper: n, salt: 5).prefix(5) { add(0, F.youhou(it, &rng), .youhou) }

        // 文法
        let gs = share(pack.grammar.filter { !$0.examples.isEmpty }, paper: n, salt: 2)
        for g in gs.prefix(13) { add(0, F.bunpou(g, &rng), .bunpou) }
        // 语法条目不足 180 条时，組み立て题从另一轮分配里取（与本卷文法形式题不重复）
        let gs2 = share(pack.grammar.filter { !$0.examples.isEmpty }, paper: n, salt: 3).filter { g in !gs.prefix(13).contains { $0.id == g.id } }
        for g in (gs.count >= 18 ? Array(gs.dropFirst(13)) : gs2).prefix(5) { add(0, F.star(g, &rng), .star) }
        if let b = share(pack.jlpt.bunshou.sorted { $0.id < $1.id }, paper: n, salt: 6).first {
            for q in N3.bunshouQuestions(b) { items.append(Item(section: 0, step: .question(q))) }
        }

        // 読解
        let plan: [(String, Int)] = [("短文", 4), ("中文", 2), ("長文", 1), ("情報検索", 1)]
        for (i, (kind, k)) in plan.enumerated() {
            let pool = share(pack.readings.filter { $0.kind == kind }.sorted { $0.id < $1.id }, paper: n, salt: 10 + UInt64(i))
            for p in pool.prefix(k) { items.append(Item(section: 1, step: .reading(p))) }
        }

        // 聴解（未配置自然语音时跳过）
        if SpeechService.shared.naturalAvailable {
            let lplan: [(N3Type, Int)] = [(.kadai, 2), (.point, 2), (.gaiyou, 1), (.hatsuwa, 1), (.sokuji, 2)]
            for (i, (t, k)) in lplan.enumerated() {
                let pool = share(pack.listening.filter { $0.kind == t.kind }.sorted { $0.id < $1.id }, paper: n, salt: 20 + UInt64(i))
                for l in pool.prefix(k) { add(2, F.listening(l), t) }
            }
        }

        var counts = [0, 0, 0]
        for it in items {
            if case .reading(let p) = it.step { counts[1] += p.questions.count } else { counts[it.section] += 1 }
        }
        return MockRunner.Exam(items: items, counts: counts, title: L10n.tr("n3.01e3326a", "N3 仿真试卷 第{0}回", n), paper: n, level: 3)
    }
}
