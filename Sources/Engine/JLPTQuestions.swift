import Foundation

/// JLPT N2「言語知識」的官方题型（題型名、说明与正式考试一致；题目均为原创）
enum JLPTType: String, CaseIterable, Identifiable {
    case kanjiYomi, hyouki, goukei, bunmyaku, iikae, youhou, bunpou, kumitate, star

    var id: String { rawValue }

    /// 题目标题（会显示在题目上方）
    var title: String {
        switch self {
        case .kanjiYomi: return "問題1　漢字読み"
        case .hyouki: return L10n.tr("jLPTQuestions.fd855523", "問題2　表記")
        case .goukei: return L10n.tr("jLPTQuestions.42821730", "問題3　語形成")
        case .bunmyaku: return L10n.tr("jLPTQuestions.4084b014", "問題4　文脈規定")
        case .iikae: return "問題5　言い換え類義"
        case .youhou: return L10n.tr("jLPTQuestions.08615ab6", "問題6　用法")
        case .bunpou: return "問題7　文法形式の判断"
        case .kumitate: return L10n.tr("jLPTQuestions.c7141f61", "文の組み立て（自由排序）")
        case .star: return "問題8　文の組み立て"
        }
    }

    var emoji: String {
        switch self {
        case .kanjiYomi: return "🈁"
        case .hyouki: return "✒️"
        case .goukei: return "🧱"
        case .bunmyaku: return "🧩"
        case .iikae: return "🔁"
        case .youhou: return "🎯"
        case .bunpou: return "📐"
        case .kumitate: return "🔀"
        case .star: return "⭐️"
        }
    }

    /// 中文说明
    var detail: String {
        switch self {
        case .kanjiYomi: return L10n.tr("jLPTQuestions.bd067004", "看汉字词，选出正确的假名读音")
        case .hyouki: return L10n.tr("jLPTQuestions.00603cd3", "看假名，选出正确的汉字写法")
        case .goukei: return L10n.tr("jLPTQuestions.01c0a542", "选出正确的前缀/后缀（未・不・〜化・〜性…）")
        case .bunmyaku: return L10n.tr("jLPTQuestions.9e979e56", "根据句子意思，选出填入空格的词")
        case .iikae: return L10n.tr("jLPTQuestions.ace73fcc", "选出与划线词意思最接近的说法")
        case .youhou: return L10n.tr("jLPTQuestions.d423c17e", "四个句子里，选出用法正确的一句")
        case .bunpou: return L10n.tr("jLPTQuestions.0be97f3c", "选出填入空格的语法形式")
        case .kumitate: return L10n.tr("jLPTQuestions.a4961d78", "把打乱的词块拖成正确的句子")
        case .star: return L10n.tr("jLPTQuestions.3c95680f", "四个空格排好序，选出 ★ 处的词")
        }
    }
}

extension QuestionFactory {

    // MARK: 問題1 漢字読み

    static func kanjiYomi<R: RandomNumberGenerator>(_ v: VocabItem, _ rng: inout R) -> Question {
        let r = v.reading
        // 真题的干扰项是“很像的读音”：清浊音、促音、长音、拗音的有无
        var ds = Array(readingVariants(r).shuffled(using: &rng).prefix(3))
        for o in lib.vocabSet(v).shuffled(using: &rng) where ds.count < 3 && o.reading.count == r.count && o.reading != r && !ds.contains(o.reading) {
            ds.append(o.reading)
        }
        let sentence = v.exJa.contains(v.word) ? v.exJa.replacingOccurrences(of: v.word, with: "【\(v.word)】") : "【\(v.word)】"
        return Question(kind: .choice, skill: .kanji, itemKey: v.key, title: JLPTType.kanjiYomi.title,
                        prompt: sentence, subPrompt: L10n.tr("jLPTQuestions.34cfc27b", "【　】の言葉の読み方として最もよいものを選びなさい。"),
                        choices: ([r] + ds.prefix(3)).shuffled(using: &rng), answers: [r],
                        explanation: "\(v.word)［\(r)］\(v.meaning)\(v.exZh.isEmpty ? "" : "\n\(v.exZh)")")
    }

