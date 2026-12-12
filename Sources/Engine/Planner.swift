import Foundation

enum StudyCard {
    case vocab(VocabItem)
    case kanji(KanjiItem)
    case grammar(GrammarItem)
    /// 易混对比卡：一个老是错的语法 + 同组容易混的几个
    case contrast(GrammarItem, [GrammarItem])

    var key: String {
        switch self {
        case .vocab(let v): return v.key
        case .kanji(let k): return k.key
        case .grammar(let g): return g.key
        case .contrast(let g, _): return g.key
        }
    }
}

enum SessionStep: Identifiable {
    case section(title: String, emoji: String, detail: String)
    case card(StudyCard)
    case question(Question)
    case reading(ReadingPassage)
    case story(StoryEpisode)

    var id: String {
        switch self {
        case .section(let t, _, _): return "s-\(t)"
        case .card(let c):
            switch c {
            case .vocab(let v): return "cv-\(v.id)"
            case .kanji(let k): return "ck-\(k.char)"
            case .grammar(let g): return "cg-\(g.id)"
            case .contrast(let g, _): return "cc-\(g.id)"
            }
        case .question(let q): return q.id.uuidString
        case .reading(let p): return "r-\(p.id)"
        case .story(let s): return "st-\(s.day)"
        }
    }
    var isQuestion: Bool {
        if case .question = self { return true }
        if case .reading = self { return true }
        return false
    }
}

enum SessionMode: Equatable {
    case daily
    case lesson(LessonKind)
    case boss(week: Int)
    case practice(String)
    case placement
    case quick
}

@MainActor
enum Planner {
    static var lib: ContentLibrary { .shared }
    static var store: UserStore { .shared }

    static let minMinutes = 5, maxMinutes = 240
    static var minutes: Int { min(maxMinutes, max(minMinutes, store.state.settings.dailyMinutes)) }
    static func scale(_ m: Int) -> Double { Double(min(maxMinutes, max(minMinutes, m))) / 60.0 }
    static var scale: Double { scale(minutes) }

    // 新学数量不再随学习时长放大，而是由复习时间预算反推（见 StudyLoad）
    static var newVocabPerDay: Int { StudyLoad.quota().vocab }
    static var newKanjiPerDay: Int { StudyLoad.quota().kanji }
    static var newGrammarPerDay: Int { StudyLoad.quota().grammar }

    static let sceneCount = 9

    /// 场景距离：当前场景为 0，之后的场景依次 1、2…（学完当前场景再去下一个）
    static func sceneRank(_ week: Int, from cur: Int) -> Int { ((week - cur) % sceneCount + sceneCount) % sceneCount }
    static func sceneRank(_ week: Int) -> Int { sceneRank(week, from: currentWeek) }

    // MARK: 按水平出题

    /// 学习者当前所在级别（5 = N5 … 1 = N1）：由浅到深第一个词汇掌握不到 80% 的级别
    private static var _level: (rev: Int, level: Int)?
    static var learnerLevel: Int {
        if let l = _level, l.rev == store.revision { return l.level }
        var total: [Int: Int] = [:], known: [Int: Int] = [:]
        let cards = store.state.cards
        for v in lib.vocab {
            total[v.jlpt, default: 0] += 1
            if cards[v.key] != nil { known[v.jlpt, default: 0] += 1 }
        }
        // 设了起点级别：比它简单的级别当作已过
        var lv = 1
        for l in stride(from: startLevel, through: 1, by: -1) {
            let t = total[l] ?? 0
            if t > 0 && Double(known[l] ?? 0) / Double(t) < 0.8 { lv = l; break }
        }
        _level = (store.revision, lv)
        return lv
    }
    /// 新学内容最多比当前级别难一级（N3 阶段最多到 N2），也最多只降一级（N3 阶段最多降到 N4）
    static var hardestAllowed: Int { max(1, learnerLevel - 1) }
    static var easiestAllowed: Int { min(5, learnerLevel + 1) }
    /// 学习起点（5 = 从 N5 开始）
    static var startLevel: Int { (1...5).contains(store.state.settings.startLevel) ? store.state.settings.startLevel : 5 }
    static func levelOK(_ jlpt: Int) -> Bool { jlpt >= hardestAllowed && jlpt <= easiestAllowed }
    static var autoScene: Bool { !(1...sceneCount).contains(store.state.settings.scene) }
    /// 是否属于当前指定的场景（自动轮换模式时不限制）
    static func sceneOK(_ week: Int) -> Bool { autoScene || week == currentWeek }
    /// 题目是否匹配当前指定的 NPC（自动轮换时放行；无特定场景归属的通用题归当前 NPC）
    static func questionSceneOK(_ q: Question) -> Bool {
        guard !autoScene else { return true }
        guard let w = q.sceneWeek else { return true }
        return w == currentWeek
    }

    /// 按 80% 当前等级 + 最多各 10% 上下相邻等级交错（10 题为一个周期：8 当前 + 1 降一级 + 1 升一级）
    static func interleaveByLevel<T>(_ items: [T], jlpt: (T) -> Int) -> [T] {
        let target = learnerLevel
        var cur = items.filter { jlpt($0) == target }
        var easy = items.filter { jlpt($0) > target }
        var hard = items.filter { jlpt($0) < target }
        var out: [T] = []
        out.reserveCapacity(items.count)
        var ci = 0, ei = 0, hi = 0
        while ci < cur.count {
            let blockEnd = min(cur.count, ci + 8)
            while ci < blockEnd {
                out.append(cur[ci]); ci += 1
            }
            if ei < easy.count {
                out.append(easy[ei]); ei += 1
            } else if ci < cur.count {
                out.append(cur[ci]); ci += 1
            }
            if hi < hard.count {
                out.append(hard[hi]); hi += 1
            } else if ci < cur.count {
                out.append(cur[ci]); ci += 1
            }
        }
        // 当前等级全部出完后，再补剩余的上下相邻等级
        while ei < easy.count || hi < hard.count {
            if ei < easy.count { out.append(easy[ei]); ei += 1 }
            if hi < hard.count { out.append(hard[hi]); hi += 1 }
        }
        return out
    }

