import Foundation

enum QKind: String {
    case choice          // 选择
    case input           // 输入（读音/汉字/填空/敬语）
    case reorder         // 句子重组
    case match           // 连连看
    case translateZhJa   // 汉译日
    case translateJaZh   // 日译汉
    case listen          // 听力选择
    case dictation       // 听写
    case errorFix        // 改错
    case speak           // 口语跟读（发音评测）
}

struct MatchPair: Hashable { let left: String; let right: String }

struct Question: Identifiable {
    var id = UUID()
    var kind: QKind
    var skill: Skill
    var itemKey: String? = nil
    var title: String
    var prompt: String
    var subPrompt: String = ""
    var hint: String = ""
    var choices: [String] = []
    var answers: [String] = []
    var explanation: String = ""
    var chunks: [String] = []
    var pairs: [MatchPair] = []
    var audio: [ListeningLine] = []
    var audioSeed: String = ""
    var requiredPattern: String = ""
    var reference: String = ""
    var placeholder: String = L10n.tr("questions.6bab8d33", "用日语输入法输入答案")
    var xp: Int = 10
    /// JLPT 级别（2/3）；为 nil 时按 itemKey 推断，仍推断不出则视为 N2
    var level: Int? = nil
    /// 显式指定的场景编号（1〜9），供无 itemKey 的练习题（如格助词）保留原句场景
    var explicitSceneWeek: Int? = nil
}

extension Question {
    /// 题目上显示的级别标签；摘句不显示
    var levelTag: String? {
        if itemKey?.hasPrefix("s:") == true { return nil }
        return "N\(level ?? ContentLibrary.shared.level(forKey: itemKey) ?? 2)"
    }

    /// 这道题所属的生活场景（1〜9）；用于匹配对应的场景 NPC 和背景
    var sceneWeek: Int? {
        let lib = ContentLibrary.shared
        let w: Int?
        if let wk = explicitSceneWeek {
            w = wk
        } else if let k = itemKey,
                  let wk = lib.vocabItem(k)?.week ?? lib.grammarItem(k)?.week ?? lib.kanjiItem(k)?.week {
            w = wk
        } else if !audioSeed.isEmpty,
                  let l = lib.listening.first(where: { $0.id == audioSeed }) {
            w = l.week
        } else if !pairs.isEmpty,
                  let wk = pairs.lazy.compactMap({ p in lib.vocab.first(where: { $0.word == p.left })?.week }).first {
            w = wk
        } else {
            let text = prompt + " " + subPrompt
            if text.contains("社長") || text.contains("部長") || text.contains("課長") || text.contains("会社") || text.contains("会議") || text.contains("取引先") {
                w = 7
            } else if text.contains("医者") || text.contains("患者") || text.contains("病院") || text.contains("診察") || text.contains("症状") {
                w = 9
            } else if text.contains("先生") || text.contains("学校") || text.contains("授業") || text.contains("宿題") {
                w = 3
            } else if text.contains("コンビニ") || text.contains("レジ") || text.contains("シフト") {
                w = 4
            } else if text.contains("メニュー") || text.contains("注文") || text.contains("レストラン") {
                w = 5
            } else if text.contains("役所") || text.contains("住民票") || text.contains("手続き") || text.contains("届出") {
                w = 6
            } else if text.contains("試着") || text.contains("セール") || text.contains("返品") || text.contains("買い物") {
                w = 8
            } else if text.contains("ゴミ") || text.contains("町内") || text.contains("ご近所") {
                w = 2
            } else if text.contains("家族") || text.contains("家事") || text.contains("洗濯") || text.contains("掃除") || text.contains("料理") || text.contains("台所") || text.contains("帰宅") || text.contains("夕飯") || text.contains("晩ご飯") || text.contains("朝ご飯") {
                w = 1
            } else if let ans = answers.first, !ans.isEmpty,
                      let wk = lib.vocab.first(where: { $0.word == ans || $0.word == prompt })?.week {
                w = wk
            } else if title.hasPrefix("問題") || title.hasPrefix(L10n.tr("planner.b633603b", "問題")) {
                w = 3
            } else if skill == .translation {
                w = 7
            } else {
                w = nil
            }
        }
        guard let w, (1...9).contains(w) else { return nil }
        return w
    }
}

extension Question {
    /// 判断“是不是同一道题”用的指纹：题型 + 题干 + 答案
    var signature: String { "\(kind.rawValue)|\(title)|\(prompt)|\(answers.first ?? reference)|\(pairs.map(\.left).joined())" }

    /// 粗估作答时间（秒）：用来把每一关切成差不多长
    var estSeconds: Int {
        let audioChars = audio.reduce(0) { $0 + $1.text.count }
        switch kind {
        case .choice:
            // 选项/题干是长句时要多读一会儿
            let longest = choices.map(\.count).max() ?? 0
            return 10 + min(25, (prompt.count + longest * 2) / 12)
        case .input: return 20
        case .dictation: return 22
        case .reorder: return 18 + chunks.count * 3
        case .match: return 12 + pairs.count * 6
        case .translateZhJa: return 70
        case .translateJaZh: return 55
        case .errorFix: return 45
        case .speak: return 25
        case .listen: return 15 + audioChars * 3 / 10   // 约 6 字/秒，多半会重听一遍
        }
    }
}

