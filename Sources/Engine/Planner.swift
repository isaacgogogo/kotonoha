import Foundation

enum StudyCard {
    case vocab(VocabItem)
    case kanji(KanjiItem)
    case grammar(GrammarItem)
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

    static func newVocab(_ m: Int) -> Int { max(3, Int((25 * scale(m)).rounded())) }
    static func newKanji(_ m: Int) -> Int { max(1, Int((5 * scale(m)).rounded())) }
    static func newGrammar(_ m: Int) -> Int { max(1, Int((3 * scale(m)).rounded())) }
    static var newVocabPerDay: Int { newVocab(minutes) }
    static var newKanjiPerDay: Int { newKanji(minutes) }
    static var newGrammarPerDay: Int { newGrammar(minutes) }
    static var reviewCap: Int { max(15, Int(75 * scale)) }
    /// 阅读/听力篇数：20 分钟以下不安排，之后每小时 1 篇，最多 4 篇
    static var readingPerDay: Int { minutes < 20 ? 0 : min(4, max(1, Int(scale))) }
    static var listeningPerDay: Int { minutes < 20 ? 0 : min(6, max(1, Int((1.5 * scale).rounded()))) }

    /// 按某个每日时长粗估达到 N2 的天数（用于设置界面预览）
    static func estimateDays(minutes m: Int) -> Int {
        let left = Double(unlearned(lib.orderedVocabKeys).count + unlearned(lib.orderedKanjiKeys).count + unlearned(lib.orderedGrammarKeys).count)
        let pace = Double(newVocab(m) + newKanji(m) + newGrammar(m))
        return Int((left / pace * 7 / 6 + 25 * min(1, 60 / Double(m)) + 10).rounded(.up))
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

    /// 当前所处的“课程周”：最早一个尚未学完语法的周
    static var currentWeek: Int {
        let un = unlearned(lib.orderedGrammarKeys).compactMap { lib.grammarItem($0)?.week }
        return un.min() ?? 12
    }

    static func dueKeys(now: Date = Date()) -> [String] {
        store.state.cards.filter { $0.value.due <= now }.sorted { $0.value.due < $1.value.due }.map(\.key)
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

        // ① 晨间复习（含妖怪）
        let yokaiKeys = store.activeYokai.map(\.key)
        var review = Array(dueKeys().prefix(reviewCap))
        for y in yokaiKeys where !review.contains(y) { review.append(y) }
        review = Array(review.prefix(reviewCap + 10)).shuffled()
        if !review.isEmpty {
            steps.append(.section(title: "朝の復習", emoji: "🌅", detail: "到期复习 \(review.count) 项 · 其中妖怪 \(yokaiKeys.filter { review.contains($0) }.count) 只"))
            steps += review.compactMap { question(for: $0) }.map { .question($0) }
        }

        // ② 今日词汇 + 汉字
        let nv = Array(unlearned(lib.orderedVocabKeys).prefix(vocabLeftToday)).compactMap { lib.vocabItem($0) }
        let nk = Array(unlearned(lib.orderedKanjiKeys).prefix(kanjiLeftToday)).compactMap { lib.kanjiItem($0) }
        if !nv.isEmpty || !nk.isEmpty {
            steps.append(.section(title: "今日の言葉", emoji: "📚", detail: "新词 \(nv.count) 个 · 新汉字 \(nk.count) 个"))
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
        let ng = Array(unlearned(lib.orderedGrammarKeys).prefix(grammarLeftToday)).compactMap { lib.grammarItem($0) }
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
        let gk = lib.orderedGrammarKeys
        let progress = gk.isEmpty ? 0 : Double(gk.filter { store.state.cards[$0] != nil }.count) / Double(gk.count)
        var cap = min(34, Int(progress * 33) + 1)
        if store.state.mocks.contains(where: \.passed) && progress >= 0.95 { cap = lib.stories.count }
        return cap
    }

    static func nextReading() -> ReadingPassage? {
        let done = Set(store.state.readingDone)
        let w = currentWeek
        let cand = lib.readings.filter { !done.contains($0.id) }
        return cand.filter { $0.week <= w }.sorted { $0.week < $1.week }.first ?? cand.min { $0.week < $1.week }
            ?? lib.readings.randomElement()
    }

    static func nextReadings(_ k: Int) -> [ReadingPassage] {
        guard k > 0 else { return [] }
        let done = Set(store.state.readingDone)
        let w = currentWeek
        let cand = lib.readings.filter { !done.contains($0.id) }
        let ordered = cand.filter { $0.week <= w }.sorted { $0.week < $1.week } + cand.filter { $0.week > w }.sorted { $0.week < $1.week }
        let r = Array(ordered.prefix(k))
        return r.isEmpty ? Array(lib.readings.shuffled().prefix(k)) : r
    }

    static func nextListenings(_ k: Int) -> [ListeningItem] {
        guard k > 0 else { return [] }
        let done = Set(store.state.listeningDone)
        let cand = lib.listening.filter { !done.contains($0.id) }
        let ordered = cand.filter { $0.week <= currentWeek } + cand.filter { $0.week > currentWeek }
        let r = Array(ordered.prefix(k))
        return r.isEmpty ? Array(lib.listening.shuffled().prefix(k)) : r
    }

    static func nextListening() -> ListeningItem? {
        let done = Set(store.state.listeningDone)
        let cand = lib.listening.filter { !done.contains($0.id) }
        return cand.filter { $0.week <= currentWeek }.first ?? cand.first ?? lib.listening.randomElement()
    }

    // MARK: Boss 战（周测）

    static func bossQuestions(week: Int) -> [SessionStep] {
        let vk = lib.vocab.filter { $0.week == week }.shuffled().prefix(8)
        let gk = lib.grammar.filter { $0.week == week }.shuffled().prefix(7)
        let kk = lib.kanji.filter { $0.week == week }.shuffled().prefix(3)
        var qs: [Question] = vk.map { QuestionFactory.vocab($0, mastery: 2, listeningOK: SpeechService.shared.naturalAvailable) }
        qs += gk.map { QuestionFactory.grammar($0, mastery: 2) }
        qs += kk.map { QuestionFactory.kanji($0, mastery: 2) }
        if let k = lib.keigo.randomElement() { qs.append(QuestionFactory.keigo(k)) }
        // 前几周抽查
        let old = store.state.cards.keys.filter { k in
            (lib.grammarItem(k)?.week ?? lib.vocabItem(k)?.week ?? 99) < week
        }.shuffled().prefix(4)
        qs += old.compactMap { question(for: $0) }
        return qs.shuffled().map { .question($0) }
    }

    static func bossAvailable(week: Int) -> Bool {
        guard !store.state.bossCleared.contains(week) else { return false }
        let wg = lib.grammar.filter { $0.week == week }.map(\.key)
        return !wg.isEmpty && wg.allSatisfy { store.state.cards[$0] != nil }
    }

    // MARK: 入学诊断

    static func placementSteps() -> [SessionStep] {
        var qs: [Question] = []
        for w in 1...12 {
            if let v = lib.vocab.filter({ $0.week == w }).randomElement() {
                qs.append(QuestionFactory.vocab(v, mastery: 0, listeningOK: false))
            }
            if let g = lib.grammar.filter({ $0.week == w }).randomElement() {
                var q = QuestionFactory.grammar(g, mastery: 0)
                if q.kind != .choice { q = QuestionFactory.grammar(g, mastery: 0) }
                qs.append(q)
            }
        }
        return [.section(title: "入学诊断", emoji: "🧭", detail: "约 24 题，测出你已经会的 N2 内容，会的就不用再学")] + qs.map { .question($0) }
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
        let planned = Double(Planner.newVocabPerDay + Planner.newGrammarPerDay + Planner.newKanjiPerDay)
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
