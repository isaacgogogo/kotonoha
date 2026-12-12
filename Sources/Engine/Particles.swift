import Foundation

/// 格助词专项：从词汇例句、语法例句里挖掉一个格助词出题
enum ParticleDrill {
    static let particles = ["が", "を", "に", "で", "へ", "と", "から", "まで", "より"]

    /// 各格助词的主要用法（速查表 + 解析）
    static let notes: [String: String] = [
        "が": L10n.tr("particles.c022152e", "主语（雨が降る）；好恶・能力・愿望的对象（日本語が分かる／水が飲みたい）"),
        "を": L10n.tr("particles.d3dbef32", "动作对象（本を読む）；经过的场所（公園を歩く）；离开的地点（家を出る）"),
        "に": L10n.tr("particles.baabc787", "存在场所（部屋にいる）；时间点（7時に起きる）；到达点（駅に着く）；对象（友達に会う）；目的（買い物に行く）；变化结果（医者になる）"),
        "で": L10n.tr("particles.638ebde1", "动作场所（図書館で勉強する）；手段・工具（バスで行く）；原因（風邪で休む）；范围（クラスで一番）；材料（木で作る）"),
        "へ": L10n.tr("particles.6bf02ef3", "移动的方向（東京へ向かう）"),
        "と": L10n.tr("particles.ba688113", "共同动作的对象（友達と遊ぶ）；引用（〜と思う／〜と言う）；比较的对象（〜と違う）"),
        "から": L10n.tr("particles.c353e2dd", "起点（9時から／駅から）；原料（米から作る）；动作发出者（先生から聞く）"),
        "まで": L10n.tr("particles.d511aa39", "终点・范围（5時まで／駅まで）"),
        "より": L10n.tr("particles.41ba67cb", "比较的基准（AよりBのほうが）；书面语中的起点（会議は3時より始まる）"),
    ]

    /// 互相常可替换的组合：不同时作为正确答案与干扰项，避免出现两个都对的选项
    static func conflicts(_ p: String, in sentence: String) -> Set<String> {
        var s: Set<String> = []
        switch p {
        case "へ": s = ["に"]
        case "に": s = ["へ", "と"]
        case "と": s = ["に"]
        case "から": s = ["より"]
        case "より": s = ["から"]
        default: break
        }
        // 「〜が好き／〜が分かる／〜が飲みたい」等可与を互换的情况
        let objectPreds = ["たい", "できる", "できな", "好き", "嫌い", L10n.tr("particles.0feb317f", "分か"), "わか", "欲し", "上手", L10n.tr("particles.0b0b9862", "得意"), L10n.tr("particles.454e2dfd", "苦手"), L10n.tr("particles.9b66b809", "要る"), "いる"]
        if (p == "が" || p == "を") && objectPreds.contains(where: { sentence.contains($0) }) {
            s.insert(p == "が" ? "を" : "が")
        }
        if p == "で" { s.insert("に") }   // 会議で／に など、场所的で/に有时都通
        if p == "に" { s.insert("で") }
        return s
    }

    struct Slot { let before: String; let particle: String; let after: String }

    /// 找出句中可以挖空的格助词
    static func slots(in sentence: String) -> [Slot] {
        let toks = JapaneseText.tokenize(sentence)
        guard toks.count >= 3 else { return [] }
        var out: [Slot] = []
        for i in 1..<(toks.count - 1) where particles.contains(toks[i]) {
            let prev = toks[i - 1], next = toks[i + 1]
            guard let pl = prev.last, let nf = next.first else { continue }
            // 前面应是名词性成分（含汉字/片假名），排除「読んで」「静かに」这类动词・形容动词词尾
            let prevNouny = JapaneseText.containsKanji(String(pl)) || ("ァ"..."ヶ").contains(String(pl)) || pl == "ー"
                || (pl.isNumber) || ["こ", "そ", "あ", "ど"].contains(where: { prev == $0 + "こ" })
            guard prevNouny else { continue }
            if "、。！？「」（）".contains(nf) && toks[i] != "まで" { continue }
            // 复合助词（について・によって・として 等）交给“复合格助词”练习
            if toks[i] == "に" && ["つい", "よっ", "よる", "より", "対し", "関し", "とっ", "おい", "わたっ", "沿っ", "基づ", "かけ"].contains(where: { next.hasPrefix($0) }) { continue }
            if toks[i] == "と" && ["し", "とも"].contains(where: { next.hasPrefix($0) }) { continue }
            if toks[i] == "を" && ["めぐ", "通じ", "通し", "もと", L10n.tr("particles.e8f9160a", "中心")].contains(where: { next.hasPrefix($0) }) { continue }
            out.append(Slot(before: toks[..<i].joined(), particle: toks[i], after: toks[(i + 1)...].joined()))
        }
        return out
    }

