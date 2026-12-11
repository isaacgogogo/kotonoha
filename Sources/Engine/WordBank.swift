import Foundation

/// 单词库（多邻国式“点字块拼答案”）：把填空/读音/听写/翻译/改错题的答案拆成字块，再混入干扰块
@MainActor
enum WordBank {
    /// 易混假名：浊音・半浊音・促音・拗音・长音
    static let confusable: [Character: [Character]] = {
        let groups: [[Character]] = [
            ["か", "が"], ["き", "ぎ"], ["く", "ぐ"], ["け", "げ"], ["こ", "ご"],
            ["さ", "ざ"], ["し", "じ"], ["す", "ず"], ["せ", "ぜ"], ["そ", "ぞ"],
            ["た", "だ"], ["ち", "ぢ", "じ"], ["つ", "づ", "っ", "ず"], ["て", "で"], ["と", "ど"],
            ["は", "ば", "ぱ"], ["ひ", "び", "ぴ"], ["ふ", "ぶ", "ぷ"], ["へ", "べ", "ぺ"], ["ほ", "ぼ", "ぽ"],
            ["や", "ゃ"], ["ゆ", "ゅ"], ["よ", "ょ"], ["う", "ゅ"], ["お", "う"], ["い", "え"],
            ["ん", "う"], ["を", "お"], ["わ", "は"],
        ]
        var m: [Character: [Character]] = [:]
        for g in groups { for c in g { m[c, default: []] += g.filter { $0 != c } } }
        return m
    }()

