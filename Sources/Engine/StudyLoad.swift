import Foundation

// MARK: - 复习负荷：按“时间预算”决定每天学多少新的
//
// 每天的复习量由“每天新学多少”决定，而不是“总共学过多少”：一个知识点的复习集中在头一个月，
// 之后间隔拉到几个月，对每日负担几乎没有影响。所以这里不再按学习时长线性放大新学数量，
// 而是先定一个每日间隔重复的时间预算，再用 FSRS 模拟未来两周每天的到期量，反推今天还能学几个新的。
// 多出来的学习时间交给阅读、听力、翻译（它们不会产生复习债务）。

@MainActor
enum StudyLoad {
    static var store: UserStore { .shared }
    static let horizon = 14

    // MARK: 用时估计

    /// 一次复习的平均用时（秒，含看反馈）
    static func reviewSeconds(_ key: String) -> Double {
        switch key.prefix(2) {
        case "g:": return 42
        case "s:": return 48
        case "k:": return 22
        default: return 20
        }
    }

    /// 学一个新知识点当天的用时（学习卡 + 紧跟的练习题）
    static func learnSeconds(_ prefix: String) -> Double {
        switch prefix {
        case "g:": return 45 + 2 * 34
        case "k:": return 25 + 24
        default: return 15 + 22
        }
    }

    /// 复习时会答错一部分，答错要重学：按目标记忆率放大复习用时
    static var failureFactor: Double { 1 + (1 - FSRS.desiredRetention) * 2 }

    static var budgetSeconds: Double { Double(max(5, store.state.settings.reviewBudgetMinutes)) * 60 }

    /// 今天已经花在复习上的时间（按复习次数估算）
    static var doneTodaySeconds: Double { Double(store.today.reviews) * 24 }

    /// 今天可用于间隔重复的时间：预算与今天计划学习时长取小（只学 15 分钟的日子也要能做完）
    static var todayBudgetSeconds: Double {
        min(budgetSeconds, Double(max(5, store.state.settings.dailyMinutes)) * 60 * 0.9)
    }

    // MARK: 预测

    struct Forecast {
        var seconds: [Double]   // 每天的复习用时（秒），下标 0 = 今天
        var counts: [Int]       // 每天的到期数量（不含溢出）
        var minutes: [Double] { seconds.map { $0 / 60 } }
    }

    private static func dayIndex(_ d: Date, _ start: Date) -> Int {
        max(0, Int(floor(d.timeIntervalSince(start) / 86400)))
    }

    /// 按“每次都答对”推演一张卡在未来 horizon 天里的复习，计入每日用时
    private static func simulate(_ card: SRSCard, key: String, now: Date, start: Date, days: Int,
                                 into secs: inout [Double], counts: inout [Int]) {
        var c = card
        var t = max(c.due, now)
        let end = start.addingTimeInterval(Double(days) * 86400)
        let s = reviewSeconds(key) * failureFactor
        var n = 0
        while t < end && n < 40 {
            let d = dayIndex(t, start)
            guard d < days else { break }
            secs[d] += s; counts[d] += 1
            c = FSRS.review(c, rating: .good, now: t)
            t = c.due; n += 1
        }
    }

    private static var cache: [String: Any] = [:]
    private static var cacheTag = ""

    private static func cached<T>(_ name: String, _ make: () -> T) -> T {
        let tag = "\(store.revision)|\(UserStore.todayKey)|\(FSRS.desiredRetention)|\(store.state.settings.reviewBudgetMinutes)|\(store.state.settings.dailyMinutes)|\(store.state.settings.scene)"
        if tag != cacheTag { cache.removeAll(); cacheTag = tag }
        if let v = cache[name] as? T { return v }
        let v = make()
        cache[name] = v
        return v
    }

    /// 今天新学的卡（不计入“基础负荷”，否则学了新的之后配额会被重复扣减）
    static func learnedToday(_ c: SRSCard) -> Bool {
        c.learnedAt >= Calendar.current.startOfDay(for: Date()) && c.stability < 8
    }