/// 最近做过的题（按指纹记时间）：出题时把做过的往后放
@MainActor
enum RecentQuestions {
    private static let key = "recentQuestions"
    private static var cache: [String: Double]? = nil

    private static var all: [String: Double] {
        if let c = cache { return c }
        let d = (UserDefaults.standard.dictionary(forKey: key) as? [String: Double]) ?? [:]
        cache = d
        return d
    }

    static func note(_ q: Question) {
        var d = all
        let now = Date().timeIntervalSince1970
        d[q.signature] = now
        if d.count > 1500 {   // 只留最近 7 天、最多 1500 条
            d = d.filter { now - $0.value < 7 * 86400 }
            if d.count > 1500 { d = Dictionary(uniqueKeysWithValues: d.sorted { $0.value > $1.value }.prefix(1200).map { ($0.key, $0.value) }) }
        }
        cache = d
        UserDefaults.standard.set(d, forKey: key)
    }

    static func lastSeen(_ q: Question) -> Date? {
        all[q.signature].map { Date(timeIntervalSince1970: $0) }
    }

    static func isRecent(_ q: Question, hours: Double = 20) -> Bool {
        guard let d = lastSeen(q) else { return false }
        return Date().timeIntervalSince(d) < hours * 3600
    }
}

extension Question {
    /// 用于“显示答案”和错题记录的正确答案文字
    var answerText: String {
        switch kind {
        case .match: return pairs.map { "\($0.left)＝\($0.right)" }.joined(separator: "　")
        case .reorder: return chunks.joined()
        case .translateZhJa, .translateJaZh, .errorFix: return reference.isEmpty ? (answers.first ?? "") : reference
        default:
            let a = answers.first ?? reference
            return answers.count > 1 && kind == .input ? answers.uniqued().joined(separator: " / ") : a
        }
    }

    /// 从错题记录还原成可重做的题目
    init(record m: MistakeRecord) {
        self.init(kind: QKind(rawValue: m.kind) ?? .choice, skill: m.skill, itemKey: m.itemKey, title: m.title,
                  prompt: m.prompt, subPrompt: m.subPrompt, choices: m.choices.shuffled(), answers: m.answers,
                  explanation: m.explanation, chunks: m.chunks, audio: m.audio, audioSeed: m.prompt, reference: m.reference)
    }
}

struct Verdict {
    var ok: Bool
    var score: Int? = nil
    var feedback: String = ""
    var corrected: String = ""
    /// 对了，但借助了提示 / 自评改判 / 离线模糊判对：记忆曲线按“困难”算，宁可多出现一次
    var assisted: Bool = false
    var rating: Rating { ok ? (assisted ? .hard : .good) : .again }
}

// MARK: - 出题工厂

enum QuestionFactory {
    static var lib: ContentLibrary { .shared }

    // MARK: 词汇

