import Foundation

/// 单词库（多邻国式“点字块拼答案”）：把填空/读音/听写题的答案拆成字块，再混入干扰块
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
        // 选用哪个答案拼：考汉字书写时用汉字；其余有假名答案的用假名（和“N 个假名”提示一致，也能练浊音・促音・长音）
        let kanaAnswer = q.answers.first { JapaneseText.isKana($0) }
        let wantsKanji = q.title == "汉字书写" || q.subPrompt.contains("汉字") && !q.subPrompt.contains("假名")
        let picked = wantsKanji ? q.answers.first : (kanaAnswer ?? q.answers.first)
        guard q.kind == .input || q.kind == .dictation, let target = picked?.trimmingCharacters(in: .whitespaces),
              !target.isEmpty, target.count <= 16,
              target.unicodeScalars.allSatisfy({ $0.value > 0x2E80 })   // 只要日文（敬语转换等长句也可以）
        else { return nil }

        // 格助词题：从格助词里选
        if q.title == "格助词填空" {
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
}