    /// 未来 horizon 天每天的复习负荷（超出预算的部分顺延到第二天，和实际的复习队列一致）
    static func forecast(excludingLearnedToday: Bool = false) -> Forecast {
        cached("fc\(excludingLearnedToday)") {
            let now = Date(), start = Calendar.current.startOfDay(for: now)
            var secs = [Double](repeating: 0, count: horizon), counts = [Int](repeating: 0, count: horizon)
            for (k, c) in store.state.cards where !c.retired && Planner.reviewEligible(k) {
                if excludingLearnedToday && learnedToday(c) { continue }
                simulate(c, key: k, now: now, start: start, days: horizon, into: &secs, counts: &counts)
            }
            // 积压顺延：每天最多做预算那么多，剩下的推到后一天。
            // 今天已经做完的复习只占今天的预算，不会被顺延
            let b = budgetSeconds
            let done = doneTodaySeconds
            let room0 = max(0, b - done)
            if secs[0] > room0 { secs[1] += secs[0] - room0; secs[0] = room0 }
            secs[0] += done
            for d in 1..<(horizon - 1) where secs[d] > b {
                secs[d + 1] += secs[d] - b
                secs[d] = b
            }
            return Forecast(seconds: secs, counts: counts)
        }
    }

    /// 图表用：今天只显示还没做的部分（已经做完的不算“负荷”）
    static func pendingMinutes(_ f: Forecast, day: Int) -> Double {
        (day == 0 ? max(0, f.seconds[0] - doneTodaySeconds) : f.seconds[day]) / 60
    }

    /// 今天学一个新知识点，未来 horizon 天每天增加的用时
    static func newCost(_ prefix: String) -> [Double] {
        cached("nc\(prefix)") {
            let now = Date(), start = Calendar.current.startOfDay(for: now)
            var secs = [Double](repeating: 0, count: horizon), counts = [Int](repeating: 0, count: horizon)
            secs[0] += learnSeconds(prefix)
            let c = FSRS.review(SRSCard(), rating: .good, now: now)
            simulate(c, key: prefix, now: now, start: start, days: horizon, into: &secs, counts: &counts)
            return secs
        }
    }

    /// 一个新知识点一年内的总复习用时（秒），用来算长期可持续的新学速度
    static func lifetimeCost(_ prefix: String) -> Double {
        cached("lc\(prefix)") {
            let now = Date(), start = Calendar.current.startOfDay(for: now)
            var secs = [Double](repeating: 0, count: 366), counts = [Int](repeating: 0, count: 366)
            let c = FSRS.review(SRSCard(), rating: .good, now: now)
            simulate(c, key: prefix, now: now, start: start, days: 366, into: &secs, counts: &counts)
            return secs.reduce(0, +) + learnSeconds(prefix)
        }
    }

    /// 新词 : 汉字 : 语法 的比例
    static let mix: [(prefix: String, weight: Double, cap: Int)] = [("v:", 25, 30), ("k:", 5, 8), ("g:", 3, 6)]

    /// 长期稳态下每天可以学多少个新知识点（按预算）。
    /// 稳态时每天的工作量 = 每天新学数 × 每个知识点一生的总复习用时，所以 新学数 = 预算 ÷ 单个总用时
    /// 长期每天真正能花在间隔重复上的分钟数：复习预算与每日学习时长（留 10% 余量）取小
    static func effectiveBudgetMinutes(budgetMinutes: Int? = nil, dailyMinutes: Int? = nil) -> Double {
        let b = Double(max(5, budgetMinutes ?? store.state.settings.reviewBudgetMinutes))
        let d = Double(max(5, dailyMinutes ?? store.state.settings.dailyMinutes)) * 0.9
        return min(b, d)
    }

    static func steadyNewPerDay(budgetMinutes: Int? = nil, dailyMinutes: Int? = nil) -> Double {
        let b = effectiveBudgetMinutes(budgetMinutes: budgetMinutes, dailyMinutes: dailyMinutes) * 60
        let wsum = mix.reduce(0) { $0 + $1.weight }
        let perItem = mix.reduce(0) { $0 + $1.weight / wsum * lifetimeCost($1.prefix) }
        return perItem > 0 ? b / perItem : 0
    }

    // MARK: 新学配额

    struct Quota {
        var vocab = 0, kanji = 0, grammar = 0
        /// 学完这些，未来两周平均每天多出的复习分钟数
        var addedMinutesPerDay: Double = 0
        var reason = ""
        var total: Int { vocab + kanji + grammar }
        var summary: String {
            total == 0 ? L10n.tr("studyLoad.12ed413e", "今天不学新的") : [L10n.tr("studyLoad.1e425b49", "新词 {0}", vocab), L10n.tr("studyLoad.1acc6257", "汉字 {0}", kanji), L10n.tr("studyLoad.dc52f12d", "语法 {0}", grammar)].joined(separator: " · ")
        }
    }