    static func vocab(_ v: VocabItem, mastery: Int, listeningOK: Bool) -> Question {
        var options: [Int] = [0]
        let kanji = JapaneseText.containsKanji(v.word), inEx = !v.exJa.isEmpty && v.exJa.contains(v.word)
        if kanji { options.append(1) }
        // N2 正式题型：漢字読み・表記（带例句语境）、文脈規定
        if kanji && inEx { options += [8, 8, 9] }
        if mastery >= 1 && inEx { options += [10, 10] }
        if mastery >= 1 {
            if !v.exJa.isEmpty && v.exJa.contains(v.word) { options.append(2) }
            if JapaneseText.containsKanji(v.word) { options.append(1) }
            if listeningOK { options.append(6) }
        }
        if mastery >= 2 {
            options.append(4)
            if !v.exJa.isEmpty && v.exJa.contains(v.word) { options += [2, 5] }
        }
        if mastery == 0 { options += [0, 7] }
        // 扩展题型：例句理解、○×、拼词、送假名、例句重组、听音选词等
        options += mastery == 0 ? [11, 12, 13] : [11, 13, 14, 15, 16, 19, 12]
        if listeningOK && mastery >= 1 { options += [17, 18] }
        // 口语：读例句 / 读单词（多邻国式跟读，按发音打分）
        if Speaking.enabled {
            if mastery >= 1 && inEx && v.exJa.count <= 40 { options += [20, 20] }
            else if mastery == 0 { options.append(21) }
        }
        var rng = SystemRandomNumberGenerator()
        let pick = options.randomElement()!
        if pick == 20 {
            return speak(v.exJa, zh: v.exZh, skill: .vocab, key: v.key, title: L10n.tr("planner.29d8eab7", "口语 · 读句子"),
                         explanation: L10n.tr("planner.29475b53", "{0}［{1}］{2}\n例：{3}\n　　{4}", v.word, v.reading, v.meaning, v.exJa, v.exZh))
        }
        if pick == 21 {
            return speak(v.word, zh: "\(v.reading)　\(v.meaning)", skill: .vocab, key: v.key, title: L10n.tr("questions.f58bab1e", "口语 · 读单词"),
                         explanation: "\(v.word)［\(v.reading)］\(v.meaning)")
        }
        if pick >= 11 {
            let t: ExtraType
            switch pick {
            case 11: t = .trueFalseWord
            case 12: t = .kanaSpell
            case 13: t = .sentenceMeaning
            case 14: t = .okurigana
            case 15: t = .exampleReorder
            case 16: t = .jaSentenceChoice
            case 17: t = .listenWord
            case 18: t = .listenSentence
            default: t = .wordFromDefinition
            }
            if let q = extraVocab(t, v) { return q }
        }
        switch pick {
        case 8: return kanjiYomi(v, &rng)
        case 9: return hyouki(v, &rng)
        case 10: return bunmyaku(v, &rng)
        case 1: // 读音输入
            return writeKana(v)
        case 2: // 语境填空（无选项）
            let blank = v.exJa.replacingOccurrences(of: v.word, with: "（　　）")
            return Question(kind: .input, skill: .vocab, itemKey: v.key, title: L10n.tr("questions.0f2e0825", "语境填空"),
                            prompt: blank, subPrompt: v.exZh, hint: L10n.tr("questions.79b3ef8f", "提示：{0}，读作 {1}……", v.meaning, String(v.reading.prefix(1))),
                            answers: [v.word, v.reading], explanation: "\(v.exJa)\n\(v.word)［\(v.reading)］\(v.meaning)", xp: 14)
        case 4: // 中→日 单词
            return Question(kind: .input, skill: .vocab, itemKey: v.key, title: L10n.tr("questions.b62a88ac", "说日语"),
                            prompt: v.meaning, subPrompt: L10n.tr("questions.44315f92", "用日语怎么说？（汉字或假名均可）"),
                            answers: [v.word, v.reading], explanation: "\(v.word)［\(v.reading)］", xp: 12)
        case 5: // 例句汉译日
            return Question(kind: .translateZhJa, skill: .translation, itemKey: v.key, title: L10n.tr("questions.70f7e399", "汉译日"),
                            prompt: v.exZh, subPrompt: L10n.tr("questions.30c52ea5", "必须使用：{0}", v.word), hint: "\(v.word)［\(v.reading)］",
                            requiredPattern: v.word, reference: v.exJa, placeholder: L10n.tr("questions.f42eca43", "输入日语译文"), xp: 20)
        case 6: // 听写
            let npc = Cast.host(scene: v.week)
            return Question(kind: .dictation, skill: .listening, itemKey: v.key, title: L10n.tr("planner.3dcf3e99", "听写"),
                            prompt: L10n.tr("planner.9fe3957b", "听发音，写出这个词"), subPrompt: L10n.tr("moreQuestions.26a37f6e", "汉字或假名均可"),
                            answers: [v.word, v.reading], explanation: "\(v.word)［\(v.reading)］\(v.meaning)",
                            audio: [ListeningLine(speaker: npc.voiceSpeaker, text: v.word, voice: npc.id)], audioSeed: v.id, xp: 12)
        case 7: // 中→日 选择
            let ds = distractVocab(v, n: 3).map(\.word)
            return Question(kind: .choice, skill: .vocab, itemKey: v.key, title: L10n.tr("questions.910ad1af", "选出对应的日语"),
                            prompt: v.meaning, choices: ([v.word] + ds).shuffled(), answers: [v.word],
                            explanation: "\(v.word)［\(v.reading)］\(v.meaning)")
        default: // 日→中 选择
            let ds = distractVocab(v, n: 3).map(\.meaning)
            return Question(kind: .choice, skill: .vocab, itemKey: v.key, title: L10n.tr("questions.671107db", "词义选择"),
                            prompt: v.word, subPrompt: mastery == 0 && JapaneseText.containsKanji(v.word) ? v.reading : "",
                            choices: ([v.meaning] + ds).shuffled(), answers: [v.meaning],
                            explanation: "\(v.word)［\(v.reading)］\(v.meaning)\(v.exJa.isEmpty ? "" : L10n.tr("questions.71531e80", "\n例：{0}\n　　{1}", v.exJa, v.exZh))")
        }
    }

    /// 口语跟读题
    static func speak(_ text: String, zh: String, skill: Skill, key: String?, title: String, explanation: String) -> Question {
        Question(kind: .speak, skill: skill, itemKey: key, title: title, prompt: text, subPrompt: zh,
                 answers: [text], explanation: explanation, reference: text, xp: 15)
    }

