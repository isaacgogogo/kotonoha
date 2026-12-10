import Foundation

/// 扩展题型：让每天的练习不再单调。全部由现有词汇/汉字/语法/敬语数据自动生成。
enum ExtraType: String, CaseIterable, Identifiable {
    // 词汇
    case sentenceMeaning, jaSentenceChoice, kanaSpell, trueFalseWord, listenWord, listenSentence, okurigana, exampleReorder, wordFromDefinition
    // 汉字
    case partsToKanji, onReading, kanjiBlank
    // 语法・敬语
    case grammarSentenceMeaning, trueFalseGrammar, listenGrammar, keigoChoice

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sentenceMeaning: return "例句理解"
        case .jaSentenceChoice: return "选出日语句子"
        case .kanaSpell: return "假名拼词"
        case .trueFalseWord: return "○×快判"
        case .listenWord: return "听音选词"
        case .listenSentence: return "听句选义"
        case .okurigana: return "送り仮名"
        case .exampleReorder: return "例句重组"
        case .wordFromDefinition: return "看解释猜词"
        case .partsToKanji: return "部件拼字"
        case .onReading: return "音读选择"
        case .kanjiBlank: return "汉字填空"
        case .grammarSentenceMeaning: return "语法例句理解"
        case .trueFalseGrammar: return "语法○×快判"
        case .listenGrammar: return "听句辨语法"
        case .keigoChoice: return "敬语选择"
        }
    }

    var emoji: String {
        switch self {
        case .sentenceMeaning: return "💬"
        case .jaSentenceChoice: return "🔤"
        case .kanaSpell: return "🧸"
        case .trueFalseWord: return "⭕️"
        case .listenWord: return "👂"
        case .listenSentence: return "🎧"
        case .okurigana: return "🖋"
        case .exampleReorder: return "🪢"
        case .wordFromDefinition: return "🔎"
        case .partsToKanji: return "🧩"
        case .onReading: return "📢"
        case .kanjiBlank: return "⬜️"
        case .grammarSentenceMeaning: return "📘"
        case .trueFalseGrammar: return "❌"
        case .listenGrammar: return "📻"
        case .keigoChoice: return "🙇"
        }
    }

    var detail: String {
        switch self {
        case .sentenceMeaning: return "读日语例句，选出正确的中文意思"
        case .jaSentenceChoice: return "看中文，选出对应的日语句子"
        case .kanaSpell: return "把打乱的假名拼成单词的读音"
        case .trueFalseWord: return "词和意思配得对吗？快速判断"
        case .listenWord: return "听发音，从相似的词里选出听到的那个"
        case .listenSentence: return "听一句话，选出它的意思"
        case .okurigana: return "选出送假名写对的那一个"
        case .exampleReorder: return "把词汇例句的词块排成正确顺序"
        case .wordFromDefinition: return "看日语例句和中文提示，写出空格里的词"
        case .partsToKanji: return "根据部件和意思，选出对应的汉字"
        case .onReading: return "选出这个汉字的音读"
        case .kanjiBlank: return "词里缺了一个汉字，把它补上"
        case .grammarSentenceMeaning: return "读语法例句，选出正确的中文意思"
        case .trueFalseGrammar: return "语法和意思配得对吗？"
        case .listenGrammar: return "听一句话，选出句中用到的语法"
        case .keigoChoice: return "选出正确的尊敬语/谦让语"
        }
    }

    var needsAudio: Bool { [.listenWord, .listenSentence, .listenGrammar].contains(self) }
    var isGrammar: Bool { [.grammarSentenceMeaning, .trueFalseGrammar, .listenGrammar, .keigoChoice].contains(self) }
    var isKanji: Bool { [.partsToKanji, .onReading, .kanjiBlank].contains(self) }
}

extension QuestionFactory {
    static let tfChoices = ["○ 正确", "× 错误"]

    // MARK: 词汇

    /// 同主题（同一周）优先的干扰词
    static func peers(_ v: VocabItem, _ n: Int, where ok: (VocabItem) -> Bool = { _ in true }) -> [VocabItem] {
        let base = lib.vocabSet(v).filter { $0.id != v.id && $0.word != v.word && $0.meaning != v.meaning && ok($0) }
        let same = base.filter { $0.week == v.week }.shuffled()
        let rest = base.filter { $0.week != v.week }.shuffled()
        return Array((same + rest).prefix(n))
    }

    static func sentenceMeaning(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, !v.exZh.isEmpty else { return nil }
        let ds = peers(v, 3) { !$0.exZh.isEmpty }.map(\.exZh)
        return Question(kind: .choice, skill: .vocab, itemKey: v.key, title: ExtraType.sentenceMeaning.title,
                        prompt: v.exJa, subPrompt: "这句话是什么意思？",
                        choices: ([v.exZh] + ds).shuffled(), answers: [v.exZh],
                        explanation: "\(v.exJa)\n\(v.exZh)\n\(v.word)［\(v.reading)］\(v.meaning)")
    }