    /// 生成与 r 相似但不同的读音
    static func readingVariants(_ r: String) -> [String] {
        let s = Array(r)
        var out = Set<String>()
        let daku: [Character: Character] = ["か": "が", "き": "ぎ", "く": "ぐ", "け": "げ", "こ": "ご", "さ": "ざ", "し": "じ", "す": "ず", "せ": "ぜ", "そ": "ぞ",
                                            "た": "だ", "ち": "ぢ", "つ": "づ", "て": "で", "と": "ど", "は": "ば", "ひ": "び", "ふ": "ぶ", "へ": "べ", "ほ": "ぼ"]
        let undaku = Dictionary(daku.map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        let handaku: [Character: Character] = ["は": "ぱ", "ひ": "ぴ", "ふ": "ぷ", "へ": "ぺ", "ほ": "ぽ", "ば": "ぱ", "び": "ぴ", "ぶ": "ぷ", "べ": "ぺ", "ぼ": "ぽ"]
        let unhandaku: [Character: Character] = ["ぱ": "は", "ぴ": "ひ", "ぷ": "ふ", "ぺ": "へ", "ぽ": "ほ"]
        let oRow: Set<Character> = ["こ", "そ", "と", "の", "ほ", "も", "よ", "ろ", "ご", "ぞ", "ど", "ぼ", "ぽ", "ょ", "ゅ", "う", "く", "す", "つ", "ぬ", "ふ", "む", "る", "ぐ", "ず", "ぶ"]
        let tsuBefore: Set<Character> = ["か", "き", "く", "け", "こ", "さ", "し", "す", "せ", "そ", "た", "ち", "つ", "て", "と", "ぱ", "ぴ", "ぷ", "ぺ", "ぽ"]
        func put(_ a: [Character]) { let t = String(a); if t != r && !t.isEmpty { out.insert(t) } }
        for i in s.indices {
            let c = s[i]
            if let d = daku[c] { var a = s; a[i] = d; put(a) }
            if let d = undaku[c] { var a = s; a[i] = d; put(a) }
            if let d = handaku[c] { var a = s; a[i] = d; put(a) }
            if let d = unhandaku[c] { var a = s; a[i] = d; put(a) }
            if c == "っ" { var a = s; a.remove(at: i); put(a); a = s; a[i] = "つ"; put(a) }
            if i > 0, tsuBefore.contains(c), s[i - 1] != "っ", s[i - 1] != "ん", !(i >= 2 && s[i - 2] == "っ") { var a = s; a.insert("っ", at: i); put(a) }
            // 长音：去掉「う」「い」，或在 お段/う段 后补「う」
            if i > 0, c == "う" || (c == "い" && "えけせてねへめれげぜでべぺ".contains(s[i - 1])) { var a = s; a.remove(at: i); put(a) }
            if oRow.contains(c), i + 1 == s.count || s[i + 1] != "う" { var a = s; a.insert("う", at: i + 1); put(a) }
            if c == "ん", i > 0 { var a = s; a.remove(at: i); put(a) }
        }
        return Array(out)
    }

    // MARK: 問題2 表記

    /// 音读相同的汉字（用于表記题的干扰项：同音不同字最像真题）
    private static var sameOn: [Character: [Character]] = {
        var byReading: [String: Set<Character>] = [:]
        var readingsOf: [Character: [String]] = [:]
        // 汉字表里的音读 + 词汇中出现的所有汉字（用系统分词器取单字读音）
        for k in ContentLibrary.shared.kanji {
            guard let c = k.char.first else { continue }
            readingsOf[c] = k.on.split(whereSeparator: { "・、, /".contains($0) }).map { JapaneseText.toHiragana(String($0)) }.filter { !$0.isEmpty }
        }
        for c in allKanjiChars where readingsOf[c] == nil {
            let r = JapaneseText.reading(of: String(c))
            if !r.isEmpty, !JapaneseText.containsKanji(r) { readingsOf[c] = [r] }
        }
        for (c, rs) in readingsOf { for r in rs { byReading[r, default: []].insert(c) } }
        var out: [Character: [Character]] = [:]
        for (c, rs) in readingsOf {
            out[c] = Array(Set(rs.flatMap { byReading[$0] ?? [] }).subtracting([c]))
        }
        return out
    }()

    private static var allKanjiChars: [Character] = {
        var s = Set<Character>()
        for v in ContentLibrary.shared.vocab { for ch in v.word where JapaneseText.containsKanji(String(ch)) { s.insert(ch) } }
        return Array(s)
    }()

    static func hyouki<R: RandomNumberGenerator>(_ v: VocabItem, _ rng: inout R) -> Question {
        let chars = Array(v.word)
        let positions = chars.indices.filter { JapaneseText.containsKanji(String(chars[$0])) }
        var ds: [String] = []
        var tries = 0
        while ds.count < 3 && tries < 60 && !positions.isEmpty {
            tries += 1
            guard let pos = positions.randomElement(using: &rng) else { break }
            let near = sameOn[chars[pos]] ?? []
            // 优先同音字；没有时用其他常见汉字
            let pool = (near.isEmpty || tries > 30) ? allKanjiChars : near
            guard let c = pool.randomElement(using: &rng), c != chars[pos] else { continue }
            var w = chars; w[pos] = c
            let s = String(w)
            if s != v.word && !ds.contains(s) && !lib.vocabSet(v).contains(where: { $0.word == s && $0.reading == v.reading }) { ds.append(s) }
        }
        let sentence = v.exJa.contains(v.word) ? v.exJa.replacingOccurrences(of: v.word, with: "【\(v.reading)】") : "【\(v.reading)】"
        return Question(kind: .choice, skill: .kanji, itemKey: v.key, title: JLPTType.hyouki.title,
                        prompt: sentence, subPrompt: L10n.tr("jLPTQuestions.f83fae6a", "【　】の言葉を漢字で書くとき、最もよいものを選びなさい。"),
                        choices: ([v.word] + ds).shuffled(using: &rng), answers: [v.word],
                        explanation: "\(v.reading) → \(v.word)（\(v.meaning)）")
    }

    // MARK: 問題3 語形成

    static func goukei<R: RandomNumberGenerator>(_ it: JLPTChoiceItem, _ rng: inout R, level: Int = 2) -> Question {
        Question(kind: .choice, skill: .vocab, title: JLPTType.goukei.title,
                 prompt: it.s, subPrompt: L10n.tr("jLPTQuestions.1f00f97d", "（　　）に入れるのに最もよいものを選びなさい。"),
                 choices: it.c.shuffled(using: &rng), answers: [it.a],
                 explanation: "\(it.s.replacingOccurrences(of: "（　）", with: it.a))\n\(it.ex)", level: level)
    }

    // MARK: 問題4 文脈規定

    static func bunmyaku<R: RandomNumberGenerator>(_ v: VocabItem, _ rng: inout R) -> Question {
        // 干扰项：同词性、同主题（同一周）的词，其次是同词性、长度相近的词
        let ok: (VocabItem) -> Bool = { $0.id != v.id && $0.pos == v.pos && $0.word != v.word && !v.exJa.contains($0.word) && $0.meaning != v.meaning }
        let sameWeek = lib.vocabSet(v).filter { ok($0) && $0.week == v.week }.shuffled(using: &rng)
        let near = lib.vocabSet(v).filter { ok($0) && $0.week != v.week && abs($0.word.count - v.word.count) <= 1 }.shuffled(using: &rng)
        let ds = Array((sameWeek + near).map(\.word).uniqued().prefix(3))
        return Question(kind: .choice, skill: .vocab, itemKey: v.key, title: JLPTType.bunmyaku.title,
                        prompt: v.exJa.replacingOccurrences(of: v.word, with: "（　　）"),
                        subPrompt: L10n.tr("jLPTQuestions.1f00f97d", "（　　）に入れるのに最もよいものを選びなさい。"),
                        choices: ([v.word] + ds).shuffled(using: &rng), answers: [v.word],
                        explanation: "\(v.exJa)\n\(v.exZh)\n\(v.word)［\(v.reading)］\(v.meaning)")
    }

    // MARK: 問題5 言い換え類義

    static func iikae<R: RandomNumberGenerator>(_ it: JLPTChoiceItem, _ rng: inout R, level: Int = 2) -> Question {
        Question(kind: .choice, skill: .vocab, title: JLPTType.iikae.title,
                 prompt: it.s, subPrompt: L10n.tr("jLPTQuestions.aec400da", "【　】の言葉に意味が最も近いものを選びなさい。"),
                 choices: it.c.shuffled(using: &rng), answers: [it.a], explanation: it.ex, level: level)
    }

    // MARK: 問題6 用法

    static func youhou<R: RandomNumberGenerator>(_ it: JLPTUsageItem, _ rng: inout R, level: Int = 2) -> Question {
        let right = it.c[safe: it.a] ?? ""
        return Question(kind: .choice, skill: .vocab, title: JLPTType.youhou.title,
                        prompt: it.w, subPrompt: L10n.tr("jLPTQuestions.9f4d1c80", "次の言葉の使い方として最もよいものを選びなさい。（{0}）", it.r),
                        choices: it.c.shuffled(using: &rng), answers: [right],
                        explanation: L10n.tr("jLPTQuestions.5f570a43", "正确用法：{0}\n{1}", right, it.ex), level: level)
    }

    // MARK: 問題7 文法形式の判断

    static func bunpou<R: RandomNumberGenerator>(_ g: GrammarItem, _ rng: inout R) -> Question {
        let ex = g.examples[Int.random(in: 0..<max(1, g.examples.count), using: &rng) % max(1, g.examples.count)]
        let same = lib.grammarSet(g).filter { $0.id != g.id && $0.group == g.group }.shuffled(using: &rng)
        let rest = lib.grammarSet(g).filter { $0.id != g.id && $0.group != g.group }.shuffled(using: &rng)
        var ds: [String] = []
        for o in same + rest {
            guard let h = o.examples.first?.hit, h != ex.hit, !ds.contains(h), !ex.ja.contains(h) else { continue }
            ds.append(h); if ds.count == 3 { break }
        }
        return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: JLPTType.bunpou.title,
                        prompt: ex.ja.replacingOccurrences(of: ex.hit, with: "（　　）"),
                        subPrompt: L10n.tr("jLPTQuestions.1f00f97d", "（　　）に入れるのに最もよいものを選びなさい。"),
                        choices: ([ex.hit] + ds).shuffled(using: &rng), answers: [ex.hit],
                        explanation: L10n.tr("jLPTQuestions.c9b659b7", "{0}：{1}\n接续：{2}\n例：{3}\n　　{4}", g.pattern, g.meaning, g.connection, ex.ja, ex.zh))
    }