    /// 写假名：看汉字词，输入读音
    static func writeKana(_ v: VocabItem) -> Question {
        Question(kind: .input, skill: .vocab, itemKey: v.key, title: L10n.tr("questions.03a1876b", "读音输入"),
                 prompt: v.word, subPrompt: L10n.tr("questions.93c17ebf", "这个词怎么读？用假名输入（{0}）", v.meaning),
                 answers: [v.reading], explanation: "\(v.word)［\(v.reading)］\(v.meaning)\(v.exJa.isEmpty ? "" : L10n.tr("questions.aa6bb183", "\n例：{0}", v.exJa))",
                 placeholder: L10n.tr("questions.5973d2aa", "例：かくだい（也可以输入罗马字）"))
    }

    static func distractVocab(_ v: VocabItem, n: Int) -> [VocabItem] {
        let same = lib.vocabSet(v).filter { $0.id != v.id && $0.pos == v.pos && $0.meaning != v.meaning }
        let pool = same.count >= n ? same : lib.vocabSet(v).filter { $0.id != v.id }
        return Array(pool.shuffled().prefix(n))
    }

    /// 同读音/形近的读音干扰
    static func readingChoice(_ v: VocabItem) -> Question {
        var ds = Set<String>()
        let r = v.reading
        let swaps: [(String, String)] = [("う", ""), ("っ", "つ"), ("つ", "っ"), ("ょう", "よう"), ("ゅう", "ゆう"), ("ぱ", "は"), ("ぽ", "ほ"),
                                         ("が", "か"), ("ざ", "さ"), ("じ", "し"), ("ど", "と"), ("ば", "は"), ("ぶ", "ふ"), ("ご", "こ"), ("ぞ", "そ"), ("ちょう", "しょう"), ("せい", "しょう")]
        for (a, b) in swaps.shuffled() where r.contains(a) {
            ds.insert(r.replacingOccurrences(of: a, with: b, options: [], range: r.range(of: a)))
            if ds.count >= 3 { break }
        }
        for o in distractVocab(v, n: 6) where ds.count < 3 { ds.insert(o.reading) }
        ds.remove(r)
        return Question(kind: .choice, skill: .kanji, itemKey: v.key, title: L10n.tr("questions.38dddcde", "读音判断"),
                        prompt: v.word, choices: ([r] + Array(ds.prefix(3))).shuffled(), answers: [r],
                        explanation: "\(v.word)［\(r)］\(v.meaning)")
    }

    // MARK: 汉字

    static func kanji(_ k: KanjiItem, mastery: Int) -> Question {
        // 约四成概率出扩展题型：部件拼字、音读选择、汉字填空
        if Double.random(in: 0...1) < 0.4 {
            let makers: [(KanjiItem) -> Question?] = mastery == 0 ? [partsToKanji, kanjiBlank] : [partsToKanji, onReading, kanjiBlank]
            if let q = makers.randomElement()!(k) { return q }
        }
        let w = k.words.randomElement() ?? KanjiWord(word: k.char, reading: k.on, meaning: k.meaning)
        switch [0, 1, 1, 3].prefix(mastery >= 1 ? 4 : 2).randomElement()! {
        case 0:
            let ds = lib.kanjiSet(k).filter { $0.char != k.char }.shuffled().prefix(3).map(\.meaning)
            return Question(kind: .choice, skill: .kanji, itemKey: k.key, title: L10n.tr("questions.812897a2", "汉字含义"),
                            prompt: k.char, subPrompt: L10n.tr("questions.01de5b04", "音：{0}　训：{1}", k.on.isEmpty ? "—" : k.on, k.kun.isEmpty ? "—" : k.kun),
                            choices: ([k.meaning] + ds).shuffled(), answers: [k.meaning],
                            explanation: "\(k.char)：\(k.meaning)\n\(k.words.map { "\($0.word)［\($0.reading)］\($0.meaning)" }.joined(separator: "\n"))")
        case 1:
            return Question(kind: .input, skill: .kanji, itemKey: k.key, title: L10n.tr("questions.8ceb2290", "汉字词读音"),
                            prompt: w.word, subPrompt: L10n.tr("questions.11d3d36c", "用假名写出读音（{0}）", w.meaning), answers: [w.reading],
                            explanation: "\(w.word)［\(w.reading)］\(w.meaning)")
        default:
            let others = lib.kanjiSet(k).filter { $0.char != k.char }.shuffled().prefix(3)
            let opts = ([w.word] + others.compactMap { o in
                w.word.replacingOccurrences(of: k.char, with: o.char)
            }).uniqued()
            return Question(kind: .choice, skill: .kanji, itemKey: k.key, title: L10n.tr("questions.c838d10b", "形近字找茬"),
                            prompt: w.reading, subPrompt: L10n.tr("questions.e00ead94", "哪个写法正确？（{0}）", w.meaning),
                            choices: opts.shuffled(), answers: [w.word],
                            explanation: "\(w.word)［\(w.reading)］：\(k.char) = \(k.meaning)")
        }
    }

    // MARK: 语法