    /// 新学排序（只保留当前等级 ±1 级的内容，且跨级比率不超过 10%）：
    /// · 同级别里各场景轮流出（今天的场景排第一）
    /// · 级别按 80% 当前等级 + 各 ≤10% 上下一级交错
    static func levelFirst(_ keys: [String], week: (String) -> Int?, jlpt: (String) -> Int?) -> [String] {
        let cur = currentWeek, auto = autoScene
        var pos: [String: Int] = [:]   // 在（场景, 级别）组里的第几个，用来轮流
        var items: [(key: String, w: Int, l: Int, p: Int)] = []
        for k in keys {
            let w = week(k) ?? 1, l = jlpt(k) ?? 2
            guard levelOK(l), auto || w == cur else { continue }
            let g = "\(w)|\(l)"
            let p = pos[g, default: 0]; pos[g] = p + 1
            items.append((k, w, l, p))
        }
        let sceneSorted = items.sorted { a, b in
            let ra = sceneRank(a.w, from: cur), rb = sceneRank(b.w, from: cur)
            if ra != rb { return ra < rb }
            return a.p < b.p
        }
        return interleaveByLevel(sceneSorted, jlpt: \.l).map(\.key)
    }
    static var kanjiOrder: [String] { levelFirst(lib.orderedKanjiKeys, week: { lib.kanjiItem($0)?.week }, jlpt: { lib.kanjiItem($0)?.jlpt }) }
    static var grammarOrder: [String] { levelFirst(lib.orderedGrammarKeys, week: { lib.grammarItem($0)?.week }, jlpt: { lib.grammarItem($0)?.jlpt }) }

    /// 新词顺序：按水平（见 levelFirst），同级别同场景里在阅读/听力素材中出现得多的词先学
    private static var _vocabOrder: (tag: String, keys: [String])?
    static var vocabOrder: [String] {
        let tag = "\(currentWeek)|\(autoScene)|\(learnerLevel)|\(easiestAllowed)|\(hardestAllowed)"
        if let o = _vocabOrder, o.tag == tag { return o.keys }
        let f = StudyLoad.vocabFrequency
        let base = lib.orderedVocabKeys
        let idx = Dictionary(uniqueKeysWithValues: base.enumerated().map { ($1, $0) })
        // 同场景同级别里：素材中出现得多的词先学，然后交给 levelFirst 做场景轮流与 80/10/10 配比
        let pre = base.sorted { a, b in
            let fa = f[a] ?? 0, fb = f[b] ?? 0
            return fa != fb ? fa > fb : idx[a]! < idx[b]!
        }
        let o = levelFirst(pre, week: { lib.vocabItem($0)?.week }, jlpt: { lib.vocabItem($0)?.jlpt })
        _vocabOrder = (tag, o)
        return o
    }
    static func resetVocabOrder() { _vocabOrder = nil; _level = nil; _dueKeys = nil; _sceneProgress = nil }

    /// 同组易混语法（对比卡用），优先已学过的
    static func confusables(_ g: GrammarItem, n: Int = 3) -> [GrammarItem] {
        let cards = store.state.cards
        return Array(lib.grammarSet(g).filter { $0.id != g.id && $0.group == g.group }
            .sorted { (cards[$0.key] != nil ? 0 : 1, $0.id) < (cards[$1.key] != nil ? 0 : 1, $1.id) }
            .prefix(n))
    }
    /// 阅读/听力篇数：20 分钟以下不安排，之后每小时 1 篇，最多 4 篇
    static var readingPerDay: Int { minutes < 20 ? 0 : min(4, max(1, Int(scale))) }
    static var listeningPerDay: Int { minutes < 20 ? 0 : min(6, max(1, Int((1.5 * scale).rounded()))) }

    /// 按复习预算的长期节奏粗估学完全部 N2 内容的天数（用于设置界面预览）
    static func estimateDays(budgetMinutes b: Int? = nil, dailyMinutes d: Int? = nil) -> Int {
        let left = Double(unlearned(lib.orderedVocabKeys).count + unlearned(lib.orderedKanjiKeys).count + unlearned(lib.orderedGrammarKeys).count)
        let pace = max(1, StudyLoad.steadyNewPerDay(budgetMinutes: b, dailyMinutes: d))
        return Int((left / pace + 25).rounded(.up))
    }

    static func minutesText(_ m: Int) -> String {
        if m < 60 { return L10n.tr("planner.c16d7397", "{0} 分钟", m) }
        return m % 60 == 0 ? L10n.tr("planner.5247a4ad", "{0} 小时", m / 60) : L10n.tr("planner.1cf4ee42", "{0} 小时 {1} 分", m / 60, m % 60)
    }

    static func unlearned(_ keys: [String]) -> [String] { keys.filter { store.state.cards[$0] == nil } }

    /// 今天已新学的数量（按前缀 v: / k: / g:）
    static func learnedToday(_ prefix: String) -> Int {
        let start = Calendar.current.startOfDay(for: Date())
        return store.state.cards.filter { $0.key.hasPrefix(prefix) && $0.value.learnedAt >= start && $0.value.stability < 8 }.count
    }
    static var vocabLeftToday: Int { max(0, newVocabPerDay - learnedToday("v:")) }
    static var kanjiLeftToday: Int { max(0, newKanjiPerDay - learnedToday("k:")) }
    static var grammarLeftToday: Int { max(0, newGrammarPerDay - learnedToday("g:")) }

    /// 当前所在的场景（1 家庭 … 9 医院）：用户选定的，或最早一个还没学完的场景
    static var currentWeek: Int {
        let s = store.state.settings.scene
        if (1...sceneCount).contains(s) { return s }
        // 自动模式：从第 1 个场景开始，选最早一个还没学完的场景
        let un = Set(unlearned(lib.orderedVocabKeys).compactMap { lib.vocabItem($0)?.week })
        for w in 1...sceneCount {
            if un.isEmpty || un.contains(w) { return w }
        }
        return 1
    }
    /// 当前场景的 NPC
    static var sceneHost: Townie { Cast.host(scene: currentWeek) }

    /// 复习卡片所属场景（词汇/语法/汉字返回 1...9；摘句等无场景内容返回 nil）
    static func itemWeek(_ key: String) -> Int? {
        lib.vocabItem(key)?.week ?? lib.grammarItem(key)?.week ?? lib.kanjiItem(key)?.week
    }

    /// 复习卡片是否在当前固定场景内（自动轮换时不限；无场景归属的摘句默认放行）
    static func reviewSceneOK(_ key: String) -> Bool {
        if autoScene { return true }
        guard let w = itemWeek(key) else { return true }
        return w == currentWeek
    }