    // MARK: 文の組み立て

    /// 自由排序：把词块拖成完整句子
    static func kumitate<R: RandomNumberGenerator>(_ g: GrammarItem, _ rng: inout R) -> Question {
        let ex = g.examples[Int.random(in: 0..<max(1, g.examples.count), using: &rng) % max(1, g.examples.count)]
        let ch = JapaneseText.chunks(ex.ja, target: 5, keep: ex.hit)
        guard ch.count >= 3 else { return bunpou(g, &rng) }
        return Question(kind: .reorder, skill: .grammar, itemKey: g.key, title: JLPTType.kumitate.title,
                        prompt: ex.zh, subPrompt: L10n.tr("jLPTQuestions.85735608", "言葉を並べ替えて、正しい文を作りなさい。"), answers: [ex.ja],
                        explanation: "\(g.pattern)：\(g.meaning)\n\(ex.ja)", chunks: ch)
    }

    /// 正式考试形式：句中四个空格，排好顺序后选出 ★ 位置的词块
    static func star<R: RandomNumberGenerator>(_ g: GrammarItem, _ rng: inout R) -> Question {
        let ex = g.examples[Int.random(in: 0..<max(1, g.examples.count), using: &rng) % max(1, g.examples.count)]
        let ch = JapaneseText.chunks(ex.ja, target: 7, keep: ex.hit)
        guard ch.count >= 5 else { return kumitate(g, &rng) }
        // 选连续 4 块作为空格：句末带「。」的块留在题干里；尽量不让空格块带标点
        let hitIdx = ch.firstIndex { $0.contains(ex.hit) || ex.hit.contains($0) } ?? ch.count / 2
        let last = ch.count - 1
        let starts = (0...max(0, last - 4)).filter { s in s + 4 <= last || !"。！？".contains(ch[last].last ?? " ") }
            .filter { s in s + 4 <= ch.count }
        guard !starts.isEmpty else { return kumitate(g, &rng) }
        func score(_ s: Int) -> Int {
            let w = ch[s..<(s + 4)]
            return (w.contains { $0.contains("、") } ? 2 : 0) + ((s...(s + 3)).contains(hitIdx) ? 0 : 3) + (s == 0 ? 1 : 0)
        }
        let best = starts.map(score).min() ?? 0
        let start = starts.filter { score($0) == best }.randomElement(using: &rng) ?? starts[0]
        let blanks = Array(ch[start..<(start + 4)])
        // 四块必须互不相同，否则无法唯一确定答案
        guard Set(blanks).count == 4 else { return kumitate(g, &rng) }
        let starPos = Int.random(in: 0..<4, using: &rng)
        let head = ch[..<start].joined(), tail = ch[(start + 4)...].joined()
        let slots = (0..<4).map { $0 == starPos ? "＿★＿" : "＿＿＿" }.joined(separator: " ")
        return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: JLPTType.star.title,
                        prompt: "\(head) \(slots) \(tail)",
                        subPrompt: L10n.tr("jLPTQuestions.6edf1b84", "次の文の ★ に入る最もよいものを選びなさい。（{0}）", ex.zh),
                        choices: blanks.shuffled(using: &rng), answers: [blanks[starPos]],
                        explanation: L10n.tr("jLPTQuestions.8d6422e9", "正确顺序：{0}\n完整句子：{1}\n{2}：{3}", blanks.joined(separator: " → "), ex.ja, g.pattern, g.meaning))
    }

    // MARK: 按题型批量出题（专项练习用）

    /// 词汇池：按当前等级（80% 当前级 + 各 ≤10% 上下一级），优先已学过的词，不够时按学习顺序补足；指定 NPC 时仅限该场景
    @MainActor
    static func vocabPool(_ n: Int, where ok: (VocabItem) -> Bool) -> [VocabItem] {
        let st = UserStore.shared.state
        let inScene = lib.vocab.filter { ok($0) && Planner.sceneOK($0.week) }
        let fit = inScene.filter { Planner.levelOK($0.jlpt) }
        let base = fit.isEmpty ? inScene : fit
        let learned = base.filter { st.cards[$0.key] != nil }.shuffled()
        let rest = Planner.vocabOrder.compactMap { lib.vocabItem($0) }.filter { ok($0) && st.cards[$0.key] == nil }
        let combined = learned + rest
        return Array(Planner.interleaveByLevel(combined, jlpt: \.jlpt).prefix(n))
    }

    @MainActor
    static func grammarPool(_ n: Int) -> [GrammarItem] {
        let st = UserStore.shared.state
        let inScene = lib.grammar.filter { !$0.examples.isEmpty && Planner.sceneOK($0.week) }
        let fit = inScene.filter { Planner.levelOK($0.jlpt) }
        let base = fit.isEmpty ? inScene : fit
        let learned = base.filter { st.cards[$0.key] != nil }.shuffled()
        let rest = Planner.grammarOrder.compactMap { lib.grammarItem($0) }.filter { st.cards[$0.key] == nil && !$0.examples.isEmpty }
        let combined = learned + rest
        return Array(Planner.interleaveByLevel(combined, jlpt: \.jlpt).prefix(n))
    }

    @MainActor
    static func drill(_ type: JLPTType, count n: Int) -> [Question] {
        var rng = SystemRandomNumberGenerator()
        let withKanjiInEx: (VocabItem) -> Bool = { JapaneseText.containsKanji($0.word) && $0.exJa.contains($0.word) }
        let lv = Planner.learnerLevel
        switch type {
        case .kanjiYomi: return vocabPool(n, where: withKanjiInEx).map { kanjiYomi($0, &rng) }
        case .hyouki: return vocabPool(n, where: withKanjiInEx).map { hyouki($0, &rng) }
        case .bunmyaku: return vocabPool(n, where: { $0.exJa.contains($0.word) }).map { bunmyaku($0, &rng) }
        case .goukei:
            return Array(lib.jlpt.goukei.shuffled().lazy.map { goukei($0, &rng, level: 2) }.filter { Planner.questionSceneOK($0) }.prefix(n))
        case .iikae:
            if lv >= 3 && !lib.n3.jlpt.iikae.isEmpty {
                let n2Cap = max(0, n / 10)
                let n3Part = Array(lib.n3.jlpt.iikae.shuffled().lazy.map { iikae($0, &rng, level: 3) }.filter { Planner.questionSceneOK($0) }.prefix(n - n2Cap))
                let n2Part = Array(lib.jlpt.iikae.shuffled().lazy.map { iikae($0, &rng, level: 2) }.filter { Planner.questionSceneOK($0) }.prefix(n2Cap))
                return (n3Part + n2Part).shuffled(using: &rng)
            }
            return Array(lib.jlpt.iikae.shuffled().lazy.map { iikae($0, &rng, level: 2) }.filter { Planner.questionSceneOK($0) }.prefix(n))
        case .youhou:
            if lv >= 3 && !lib.n3.jlpt.youhou.isEmpty {
                let n2Cap = max(0, n / 10)
                let n3Part = Array(lib.n3.jlpt.youhou.shuffled().lazy.map { youhou($0, &rng, level: 3) }.filter { Planner.questionSceneOK($0) }.prefix(n - n2Cap))
                let n2Part = Array(lib.jlpt.youhou.shuffled().lazy.map { youhou($0, &rng, level: 2) }.filter { Planner.questionSceneOK($0) }.prefix(n2Cap))
                return (n3Part + n2Part).shuffled(using: &rng)
            }
            return Array(lib.jlpt.youhou.shuffled().lazy.map { youhou($0, &rng, level: 2) }.filter { Planner.questionSceneOK($0) }.prefix(n))
        case .bunpou: return grammarPool(n).map { bunpou($0, &rng) }
        case .kumitate: return grammarPool(n).map { kumitate($0, &rng) }
        case .star: return grammarPool(n).map { star($0, &rng) }
        }
    }
}