    static func isKanji(_ c: Character) -> Bool {
        c.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) || $0.value == 0x3005 }
    }
    static func isHiragana(_ c: Character) -> Bool {
        c.unicodeScalars.allSatisfy { (0x3041...0x309F).contains($0.value) || $0.value == 0x30FC }
    }

    /// 返回 (正确字块, 打乱后的全部字块)；不适合用字块的题返回 nil
    static func tiles(for q: Question) -> (answer: [String], all: [String])? {
        switch q.kind {
        case .translateZhJa, .errorFix:
            let target = (q.reference.isEmpty ? q.answers.first : q.reference)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return japaneseSentenceTiles(target: target, wrongPrompt: q.kind == .errorFix ? q.prompt : nil)
        case .translateJaZh:
            let target = (q.reference.isEmpty ? q.answers.first : q.reference)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return chineseSentenceTiles(target: target)
        case .input, .dictation:
            break
        default:
            return nil
        }

        // 选用哪个答案拼：考汉字书写时用汉字；其余有假名答案的用假名（和“N 个假名”提示一致，也能练浊音・促音・长音）
        let kanaAnswer = q.answers.first { JapaneseText.isKana($0) }
        let wantsKanji = q.title == L10n.tr("questions.cc0229e2", "汉字书写") || q.subPrompt.contains(L10n.tr("wordBank.c06ce2d7", "汉字")) && !q.subPrompt.contains(L10n.tr("wordBank.d6d52c59", "假名"))
        let picked = wantsKanji ? q.answers.first : (kanaAnswer ?? q.answers.first)
        guard let target = picked?.trimmingCharacters(in: .whitespacesAndNewlines), !target.isEmpty else { return nil }

        // 较长或带标点的日语句子（如长敬语转换）走整句词块模式
        if target.count > 16 || !target.unicodeScalars.allSatisfy({ $0.value > 0x2E80 }) {
            return japaneseSentenceTiles(target: target, wrongPrompt: nil)
        }

        // 格助词题：从格助词里选
        if q.title == L10n.tr("particles.cdf11579", "格助词填空") {
            let others = ParticleDrill.particles.filter { $0 != target }.shuffled().prefix(5)
            return ([target], ([target] + others).shuffled())
        }

        let answer: [String]
        if target.count <= 9 {
            answer = target.map(String.init)
        } else {
            // 长答案：按 2–3 字切块，读起来更自然
            var out: [String] = [], cur = ""
            for c in target {
                cur.append(c)
                if cur.count >= (target.count > 13 ? 3 : 2) { out.append(cur); cur = "" }
            }
            if !cur.isEmpty { out.append(cur) }
            answer = out
        }

        let want = min(7, max(3, answer.count / 2 + 2))
        var distract: [String] = []
        let answerSet = Set(answer)
        func add(_ s: String) {
            if !answerSet.contains(s), !distract.contains(s), distract.count < want { distract.append(s) }
        }

        if answer.allSatisfy({ $0.count == 1 }) {
            // 先放易混假名（训练浊音、促音、长音）
            for ch in target.shuffled() {
                if let alts = confusable[ch], let a = alts.randomElement() { add(String(a)) }
                if distract.count >= want / 2 + 1 { break }
            }
            // 再从其他单词里取同类字符
            let hasKanji = target.contains(where: isKanji)
            let pool = ContentLibrary.shared.vocab.shuffled().prefix(60)
            for v in pool where distract.count < want {
                let src = hasKanji && Bool.random() ? v.word : v.reading
                if let c = src.filter({ hasKanji ? isKanji($0) : isHiragana($0) }).randomElement() { add(String(c)) }
            }
        } else {
            // 长答案的干扰块：从其他单词读音里切出同样长度的片段
            let len = answer.first?.count ?? 2
            for v in ContentLibrary.shared.vocab.shuffled().prefix(40) where distract.count < want {
                let r = Array(v.reading)
                guard r.count >= len else { continue }
                let i = Int.random(in: 0...(r.count - len))
                add(String(r[i..<(i + len)]))
            }
        }
        return (answer, (answer + distract).shuffled())
    }

    // MARK: - 整句词块（汉译日 / 改错题 / 日译汉）

    /// 把日语句子按文节切块并混入干扰词块；改错题会优先把原错句中不同的词块作为干扰项
    private static func japaneseSentenceTiles(target: String, wrongPrompt: String?) -> (answer: [String], all: [String])? {
        guard !target.isEmpty else { return nil }
        var answer = mergeToLimit(JapaneseText.phraseChunks(target), maxCount: 9)
        if answer.count < 2 {
            answer = sliceChunks(target, size: target.count > 12 ? 3 : 2)
        }
        guard !answer.isEmpty else { return nil }

        let want = min(5, max(3, answer.count / 2 + 1))
        var distract: [String] = []
        let answerSet = Set(answer)
        func add(_ s: String) {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty, t.count <= 8, !answerSet.contains(t), !distract.contains(t), distract.count < want {
                distract.append(t)
            }
        }

        // 改错题：把原句中出错的词块加入干扰池，真正考察改错而不是纯拼句
        if let wrong = wrongPrompt {
            for c in JapaneseText.phraseChunks(wrong) { add(c) }
        }
        for g in ContentLibrary.shared.grammar.shuffled().prefix(30) where distract.count < want {
            guard let ex = g.examples.randomElement() else { continue }
            if let c = JapaneseText.phraseChunks(ex.ja).randomElement() { add(c) }
        }
        for v in ContentLibrary.shared.vocab.shuffled().prefix(30) where distract.count < want {
            guard !v.exJa.isEmpty else { continue }
            if let c = JapaneseText.phraseChunks(v.exJa).randomElement() { add(c) }
        }
        return (answer, (answer + distract).shuffled())
    }

    /// 把中文句子分词切块并混入其他中文例句的词块作为干扰项
    private static func chineseSentenceTiles(target: String) -> (answer: [String], all: [String])? {
        guard !target.isEmpty else { return nil }
        var answer = chineseChunks(target)
        if answer.count < 2 {
            answer = sliceChunks(target, size: 2)
        }
        guard !answer.isEmpty else { return nil }

        let want = min(5, max(3, answer.count / 2 + 1))
        var distract: [String] = []
        let answerSet = Set(answer)
        func add(_ s: String) {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty, t.count <= 6, !answerSet.contains(t), !distract.contains(t), distract.count < want {
                distract.append(t)
            }
        }

        for g in ContentLibrary.shared.grammar.shuffled().prefix(35) where distract.count < want {
            guard let ex = g.examples.randomElement(), !ex.zh.isEmpty else { continue }
            if let c = chineseChunks(ex.zh).randomElement() { add(c) }
        }
        for v in ContentLibrary.shared.vocab.shuffled().prefix(35) where distract.count < want {
            guard !v.exZh.isEmpty else { continue }
            if let c = chineseChunks(v.exZh).randomElement() { add(c) }
        }
        return (answer, (answer + distract).shuffled())
    }

    private static let zhPunct = CharacterSet(charactersIn: " 　、。，,.!！?？「」『』（）()・…〜~—-―\"'“”‘’：:；;\n\t")

    /// 使用系统中文分词器切分中文句子，并合并过碎的词块到合适数量
    private static func chineseChunks(_ s: String) -> [String] {
        let cf = s as CFString
        let ns = s as NSString
        let tok = CFStringTokenizerCreate(nil, cf, CFRangeMake(0, CFStringGetLength(cf)),
                                          kCFStringTokenizerUnitWordBoundary, Locale(identifier: "zh_Hans") as CFLocale)
        var raw: [String] = []
        var t = CFStringTokenizerAdvanceToNextToken(tok)
        while t.rawValue != 0 {
            let r = CFStringTokenizerGetCurrentTokenRange(tok)
            let w = ns.substring(with: NSRange(location: r.location, length: r.length)).trimmingCharacters(in: zhPunct)
            if !w.isEmpty { raw.append(w) }
            t = CFStringTokenizerAdvanceToNextToken(tok)
        }
        return mergeToLimit(raw, maxCount: 9)
    }

    /// 把词块数量压缩到 maxCount 以内（优先合并最短的相邻两块）
    private static func mergeToLimit(_ chunks: [String], maxCount: Int) -> [String] {
        var out = chunks
        while out.count > maxCount {
            var best = 0, bestLen = Int.max
            for i in 0..<(out.count - 1) {
                let l = out[i].count + out[i + 1].count
                if l < bestLen { bestLen = l; best = i }
            }
            out[best] = out[best] + out[best + 1]
            out.remove(at: best + 1)
        }
        return out
    }

    /// 兜底按固定字数切块（去掉标点）
    private static func sliceChunks(_ s: String, size: Int) -> [String] {
        let clean = String(s.unicodeScalars.filter { !zhPunct.contains($0) })
        var out: [String] = [], cur = ""
        for c in clean {
            cur.append(c)
            if cur.count >= size { out.append(cur); cur = "" }
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }
}