    /// 复习卡片是否仍在允许的最低难度内（比当前等级简单超过 1 级的旧卡不再出现在日常复习中）
    static func reviewLevelOK(_ key: String) -> Bool {
        guard let lv = itemLevel(key) else { return true }
        return lv <= easiestAllowed
    }

    /// 复习卡片是否同时满足等级与固定场景条件
    static func reviewEligible(_ key: String) -> Bool {
        reviewLevelOK(key) && reviewSceneOK(key)
    }

    private static var _dueKeys: (rev: Int, minute: Int, keys: [String])?
    /// 所有到期的（不含已毕业的，且受等级与固定场景过滤）。按 store.revision + 分钟分桶缓存，避免视图重绘时反复全量扫描
    static func dueKeys(now: Date = Date()) -> [String] {
        let rev = store.revision
        let minute = Int(now.timeIntervalSince1970 / 60)
        if let c = _dueKeys, c.rev == rev, c.minute == minute { return c.keys }
        let keys = store.state.cards.filter { $0.value.due <= now && !$0.value.retired && reviewEligible($0.key) }.sorted { $0.value.due < $1.value.due }.map(\.key)
        _dueKeys = (rev, minute, keys)
        return keys
    }

    static func question(for key: String) -> Question? {
        let m = store.state.cards[key]?.mastery ?? 0
        if let v = lib.vocabItem(key) {
            if m == 1 && JapaneseText.containsKanji(v.word) && Bool.random() && Double.random(in: 0...1) < 0.3 {
                return QuestionFactory.readingChoice(v)
            }
            return QuestionFactory.vocab(v, mastery: m, listeningOK: SpeechService.shared.naturalAvailable)
        }
        if let k = lib.kanjiItem(key) { return QuestionFactory.kanji(k, mastery: m) }
        if let g = lib.grammarItem(key) { return QuestionFactory.grammar(g, mastery: m, listeningOK: SpeechService.shared.naturalAvailable) }
        if key.hasPrefix("s:"), let ms = store.state.mined.first(where: { $0.key == key }) { return QuestionFactory.mined(ms, mastery: m) }
        return nil
    }

    // MARK: 每日课程