    static func jaSentenceChoice(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, !v.exZh.isEmpty else { return nil }
        let ds = peers(v, 3) { !$0.exJa.isEmpty }.map(\.exJa)
        return Question(kind: .choice, skill: .vocab, itemKey: v.key, title: ExtraType.jaSentenceChoice.title,
                        prompt: v.exZh, subPrompt: "选出意思相同的日语句子",
                        choices: ([v.exJa] + ds).shuffled(), answers: [v.exJa],
                        explanation: "\(v.exJa)\n\(v.word)［\(v.reading)］\(v.meaning)")
    }

    static func kanaSpell(_ v: VocabItem) -> Question? {
        let r = Array(v.reading)
        guard (3...7).contains(r.count), JapaneseText.containsKanji(v.word) else { return nil }
        return Question(kind: .reorder, skill: .kanji, itemKey: v.key, title: ExtraType.kanaSpell.title,
                        prompt: v.word, subPrompt: "把假名排成「\(v.word)」的读音（\(v.meaning)）",
                        answers: [v.reading], explanation: "\(v.word)［\(v.reading)］\(v.meaning)",
                        chunks: r.map(String.init))
    }

    static func trueFalseWord(_ v: VocabItem) -> Question {
        let truth = Bool.random()
        let shown = truth ? v.meaning : (peers(v, 1).first?.meaning ?? v.meaning)
        let right = (shown == v.meaning) ? tfChoices[0] : tfChoices[1]
        return Question(kind: .choice, skill: .vocab, itemKey: v.key, title: ExtraType.trueFalseWord.title,
                        prompt: v.word, subPrompt: "意思是「\(shown)」吗？",
                        choices: tfChoices, answers: [right],
                        explanation: "\(v.word)［\(v.reading)］\(v.meaning)")
    }

    static func listenWord(_ v: VocabItem) -> Question {
        // 干扰项：读音开头相同或长度相同的词，听起来容易混
        let first = v.reading.prefix(1)
        var ds = lib.vocabSet(v).filter { $0.id != v.id && $0.reading != v.reading && $0.reading.hasPrefix(first) }.shuffled().prefix(3).map(\.word)
        if ds.count < 3 { ds += peers(v, 3 - ds.count).map(\.word) }
        return Question(kind: .listen, skill: .listening, itemKey: v.key, title: ExtraType.listenWord.title,
                        prompt: "听到的是哪个词？", choices: ([v.word] + ds).uniqued().shuffled(), answers: [v.word],
                        explanation: "\(v.word)［\(v.reading)］\(v.meaning)",
                        audio: [ListeningLine(speaker: "F", text: v.word)], audioSeed: v.id, xp: 12)
    }

    static func listenSentence(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, !v.exZh.isEmpty else { return nil }
        let ds = peers(v, 3) { !$0.exZh.isEmpty }.map(\.exZh)
        return Question(kind: .listen, skill: .listening, itemKey: v.key, title: ExtraType.listenSentence.title,
                        prompt: "这句话是什么意思？", choices: ([v.exZh] + ds).shuffled(), answers: [v.exZh],
                        explanation: "\(v.exJa)\n\(v.exZh)", audio: [ListeningLine(speaker: "F", text: v.exJa)], audioSeed: v.id, xp: 15)
    }

    /// 送假名：单个汉字 + 假名词尾的词（明らか、少ない、届ける…）
    static func okurigana(_ v: VocabItem) -> Question? {
        let w = Array(v.word)
        guard w.count >= 2, JapaneseText.containsKanji(String(w[0])), w.dropFirst().allSatisfy({ JapaneseText.isKana(String($0)) }) else { return nil }
        let okuri = String(w.dropFirst())
        let r = v.reading
        guard r.hasSuffix(okuri), r.count > okuri.count else { return nil }
        let stemR = Array(r.dropLast(okuri.count))
        let k = String(w[0])
        var ds: [String] = []
        if let last = stemR.last { ds.append(k + String(last) + okuri) }                         // 送多一个
        if okuri.count >= 2 { ds.append(k + String(okuri.dropFirst())) }                         // 送少一个
        if stemR.count >= 3 { ds.append(k + String(stemR.suffix(2)) + okuri) }                  // 送多两个
        if stemR.count >= 2 && okuri.count >= 3 { ds.append(k + String(okuri.dropFirst(2))) }
        ds = ds.filter { $0 != v.word }.uniqued()
        guard ds.count >= 2 else { return nil }
        return Question(kind: .choice, skill: .kanji, itemKey: v.key, title: ExtraType.okurigana.title,
                        prompt: r, subPrompt: "「\(v.meaning)」写成汉字，送假名正确的是哪个？",
                        choices: ([v.word] + ds.prefix(3)).shuffled(), answers: [v.word],
                        explanation: "\(r) → \(v.word)（\(k)＋\(okuri)）")
    }