    /// 今天的新学总配额（含已经学了的）
    static func quota() -> Quota {
        cached("quota") {
            let base = forecast(excludingLearnedToday: true).seconds
            let b = budgetSeconds, todayB = todayBudgetSeconds
            var q = Quota()
            if base[0] >= todayB * 0.95 {
                q.reason = L10n.tr("studyLoad.c08bc308", "今天的到期复习已经占满预算，先把复习清掉，明天再学新的")
                return q
            }
            let costs = Dictionary(uniqueKeysWithValues: mix.map { ($0.prefix, newCost($0.prefix)) })
            let wsum = mix.reduce(0) { $0 + $1.weight }
            let steady = steadyNewPerDay()
            // 长期节奏上限：防止前几天负担轻就猛学，过一两周复习集中爆发
            let steadyCap = Dictionary(uniqueKeysWithValues: mix.map { ($0.prefix, Int((steady * 1.3 * $0.weight / wsum).rounded(.up))) })
            let avail: [String: Int] = [
                "v:": Planner.unlearned(Planner.vocabOrder).count,
                "k:": Planner.unlearned(Planner.kanjiOrder).count,
                "g:": Planner.unlearned(Planner.grammarOrder).count,
            ]
            var load = base
            var n: [String: Int] = ["v:": 0, "k:": 0, "g:": 0]
            var blocked = Set<String>()
            var limitedBySteady = false
            let window = 8   // 只看今天和接下来一周
            while blocked.count < mix.count {
                // 按比例挑当前最“欠”的类型
                guard let t = mix.filter({ !blocked.contains($0.prefix) })
                    .min(by: { Double(n[$0.prefix]!) / $0.weight < Double(n[$1.prefix]!) / $1.weight }) else { break }
                let p = t.prefix
                if n[p]! >= min(t.cap, avail[p] ?? 0) { blocked.insert(p); continue }
                if n[p]! >= steadyCap[p] ?? 0 { blocked.insert(p); limitedBySteady = true; continue }
                let c = costs[p]!
                let fits = (0..<window).allSatisfy { d in load[d] + c[d] <= (d == 0 ? todayB : b) }
                if !fits { blocked.insert(p); continue }
                for d in 0..<horizon { load[d] += c[d] }
                n[p]! += 1
            }
            q.vocab = n["v:"]!; q.kanji = n["k:"]!; q.grammar = n["g:"]!
            let added = (1..<horizon).reduce(0.0) { acc, d in acc + load[d] - base[d] } / Double(horizon - 1)
            q.addedMinutesPerDay = added / 60
            if q.total == 0 {
                q.reason = L10n.tr("studyLoad.56425a61", "未来几天的复习已经接近预算，今天先巩固")
            } else if limitedBySteady {
                q.reason = L10n.tr("studyLoad.ec45feb9", "按长期可持续的节奏（预算 {0} 分钟/天）", store.state.settings.reviewBudgetMinutes)
            } else {
                q.reason = L10n.tr("studyLoad.cfa8fd71", "未来一周的复习负担不会超过预算")
            }
            return q
        }
    }

    // MARK: 今天的复习队列

    /// 到期复习：按“最快忘的 / 难点 / 妖怪”优先，只出预算内的量，剩下的自然顺延
    static func reviewQueue() -> [String] {
        let now = Date()
        let start = Calendar.current.startOfDay(for: now)
        let yokai = Set(store.activeYokai.map(\.key))
        var keys = store.state.cards.filter { k, c in
            guard !c.retired && Planner.reviewEligible(k) else { return false }
            if (c.lastReview ?? .distantPast) >= start && c.due > now { return false }
            return c.due <= now || yokai.contains(k)
        }
        .map { (key: $0.key, card: $0.value) }
        keys.sort { a, b in
            let pa = (yokai.contains(a.key) || a.card.isLeech) ? 0 : 1
            let pb = (yokai.contains(b.key) || b.card.isLeech) ? 0 : 1
            if pa != pb { return pa < pb }
            return a.card.retrievability(at: now) < b.card.retrievability(at: now)
        }
        // 学得多的日子可以多清一点积压，但不超过学习时长的一半
        let cap = max(todayBudgetSeconds, min(Double(store.state.settings.dailyMinutes) * 60 / 2, budgetSeconds * 2))
        var left = cap - doneTodaySeconds
        var out: [String] = []
        for k in keys {
            let s = reviewSeconds(k.key)
            if left < s && !out.isEmpty { break }
            if left <= 0 { break }
            out.append(k.key); left -= s
        }
        return out
    }

