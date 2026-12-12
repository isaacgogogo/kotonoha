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
        case .sentenceMeaning: return L10n.tr("moreQuestions.dcdaec6d", "例句理解")
        case .jaSentenceChoice: return L10n.tr("moreQuestions.ae1e64a3", "选出日语句子")
        case .kanaSpell: return L10n.tr("moreQuestions.31b10efc", "假名拼词")
        case .trueFalseWord: return L10n.tr("moreQuestions.7c13d7bc", "○×快判")
        case .listenWord: return L10n.tr("moreQuestions.2a9cd92a", "听音选词")
        case .listenSentence: return L10n.tr("moreQuestions.94ba5f71", "听句选义")
        case .okurigana: return "送り仮名"
        case .exampleReorder: return L10n.tr("moreQuestions.06d2e548", "例句重组")
        case .wordFromDefinition: return L10n.tr("moreQuestions.c23a6c85", "看解释猜词")
        case .partsToKanji: return L10n.tr("moreQuestions.f56febe0", "部件拼字")
        case .onReading: return L10n.tr("moreQuestions.fbeb2462", "音读选择")
        case .kanjiBlank: return L10n.tr("moreQuestions.5bf55115", "汉字填空")
        case .grammarSentenceMeaning: return L10n.tr("moreQuestions.ef1354c1", "语法例句理解")
        case .trueFalseGrammar: return L10n.tr("moreQuestions.d41d14a5", "语法○×快判")
        case .listenGrammar: return L10n.tr("moreQuestions.c2fea68c", "听句辨语法")
        case .keigoChoice: return L10n.tr("moreQuestions.7f9e4047", "敬语选择")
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
        case .sentenceMeaning: return L10n.tr("moreQuestions.922df43e", "读日语例句，选出正确的中文意思")
        case .jaSentenceChoice: return L10n.tr("moreQuestions.0711b792", "看中文，选出对应的日语句子")
        case .kanaSpell: return L10n.tr("moreQuestions.d762085b", "把打乱的假名拼成单词的读音")
        case .trueFalseWord: return L10n.tr("moreQuestions.f2702d64", "词和意思配得对吗？快速判断")
        case .listenWord: return L10n.tr("moreQuestions.0d5e3be1", "听发音，从相似的词里选出听到的那个")
        case .listenSentence: return L10n.tr("moreQuestions.1900ee01", "听一句话，选出它的意思")
        case .okurigana: return L10n.tr("moreQuestions.fa941ce8", "选出送假名写对的那一个")
        case .exampleReorder: return L10n.tr("moreQuestions.ede5b63a", "把词汇例句的词块排成正确顺序")
        case .wordFromDefinition: return L10n.tr("moreQuestions.d84f03ed", "看日语例句和中文提示，写出空格里的词")
        case .partsToKanji: return L10n.tr("moreQuestions.10e871f1", "根据部件和意思，选出对应的汉字")
        case .onReading: return L10n.tr("moreQuestions.97930466", "选出这个汉字的音读")
        case .kanjiBlank: return L10n.tr("moreQuestions.09f9a8f5", "词里缺了一个汉字，把它补上")
        case .grammarSentenceMeaning: return L10n.tr("moreQuestions.c9e6b040", "读语法例句，选出正确的中文意思")
        case .trueFalseGrammar: return L10n.tr("moreQuestions.8013c6c4", "语法和意思配得对吗？")
        case .listenGrammar: return L10n.tr("moreQuestions.dab5b0b2", "听一句话，选出句中用到的语法")
        case .keigoChoice: return L10n.tr("moreQuestions.88ba30cd", "选出正确的尊敬语/谦让语")
        }
    }

    var needsAudio: Bool { [.listenWord, .listenSentence, .listenGrammar].contains(self) }
    var isGrammar: Bool { [.grammarSentenceMeaning, .trueFalseGrammar, .listenGrammar, .keigoChoice].contains(self) }
    var isKanji: Bool { [.partsToKanji, .onReading, .kanjiBlank].contains(self) }
}