    static func dailySession() -> [SessionStep] {
        var steps: [SessionStep] = []
        let area = lib.area(week: currentWeek)

        // ① 晨间复习：只出预算内的量（最快忘的、难点、妖怪优先），剩下的顺延
        let yokaiKeys = Set(store.activeYokai.map(\.key))
        let review = interleave(StudyLoad.reviewQueue())
        if !review.isEmpty {
            let deferred = StudyLoad.deferredCount
            steps.append(.section(title: "朝の復習", emoji: "🌅", detail: L10n.tr("planner.1a113d55", "今天复习 {0} 项 · 其中易错点 {1} 个", review.count, review.filter { yokaiKeys.contains($0) }.count)
                                  + (deferred > 0 ? L10n.tr("planner.b83a0d9e", " · 另有 {0} 项顺延到之后几天", deferred) : "")))
            steps += reviewSteps(review)
        }

        // ② 今日词汇 + 汉字
        let nv = Array(unlearned(vocabOrder).prefix(vocabLeftToday)).compactMap { lib.vocabItem($0) }
        let nk = Array(unlearned(kanjiOrder).prefix(kanjiLeftToday)).compactMap { lib.kanjiItem($0) }
        if !nv.isEmpty || !nk.isEmpty {
            steps.append(.section(title: "今日の言葉", emoji: area?.emoji ?? "📚", detail: L10n.tr("planner.278207db", "{0}场景 · 新词 {1} 个 · 新汉字 {2} 个", area?.name ?? "", nv.count, nk.count)))
            for group in nv.chunked(5) {
                steps += group.map { .card(.vocab($0)) }
                steps += group.map { .question(QuestionFactory.vocab($0, mastery: 0, listeningOK: false)) }
                if group.count >= 4 { steps.append(.question(QuestionFactory.match(group))) }
            }
            for k in nk {
                steps.append(.card(.kanji(k)))
                steps.append(.question(QuestionFactory.kanji(k, mastery: 0)))
            }
        }

        // ②′ 真题题型小练：N3 阶段以 N3 题为主（最多 10% N2）；N2 及以上以 N2 题为主
        if minutes >= 15 && learnerLevel <= 3 {
            var rng = SystemRandomNumberGenerator()
            let j2 = lib.jlpt
            let j3 = lib.n3.jlpt
            let pool: [Question]
            let label: String
            if learnerLevel == 3 && (!j3.iikae.isEmpty || !j3.youhou.isEmpty) {
                var n3Pool: [Question] = Array(j3.iikae.shuffled().lazy.map { QuestionFactory.iikae($0, &rng, level: 3) }.filter { questionSceneOK($0) }.prefix(30))
                n3Pool += Array(j3.youhou.shuffled().lazy.map { QuestionFactory.youhou($0, &rng, level: 3) }.filter { questionSceneOK($0) }.prefix(30))
                var n2Pool: [Question] = Array(j2.goukei.shuffled().lazy.map { QuestionFactory.goukei($0, &rng, level: 2) }.filter { questionSceneOK($0) }.prefix(10))
                n2Pool += Array(j2.iikae.shuffled().lazy.map { QuestionFactory.iikae($0, &rng, level: 2) }.filter { questionSceneOK($0) }.prefix(10))
                n2Pool += Array(j2.youhou.shuffled().lazy.map { QuestionFactory.youhou($0, &rng, level: 2) }.filter { questionSceneOK($0) }.prefix(10))
                let ordered = interleaveByLevel(freshFirst(n3Pool.shuffled()) + freshFirst(n2Pool.shuffled()), jlpt: { $0.level ?? 2 })
                pool = ordered
                label = L10n.tr("planner.3e409b3c", "N3 真题形式：言い換え類義・用法")
            } else {
                var n2Pool: [Question] = Array(j2.goukei.shuffled().lazy.map { QuestionFactory.goukei($0, &rng, level: 2) }.filter { questionSceneOK($0) }.prefix(30))
                n2Pool += Array(j2.iikae.shuffled().lazy.map { QuestionFactory.iikae($0, &rng, level: 2) }.filter { questionSceneOK($0) }.prefix(30))
                n2Pool += Array(j2.youhou.shuffled().lazy.map { QuestionFactory.youhou($0, &rng, level: 2) }.filter { questionSceneOK($0) }.prefix(30))
                pool = freshFirst(n2Pool.shuffled())
                label = L10n.tr("planner.0acebc93", "N2 真题形式：語形成・言い換え類義・用法")
            }
            let qs = fill(pool, seconds: Planner.lessonSeconds)
            if !qs.isEmpty {
                steps.append(.section(title: "語彙力チェック", emoji: "🧱", detail: L10n.tr("planner.c35c6643", "{0} {1} 题", label, qs.count)))
                steps += qs.map { .question($0) }
            }
        }

        // ③ 语法道场
        let ng = Array(unlearned(grammarOrder).prefix(grammarLeftToday)).compactMap { lib.grammarItem($0) }
        if !ng.isEmpty {
            steps.append(.section(title: L10n.tr("lessons.76925832", "文法道場"), emoji: "🥋", detail: ng.map(\.pattern).joined(separator: "、")))
            for g in ng {
                steps.append(.card(.grammar(g)))
                steps.append(.question(QuestionFactory.grammar(g, mastery: 0)))
                steps.append(.question(QuestionFactory.grammar(g, mastery: 1)))
            }
        }

        // ④ 阅读任务
        let ps = nextReadings(readingPerDay)
        if !ps.isEmpty {
            steps.append(.section(title: L10n.tr("lessons.9da72d1f", "読解クエスト"), emoji: "📖", detail: ps.map { "\($0.displayKind)「\($0.title)」" }.joined(separator: "、") + L10n.tr("planner.876d740e", " · 计时阅读")))
            steps += ps.map { .reading($0) }
        }

        // ⑤ 听力（仅在有自然语音时）
        // 篇数至少凑够大半关的时间，免得一关只有一道题
        var ls = SpeechService.shared.naturalAvailable ? nextListenings(listeningPerDay) : []
        if !ls.isEmpty {
            let more = nextListenings(listeningPerDay + 6)
            for l in more where !ls.contains(l) {
                if ls.reduce(0, { $0 + QuestionFactory.listening($1).estSeconds }) >= Planner.lessonSeconds * 7 / 10 { break }
                ls.append(l)
            }
        }
        if !ls.isEmpty {
            steps.append(.section(title: L10n.tr("lessons.11142e0e", "聴解ラジオ"), emoji: "🎧", detail: ls.map { "\($0.kind)「\($0.title)」" }.joined(separator: "、")))
            steps += ls.map { .question(QuestionFactory.listening($0)) }
        }

        // ⑥ 翻译工坊：用已学语法（同样限制在当前等级 ±1 级以内）
        let learnedG = store.state.cards.keys.filter { $0.hasPrefix("g:") }.compactMap { lib.grammarItem($0) }
            .filter { levelOK($0.jlpt) && (autoScene || $0.week == currentWeek) }
        let pool = (learnedG + ng).shuffled()
        // 直接用固定题型出题（以前随机出题后再过滤，常常只剩一两题），题量按用时：至少一关，时间多的人多几关
        var trans: [Question] = []
        if minutes >= 15 && !pool.isEmpty {
            var cand: [Question] = []
            for g in pool.prefix(40) {
                let makers: [(GrammarItem) -> Question?] = [{ QuestionFactory.grammarZhJa($0) }, { QuestionFactory.grammarJaZh($0) }, { QuestionFactory.grammarErrorFix($0) }]
                if let q = makers.shuffled().lazy.compactMap({ $0(g) }).first { cand.append(q) }
            }
            if let q = keigoPool(forWeek: currentWeek).shuffled().lazy.map({ (Bool.random() ? QuestionFactory.keigoChoice($0) : nil) ?? QuestionFactory.keigo($0) }).first(where: { questionSceneOK($0) }) {
                cand.insert(q, at: min(2, cand.count))
            }
            let budget = Planner.lessonSeconds * max(1, Int((scale * 1.5).rounded()))
            trans = fill(freshFirst(cand), seconds: min(budget, 3 * Planner.lessonSeconds))
        }
        if !trans.isEmpty {
            steps.append(.section(title: L10n.tr("lessons.bbecdb2d", "翻訳工房"), emoji: "✍️", detail: L10n.tr("planner.28f4097c", "汉译日 · 日译汉 · 敬语")))
            steps += trans.map { .question($0) }
        }

        // ⑦ 今日剧情：跟随当前场景解锁对应 NPC 的下一话
        let sw = currentWeek
        let unlocked = store.state.unlockedStoryCount(for: sw)
        if store.state.storySeenToday != UserStore.todayKey,
           unlocked < storyCap(week: sw),
           let ep = lib.story(week: sw, ep: unlocked + 1) {
            steps.append(.story(ep))
        }
        _ = area
        return dedupe(steps)
    }

    /// 复习打散：同一个知识点不连着出，同组语法尽量分开
    static func interleave(_ keys: [String]) -> [String] {
        var pool = keys.shuffled(), out: [String] = []
        func group(_ k: String) -> String { lib.grammarItem(k)?.group ?? String(k.prefix(2)) }
        while !pool.isEmpty {
            let lastG = out.last.map(group)
            let i = pool.firstIndex { group($0) != lastG || !$0.hasPrefix("g:") } ?? 0
            out.append(pool.remove(at: i))
        }
        return out
    }

    /// 复习步骤：难点先重新学一遍（语法还要看对比卡、做易混辨析），反复错过的语法加一道易混题
    static func reviewSteps(_ keys: [String]) -> [SessionStep] {
        var out: [SessionStep] = []
        for k in keys {
            let c = store.state.cards[k]
            if c?.isLeech == true {
                if let v = lib.vocabItem(k) { out.append(.card(.vocab(v))) }
                else if let kk = lib.kanjiItem(k) { out.append(.card(.kanji(kk))) }
                else if let g = lib.grammarItem(k) {
                    let others = confusables(g)
                    out.append(.card(others.isEmpty ? .grammar(g) : .contrast(g, others)))
                }
            }
            if let g = lib.grammarItem(k), (c?.lapses ?? 0) >= 2, let q = QuestionFactory.grammarContrast(g) {
                out.append(.question(q))
                continue
            }
            if let q = question(for: k) { out.append(.question(q)) }
        }
        return out
    }