    static func grammar(_ g: GrammarItem, mastery: Int, listeningOK: Bool = false) -> Question {
        guard let ex = g.examples.randomElement() else {
            return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: L10n.tr("questions.b3e49bde", "语法"), prompt: g.pattern,
                            choices: [g.meaning], answers: [g.meaning])
        }
        var options = [0, 0]
        if mastery >= 1 { options += [1, 2, 6] }
        if mastery >= 2 { options += [3, 4, 2] }
        if g.mistake != nil && mastery >= 1 { options.append(5) }
        if mastery == 0 { options.append(1) }
        let explain = L10n.tr("questions.ee3341ad", "{0}：{1}\n接续：{2}\n{3}\n例：{4}\n　　{5}", g.pattern, g.meaning, g.connection, g.nuance, ex.ja, ex.zh)
        // 扩展题型：例句理解、○×、听句辨语法
        options += [7, 8]
        if mastery >= 1 && listeningOK { options.append(9) }
        if mastery >= 1 && Speaking.enabled && ex.ja.count <= 45 { options += [10, 10] }
        let pick = options.randomElement()!
        switch pick {
        case 10: return speak(ex.ja, zh: ex.zh, skill: .grammar, key: g.key, title: L10n.tr("planner.29d8eab7", "口语 · 读句子"), explanation: explain)
        case 7: if let q = grammarSentenceMeaning(g) { return q }
        case 8: return trueFalseGrammar(g)
        case 9: if let q = listenGrammar(g) { return q }
        default: break
        }
        switch pick {
        case 1: // 句子重组
            let ch = JapaneseText.chunks(ex.ja, target: 5, keep: ex.hit)
            if ch.count >= 3 {
                return Question(kind: .reorder, skill: .grammar, itemKey: g.key, title: L10n.tr("questions.64b0b329", "句子重组"),
                                prompt: ex.zh, subPrompt: L10n.tr("questions.a7ff3cb7", "把词块排成正确的句子"), answers: [ex.ja],
                                explanation: explain, chunks: ch, xp: 14)
            }
            fallthrough
        case 2: // 语法填空（输入）
            let blank = ex.ja.replacingOccurrences(of: ex.hit, with: "（　　）")
            return Question(kind: .input, skill: .grammar, itemKey: g.key, title: L10n.tr("questions.d7c83a50", "语法填空"),
                            prompt: blank, subPrompt: ex.zh, hint: L10n.tr("questions.05375201", "提示：{0}（{1}）", g.pattern, g.meaning),
                            answers: [ex.hit], explanation: explain, placeholder: L10n.tr("questions.88b503fb", "填入空格部分"), xp: 14)
        case 3: // 汉译日（指定语法）
            return grammarZhJa(g, ex)!
        case 4: // 日译汉
            return grammarJaZh(g, ex)!
        case 5: // 改错
            return grammarErrorFix(g, ex)!
        case 6: // 语义选择
            let ds = similarGrammar(g, n: 3).map(\.meaning)
            return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: L10n.tr("questions.060c0192", "语法含义"),
                            prompt: g.pattern, subPrompt: ex.ja,
                            choices: ([g.meaning] + ds).shuffled(), answers: [g.meaning], explanation: explain)
        default: // 语法选择填空
            let blank = ex.ja.replacingOccurrences(of: ex.hit, with: "（　　）")
            // 干扰项排除意思相同的近义语法，并始终给出中文句意，避免出现两个都对的选项
            let ds = similarGrammar(g, n: 8).filter { $0.meaning != g.meaning }
                .compactMap { $0.examples.first?.hit }.filter { $0 != ex.hit && !ex.ja.contains($0) }
            return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: L10n.tr("questions.3577c7c0", "语法选择"),
                            prompt: blank, subPrompt: ex.zh,
                            choices: ([ex.hit] + ds.prefix(3)).uniqued().shuffled(), answers: [ex.hit], explanation: explain)
        }
    }

    // MARK: 固定题型（翻译工坊直接调用，避免随机抽题后被过滤为空）

    static func grammarZhJa(_ g: GrammarItem, _ example: GrammarExample? = nil) -> Question? {
        guard let ex = example ?? g.examples.filter({ !$0.zh.isEmpty }).randomElement() else { return nil }
        return Question(kind: .translateZhJa, skill: .translation, itemKey: g.key, title: L10n.tr("questions.70f7e399", "汉译日"),
                        prompt: ex.zh, subPrompt: L10n.tr("questions.376cb60c", "必须使用语法：{0}", g.pattern), hint: L10n.tr("questions.84975bd0", "接续：{0}", g.connection),
                        requiredPattern: g.pattern, reference: ex.ja, placeholder: L10n.tr("questions.f42eca43", "输入日语译文"), xp: 22)
    }

    static func grammarJaZh(_ g: GrammarItem, _ example: GrammarExample? = nil) -> Question? {
        guard let ex = example ?? g.examples.randomElement() else { return nil }
        return Question(kind: .translateJaZh, skill: .translation, itemKey: g.key, title: L10n.tr("questions.7351aa6a", "日译汉"),
                        prompt: ex.ja, subPrompt: L10n.tr("questions.c5eafe38", "翻译成中文，注意「{0}」的语感", g.pattern),
                        requiredPattern: g.pattern, reference: ex.zh, placeholder: L10n.tr("questions.09c48afe", "输入中文译文"), xp: 18)
    }

    static func grammarReorder(_ g: GrammarItem, _ example: GrammarExample? = nil) -> Question? {
        guard let ex = example ?? g.examples.filter({ !$0.zh.isEmpty }).randomElement() else { return nil }
        let ch = JapaneseText.chunks(ex.ja, target: 5, keep: ex.hit)
        guard ch.count >= 3 else { return nil }
        let explain = L10n.tr("questions.ee3341ad", "{0}：{1}\n接续：{2}\n{3}\n例：{4}\n　　{5}", g.pattern, g.meaning, g.connection, g.nuance, ex.ja, ex.zh)
        return Question(kind: .reorder, skill: .grammar, itemKey: g.key, title: L10n.tr("questions.64b0b329", "句子重组"),
                        prompt: ex.zh, subPrompt: L10n.tr("questions.a7ff3cb7", "把词块排成正确的句子"), answers: [ex.ja],
                        explanation: explain, chunks: ch, xp: 14)
    }

    static func grammarErrorFix(_ g: GrammarItem, _ example: GrammarExample? = nil) -> Question? {
        guard let m = g.mistake, let ex = example ?? g.examples.randomElement() else { return nil }
        let explain = L10n.tr("questions.ee3341ad", "{0}：{1}\n接续：{2}\n{3}\n例：{4}\n　　{5}", g.pattern, g.meaning, g.connection, g.nuance, ex.ja, ex.zh)
        return Question(kind: .errorFix, skill: .grammar, itemKey: g.key, title: L10n.tr("questions.f8fdc246", "改错题"),
                        prompt: m.wrong, subPrompt: L10n.tr("questions.16447276", "这句话有一处语法错误，请改写成正确的句子"),
                        answers: [m.right], explanation: L10n.tr("questions.b76077d0", "正：{0}\n{1}\n\n{2}", m.right, m.note, explain),
                        reference: m.right, placeholder: L10n.tr("questions.65170ce7", "输入改正后的整句"), xp: 18)
    }

    static func vocabZhJa(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, !v.exZh.isEmpty else { return nil }
        return Question(kind: .translateZhJa, skill: .translation, itemKey: v.key, title: L10n.tr("questions.70f7e399", "汉译日"),
                        prompt: v.exZh, subPrompt: L10n.tr("questions.30c52ea5", "必须使用：{0}", v.word), hint: "\(v.word)［\(v.reading)］",
                        requiredPattern: v.word, reference: v.exJa, placeholder: L10n.tr("questions.f42eca43", "输入日语译文"), xp: 20)
    }

    /// 易混辨析：同组（如「判断·推测」）的语法放在一起，选出句子里该用哪一个
    static func grammarContrast(_ g: GrammarItem) -> Question? {
        guard let ex = g.examples.randomElement() else { return nil }
        let others = lib.grammarSet(g).filter { $0.id != g.id && $0.group == g.group }.shuffled()
        let ds = others.compactMap { $0.examples.first?.hit }.filter { $0 != ex.hit }.uniqued()
        guard ds.count >= 2 else { return nil }
        let explain = L10n.tr("questions.07a8a0d3", "{0}：{1}\n接续：{2}\n{3}\n例：{4}\n　　{5}\n\n同组易混：", g.pattern, g.meaning, g.connection, g.nuance, ex.ja, ex.zh) +
            others.prefix(3).map { "\($0.pattern)（\($0.meaning)）" }.joined(separator: "、")
        return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: L10n.tr("questions.923ff2e2", "易混辨析"),
                        prompt: ex.ja.replacingOccurrences(of: ex.hit, with: "（　　）"), subPrompt: ex.zh,
                        choices: ([ex.hit] + ds.prefix(3)).shuffled(), answers: [ex.hit], explanation: explain, xp: 14)
    }

    static func similarGrammar(_ g: GrammarItem, n: Int) -> [GrammarItem] {
        let same = lib.grammarSet(g).filter { $0.id != g.id && $0.group == g.group }.shuffled()
        let rest = lib.grammarSet(g).filter { $0.id != g.id && $0.group != g.group }.shuffled()
        return Array((same + rest).prefix(n))
    }

    // MARK: 其他

    static func match(_ items: [VocabItem]) -> Question {
        let topLevel = Dictionary(grouping: items.prefix(5), by: \.jlpt).max { $0.value.count < $1.value.count }?.key
        return Question(kind: .match, skill: .vocab, title: L10n.tr("questions.4b68f13a", "词汇连连看"), prompt: L10n.tr("questions.bc39451f", "把日语和中文配对"),
                        pairs: items.prefix(5).map { MatchPair(left: $0.word, right: $0.meaning) }, xp: 15, level: topLevel)
    }

    static func keigo(_ k: KeigoItem) -> Question {
        Question(kind: .input, skill: .translation, title: L10n.tr("questions.6357409d", "敬语转换"),
                 prompt: k.plain, subPrompt: L10n.tr("questions.fd128cf4", "改为「{0}」表达", k.target), answers: k.answers,
                 explanation: "\(k.answers.joined(separator: " / "))\n\(k.note)", placeholder: L10n.tr("questions.b0cc4be6", "输入敬语形式"), xp: 14)
    }

    static func listening(_ l: ListeningItem) -> Question {
        Question(kind: .listen, skill: .listening, title: L10n.tr("questions.4a695f57", "听力 · {0}", l.kind), prompt: l.question,
                 choices: l.choices.shuffled(), answers: [l.choices[safe: l.answer] ?? ""],
                 explanation: L10n.tr("questions.36a52618", "{0}\n\n【原文】\n{1}\n\n【译文】\n{2}", l.explain, l.lines.map { "\($0.speaker == "N" ? "" : $0.speaker + "：")\($0.text)" }.joined(separator: "\n"), l.translation),
                 audio: l.lines, audioSeed: l.id, xp: 20, level: l.jlpt)
    }

    static func readingQuestion(_ p: ReadingPassage, _ i: Int) -> Question {
        let q = p.questions[i]
        return Question(kind: .choice, skill: .reading, title: L10n.tr("questions.8bd38d27", "阅读理解"), prompt: q.q, choices: q.choices.shuffled(),
                        answers: [q.choices[safe: q.answer] ?? ""], explanation: q.explain, xp: 18, level: p.jlpt)
    }
}