    /// 到期但今天排不下、顺延到之后的数量
    static var deferredCount: Int {
        let now = Date()
        let due = store.state.cards.filter { !$0.value.retired && $0.value.due <= now && Planner.reviewEligible($0.key) }.count
        return max(0, due - reviewQueue().count)
    }

    // MARK: 作答 → 评分

    /// 产出型题目：要自己把日语写/说出来
    static func isProduction(_ q: Question) -> Bool {
        switch q.kind {
        case .translateZhJa, .errorFix, .dictation, .speak: return true
        case .input: return [L10n.tr("questions.b62a88ac", "说日语"), L10n.tr("questions.0f2e0825", "语境填空"), L10n.tr("questions.d7c83a50", "语法填空"), L10n.tr("questions.cc0229e2", "汉字书写")].contains(q.title)
        default: return false
        }
    }

    static func rating(_ q: Question, _ v: Verdict, card: SRSCard) -> Rating {
        guard v.ok else { return .again }
        if v.assisted { return .hard }                       // 看了提示 / 自评改判 / 离线模糊判对
        if let s = v.score, s < 80 { return .hard }
        if let s = v.score, s >= 95, card.reps > 2 { return .easy }
        if isProduction(q) && card.reps > 2 && card.lapses == 0 { return .easy }
        return .good
    }

    /// 把一次作答写进记忆曲线；返回是否是第一次学
    @discardableResult
    static func apply(_ q: Question, _ v: Verdict, answer: String) -> Bool {
        guard let key = q.itemKey else { return false }
        let wasNew = store.state.cards[key] == nil
        var card = store.state.cards[key] ?? SRSCard()
        card = FSRS.review(card, rating: rating(q, v, card: card))
        if v.ok && !v.assisted && isProduction(q) { card.produced = Date() }
        store.update { st in
            st.cards[key] = card
            if !v.ok, let tag = ErrorTagger.tag(q, answer: answer, feedback: v.feedback) {
                st.errorLog.append(ErrorEntry(tag: tag, key: key))
                if st.errorLog.count > 800 { st.errorLog.removeFirst(st.errorLog.count - 800) }
            }
        }
        return wasNew
    }

    // MARK: 阅读中的隐性复习

    /// 读到已学的词：算一次轻量复习，把下次到期时间往后推一点（每词每天最多一次，已到期的不推）
    @discardableResult
    static func passiveExposure(_ text: String) -> Int {
        let keys = Set(JapaneseText.rubySegments(text).compactMap(\.key))
        guard !keys.isEmpty else { return 0 }
        let now = Date(), start = Calendar.current.startOfDay(for: now)
        var n = 0
        store.update { st in
            for k in keys {
                guard var c = st.cards[k], c.reps > 0, c.due > now, let last = c.lastReview, last < start,
                      (c.passive ?? .distantPast) < start else { continue }
                let push = min(7 * 86400, c.due.timeIntervalSince(last) * 0.15)
                c.due = c.due.addingTimeInterval(push)
                c.passive = now
                st.cards[k] = c
                n += 1
            }
        }
        return n
    }

    // MARK: 统计

    struct Snapshot {
        var dueToday = 0, inBudget = 0, deferred = 0
        var stable = 0, retired = 0, leeches = 0, learned = 0
        var reviewMinutesToday: Double = 0
    }

    static func snapshot() -> Snapshot {
        cached("snap") {
            let cards = store.state.cards.values
            let now = Date()
            let queue = reviewQueue()
            var s = Snapshot()
            s.dueToday = store.state.cards.filter { !$0.value.retired && $0.value.due <= now && Planner.reviewEligible($0.key) }.count
            s.inBudget = queue.count
            s.deferred = max(0, s.dueToday - queue.filter { store.state.cards[$0]?.due ?? now <= now }.count)
            s.stable = cards.filter(\.isStable).count
            s.retired = cards.filter(\.retired).count
            s.leeches = cards.filter(\.isLeech).count
            s.learned = cards.filter { $0.reps > 0 }.count
            s.reviewMinutesToday = queue.reduce(0) { $0 + reviewSeconds($1) } / 60
            return s
        }
    }