    /// 同一天的课程里不出两道一样的题；最近做过的题换个题型再出（实在换不了就往后放/去掉）
    static func dedupe(_ steps: [SessionStep]) -> [SessionStep] {
        var seen = Set<String>()
        var out: [SessionStep] = []
        for s in steps {
            guard case .question(var q) = s else { out.append(s); continue }
            // 真题形式的题不换题型；其他有知识点的题可以换个题型重出
            let canRegen = q.itemKey != nil && !q.title.hasPrefix(L10n.tr("planner.b633603b", "問題")) && q.kind != .listen
            var tries = 0
            while canRegen, tries < 5, seen.contains(q.signature) || RecentQuestions.isRecent(q),
                  let key = q.itemKey, let nq = regenerate(key, like: q) {
                q = nq; tries += 1
            }
            if seen.contains(q.signature) { continue }
            seen.insert(q.signature)
            out.append(.question(q))
        }
        return out
    }

    /// 同一个知识点换一道题（尽量保持难度）
    static func regenerate(_ key: String, like q: Question) -> Question? {
        if let g = lib.grammarItem(key), store.state.cards[key] == nil {
            return QuestionFactory.grammar(g, mastery: Int.random(in: 0...1))
        }
        if let v = lib.vocabItem(key), store.state.cards[key] == nil {
            return QuestionFactory.vocab(v, mastery: 0, listeningOK: false)
        }
        if let k = lib.kanjiItem(key), store.state.cards[key] == nil {
            return QuestionFactory.kanji(k, mastery: 0)
        }
        return question(for: key)
    }

    /// 没做过的在前，做过的按时间从久到近往后排
    static func freshFirst(_ qs: [Question]) -> [Question] {
        let t = qs.map { RecentQuestions.lastSeen($0)?.timeIntervalSince1970 ?? 0 }
        return zip(qs, t).enumerated().sorted { ($0.element.1, $0.offset) < ($1.element.1, $1.offset) }.map(\.element.0)
    }

    /// 从前往后取题，直到估计用时够 seconds
    static func fill(_ qs: [Question], seconds: Int) -> [Question] {
        var out: [Question] = [], acc = 0
        var seen = Set<String>()
        for q in qs where acc < seconds && seen.insert(q.signature).inserted {
            out.append(q); acc += q.estSeconds + 4
        }
        return out
    }

    /// 剧情按对应场景学习进度解锁：每场景 10 话，每天最多一话；第 10 话需该场景进度 ≥ 90% 或通过结业考
    static func storyCap(week: Int) -> Int {
        let total = lib.stories(week: week).count
        guard total > 0 else { return 0 }
        let progress = sceneProgress(week)
        if progress >= 0.9 || store.state.bossCleared.contains(week) { return total }
        return min(total - 1, Int(progress * Double(total - 1)) + 1)
    }

    static func nextReading() -> ReadingPassage? {
        let done = Set(store.state.readingDone)
        let w = currentWeek
        let cand = lib.readings.filter { !done.contains($0.id) }
        return cand.min { (sceneRank($0.week, from: w), -$0.jlpt) < (sceneRank($1.week, from: w), -$1.jlpt) } ?? lib.readings.randomElement()
    }

    /// 阅读/听力素材排序：规则同 levelFirst（不超出水平；自动轮换时各场景轮流，指定场景只取该场景）。
    /// 当前水平里没有可用素材时放宽水平限制
    static func sceneMixed<T>(_ xs: [T], week: (T) -> Int, jlpt: (T) -> Int, id: (T) -> String, from cur: Int) -> [T] {
        let auto = autoScene
        let inScene = xs.filter { auto || week($0) == cur }
        let fit = inScene.filter { levelOK(jlpt($0)) }
        let notTooEasy = inScene.filter { jlpt($0) <= easiestAllowed }
        let base = !fit.isEmpty ? fit : (!notTooEasy.isEmpty ? notTooEasy : inScene)
        var pos: [String: Int] = [:]
        let tagged = base.map { x -> (T, Int) in
            let g = "\(week(x))|\(jlpt(x))"; let p = pos[g, default: 0]; pos[g] = p + 1; return (x, p)
        }
        let sceneSorted = tagged.sorted { a, b in
            let ra = sceneRank(week(a.0), from: cur), rb = sceneRank(week(b.0), from: cur)
            if ra != rb { return ra < rb }
            if a.1 != b.1 { return a.1 < b.1 }
            return id(a.0) < id(b.0)
        }.map(\.0)
        return interleaveByLevel(sceneSorted, jlpt: jlpt)
    }

    static func nextReadings(_ k: Int) -> [ReadingPassage] {
        guard k > 0 else { return [] }
        let done = Set(store.state.readingDone)
        let w = currentWeek
        let all = lib.readings.filter { !done.contains($0.id) }
        let ordered = sceneMixed(all, week: \.week, jlpt: \.jlpt, id: \.id, from: w)
        let r = Array(ordered.prefix(k))
        return r.isEmpty ? Array(sceneMixed(lib.readings.shuffled(), week: \.week, jlpt: \.jlpt, id: \.id, from: w).prefix(k)) : r
    }

    static func nextListenings(_ k: Int) -> [ListeningItem] {
        guard k > 0 else { return [] }
        let done = Set(store.state.listeningDone)
        let all = lib.listening.filter { !done.contains($0.id) }
        let w = currentWeek
        let ordered = sceneMixed(all, week: \.week, jlpt: \.jlpt, id: \.id, from: w)
        let r = Array(ordered.prefix(k))
        return r.isEmpty ? Array(sceneMixed(lib.listening.shuffled(), week: \.week, jlpt: \.jlpt, id: \.id, from: w).prefix(k)) : r
    }

    static func nextListening() -> ListeningItem? {
        let done = Set(store.state.listeningDone)
        let cand = lib.listening.filter { !done.contains($0.id) }
        return cand.filter { $0.week == currentWeek }.first ?? cand.first ?? lib.listening.randomElement()
    }

    // MARK: 场景结业考（从该场景已学过的内容里出题）