// MARK: - 判分

enum Checker {
    static func check(_ q: Question, input: String) -> Verdict {
        switch q.kind {
        case .choice, .listen:
            let ok = q.answers.contains(input)
            return Verdict(ok: ok, feedback: ok ? "" : L10n.tr("questions.4d66f1cf", "正确答案：{0}", q.answers.first ?? ""))
        case .input, .dictation:
            let u = JapaneseText.normalize(JapaneseText.romajiToHiragana(input))
            let ok = q.answers.contains { JapaneseText.normalize($0) == u }
            if !ok, q.skill == .kanji || q.title == L10n.tr("questions.cc0229e2", "汉字书写"),
               q.answers.contains(where: { JapaneseText.normalize(JapaneseText.reading(of: $0)) == u }) {
                return Verdict(ok: false, feedback: L10n.tr("questions.c1af6776", "读音对了，但要写成汉字：{0}", q.answers.first ?? ""))
            }
            return Verdict(ok: ok, feedback: ok ? "" : L10n.tr("questions.4d66f1cf", "正确答案：{0}", q.answers.joined(separator: " / ")))
        case .reorder:
            let ok = JapaneseText.normalize(input) == JapaneseText.normalize(q.chunks.joined())
            return Verdict(ok: ok, feedback: ok ? "" : L10n.tr("questions.b15e03f8", "正确顺序：{0}", q.chunks.joined(separator: " / ")))
        case .match, .speak:
            return Verdict(ok: input == "ok")
        case .errorFix, .translateZhJa, .translateJaZh:
            return offlineTranslation(q, input: input)
        }
    }