    static func exampleReorder(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, !v.exZh.isEmpty, v.exJa.contains(v.word) else { return nil }
        let ch = JapaneseText.chunks(v.exJa, target: 5, keep: v.word)
        guard ch.count >= 3 else { return nil }
        return Question(kind: .reorder, skill: .vocab, itemKey: v.key, title: ExtraType.exampleReorder.title,
                        prompt: v.exZh, subPrompt: "用「\(v.word)」把词块排成正确的句子", answers: [v.exJa],
                        explanation: "\(v.exJa)\n\(v.word)［\(v.reading)］\(v.meaning)", chunks: ch, xp: 14)
    }

    static func wordFromDefinition(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, v.exJa.contains(v.word) else { return nil }
        return Question(kind: .input, skill: .vocab, itemKey: v.key, title: ExtraType.wordFromDefinition.title,
                        prompt: v.exJa.replacingOccurrences(of: v.word, with: "（　　）"),
                        subPrompt: "提示：\(v.meaning)（\(v.reading.count) 个假名）",
                        answers: [v.word, v.reading], explanation: "\(v.exJa)\n\(v.word)［\(v.reading)］\(v.meaning)",
                        placeholder: "汉字或假名均可", xp: 14)
    }

    // MARK: 汉字

    static func partsToKanji(_ k: KanjiItem) -> Question? {
        guard !k.parts.isEmpty else { return nil }
        let myParts = Set(k.parts.split(separator: "+").map(String.init))
        let others = lib.kanjiSet(k).filter { $0.char != k.char }
        let similar = others.filter { !Set($0.parts.split(separator: "+").map(String.init)).isDisjoint(with: myParts) }.shuffled()
        let ds = (similar + others.shuffled()).map(\.char).uniqued().prefix(3)
        let isPictograph = k.parts == "象形" || k.parts.contains("象形")
        let prompt = isPictograph ? "意思是「\(k.meaning)」的汉字是？" : k.parts
        let subPrompt = isPictograph ? k.parts : "由这些部件组成、意思是「\(k.meaning)」的汉字是？"
        return Question(kind: .choice, skill: .kanji, itemKey: k.key, title: ExtraType.partsToKanji.title,
                        prompt: prompt, subPrompt: subPrompt,
                        choices: ([k.char] + ds).shuffled(), answers: [k.char],
                        explanation: "\(k.char) = \(k.parts)：\(k.meaning)\n\(k.story)")
    }

    static func onReading(_ k: KanjiItem) -> Question? {
        guard !k.on.isEmpty else { return nil }
        let ds = lib.kanjiSet(k).filter { $0.char != k.char && !$0.on.isEmpty && $0.on != k.on }.shuffled().map(\.on).uniqued().prefix(3)
        return Question(kind: .choice, skill: .kanji, itemKey: k.key, title: ExtraType.onReading.title,
                        prompt: k.char, subPrompt: "这个汉字的音读是？（\(k.meaning)）",
                        choices: ([k.on] + ds).shuffled(), answers: [k.on],
                        explanation: "\(k.char)　音：\(k.on)　训：\(k.kun.isEmpty ? "—" : k.kun)\n\(k.words.map { "\($0.word)［\($0.reading)］" }.joined(separator: "、"))")
    }

    static func kanjiBlank(_ k: KanjiItem) -> Question? {
        guard let w = k.words.filter({ $0.word.count >= 2 && $0.word.contains(k.char) }).randomElement() else { return nil }
        let blank = w.word.replacingOccurrences(of: k.char, with: "□")
        let ds = lib.kanjiSet(k).filter { $0.char != k.char }.shuffled().map(\.char).prefix(3)
        return Question(kind: .choice, skill: .kanji, itemKey: k.key, title: ExtraType.kanjiBlank.title,
                        prompt: blank, subPrompt: "读音：\(w.reading)　意思：\(w.meaning)　□里填哪个字？",
                        choices: ([k.char] + ds).shuffled(), answers: [k.char],
                        explanation: "\(w.word)［\(w.reading)］\(w.meaning)\n\(k.char)：\(k.meaning)")
    }

    // MARK: 语法・敬语