    static func bossQuestions(week: Int) -> [SessionStep] {
        let cards = store.state.cards
        func learnedFirst<T>(_ xs: [T], _ key: (T) -> String, jlpt: (T) -> Int) -> [T] {
            let fit = xs.filter { levelOK(jlpt($0)) }
            let base = fit.isEmpty ? xs : fit
            return base.shuffled().sorted { (cards[key($0)] != nil ? 0 : 1) < (cards[key($1)] != nil ? 0 : 1) }
        }
        let vk = learnedFirst(lib.vocab.filter { $0.week == week }, \.key, jlpt: \.jlpt).prefix(8)
        let gk = learnedFirst(lib.grammar.filter { $0.week == week }, \.key, jlpt: \.jlpt).prefix(7)
        let kk = learnedFirst(lib.kanji.filter { $0.week == week }, \.key, jlpt: \.jlpt).prefix(3)
        var qs: [Question] = vk.map { QuestionFactory.vocab($0, mastery: 2, listeningOK: SpeechService.shared.naturalAvailable) }
        qs += gk.map { QuestionFactory.grammar($0, mastery: 2) }
        qs += kk.map { QuestionFactory.kanji($0, mastery: 2) }
        if let k = keigoPool(forWeek: week).randomElement() { qs.append(QuestionFactory.keigo(k)) }
        let listenInScene = lib.listening.filter { $0.week == week }
        let listenFit = listenInScene.filter { levelOK($0.jlpt) }
        if SpeechService.shared.naturalAvailable, let l = (listenFit.isEmpty ? listenInScene : listenFit).randomElement() {
            qs.append(QuestionFactory.listening(l))
        }
        return qs.shuffled().map { .question($0) }
    }

    /// 按场景过滤敬语题：职场称谓仅限公司(7)，医生/患者仅限医院(9)，老师仅限学校(3)/医院(9)，客人仅限服务/职场场景(4/5/7/8)
    static func keigoPool(forWeek week: Int) -> [KeigoItem] {
        let filtered = lib.keigo.filter { k in
            let p = k.plain
            if p.contains("社長") || p.contains("部長") || p.contains("課長") { return week == 7 }
            if p.contains("医者") || p.contains("患者") { return week == 9 }
            if p.contains("先生") { return week == 3 || week == 9 }
            if p.contains("お客様") { return [4, 5, 7, 8].contains(week) }
            return true
        }
        return filtered.isEmpty ? lib.keigo : filtered
    }

    private static var _sceneProgress: (rev: Int, map: [Int: Double])?
    /// 场景学习进度（词汇 + 语法 + 汉字中已学的比例），按 store.revision 缓存避免反复过滤全词库
    static func sceneProgress(_ week: Int) -> Double {
        let rev = store.revision
        if let c = _sceneProgress, c.rev == rev, let val = c.map[week] { return val }
        let keys = lib.vocab.filter { $0.week == week }.map(\.key) + lib.grammar.filter { $0.week == week }.map(\.key)
            + lib.kanji.filter { $0.week == week }.map(\.key)
        let val = keys.isEmpty ? 0 : Double(keys.filter { store.state.cards[$0] != nil }.count) / Double(keys.count)
        var map = (_sceneProgress?.rev == rev) ? (_sceneProgress?.map ?? [:]) : [:]
        map[week] = val
        _sceneProgress = (rev, map)
        return val
    }

    /// 该场景学过四成以上即可挑战结业考
    static func bossAvailable(week: Int) -> Bool {
        guard !store.state.bossCleared.contains(week) else { return false }
        return sceneProgress(week) >= 0.4
    }

    // MARK: 入学诊断

    /// 能力测试各题型权重：听力、例句重组、汉译日、改错权重更高（2.0），其余题型为 1.0
    static func placementWeight(for kind: QKind) -> Double {
        switch kind {
        case .listen, .reorder, .translateZhJa, .errorFix:
            return 2.0
        default:
            return 1.0
        }
    }

