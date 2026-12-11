import Foundation

/// 可复现的随机数（SplitMix64）：同一套试卷每次打开题目都一样
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// 整套仿真试卷（第1回〜第10回）。
/// 题目全部为原创内容，按 JLPT N2 官方题型结构编排；各回之间题目不重复。
@MainActor
enum MockPaper {
    static let count = 10
    static var lib: ContentLibrary { .shared }

    /// 用固定种子打乱后轮流分给 10 套试卷，取第 n 套（1 起）的那一份
    static func share<T>(_ arr: [T], paper n: Int, salt: UInt64) -> [T] {
        var rng = SeededRNG(seed: 0x4B4F_544F_4E4F_4841 &+ salt)
        return arr.shuffled(using: &rng).enumerated().filter { $0.offset % count == n - 1 }.map(\.element)
    }

    static func build(_ n: Int) -> MockRunner.Exam {
        var rng = SeededRNG(seed: UInt64(n) &* 7919)
        typealias Item = MockRunner.Item
        var items: [Item] = []
        func add(_ s: Int, _ q: Question) { items.append(Item(section: s, step: .question(q))) }

        // ── 言語知識（文字・語彙）：問題1〜6
        typealias F = QuestionFactory
        let vs = share(lib.vocab.filter { $0.jlpt <= 2 }, paper: n, salt: 1)
        let inEx = vs.filter { $0.exJa.contains($0.word) }
        var used = Set<String>()
        func pick(_ pool: [VocabItem], _ k: Int) -> [VocabItem] {
            let r = Array(pool.filter { !used.contains($0.id) }.prefix(k)); r.forEach { used.insert($0.id) }; return r
        }
        let kanjiInEx = inEx.filter { JapaneseText.containsKanji($0.word) }
        for v in pick(kanjiInEx, 5) { add(0, F.kanjiYomi(v, &rng)) }
        for v in pick(kanjiInEx, 5) { add(0, F.hyouki(v, &rng)) }
        for it in share(lib.jlpt.goukei, paper: n, salt: 3).prefix(3) { add(0, F.goukei(it, &rng)) }
        for v in pick(inEx, 7) { add(0, F.bunmyaku(v, &rng)) }
        for it in share(lib.jlpt.iikae, paper: n, salt: 4).prefix(5) { add(0, F.iikae(it, &rng)) }
        for it in share(lib.jlpt.youhou, paper: n, salt: 5).prefix(5) { add(0, F.youhou(it, &rng)) }

        // ── 言語知識（文法）：問題7〜8
        let gs = share(lib.grammar(level: 2).filter { !$0.examples.isEmpty }, paper: n, salt: 2)
        for g in gs.prefix(12) { add(0, F.bunpou(g, &rng)) }
        for g in gs.dropFirst(12).prefix(5) { add(0, F.star(g, &rng)) }

        // ── 読解
        let plan: [(String, Int)] = [("短文", 3), ("中文", 2), ("統合理解", 1), ("長文", 1), ("情報検索", 1)]
        for (i, (kind, k)) in plan.enumerated() {
            // N2 卷以 N2/N1 文章为主，篇数不够时补 N3
            var src = lib.readings.filter { $0.kind == kind && $0.jlpt <= 2 }
            if src.count < k * count { src += lib.readings.filter { $0.kind == kind && $0.jlpt == 3 } }
            let pool = share(src.sorted { $0.id < $1.id }, paper: n, salt: 10 + UInt64(i))
            for p in pool.prefix(k) { items.append(Item(section: 1, step: .reading(p))) }
        }

        // ── 聴解（未配置自然语音时跳过）
        if SpeechService.shared.naturalAvailable {
            let lplan: [(String, Int)] = [("課題理解", 3), ("ポイント理解", 3), ("概要理解", 2), ("即時応答", 4)]
            for (i, (kind, k)) in lplan.enumerated() {
                var src = lib.listening.filter { $0.kind == kind && $0.jlpt <= 2 }
                if src.count < k * count { src += lib.listening.filter { $0.kind == kind && $0.jlpt == 3 } }
                let pool = share(src.sorted { $0.id < $1.id }, paper: n, salt: 20 + UInt64(i))
                for l in pool.prefix(k) { add(2, QuestionFactory.listening(l)) }
            }
        }

        var counts = [0, 0, 0]
        for it in items {
            if case .reading(let p) = it.step { counts[1] += p.questions.count } else { counts[it.section] += 1 }
        }
        return MockRunner.Exam(items: items, counts: counts, title: L10n.tr("mockPaper.ff827a3b", "仿真试卷 第{0}回", n), paper: n)
    }
}