    static func grammarSentenceMeaning(_ g: GrammarItem) -> Question? {
        guard let ex = g.examples.randomElement(), !ex.zh.isEmpty else { return nil }
        let ds = similarGrammar(g, n: 6).compactMap { $0.examples.randomElement()?.zh }.filter { $0 != ex.zh }.uniqued().prefix(3)
        guard ds.count >= 2 else { return nil }
        return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: ExtraType.grammarSentenceMeaning.title,
                        prompt: ex.ja, subPrompt: "注意「\(g.pattern)」的意思，选出正确的翻译",
                        choices: ([ex.zh] + ds).shuffled(), answers: [ex.zh],
                        explanation: "\(g.pattern)：\(g.meaning)\n\(ex.ja)\n\(ex.zh)")
    }

    static func trueFalseGrammar(_ g: GrammarItem) -> Question {
        let truth = Bool.random()
        let shown = truth ? g.meaning : (similarGrammar(g, n: 4).first { $0.meaning != g.meaning && !$0.meaning.contains(g.meaning) && !g.meaning.contains($0.meaning) }?.meaning ?? g.meaning)
        let right = shown == g.meaning ? tfChoices[0] : tfChoices[1]
        return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: ExtraType.trueFalseGrammar.title,
                        prompt: g.pattern, subPrompt: "意思是「\(shown)」吗？",
                        choices: tfChoices, answers: [right],
                        explanation: "\(g.pattern)：\(g.meaning)\n例：\(g.examples.first?.ja ?? "")")
    }

    static func listenGrammar(_ g: GrammarItem) -> Question? {
        guard let ex = g.examples.randomElement() else { return nil }
        let ds = similarGrammar(g, n: 6).map(\.pattern).filter { $0 != g.pattern }.prefix(3)
        return Question(kind: .listen, skill: .listening, itemKey: g.key, title: ExtraType.listenGrammar.title,
                        prompt: "这句话用了哪个语法？", choices: ([g.pattern] + ds).shuffled(), answers: [g.pattern],
                        explanation: "\(ex.ja)\n\(ex.zh)\n\(g.pattern)：\(g.meaning)",
                        audio: [ListeningLine(speaker: "M", text: ex.ja)], audioSeed: g.key, xp: 15)
    }

    static func keigoChoice(_ k: KeigoItem) -> Question? {
        guard let right = k.answers.first else { return nil }
        let ds = lib.keigo.filter { $0.plain != k.plain }.compactMap(\.answers.first).filter { $0 != right }.shuffled().uniqued().prefix(3)
        return Question(kind: .choice, skill: .translation, title: ExtraType.keigoChoice.title,
                        prompt: k.plain, subPrompt: "改为「\(k.target)」表达，正确的是？",
                        choices: ([right] + ds).shuffled(), answers: [right],
                        explanation: "\(k.answers.joined(separator: " / "))\n\(k.note)")
    }

    // MARK: 批量出题（专项练习）

    @MainActor
    static func drill(_ t: ExtraType, count n: Int) -> [Question] {
        if t.isGrammar {
            if t == .keigoChoice { return lib.keigo.shuffled().compactMap(keigoChoice).prefix(n).map { $0 } }
            let gs = grammarPool(n * 2)
            let make: (GrammarItem) -> Question? = {
                switch t {
                case .grammarSentenceMeaning: return grammarSentenceMeaning($0)
                case .listenGrammar: return listenGrammar($0)
                default: return trueFalseGrammar($0)
                }
            }
            return Array(gs.compactMap(make).prefix(n))
        }
        if t.isKanji {
            let st = UserStore.shared.state
            let fit = lib.kanji.filter { Planner.levelOK($0.jlpt) }
            let base = fit.isEmpty ? lib.kanji : fit
            let learned = base.filter { st.cards[$0.key] != nil }.shuffled()
            let rest = Planner.kanjiOrder.compactMap { lib.kanjiItem($0) }.filter { st.cards[$0.key] == nil }
            let ordered = Planner.interleaveByLevel(learned + rest, jlpt: \.jlpt)
            let make: (KanjiItem) -> Question? = {
                switch t {
                case .partsToKanji: return partsToKanji($0)
                case .onReading: return onReading($0)
                default: return kanjiBlank($0)
                }
            }
            return Array(ordered.prefix(n * 3).compactMap(make).prefix(n))
        }
        let vs = vocabPool(n * 4) { _ in true }
        return Array(vs.compactMap { extraVocab(t, $0) }.prefix(n))
    }

    static func extraVocab(_ t: ExtraType, _ v: VocabItem) -> Question? {
        switch t {
        case .sentenceMeaning: return sentenceMeaning(v)
        case .jaSentenceChoice: return jaSentenceChoice(v)
        case .kanaSpell: return kanaSpell(v)
        case .trueFalseWord: return trueFalseWord(v)
        case .listenWord: return listenWord(v)
        case .listenSentence: return listenSentence(v)
        case .okurigana: return okurigana(v)
        case .exampleReorder: return exampleReorder(v)
        case .wordFromDefinition: return wordFromDefinition(v)
        default: return nil
        }
    }
}