    /// 按级别测水平：N5→N1 每个级别对现有可用题型各出 1 道（去掉汉字猜义和二选一判断），
    /// 语音关闭时不出听力/听写/口语；听力、例句重组、汉译日、改错计分权重更高
    static func placementSteps() -> [SessionStep] {
        let audioOK = SpeechService.shared.naturalAvailable
        let speakOK = Speaking.enabled
        var rng = SystemRandomNumberGenerator()
        var qs: [Question] = []
        for l in stride(from: 5, through: 1, by: -1) {
            var picked: [Question] = []
            var usedKeys = Set<String>()
            var usedKinds = Set<QKind>()
            let vs = lib.vocab.filter { $0.jlpt == l }.shuffled()
            let gs = lib.grammar.filter { $0.jlpt == l && !$0.examples.isEmpty }.shuffled()

            func add(_ raw: Question, keys: [String] = []) {
                guard !usedKinds.contains(raw.kind) else { return }
                var q = raw
                q.level = l
                usedKinds.insert(q.kind)
                for k in keys { usedKeys.insert(k) }
                picked.append(q)
            }

            // 1. 选择题（.choice）：用 ★ 排序或文脉规定，不出汉字猜义与二选一判断
            if let g = gs.first(where: { !usedKeys.contains($0.key) }) {
                add(QuestionFactory.star(g, &rng), keys: [g.key])
            } else if let v = vs.first(where: { !usedKeys.contains($0.key) && !$0.exJa.isEmpty && $0.exJa.contains($0.word) }) {
                add(QuestionFactory.bunmyaku(v, &rng), keys: [v.key])
            }

            // 2. 输入题（.input）：优先语境填空，其次读音输入
            if let v = vs.first(where: { !usedKeys.contains($0.key) && !$0.exJa.isEmpty && $0.exJa.contains($0.word) }),
               let q = QuestionFactory.wordFromDefinition(v) {
                add(q, keys: [v.key])
            } else if let v = vs.first(where: { !usedKeys.contains($0.key) && JapaneseText.containsKanji($0.word) }) {
                add(QuestionFactory.writeKana(v), keys: [v.key])
            }

            // 3. 例句重组（.reorder，高权重）
            if let v = vs.first(where: { !usedKeys.contains($0.key) && !$0.exJa.isEmpty && !$0.exZh.isEmpty && $0.exJa.contains($0.word) }),
               let q = QuestionFactory.exampleReorder(v) {
                add(q, keys: [v.key])
            } else if let g = gs.first(where: { !usedKeys.contains($0.key) }),
                      let q = QuestionFactory.grammarReorder(g) {
                add(q, keys: [g.key])
            }

            // 4. 连连看（.match）：优先挑假名词避免靠汉字直猜
            let matchKana = vs.filter { !usedKeys.contains($0.key) && !JapaneseText.containsKanji($0.word) }
            let matchRest = vs.filter { !usedKeys.contains($0.key) && JapaneseText.containsKanji($0.word) }
            let matchPool = Array((matchKana + matchRest).prefix(4))
            if matchPool.count >= 4 {
                add(QuestionFactory.match(matchPool), keys: matchPool.map(\.key))
            }

            // 5. 汉译日（.translateZhJa，高权重）
            if let g = gs.first(where: { !usedKeys.contains($0.key) }),
               let q = QuestionFactory.grammarZhJa(g) {
                add(q, keys: [g.key])
            } else if let v = vs.first(where: { !usedKeys.contains($0.key) && !$0.exJa.isEmpty && !$0.exZh.isEmpty }),
                      let q = QuestionFactory.vocabZhJa(v) {
                add(q, keys: [v.key])
            }

            // 6. 日译汉（.translateJaZh）
            if let g = gs.first(where: { !usedKeys.contains($0.key) }),
               let q = QuestionFactory.grammarJaZh(g) {
                add(q, keys: [g.key])
            }

            // 7. 听力选择（.listen，高权重，语音开启时）
            if audioOK, let li = lib.listening.filter({ $0.jlpt == l }).shuffled().first {
                add(QuestionFactory.listening(li))
            }

            // 8. 听写（.dictation，语音开启时）
            if audioOK, let v = vs.first(where: { !usedKeys.contains($0.key) }) {
                let npc = Cast.host(scene: v.week)
                add(Question(kind: .dictation, skill: .listening, itemKey: v.key, title: L10n.tr("planner.3dcf3e99", "听写"),
                             prompt: L10n.tr("planner.9fe3957b", "听发音，写出这个词"), subPrompt: L10n.tr("moreQuestions.26a37f6e", "汉字或假名均可"),
                             answers: [v.word, v.reading], explanation: "\(v.word)［\(v.reading)］\(v.meaning)",
                             audio: [ListeningLine(speaker: npc.voiceSpeaker, text: v.word, voice: npc.id)], audioSeed: v.id, xp: 12), keys: [v.key])
            }

            // 9. 改错题（.errorFix，高权重，该级别有改错素材时）
            if let g = gs.first(where: { !usedKeys.contains($0.key) && $0.mistake != nil }),
               let q = QuestionFactory.grammarErrorFix(g) {
                add(q, keys: [g.key])
            }

            // 10. 口语跟读（.speak，语音与口语均开启时）
            if speakOK, let v = vs.first(where: { !usedKeys.contains($0.key) && !$0.exJa.isEmpty && $0.exJa.count <= 40 }) {
                add(QuestionFactory.speak(v.exJa, zh: v.exZh, skill: .vocab, key: v.key, title: L10n.tr("planner.29d8eab7", "口语 · 读句子"),
                                          explanation: L10n.tr("planner.29475b53", "{0}［{1}］{2}\n例：{3}\n　　{4}", v.word, v.reading, v.meaning, v.exJa, v.exZh)), keys: [v.key])
            }

            qs += picked.shuffled()
        }
        let detail = audioOK
            ? L10n.tr("planner.30f61877", "共 {0} 题，从 N5 到 N1 由浅到深，每级涵盖全部可用题型各 1 道（听力、例句重组、汉译日、改错权重更高）。当前级别错题较多会自动提前结束并判定水平在该级别以下，不会的题直接点「答案」跳过就好", qs.count)
            : L10n.tr("planner.9b493c2c", "共 {0} 题，从 N5 到 N1 由浅到深，每级涵盖全部非语音题型各 1 道（例句重组、汉译日、改错权重更高；当前已关闭语音，暂不出听力、听写与口语题）。当前级别错题较多会自动提前结束，不会的题直接点「答案」跳过就好", qs.count)
        return [.section(title: L10n.tr("planner.4b9f48a5", "入学诊断"), emoji: "🧭", detail: detail)] + qs.map { .question($0) }
    }

    static func itemLevel(_ key: String) -> Int? {
        lib.vocabItem(key)?.jlpt ?? lib.grammarItem(key)?.jlpt ?? lib.kanjiItem(key)?.jlpt
    }

    /// 诊断结果 → 估计级别：由浅到深，第一个加权得分不到 75% 的级别就是起点
    static func placementLevel(results: [(key: String?, level: Int?, kind: QKind, ok: Bool)]) -> Int {
        var score: [Int: (ok: Double, total: Double)] = [:]
        for r in results {
            guard let l = r.level ?? r.key.flatMap(itemLevel) else { continue }
            let w = placementWeight(for: r.kind)
            var s = score[l] ?? (0, 0)
            s.total += w
            if r.ok { s.ok += w }
            score[l] = s
        }
        for l in stride(from: 5, through: 1, by: -1) {
            guard let s = score[l], s.total > 0 else { continue }
            if s.ok / s.total < 0.75 { return l }
        }
        return 1
    }

    /// 诊断结果：定下起点级别；答对的题（限起点 ±1 级以内）进复习；仅从比起点低 1 级的词抽 25% 进复习，避免跨 2 级出题
    static func applyPlacement(results: [(key: String?, level: Int?, kind: QKind, ok: Bool)]) {
        let level = placementLevel(results: results)
        let easiest = min(5, level + 1)
        let totalW = results.reduce(0.0) { $0 + placementWeight(for: $1.kind) }
        let rightW = results.filter(\.ok).reduce(0.0) { $0 + placementWeight(for: $1.kind) }
        store.update { st in
            st.placementDone = true
            st.placementScore = totalW == 0 ? 0 : rightW / totalW
            st.settings.startLevel = level
            for r in results where r.ok {
                guard let k = r.key else { continue }
                if let lv = r.level ?? itemLevel(k), lv > easiest { continue }
                var c = SRSCard(); c.stability = 8; c.difficulty = 4; c.reps = 1
                c.lastReview = Date(); c.due = Date().addingTimeInterval(5 * 86400)
                st.cards[k] = c
            }
            if level < 5 {
                let oneLevelEasier = lib.vocab.filter { $0.jlpt == level + 1 && st.cards[$0.key] == nil }
                for v in oneLevelEasier.shuffled().prefix(oneLevelEasier.count / 4) {
                    var c = SRSCard(); c.stability = 10; c.difficulty = 4; c.reps = 1; c.lastReview = Date()
                    c.due = Date().addingTimeInterval(Double.random(in: 2...30) * 86400)
                    st.cards[v.key] = c
                }
            }
        }
        resetVocabOrder()
        LessonPlan.shared.invalidate()
        LessonPlan.shared.rebuildNow()
    }
}

