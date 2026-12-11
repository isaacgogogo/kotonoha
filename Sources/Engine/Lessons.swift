import SwiftUI

// MARK: - 闯关：把每天的学习拆成 3–5 分钟一关（参考多邻国的课程路线、开心词场的星级闯关）

enum LessonKind: String, Codable {
    case review, words, kanji, jlpt, grammar, reading, listening, translate, story, tower

    var emoji: String {
        switch self {
        case .review: return "🌅"
        case .words: return "📚"
        case .kanji: return "🀄️"
        case .jlpt: return "🧱"
        case .grammar: return "🥋"
        case .reading: return "📖"
        case .listening: return "🎧"
        case .translate: return "✍️"
        case .story: return "📜"
        case .tower: return "🗼"
        }
    }
    var name: String {
        switch self {
        case .review: return "朝の復習"
        case .words: return "今日の言葉"
        case .kanji: return "漢字"
        case .jlpt: return "語彙力チェック"
        case .grammar: return L10n.tr("lessons.76925832", "文法道場")
        case .reading: return L10n.tr("lessons.9da72d1f", "読解クエスト")
        case .listening: return L10n.tr("lessons.11142e0e", "聴解ラジオ")
        case .translate: return L10n.tr("lessons.bbecdb2d", "翻訳工房")
        case .story: return "今日の物語"
        case .tower: return "試練の塔"
        }
    }
    var color: Color {
        switch self {
        case .review: return .orange
        case .words: return Theme.coral
        case .kanji: return .brown
        case .jlpt: return .teal
        case .grammar: return Theme.indigo
        case .reading: return Theme.matcha
        case .listening: return .purple
        case .translate: return .pink
        case .story: return Theme.gold
        case .tower: return Color(red: 0.45, green: 0.3, blue: 0.75)
        }
    }
    /// 每天只出现一次的关卡类型（其余类型按剩余学习量动态生成）
    var oncePerDay: Bool { [.jlpt, .listening, .translate].contains(self) }
    /// 有「波次 + 守关妖怪 + 闪电挑战」的关卡（阅读、剧情是一整篇，不拆）
    var hasWaves: Bool { ![.reading, .story].contains(self) }
}

struct Lesson: Identifiable {
    let id = UUID()
    let kind: LessonKind
    var title: String
    var subtitle: String
    var steps: [SessionStep]
    var questionCount: Int { steps.filter(\.isQuestion).count }
    /// 粗估时长（分钟）
    var seconds: Int { steps.reduce(0) { $0 + $1.estSeconds } + (kind.hasWaves ? Planner.lightningSeconds + 20 : 0) }
    var minutes: Int { max(1, Int((Double(seconds) / 60).rounded())) }
}

/// 已完成的一关（写入当天 DayLog）
struct LessonRecord: Codable {
    var kind: String
    var title: String
    var stars: Int
    var xp: Int
    var correct: Int
    var total: Int
}

enum Stars {
    /// 开心词场式星级：全对 3 星，≥80% 2 星，完成即 1 星
    static func of(correct: Int, total: Int) -> Int {
        guard total > 0 else { return 3 }
        let r = Double(correct) / Double(total)
        return r >= 0.95 ? 3 : r >= 0.8 ? 2 : 1
    }
}

extension DayLog {
    var lessonList: [LessonRecord] { lessons ?? [] }
    var lessonStars: Int { lessonList.reduce(0) { $0 + $1.stars } }
}

// MARK: - 估时：每一步大概要多少秒

extension SessionStep {
    var estSeconds: Int {
        switch self {
        case .section: return 4
        case .card(let c):
            switch c {
            case .vocab: return 15
            case .kanji: return 25
            case .grammar: return 45
            case .contrast(_, let o): return 30 + o.count * 15
            }
        case .question(let q): return q.estSeconds + 4     // 看反馈、点继续
        case .reading(let p):
            // 约 300 字/分 读完 + 每题 35 秒
            return JapaneseText.charCount(p.text) * 60 / 300 + p.questions.count * 35
        case .story(let ep): return 10 + ep.scenes.count * 8
        }
    }
}

// MARK: - 生成今天的关卡