    /// 无 AI 时的离线评估
    static func offlineTranslation(_ q: Question, input: String) -> Verdict {
        if q.kind == .errorFix { return offlineErrorFix(q, input: input) }
        if q.kind == .translateZhJa { return offlineZhJa(q, input: input) }
        // 三种相似度取最大：表层字符、假名读音、词语覆盖率（容许语序/敬语变化等不同说法）
        let surface = JapaneseText.similarity(input, q.reference)
        let readSim = JapaneseText.similarity(JapaneseText.reading(of: input), JapaneseText.reading(of: q.reference))
        let tok: (String) -> Set<String> = { s in
            Set(JapaneseText.tokenize(s).map { JapaneseText.normalize(JapaneseText.reading(of: $0)) }.filter { $0.count >= 2 })   // 过滤单字助词
        }
        let refT = tok(q.reference), inT = tok(input)
        // 参考答案实词的召回率；回答过长时按比例惩罚，防止堆词
        let padding = inT.count > refT.count * 2 ? Double(refT.count * 2) / Double(inT.count) : 1
        let overlap = refT.isEmpty ? 0 : Double(refT.intersection(inT).count) / Double(refT.count) * padding
        let sim = max(surface, readSim, overlap)
        var usesPattern = true
        if q.kind == .translateZhJa, !q.requiredPattern.isEmpty {
            let core = q.requiredPattern.replacingOccurrences(of: "～", with: "").replacingOccurrences(of: "〜", with: "")
                .components(separatedBy: CharacterSet(charactersIn: "/／・（）()"))
                .first ?? ""
            let key = String(core.prefix(3))
            usesPattern = key.isEmpty || JapaneseText.normalize(input).contains(JapaneseText.normalize(key))
        }
        let score = Int(sim * 100)
        let ok = usesPattern && (sim >= 0.72 || (q.kind == .translateZhJa && !q.requiredPattern.isEmpty && sim >= 0.6))
        var fb = L10n.tr("questions.aac53ed7", "与参考答案相似度 {0}%。", score)
        if !ok && usesPattern && sim >= 0.45 { fb += L10n.tr("questions.44998757", "可能只是说法不同——如果你确信没问题，点「我的答案其实也对」。") }
        if !usesPattern { fb += L10n.tr("questions.e294131b", "没有使用指定语法「{0}」。", q.requiredPattern) }
        fb += L10n.tr("questions.bb28e36e", "\n参考答案：{0}", q.reference)
        // 离线只能比相似度：没有和参考答案一字不差的“对”，按困难记
        let exact = JapaneseText.normalize(input) == JapaneseText.normalize(q.reference)
        return Verdict(ok: ok, score: score, feedback: fb, corrected: q.reference, assisted: ok && !exact)
    }