extension Array {
    func chunked(_ n: Int) -> [[Element]] {
        stride(from: 0, to: count, by: n).map { Array(self[$0..<Swift.min($0 + n, count)]) }
    }
}

// MARK: - N2 就绪度

struct ReadinessReport {
    struct Part: Identifiable { let skill: Skill; let value: Double; let weight: Double; let note: String; var id: String { skill.rawValue } }
    let parts: [Part]
    let overall: Double
    let mockBlend: Double?
    let remainingVocab: Int
    let remainingKanji: Int
    let remainingGrammar: Int
    let estimatedDays: Int
    let pacePerDay: Double
    var distanceText: String {
        if overall >= 0.95 { return L10n.tr("planner.e59dc490", "已达到 N2 水平！可以报名考试了 🎉") }
        return String(format: L10n.tr("planner.a66f42f9", "距离 N2 还差 %.0f%%"), (1 - overall) * 100)
    }
}

@MainActor
enum Readiness {
    private static var cached: (rev: Int, natural: Bool, day: String, report: ReadinessReport)?

    /// 进度报告计算量较大，学习数据未变化时直接用缓存
    static func report() -> ReadinessReport {
        let rev = UserStore.shared.revision, nat = SpeechService.shared.naturalAvailable, day = UserStore.todayKey
        if let c = cached, c.rev == rev, c.natural == nat, c.day == day { return c.report }
        let r = compute()
        cached = (rev, nat, day, r)
        return r
    }

    private static func compute() -> ReadinessReport {
        let lib = ContentLibrary.shared, st = UserStore.shared.state
        func coverage(_ keys: [String]) -> Double {
            guard !keys.isEmpty else { return 0 }
            let sum = keys.reduce(0.0) { acc, k in
                guard let c = st.cards[k] else { return acc }
                return acc + min(1, c.stability / 21) * 0.7 + (c.reps > 0 ? 0.3 : 0)
            }
            return sum / Double(keys.count)
        }
        let vk = lib.vocab.map(\.key), kk = lib.kanji.map(\.key), gk = lib.grammar.map(\.key)
        let v = coverage(vk), k = coverage(kk), g = coverage(gk)
        let rs = st.readingRecords.suffix(8)
        let rAcc = rs.isEmpty ? 0 : rs.map(\.accuracy).reduce(0, +) / Double(rs.count)
        let rSpd = rs.isEmpty ? 0 : rs.map(\.charsPerMinute).reduce(0, +) / Double(rs.count)
        let reading = rs.isEmpty ? 0 : (0.6 * min(1, rAcc / 0.8) + 0.4 * min(1, rSpd / 400)) * min(1, Double(st.readingRecords.count) / 12)
        let ls = UserStore.shared.skill(.listening)
        let listening = min(1, ls.recentRate / 0.8) * min(1, Double(ls.total) / 40)
        let ts = UserStore.shared.skill(.translation)
        let trans = min(1, ts.recentRate / 0.8) * min(1, Double(ts.total) / 60) * (0.5 + 0.5 * g)

        let parts: [ReadinessReport.Part] = [
            .init(skill: .vocab, value: v, weight: 0.24, note: L10n.tr("planner.93db9e9d", "已掌握 {0}/{1} 词", vk.filter { st.cards[$0]?.isMastered == true }.count, vk.count)),
            .init(skill: .kanji, value: k, weight: 0.10, note: L10n.tr("planner.a017e812", "已掌握 {0}/{1} 字", kk.filter { st.cards[$0]?.isMastered == true }.count, kk.count)),
            .init(skill: .grammar, value: g, weight: 0.24, note: L10n.tr("planner.0db18dbd", "已掌握 {0}/{1} 项", gk.filter { st.cards[$0]?.isMastered == true }.count, gk.count)),
            .init(skill: .reading, value: reading, weight: 0.18, note: rs.isEmpty ? L10n.tr("planner.ffb0e085", "尚无阅读记录") : String(format: L10n.tr("planner.8c6e0b94", "正确率 %.0f%% · %.0f 字/分"), rAcc * 100, rSpd)),
            .init(skill: .listening, value: listening, weight: 0.12, note: ls.total == 0 ? L10n.tr("planner.e30c4c6c", "尚无听力记录") : String(format: L10n.tr("planner.a8482db3", "近期正确率 %.0f%%"), ls.recentRate * 100)),
            .init(skill: .translation, value: trans, weight: 0.12, note: ts.total == 0 ? L10n.tr("planner.069ff621", "尚无翻译记录") : String(format: L10n.tr("planner.a8482db3", "近期正确率 %.0f%%"), ts.recentRate * 100)),
        ]
        // 未配置自然语音时，听力不计入总进度（权重按比例分给其他技能）
        let counted = SpeechService.shared.naturalAvailable ? parts : parts.filter { $0.skill != .listening }
        let wsum = counted.reduce(0) { $0 + $1.weight }
        var overall = counted.reduce(0) { $0 + $1.value * $1.weight } / max(wsum, 0.01)
        var blend: Double? = nil
        if let m = st.mocks.last, Date().timeIntervalSince(m.date) < 21 * 86400 {
            let mv = min(1, Double(m.total) / 110)
            blend = mv
            overall = overall * 0.6 + mv * 0.4
        }
        let rv = vk.filter { st.cards[$0] == nil }.count
        let rk = kk.filter { st.cards[$0] == nil }.count
        let rg = gk.filter { st.cards[$0] == nil }.count

        // 预计天数：按设定的每日新学量 + 巩固期
        let recentDays = st.days.sorted { $0.key > $1.key }.prefix(7).map(\.value)
        let observed = recentDays.isEmpty ? 0 : Double(recentDays.map(\.newItems).reduce(0, +)) / 7.0
        let planned = StudyLoad.steadyNewPerDay()
        let pace = observed > 3 ? (observed * 0.5 + planned * 0.5) : planned
        let remainingItems = Double(rv + rk + rg)
        let learnDays = remainingItems / max(pace, 1) * 7 / 6   // 每周 6 天学新
        let consolidate = max(0, (1 - overall) * 25)
        let est = Int((learnDays + consolidate).rounded(.up))
        return ReadinessReport(parts: parts, overall: min(1, overall), mockBlend: blend,
                               remainingVocab: rv, remainingKanji: rk, remainingGrammar: rg,
                               estimatedDays: overall >= 0.95 ? 0 : est, pacePerDay: pace)
    }
}