extension Planner {
    static func todayLessons() -> [Lesson] {
        let steps = dailySession()
        let today = store.today.lessonList
        let doneKinds = Set(today.map(\.kind))
        let startOfDay = Calendar.current.startOfDay(for: Date())

        // 1) 按环节分段
        var segments: [(LessonKind, [SessionStep])] = []
        var cur: LessonKind? = nil
        for s in steps {
            switch s {
            case .section(let t, _, _):
                cur = kind(forSection: t)
            case .story:
                segments.append((.story, [s]))
            case .reading:
                segments.append((.reading, [s]))
            default:
                var k = cur ?? .review
                if k == .words, case .card(.kanji) = s { k = .kanji }
                if k == .words || k == .kanji, case .question(let q) = s, q.itemKey?.hasPrefix("k:") == true { k = .kanji }
                // 复习：今天已经复习过的题不再重复出现（答错的当关就会重做到对，明天再复习），否则关卡永远做不完
                if k == .review, case .question(let q) = s, let key = q.itemKey, let c = store.state.cards[key],
                   let last = c.lastReview, last >= startOfDay { continue }
                // 难点重学卡跟着它的复习题走：题今天做过了，卡也不再出
                if k == .review, case .card(let sc) = s, let c = store.state.cards[sc.key],
                   let last = c.lastReview, last >= startOfDay { continue }
                if let i = segments.indices.last, segments[i].0 == k { segments[i].1.append(s) }
                else { segments.append((k, [s])) }
            }
        }

        // 若汉字段太短（少于 4 题），合并回相邻的词汇段，避免出现只有 1 道题的独立汉字关
        var mergedSegments: [(LessonKind, [SessionStep])] = []
        for seg in segments {
            if seg.0 == .kanji, seg.1.filter(\.isQuestion).count < 4,
               let last = mergedSegments.indices.last, mergedSegments[last].0 == .words {
                mergedSegments[last].1 += seg.1
            } else {
                mergedSegments.append(seg)
            }
        }

        // 2) 每段切成小关
        var lessons: [Lesson] = []
        var readingsLeft = max(0, readingPerDay - today.filter { $0.kind == LessonKind.reading.rawValue }.count)
        for (k, ss) in mergedSegments {
            if k.oncePerDay && doneKinds.contains(k.rawValue) { continue }
            if k == .reading { if readingsLeft == 0 { continue }; readingsLeft -= 1 }
            // 按估计用时和题数切：每关控制在 3–5 分钟、约 8–12 题
            let chunks: [[SessionStep]]
            switch k {
            case .words, .kanji, .grammar: chunks = split(ss, target: lessonSeconds, atCardGroups: true)
            case .reading, .story: chunks = [ss]
            default: chunks = split(ss, target: lessonSeconds, atCardGroups: false)
            }
            for c in chunks where !c.isEmpty {
                lessons.append(Lesson(kind: k, title: k.name, subtitle: subtitle(k, c), steps: c))
            }
        }

        // 防止极短关（只有 1–2 题、不到 90 秒）：优先并入相邻普通练习关
        var balanced: [Lesson] = []
        for l in lessons {
            let isShort = l.kind != .reading && l.kind != .story && l.questionCount < 3 && l.seconds < 90
            if isShort, let prev = balanced.indices.last,
               balanced[prev].kind != .reading, balanced[prev].kind != .story,
               balanced[prev].questionCount + l.questionCount <= 14 {
                balanced[prev].steps += l.steps
                balanced[prev].subtitle = subtitle(balanced[prev].kind, balanced[prev].steps)
            } else {
                balanced.append(l)
            }
        }
        if balanced.count >= 2,
           balanced[0].kind != .reading, balanced[0].kind != .story,
           balanced[0].questionCount < 3, balanced[0].seconds < 90,
           balanced[1].kind != .reading, balanced[1].kind != .story {
            balanced[1].steps = balanced[0].steps + balanced[1].steps
            balanced[1].subtitle = subtitle(balanced[1].kind, balanced[1].steps)
            balanced.removeFirst()
        }
        lessons = balanced

        // 同类关卡编号：文法道場 1、文法道場 2…
        var count: [LessonKind: Int] = [:]
        for l in lessons { count[l.kind, default: 0] += 1 }
        var seen: [LessonKind: Int] = [:]
        for i in lessons.indices where count[lessons[i].kind, default: 0] > 1 {
            let k = lessons[i].kind
            seen[k, default: 0] += 1
            lessons[i].title += " \(seen[k]!)"
        }
        return lessons
    }

    static func kind(forSection t: String) -> LessonKind {
        switch t {
        case "朝の復習": return .review
        case "今日の言葉": return .words
        case "語彙力チェック": return .jlpt
        case "文法道場": return .grammar
        case "読解クエスト": return .reading
        case "聴解ラジオ": return .listening
        case "翻訳工房": return .translate
        default: return .review
        }
    }

    /// 每一关的目标用时（秒）：约 4 分钟，避免有的关 20 多题、有的关只有 1 题
    static let lessonSeconds = 240
    /// 闪电挑战限时（秒）
    static let lightningSeconds = 45

    /// 按估计用时与题数把一段切成几关，每关耗时尽量接近（每关最多约 12 题）。
    /// atCardGroups：学新内容的段只在“新一组卡片开始”处切，保证先学后练不被拆开
    static func split(_ ss: [SessionStep], target: Int, atCardGroups: Bool) -> [[SessionStep]] {
        let total = ss.reduce(0) { $0 + $1.estSeconds }
        let qTotal = ss.filter(\.isQuestion).count
        let nByTime = Int((Double(total) / Double(target)).rounded())
        let nByCount = (qTotal + 11) / 12
        let n = max(1, max(nByTime, nByCount))
        guard n > 1 else { return [ss] }
        let per = Double(total) / Double(n)
        let perQ = Double(qTotal) / Double(n)
        var out: [[SessionStep]] = []
        var cur: [SessionStep] = []
        var acc = 0, qAcc = 0, sawQuestion = false
        for s in ss {
            let canCut: Bool
            if atCardGroups { if case .card = s { canCut = sawQuestion } else { canCut = false } }
            else if case .some(.card) = cur.last { canCut = false }   // 学习卡和它后面的题不拆开
            else { canCut = true }
            if canCut, !cur.isEmpty, (Double(acc) >= per * 0.85 || Double(qAcc) >= perQ * 0.95), out.count < n - 1 {
                out.append(cur); cur = []; acc = 0; qAcc = 0; sawQuestion = false
            }
            if case .question = s { sawQuestion = true; qAcc += 1 }
            cur.append(s); acc += s.estSeconds
        }
        if !cur.isEmpty {
            // 太短的尾巴并进上一关
            if (Double(acc) < per * 0.4 || qAcc < 3), !out.isEmpty { out[out.count - 1] += cur } else { out.append(cur) }
        }
        return out
    }