    /// 汉译日离线评估：按文节比较（语序可以不同，但助词、活用、漏词都会扣分）。
    /// 以前用“实词覆盖率”，过滤掉了单字词和助词，「晴れで布団を干す」也能拿 100%。
    static func offlineZhJa(_ q: Question, input: String) -> Verdict {
        let norm = JapaneseText.normalize(input), ref = JapaneseText.normalize(q.reference)
        let exact = !norm.isEmpty && (norm == ref
            || JapaneseText.normalize(JapaneseText.reading(of: input)) == JapaneseText.normalize(JapaneseText.reading(of: q.reference)))
        let surface = JapaneseText.similarity(input, q.reference)
        let readSim = JapaneseText.similarity(JapaneseText.reading(of: input), JapaneseText.reading(of: q.reference))
        let (chunk, missing) = JapaneseText.chunkF1(input, q.reference)
        var usesPattern = true
        if !q.requiredPattern.isEmpty {
            let core = q.requiredPattern.replacingOccurrences(of: "～", with: "").replacingOccurrences(of: "〜", with: "")
                .components(separatedBy: CharacterSet(charactersIn: "/／・（）()"))
                .first ?? ""
            let key = String(core.prefix(3))
            usesPattern = key.isEmpty || norm.contains(JapaneseText.normalize(key))
        }
        let sim = max(surface, readSim, chunk)
        // 只有一字不差才显示 100%；完全一致时直接判对，避免因语法模式含「～は～です」等拆字误杀
        let score = exact ? 100 : min(99, Int(sim * 100))
        let ok = exact || (usesPattern && (chunk >= 0.8 || max(surface, readSim) >= 0.9))
        var fb = exact ? L10n.tr("questions.02c8546e", "与参考答案一致。") : L10n.tr("questions.aac53ed7", "与参考答案相似度 {0}%。", score)
        if !exact && !missing.isEmpty && missing.count <= 4 {
            fb += L10n.tr("questions.b7b8f4da", "参考答案里的「{0}」在你的句子里没有对上。", missing.joined(separator: "」「"))
        }
        if !ok && usesPattern && sim >= 0.45 { fb += L10n.tr("questions.0383705d", "\n可能只是说法不同——如果你确信没问题，点「我的答案其实也对」。") }
        if !exact && !usesPattern { fb += L10n.tr("questions.e294131b", "没有使用指定语法「{0}」。", q.requiredPattern) }
        fb += L10n.tr("questions.bb28e36e", "\n参考答案：{0}", q.reference)
        return Verdict(ok: ok, score: score, feedback: fb, corrected: q.reference, assisted: ok && !exact)
    }

    /// 改错题离线评估：错误往往只差一个助词/活用，词语覆盖率和模糊相似度都会误判，
    /// 所以只认与参考答案完全一致（写法或读音），其余一律判错并给出字符相似度供参考。
    static func offlineErrorFix(_ q: Question, input: String) -> Verdict {
        let norm = JapaneseText.normalize(input)
        let ref = JapaneseText.normalize(q.reference)
        let readOK = !norm.isEmpty
            && JapaneseText.normalize(JapaneseText.reading(of: input)) == JapaneseText.normalize(JapaneseText.reading(of: q.reference))
        if norm == ref || readOK {
            return Verdict(ok: true, score: 100, feedback: L10n.tr("questions.ef8badd2", "与参考答案一致。\n参考答案：{0}", q.reference), corrected: q.reference)
        }
        let score = min(99, Int(JapaneseText.similarity(input, q.reference) * 100))
        var fb: String
        if norm == JapaneseText.normalize(q.prompt) {
            fb = L10n.tr("questions.2ad6e20d", "句子没有改动，错误还在。")
        } else {
            fb = L10n.tr("questions.e6ed9c82", "与参考答案不一致（字符相似度 {0}%）。如果你确信改法也正确，点「我的答案其实也对」。", score)
        }
        fb += L10n.tr("questions.bb28e36e", "\n参考答案：{0}", q.reference)
        return Verdict(ok: false, score: score, feedback: fb, corrected: q.reference)
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
extension Array where Element: Hashable {
    func uniqued() -> [Element] { var s = Set<Element>(); return filter { s.insert($0).inserted } }
}