extension QuestionFactory {
    static let tfChoices = [L10n.tr("moreQuestions.52943014", "○ 正确"), L10n.tr("moreQuestions.d4eb265c", "× 错误")]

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
                        prompt: v.exJa, subPrompt: L10n.tr("moreQuestions.ccf388c1", "这句话是什么意思？"),
                        choices: ([v.exZh] + ds).shuffled(), answers: [v.exZh],
                        explanation: "\(v.exJa)\n\(v.exZh)\n\(v.word)［\(v.reading)］\(v.meaning)")
    }

    static func jaSentenceChoice(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, !v.exZh.isEmpty else { return nil }
        let ds = peers(v, 3) { !$0.exJa.isEmpty }.map(\.exJa)
        return Question(kind: .choice, skill: .vocab, itemKey: v.key, title: ExtraType.jaSentenceChoice.title,
                        prompt: v.exZh, subPrompt: L10n.tr("moreQuestions.cafad3c2", "选出意思相同的日语句子"),
                        choices: ([v.exJa] + ds).shuffled(), answers: [v.exJa],
                        explanation: "\(v.exJa)\n\(v.word)［\(v.reading)］\(v.meaning)")
    }

    static func kanaSpell(_ v: VocabItem) -> Question? {
        let r = Array(v.reading)
        guard (3...7).contains(r.count), JapaneseText.containsKanji(v.word) else { return nil }
        return Question(kind: .reorder, skill: .kanji, itemKey: v.key, title: ExtraType.kanaSpell.title,
                        prompt: v.word, subPrompt: L10n.tr("moreQuestions.24c6d14c", "把假名排成「{0}」的读音（{1}）", v.word, v.meaning),
                        answers: [v.reading], explanation: "\(v.word)［\(v.reading)］\(v.meaning)",
                        chunks: r.map(String.init))
    }

    static func trueFalseWord(_ v: VocabItem) -> Question {
        let truth = Bool.random()
        let shown = truth ? v.meaning : (peers(v, 1).first?.meaning ?? v.meaning)
        let right = (shown == v.meaning) ? tfChoices[0] : tfChoices[1]
        return Question(kind: .choice, skill: .vocab, itemKey: v.key, title: ExtraType.trueFalseWord.title,
                        prompt: v.word, subPrompt: L10n.tr("moreQuestions.f0b21162", "意思是「{0}」吗？", shown),
                        choices: tfChoices, answers: [right],
                        explanation: "\(v.word)［\(v.reading)］\(v.meaning)")
    }

    static func listenWord(_ v: VocabItem) -> Question {
        // 干扰项：读音开头相同或长度相同的词，听起来容易混
        let first = v.reading.prefix(1)
        var ds = lib.vocabSet(v).filter { $0.id != v.id && $0.reading != v.reading && $0.reading.hasPrefix(first) }.shuffled().prefix(3).map(\.word)
        if ds.count < 3 { ds += peers(v, 3 - ds.count).map(\.word) }
        let npc = Cast.host(scene: v.week)
        return Question(kind: .listen, skill: .listening, itemKey: v.key, title: ExtraType.listenWord.title,
                        prompt: L10n.tr("moreQuestions.e3945d74", "听到的是哪个词？"), choices: ([v.word] + ds).uniqued().shuffled(), answers: [v.word],
                        explanation: "\(v.word)［\(v.reading)］\(v.meaning)",
                        audio: [ListeningLine(speaker: npc.voiceSpeaker, text: v.word, voice: npc.id)], audioSeed: v.id, xp: 12)
    }

    static func listenSentence(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, !v.exZh.isEmpty else { return nil }
        let ds = peers(v, 3) { !$0.exZh.isEmpty }.map(\.exZh)
        let npc = Cast.host(scene: v.week)
        return Question(kind: .listen, skill: .listening, itemKey: v.key, title: ExtraType.listenSentence.title,
                        prompt: L10n.tr("moreQuestions.ccf388c1", "这句话是什么意思？"), choices: ([v.exZh] + ds).shuffled(), answers: [v.exZh],
                        explanation: "\(v.exJa)\n\(v.exZh)", audio: [ListeningLine(speaker: npc.voiceSpeaker, text: v.exJa, voice: npc.id)], audioSeed: v.id, xp: 15)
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
                        prompt: r, subPrompt: L10n.tr("moreQuestions.be4a7fcc", "「{0}」写成汉字，送假名正确的是哪个？", v.meaning),
                        choices: ([v.word] + ds.prefix(3)).shuffled(), answers: [v.word],
                        explanation: "\(r) → \(v.word)（\(k)＋\(okuri)）")
    }

    static func exampleReorder(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, !v.exZh.isEmpty, v.exJa.contains(v.word) else { return nil }
        let ch = JapaneseText.chunks(v.exJa, target: 5, keep: v.word)
        guard ch.count >= 3 else { return nil }
        return Question(kind: .reorder, skill: .vocab, itemKey: v.key, title: ExtraType.exampleReorder.title,
                        prompt: v.exZh, subPrompt: L10n.tr("moreQuestions.19093e73", "用「{0}」把词块排成正确的句子", v.word), answers: [v.exJa],
                        explanation: "\(v.exJa)\n\(v.word)［\(v.reading)］\(v.meaning)", chunks: ch, xp: 14)
    }

    static func wordFromDefinition(_ v: VocabItem) -> Question? {
        guard !v.exJa.isEmpty, v.exJa.contains(v.word) else { return nil }
        return Question(kind: .input, skill: .vocab, itemKey: v.key, title: ExtraType.wordFromDefinition.title,
                        prompt: v.exJa.replacingOccurrences(of: v.word, with: "（　　）"),
                        subPrompt: L10n.tr("moreQuestions.4268add3", "提示：{0}（{1} 个假名）", v.meaning, v.reading.count),
                        answers: [v.word, v.reading], explanation: "\(v.exJa)\n\(v.word)［\(v.reading)］\(v.meaning)",
                        placeholder: L10n.tr("moreQuestions.26a37f6e", "汉字或假名均可"), xp: 14)
    }

    // MARK: 汉字

    static func partsToKanji(_ k: KanjiItem) -> Question? {
        guard !k.parts.isEmpty else { return nil }
        let myParts = Set(k.parts.split(separator: "+").map(String.init))
        let others = lib.kanjiSet(k).filter { $0.char != k.char }
        let similar = others.filter { !Set($0.parts.split(separator: "+").map(String.init)).isDisjoint(with: myParts) }.shuffled()
        let ds = (similar + others.shuffled()).map(\.char).uniqued().prefix(3)
        let isPictograph = k.parts == L10n.tr("moreQuestions.32ae0b8a", "象形") || k.parts.contains(L10n.tr("moreQuestions.32ae0b8a", "象形"))
        let prompt = isPictograph ? L10n.tr("moreQuestions.b124503f", "意思是「{0}」的汉字是？", k.meaning) : k.parts
        let subPrompt = isPictograph ? k.parts : L10n.tr("moreQuestions.7a9854cb", "由这些部件组成、意思是「{0}」的汉字是？", k.meaning)
        return Question(kind: .choice, skill: .kanji, itemKey: k.key, title: ExtraType.partsToKanji.title,
                        prompt: prompt, subPrompt: subPrompt,
                        choices: ([k.char] + ds).shuffled(), answers: [k.char],
                        explanation: "\(k.char) = \(k.parts)：\(k.meaning)\n\(k.story)")
    }

    static func onReading(_ k: KanjiItem) -> Question? {
        guard !k.on.isEmpty else { return nil }
        let ds = lib.kanjiSet(k).filter { $0.char != k.char && !$0.on.isEmpty && $0.on != k.on }.shuffled().map(\.on).uniqued().prefix(3)
        return Question(kind: .choice, skill: .kanji, itemKey: k.key, title: ExtraType.onReading.title,
                        prompt: k.char, subPrompt: L10n.tr("moreQuestions.40326db0", "这个汉字的音读是？（{0}）", k.meaning),
                        choices: ([k.on] + ds).shuffled(), answers: [k.on],
                        explanation: L10n.tr("moreQuestions.ba902818", "{0}　音：{1}　训：{2}\n{3}", k.char, k.on, k.kun.isEmpty ? "—" : k.kun, k.words.map { "\($0.word)［\($0.reading)］" }.joined(separator: "、")))
    }

    static func kanjiBlank(_ k: KanjiItem) -> Question? {
        guard let w = k.words.filter({ $0.word.count >= 2 && $0.word.contains(k.char) }).randomElement() else { return nil }
        let blank = w.word.replacingOccurrences(of: k.char, with: "□")
        let ds = lib.kanjiSet(k).filter { $0.char != k.char }.shuffled().map(\.char).prefix(3)
        return Question(kind: .choice, skill: .kanji, itemKey: k.key, title: ExtraType.kanjiBlank.title,
                        prompt: blank, subPrompt: L10n.tr("moreQuestions.18439222", "读音：{0}　意思：{1}　□里填哪个字？", w.reading, w.meaning),
                        choices: ([k.char] + ds).shuffled(), answers: [k.char],
                        explanation: "\(w.word)［\(w.reading)］\(w.meaning)\n\(k.char)：\(k.meaning)")
    }

    // MARK: 语法・敬语

    static func grammarSentenceMeaning(_ g: GrammarItem) -> Question? {
        guard let ex = g.examples.randomElement(), !ex.zh.isEmpty else { return nil }
        let ds = similarGrammar(g, n: 6).compactMap { $0.examples.randomElement()?.zh }.filter { $0 != ex.zh }.uniqued().prefix(3)
        guard ds.count >= 2 else { return nil }
        return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: ExtraType.grammarSentenceMeaning.title,
                        prompt: ex.ja, subPrompt: L10n.tr("moreQuestions.bd5a5c8e", "注意「{0}」的意思，选出正确的翻译", g.pattern),
                        choices: ([ex.zh] + ds).shuffled(), answers: [ex.zh],
                        explanation: "\(g.pattern)：\(g.meaning)\n\(ex.ja)\n\(ex.zh)")
    }

    static func trueFalseGrammar(_ g: GrammarItem) -> Question {
        let truth = Bool.random()
        let shown = truth ? g.meaning : (similarGrammar(g, n: 4).first { $0.meaning != g.meaning && !$0.meaning.contains(g.meaning) && !g.meaning.contains($0.meaning) }?.meaning ?? g.meaning)
        let right = shown == g.meaning ? tfChoices[0] : tfChoices[1]
        return Question(kind: .choice, skill: .grammar, itemKey: g.key, title: ExtraType.trueFalseGrammar.title,
                        prompt: g.pattern, subPrompt: L10n.tr("moreQuestions.f0b21162", "意思是「{0}」吗？", shown),
                        choices: tfChoices, answers: [right],
                        explanation: L10n.tr("moreQuestions.233e1e52", "{0}：{1}\n例：{2}", g.pattern, g.meaning, g.examples.first?.ja ?? ""))
    }

    static func listenGrammar(_ g: GrammarItem) -> Question? {
        guard let ex = g.examples.randomElement() else { return nil }
        let ds = similarGrammar(g, n: 6).map(\.pattern).filter { $0 != g.pattern }.prefix(3)
        let npc = Cast.host(scene: g.week)
        return Question(kind: .listen, skill: .listening, itemKey: g.key, title: ExtraType.listenGrammar.title,
                        prompt: L10n.tr("moreQuestions.ebadc7ef", "这句话用了哪个语法？"), choices: ([g.pattern] + ds).shuffled(), answers: [g.pattern],
                        explanation: "\(ex.ja)\n\(ex.zh)\n\(g.pattern)：\(g.meaning)",
                        audio: [ListeningLine(speaker: npc.voiceSpeaker, text: ex.ja, voice: npc.id)], audioSeed: g.key, xp: 15)
    }

    static func keigoChoice(_ k: KeigoItem) -> Question? {
        guard let right = k.answers.first else { return nil }
        let ds = lib.keigo.filter { $0.plain != k.plain }.compactMap(\.answers.first).filter { $0 != right }.shuffled().uniqued().prefix(3)
        return Question(kind: .choice, skill: .translation, title: ExtraType.keigoChoice.title,
                        prompt: k.plain, subPrompt: L10n.tr("moreQuestions.dcf26cac", "改为「{0}」表达，正确的是？", k.target),
                        choices: ([right] + ds).shuffled(), answers: [right],
                        explanation: "\(k.answers.joined(separator: " / "))\n\(k.note)")
    }

    // MARK: 批量出题（专项练习）

    @MainActor
    static func drill(_ t: ExtraType, count n: Int) -> [Question] {
        if t.isGrammar {
            if t == .keigoChoice {
                let pool = Planner.autoScene ? lib.keigo : Planner.keigoPool(forWeek: Planner.currentWeek)
                return Array(pool.shuffled().lazy.compactMap(keigoChoice).filter { Planner.questionSceneOK($0) }.prefix(n))
            }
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
            let inScene = lib.kanji.filter { Planner.sceneOK($0.week) }
            let fit = inScene.filter { Planner.levelOK($0.jlpt) }
            let base = fit.isEmpty ? inScene : fit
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