    static func subtitle(_ k: LessonKind, _ ss: [SessionStep]) -> String {
        var words: [String] = []
        var q = 0
        for s in ss {
            switch s {
            case .card(.vocab(let v)): words.append(v.word)
            case .card(.kanji(let kk)): words.append(kk.char)
            case .card(.grammar(let g)): words.append(g.pattern)
            case .reading(let p): return "\(p.kind)「\(p.title)」"
            case .story(let ep): return L10n.tr("lessons.6ac3eb76", "{0} · 第 {1} 話「{2}」", ContentLibrary.shared.sceneLabel(ep.week), ep.ep, ep.title)
            case .question: q += 1
            default: break
            }
        }
        if !words.isEmpty { return words.prefix(4).joined(separator: "・") + (words.count > 4 ? "…" : "") }
        return L10n.tr("lessons.f697f1bb", "{0} 题", q)
    }
}

// MARK: - 试炼之塔：今日关卡全部通关后，可以一层一层往上爬（用已学内容加练）

extension Planner {
    /// 今天已经爬了几层
    static var towerFloorsToday: Int { store.today.lessonList.filter { $0.kind == LessonKind.tower.rawValue }.count }

    /// 下一层：挑已学、今天还没复习过、记得最不牢的内容
    static func towerLesson() -> Lesson? {
        let start = Calendar.current.startOfDay(for: Date())
        let floor = towerFloorsToday + 1
        let keys = store.state.cards
            .filter { !$0.value.retired && ($0.value.lastReview ?? .distantPast) < start && $0.value.reps > 0 && reviewEligible($0.key) }
            .sorted { $0.value.stability < $1.value.stability }
            .map(\.key)
        // 层数越高题越多：10 题起，每层 +2，最多 20 题
        let n = min(20, 10 + (floor - 1) * 2)
        let qs = Array(keys.prefix(n * 2)).shuffled().prefix(n).compactMap { question(for: $0) }
        guard qs.count >= 4 else { return nil }
        return Lesson(kind: .tower, title: "試練の塔 \(floor)F", subtitle: L10n.tr("lessons.f9c44468", "已学内容加练 {0} 题", qs.count),
                      steps: qs.map { .question($0) })
    }

    /// 闪电挑战的题库：已学单词（不够时用本关的新词补）
    static func lightningPool(extra: [VocabItem] = []) -> [VocabItem] {
        var vs = store.state.cards.keys.filter { $0.hasPrefix("v:") && reviewEligible($0) }.shuffled().prefix(40).compactMap { lib.vocabItem($0) }
        for v in extra where !vs.contains(where: { $0.id == v.id }) { vs.append(v) }
        return vs.count >= 6 ? vs.shuffled() : []
    }
}

// MARK: - 关内战利品

@MainActor
enum LessonLoot {
    /// 每清完一个波次奖励一点经验
    static func roll() -> (emoji: String, text: String, xp: Int) {
        let store = UserStore.shared
        let xp = [10, 15, 20, 25, 30, 40].randomElement()!
        let got = store.gainXP(xp)
        return ("💰", "+\(got) XP", got)
    }
}

// MARK: - 今日关卡缓存（题目带随机性，不能每次刷新界面都重新生成）

@MainActor
final class LessonPlan: ObservableObject {
    static let shared = LessonPlan()
    @Published private(set) var lessons: [Lesson] = []
    @Published private(set) var ready = false
    private var day = ""
    private var dirty = true
    private var building = false

    func invalidate() { dirty = true }

    /// 需要时在下一帧重建（不阻塞界面绘制）
    func ensure() {
        guard (dirty || day != UserStore.todayKey), !building else { return }
        building = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 30_000_000)
            self.rebuildNow()
            self.building = false
        }
    }

    func rebuildNow() {
        let store = UserStore.shared
        guard store.state.placementDone else { lessons = []; ready = true; return }
        lessons = Planner.todayLessons()
        day = UserStore.todayKey
        dirty = false
        ready = true
        // 今天全部通关
        var d = store.today
        if lessons.isEmpty && !d.lessonList.isEmpty && !d.completedSession {
            d.completedSession = true
            d.readinessAfter = Readiness.report().overall
            store.today = d
            store.gainXP(50)
        }
    }

    var next: Lesson? { lessons.first }
}