    /// 最近 days 天各错因的次数（多到少）
    static func errorBreakdown(days: Int = 30) -> [(tag: String, count: Int)] {
        let since = Date().addingTimeInterval(-Double(days) * 86400)
        var m: [String: Int] = [:]
        for e in store.state.errorLog where e.date >= since { m[e.tag, default: 0] += 1 }
        return m.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    // MARK: 词频排序

    /// 已学词出现在阅读/听力素材里的次数（后台计算一次）
    nonisolated(unsafe) static var vocabFrequency: [String: Int] = [:]
    private static var freqStarted = false

    static func computeFrequencyIfNeeded() {
        guard !freqStarted else { return }
        freqStarted = true
        let lib = ContentLibrary.shared
        let texts = lib.readings.map(\.text)
            + lib.listening.flatMap { $0.lines.map(\.text) }
        Task.detached(priority: .utility) {
            var m: [String: Int] = [:]
            for t in texts { for k in JapaneseText.lexiconKeys(in: t) { m[k, default: 0] += 1 } }
            let freq = m
            await MainActor.run {
                StudyLoad.vocabFrequency = freq
                Planner.resetVocabOrder()
                LessonPlan.shared.invalidate()
            }
        }
    }
}

// MARK: - 错因标签

enum ErrorTagger {
    static let pureParticles: Set<Character> = ["は", "が", "を", "に", "で", "と", "へ", "の", "も", "や", "か"]

    static func tag(_ q: Question, answer: String, feedback: String = "") -> String? {
        if answer.contains(L10n.tr("studyLoad.0ab241b8", "查看了答案")) || answer.trimmingCharacters(in: .whitespaces).isEmpty { return L10n.tr("studyLoad.490b6df0", "没想起来") }
        switch q.kind {
        case .speak, .match: return nil
        case .listen: return L10n.tr("studyLoad.62f1b606", "听辨")
        case .dictation: return L10n.tr("studyLoad.62f1b606", "听辨")
        case .reorder: return L10n.tr("studyLoad.2e672d7c", "语序")
        case .translateJaZh: return L10n.tr("studyLoad.14304745", "理解")
        case .choice:
            switch q.skill {
            case .grammar: return L10n.tr("studyLoad.126b8432", "语法辨析")
            case .vocab: return L10n.tr("studyLoad.44d9ad9e", "词义")
            case .kanji: return L10n.tr("studyLoad.bea66a54", "汉字读写")
            case .reading: return L10n.tr("questions.8bd38d27", "阅读理解")
            case .listening: return L10n.tr("studyLoad.62f1b606", "听辨")
            case .translation: return L10n.tr("studyLoad.809c2e6f", "用词")
            }
        default: break
        }
        if feedback.contains(L10n.tr("studyLoad.98324c56", "没有使用指定语法")) { return L10n.tr("studyLoad.f7fc7f7c", "没用指定语法") }
        let refs = q.kind == .input ? q.answers : [q.reference.isEmpty ? (q.answers.first ?? "") : q.reference]
        guard let ref = refs.filter({ !$0.isEmpty }).min(by: {
            JapaneseText.similarity(answer, $0) > JapaneseText.similarity(answer, $1)
        }) else { return q.skill.label }
        if q.kind == .input && q.title.contains(L10n.tr("studyLoad.8cf7de9b", "读音")) { return L10n.tr("studyLoad.8cf7de9b", "读音") }
        let (a, b) = diff(JapaneseText.normalize(ref), JapaneseText.normalize(answer))
        if a.count + b.count > 8 { return q.kind == .translateZhJa ? L10n.tr("studyLoad.0fff5adc", "整句表达") : L10n.tr("studyLoad.809c2e6f", "用词") }
        let both = a + b
        if both.isEmpty { return L10n.tr("studyLoad.809c2e6f", "用词") }
        if both.allSatisfy({ pureParticles.contains($0) }) { return L10n.tr("studyLoad.3355a013", "助词") }
        if both.allSatisfy({ JapaneseText.isKana(String($0)) }) { return L10n.tr("studyLoad.8152b368", "活用・接续") }
        if q.skill == .kanji { return L10n.tr("studyLoad.bea66a54", "汉字读写") }
        return L10n.tr("studyLoad.809c2e6f", "用词")
    }

    /// 去掉共同前后缀，返回参考答案和作答各自不同的部分
    static func diff(_ x: String, _ y: String) -> (String, String) {
        var a = Array(x), b = Array(y)
        while let p = a.first, let q = b.first, p == q { a.removeFirst(); b.removeFirst() }
        while let p = a.last, let q = b.last, p == q { a.removeLast(); b.removeLast() }
        return (String(a), String(b))
    }
}