    struct Source { let ja: String; let zh: String; let key: String? }

    @MainActor
    static func sources() -> [Source] {
        let lib = ContentLibrary.shared
        var s = lib.vocab.filter { !$0.exJa.isEmpty && Planner.sceneOK($0.week) }.map { Source(ja: $0.exJa, zh: $0.exZh, key: nil) }
        for g in lib.grammar where Planner.sceneOK(g.week) {
            for e in g.examples { s.append(Source(ja: e.ja, zh: e.zh, key: nil)) }
        }
        return s
    }

    static func question(_ src: Source, input: Bool) -> Question? {
        guard let slot = slots(in: src.ja).randomElement() else { return nil }
        let p = slot.particle
        let blanked = slot.before + "（　）" + slot.after
        let explain = "\(src.ja)\n\n「\(p)」：\(notes[p] ?? "")"
        if input {
            return Question(kind: .input, skill: .grammar, title: L10n.tr("particles.cdf11579", "格助词填空"),
                            prompt: blanked, subPrompt: src.zh, hint: L10n.tr("particles.23cba1c9", "提示：{0} 个假名", p.count),
                            answers: [p], explanation: explain, placeholder: L10n.tr("particles.d2605439", "输入一个格助词，如 を"), xp: 10)
        }
        let banned = conflicts(p, in: src.ja)
        let pool = particles.filter { $0 != p && !banned.contains($0) }
        // 常见格助词更容易混淆，优先作为干扰项
        let common = pool.filter { ["が", "を", "に", "で", "と"].contains($0) }.shuffled()
        let rest = pool.filter { !common.contains($0) }.shuffled()
        let ds = Array((common + rest).prefix(3))
        guard ds.count == 3 else { return nil }
        return Question(kind: .choice, skill: .grammar, title: L10n.tr("particles.5393ec42", "格助词选择"),
                        prompt: blanked, subPrompt: src.zh,
                        choices: ([p] + ds).shuffled(), answers: [p], explanation: explain, xp: 8)
    }

    @MainActor
    static func drill(count n: Int, input: Bool) -> [Question] {
        var out: [Question] = []
        for s in sources().shuffled() {
            if let q = question(s, input: input), Planner.questionSceneOK(q) { out.append(q) }
            if out.count >= n { break }
        }
        return out
    }

    // MARK: 复合格助词（について・に対して…）

    static let compounds = ["について", "に対して", "によって", "による", "として", "にとって", "に関して", "をめぐって", "にわたって",
                            "を通じて", "を通して", "とともに", "において", "に沿って", "に基づいて", "をもとに", "にかけて", "に応じて", "をはじめ", "に先立って", "にしたがって", "につれて", "に伴って"]

    @MainActor
    static func compoundDrill(count n: Int) -> [Question] {
        let gs = ContentLibrary.shared.grammar.filter { g in
            Planner.sceneOK(g.week) && compounds.contains { g.pattern.contains($0) } && !g.examples.isEmpty
        }
        var rng = SystemRandomNumberGenerator()
        var out: [Question] = []
        while out.count < n && !gs.isEmpty {
            for g in gs.shuffled() where out.count < n { out.append(QuestionFactory.bunpou(g, &rng)) }
        }
        return out
    }
}
