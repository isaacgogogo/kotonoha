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

    static let sceneCount = 8

    /// 场景距离：当前场景为 0，之后的场景依次 1、2…（学完当前场景再去下一个）
    static func sceneRank(_ week: Int, from cur: Int) -> Int { ((week - cur) % sceneCount + sceneCount) % sceneCount }
    static func sceneRank(_ week: Int) -> Int { sceneRank(week, from: currentWeek) }

    /// 按“当前场景优先”轮转一组已排好序的 key（同场景内保持 N5→N1 的顺序）
    static func sceneFirst(_ keys: [String], week: (String) -> Int?) -> [String] {
        let cur = currentWeek
        return keys.enumerated().sorted { a, b in
            let ra = sceneRank(week(a.element) ?? 1, from: cur), rb = sceneRank(week(b.element) ?? 1, from: cur)
            return ra != rb ? ra < rb : a.offset < b.offset
        }.map(\.element)
    }
    static var kanjiOrder: [String] { sceneFirst(lib.orderedKanjiKeys) { lib.kanjiItem($0)?.week } }
    static var grammarOrder: [String] { sceneFirst(lib.orderedGrammarKeys) { lib.grammarItem($0)?.week } }

    /// 新词顺序：当前场景优先，同场景内由浅到深；同级别里在阅读/听力素材中出现得多的词先学
    private static var _vocabOrder: (scene: Int, keys: [String])?
    static var vocabOrder: [String] {
        let cur = currentWeek
        if let o = _vocabOrder, o.scene == cur { return o.keys }
        let f = StudyLoad.vocabFrequency
        let base = lib.orderedVocabKeys
        let idx = Dictionary(uniqueKeysWithValues: base.enumerated().map { ($1, $0) })
        let o = base.sorted { a, b in
            let va = lib.vocabItem(a), vb = lib.vocabItem(b)
            let ra = sceneRank(va?.week ?? 1, from: cur), rb = sceneRank(vb?.week ?? 1, from: cur)
            if ra != rb { return ra < rb }
            let la = va?.jlpt ?? 3, lb = vb?.jlpt ?? 3
            if la != lb { return la > lb }
            let fa = f[a] ?? 0, fb = f[b] ?? 0
            if fa != fb { return fa > fb }
            return idx[a]! < idx[b]!
        }
        _vocabOrder = (cur, o)
        return o
    }
    static func resetVocabOrder() { _vocabOrder = nil }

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
        if m < 60 { return "\(m) 分钟" }
        return m % 60 == 0 ? "\(m / 60) 小时" : "\(m / 60) 小时 \(m % 60) 分"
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

    /// 当前所在的场景（1 学校 … 8 商场）：用户选定的，或最早一个还没学完的场景
    static var currentWeek: Int {
        let s = store.state.settings.scene
        if (1...sceneCount).contains(s) { return s }
        let un = unlearned(lib.orderedVocabKeys).compactMap { lib.vocabItem($0)?.week }
        return un.min() ?? 1
    }
    /// 当前场景的 NPC
    static var sceneHost: Townie { Cast.host(scene: currentWeek) }

    /// 所有到期的（不含已毕业的）。今天实际要做的见 StudyLoad.reviewQueue()
    static func dueKeys(now: Date = Date()) -> [String] {
        store.state.cards.filter { $0.value.due <= now && !$0.value.retired }.sorted { $0.value.due < $1.value.due }.map(\.key)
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
            steps.append(.section(title: "朝の復習", emoji: "🌅", detail: "今天复习 \(review.count) 项 · 其中易错点 \(review.filter { yokaiKeys.contains($0) }.count) 个"
                                  + (deferred > 0 ? " · 另有 \(deferred) 项顺延到之后几天" : "")))
            steps += reviewSteps(review)
        }

        // ② 今日词汇 + 汉字
        let nv = Array(unlearned(vocabOrder).prefix(vocabLeftToday)).compactMap { lib.vocabItem($0) }
        let nk = Array(unlearned(kanjiOrder).prefix(kanjiLeftToday)).compactMap { lib.kanjiItem($0) }
        if !nv.isEmpty || !nk.isEmpty {
            steps.append(.section(title: "今日の言葉", emoji: area?.emoji ?? "📚", detail: "\(area?.name ?? "")场景 · 新词 \(nv.count) 个 · 新汉字 \(nk.count) 个"))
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

        // ②′ N2 题型小练：語形成・言い換え類義・用法（真题形式）
        // 题量按用时凑满一关（约 4 分钟），做过的题往后放
        if minutes >= 15 {
            var rng = SystemRandomNumberGenerator()
            let j = lib.jlpt
            var pool: [Question] = j.goukei.shuffled().prefix(30).map { QuestionFactory.goukei($0, &rng) }
            pool += j.iikae.shuffled().prefix(30).map { QuestionFactory.iikae($0, &rng) }
            pool += j.youhou.shuffled().prefix(30).map { QuestionFactory.youhou($0, &rng) }
            let qs = fill(freshFirst(pool.shuffled()), seconds: Planner.lessonSeconds)
            if !qs.isEmpty {
                steps.append(.section(title: "語彙力チェック", emoji: "🧱", detail: "N2 真题形式：語形成・言い換え類義・用法 \(qs.count) 题"))
                steps += qs.map { .question($0) }
            }
        }

        // ③ 语法道场
        let ng = Array(unlearned(grammarOrder).prefix(grammarLeftToday)).compactMap { lib.grammarItem($0) }
        if !ng.isEmpty {
            steps.append(.section(title: "文法道場", emoji: "🥋", detail: ng.map(\.pattern).joined(separator: "、")))
            for g in ng {
                steps.append(.card(.grammar(g)))
                steps.append(.question(QuestionFactory.grammar(g, mastery: 0)))
                steps.append(.question(QuestionFactory.grammar(g, mastery: 1)))
            }
        }

        // ④ 阅读任务
        let ps = nextReadings(readingPerDay)
        if !ps.isEmpty {
            steps.append(.section(title: "読解クエスト", emoji: "📖", detail: ps.map { "\($0.kind)「\($0.title)」" }.joined(separator: "、") + " · 计时阅读"))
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
            steps.append(.section(title: "聴解ラジオ", emoji: "🎧", detail: ls.map { "\($0.kind)「\($0.title)」" }.joined(separator: "、")))
            steps += ls.map { .question(QuestionFactory.listening($0)) }
        }

        // ⑥ 翻译工坊：用已学语法
        let learnedG = store.state.cards.keys.filter { $0.hasPrefix("g:") }.compactMap { lib.grammarItem($0) }
        let pool = (learnedG + ng).shuffled()
        // 直接用固定题型出题（以前随机出题后再过滤，常常只剩一两题），题量按用时：至少一关，时间多的人多几关
        var trans: [Question] = []
        if minutes >= 15 && !pool.isEmpty {
            var cand: [Question] = []
            for g in pool.prefix(40) {
                let makers: [(GrammarItem) -> Question?] = [{ QuestionFactory.grammarZhJa($0) }, { QuestionFactory.grammarJaZh($0) }, { QuestionFactory.grammarErrorFix($0) }]
                if let q = makers.shuffled().lazy.compactMap({ $0(g) }).first { cand.append(q) }
            }
            if let k = lib.keigo.randomElement() {
                cand.insert((Bool.random() ? QuestionFactory.keigoChoice(k) : nil) ?? QuestionFactory.keigo(k), at: min(2, cand.count))
            }
            let budget = Planner.lessonSeconds * max(1, Int((scale * 1.5).rounded()))
            trans = fill(freshFirst(cand), seconds: min(budget, 3 * Planner.lessonSeconds))
        }
        if !trans.isEmpty {
            steps.append(.section(title: "翻訳工房", emoji: "✍️", detail: "汉译日 · 日译汉 · 敬语"))
            steps += trans.map { .question($0) }
        }

        // ⑦ 今日剧情
        if store.state.storySeenToday != UserStore.todayKey,
           store.state.storyUnlocked < storyCap,
           let ep = lib.stories.first(where: { $0.day == store.state.storyUnlocked + 1 }) {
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
            let canRegen = q.itemKey != nil && !q.title.hasPrefix("問題") && q.kind != .listen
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

    /// 剧情按课程进度解锁：每天最多一话，最后两话需模考合格
    static var storyCap: Int {
        let gk = lib.orderedVocabKeys
        let progress = gk.isEmpty ? 0 : Double(gk.filter { store.state.cards[$0] != nil }.count) / Double(gk.count)
        let n = lib.stories.count
        var cap = min(n - 2, Int(progress * Double(n - 3)) + 1)
        if store.state.mocks.contains(where: \.passed) && progress >= 0.95 { cap = lib.stories.count }
        return cap
    }

    static func nextReading() -> ReadingPassage? {
        let done = Set(store.state.readingDone)
        let w = currentWeek
        let cand = lib.readings.filter { !done.contains($0.id) }
        return cand.min { (sceneRank($0.week, from: w), -$0.jlpt) < (sceneRank($1.week, from: w), -$1.jlpt) } ?? lib.readings.randomElement()
    }

    static func nextReadings(_ k: Int) -> [ReadingPassage] {
        guard k > 0 else { return [] }
        let done = Set(store.state.readingDone)
        let w = currentWeek
        let cand = lib.readings.filter { !done.contains($0.id) }
        // 当前场景优先，同场景里由浅到深
        let ordered = cand.sorted { (sceneRank($0.week, from: w), -$0.jlpt, $0.id) < (sceneRank($1.week, from: w), -$1.jlpt, $1.id) }
        let r = Array(ordered.prefix(k))
        return r.isEmpty ? Array(lib.readings.shuffled().prefix(k)) : r
    }

    static func nextListenings(_ k: Int) -> [ListeningItem] {
        guard k > 0 else { return [] }
        let done = Set(store.state.listeningDone)
        let cand = lib.listening.filter { !done.contains($0.id) }
        let w = currentWeek
        let ordered = cand.sorted { (sceneRank($0.week, from: w), -$0.jlpt, $0.id) < (sceneRank($1.week, from: w), -$1.jlpt, $1.id) }
        let r = Array(ordered.prefix(k))
        return r.isEmpty ? Array(lib.listening.shuffled().prefix(k)) : r
    }

    static func nextListening() -> ListeningItem? {
        let done = Set(store.state.listeningDone)
        let cand = lib.listening.filter { !done.contains($0.id) }
        return cand.filter { $0.week == currentWeek }.first ?? cand.first ?? lib.listening.randomElement()
    }

    // MARK: 场景结业考（从该场景已学过的内容里出题）

    static func bossQuestions(week: Int) -> [SessionStep] {
        let cards = store.state.cards
        func learnedFirst<T>(_ xs: [T], _ key: (T) -> String) -> [T] {
            xs.shuffled().sorted { (cards[key($0)] != nil ? 0 : 1) < (cards[key($1)] != nil ? 0 : 1) }
        }
        let vk = learnedFirst(lib.vocab.filter { $0.week == week }, \.key).prefix(8)
        let gk = learnedFirst(lib.grammar.filter { $0.week == week }, \.key).prefix(7)
        let kk = learnedFirst(lib.kanji.filter { $0.week == week }, \.key).prefix(3)
        var qs: [Question] = vk.map { QuestionFactory.vocab($0, mastery: 2, listeningOK: SpeechService.shared.naturalAvailable) }
        qs += gk.map { QuestionFactory.grammar($0, mastery: 2) }
        qs += kk.map { QuestionFactory.kanji($0, mastery: 2) }
        if let k = lib.keigo.randomElement() { qs.append(QuestionFactory.keigo(k)) }
        if SpeechService.shared.naturalAvailable, let l = lib.listening.filter({ $0.week == week }).randomElement() {
            qs.append(QuestionFactory.listening(l))
        }
        return qs.shuffled().map { .question($0) }
    }

    /// 场景学习进度（词汇 + 语法 + 汉字中已学的比例）
    static func sceneProgress(_ week: Int) -> Double {
        let keys = lib.vocab.filter { $0.week == week }.map(\.key) + lib.grammar.filter { $0.week == week }.map(\.key)
            + lib.kanji.filter { $0.week == week }.map(\.key)
        guard !keys.isEmpty else { return 0 }
        return Double(keys.filter { store.state.cards[$0] != nil }.count) / Double(keys.count)
    }

    /// 该场景学过四成以上即可挑战结业考
    static func bossAvailable(week: Int) -> Bool {
        guard !store.state.bossCleared.contains(week) else { return false }
        return sceneProgress(week) >= 0.4
    }

    // MARK: 入学诊断

    static func placementSteps() -> [SessionStep] {
        var qs: [Question] = []
        for w in 1...sceneCount {
            if let v = lib.vocab.filter({ $0.week == w }).randomElement() {
                qs.append(QuestionFactory.vocab(v, mastery: 0, listeningOK: false))
            }
            if let g = lib.grammar.filter({ $0.week == w }).randomElement() {
                var q = QuestionFactory.grammar(g, mastery: 0)
                if q.kind != .choice { q = QuestionFactory.grammar(g, mastery: 0) }
                qs.append(q)
            }
        }
        return [.section(title: "入学诊断", emoji: "🧭", detail: "约 16 题，测出你在各个场景已经会的内容，会的就不用再学")] + qs.map { .question($0) }
    }

    /// 诊断结果：对答对的知识点所在周的同周内容按比例标记为“已知”
    static func applyPlacement(results: [(key: String, ok: Bool)]) {
        var weekScore: [Int: (Int, Int)] = [:]
        for r in results {
            let w = lib.grammarItem(r.key)?.week ?? lib.vocabItem(r.key)?.week ?? 0
            var s = weekScore[w] ?? (0, 0); s.1 += 1; if r.ok { s.0 += 1 }; weekScore[w] = s
        }
        let total = results.count, right = results.filter(\.ok).count
        store.update { st in
            st.placementDone = true
            st.placementScore = total == 0 ? 0 : Double(right) / Double(total)
            for (k, ok) in results where ok {
                var c = SRSCard(); c.stability = 8; c.difficulty = 4; c.reps = 1
                c.lastReview = Date(); c.due = Date().addingTimeInterval(5 * 86400)
                st.cards[k] = c
            }
            // 某周两题全对：该周 30% 词汇视为已知，进入复习而非新学
            for (w, s) in weekScore where s.1 > 0 && s.0 == s.1 {
                for v in lib.vocab.filter({ $0.week == w }).shuffled().prefix(lib.vocab.filter { $0.week == w }.count * 3 / 10) where st.cards[v.key] == nil {
                    var c = SRSCard(); c.stability = 3; c.reps = 1; c.lastReview = Date()
                    c.due = Date().addingTimeInterval(Double.random(in: 1...6) * 86400)
                    st.cards[v.key] = c
                }
            }
        }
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
        if overall >= 0.95 { return "已达到 N2 水平！可以报名考试了 🎉" }
        return String(format: "距离 N2 还差 %.0f%%", (1 - overall) * 100)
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
            .init(skill: .vocab, value: v, weight: 0.24, note: "已掌握 \(vk.filter { st.cards[$0]?.isMastered == true }.count)/\(vk.count) 词"),
            .init(skill: .kanji, value: k, weight: 0.10, note: "已掌握 \(kk.filter { st.cards[$0]?.isMastered == true }.count)/\(kk.count) 字"),
            .init(skill: .grammar, value: g, weight: 0.24, note: "已掌握 \(gk.filter { st.cards[$0]?.isMastered == true }.count)/\(gk.count) 项"),
            .init(skill: .reading, value: reading, weight: 0.18, note: rs.isEmpty ? "尚无阅读记录" : String(format: "正确率 %.0f%% · %.0f 字/分", rAcc * 100, rSpd)),
            .init(skill: .listening, value: listening, weight: 0.12, note: ls.total == 0 ? "尚无听力记录" : String(format: "近期正确率 %.0f%%", ls.recentRate * 100)),
            .init(skill: .translation, value: trans, weight: 0.12, note: ts.total == 0 ? "尚无翻译记录" : String(format: "近期正确率 %.0f%%", ts.recentRate * 100)),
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
