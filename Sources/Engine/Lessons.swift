import SwiftUI

// MARK: - 闯关：把每天的学习拆成 3–5 分钟一关（参考多邻国的课程路线、开心词场的星级闯关）

enum LessonKind: String, Codable {
    case review, words, kanji, jlpt, grammar, reading, listening, translate, story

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
        }
    }
    var name: String {
        switch self {
        case .review: return "朝の復習"
        case .words: return "今日の言葉"
        case .kanji: return "漢字"
        case .jlpt: return "語彙力チェック"
        case .grammar: return "文法道場"
        case .reading: return "読解クエスト"
        case .listening: return "聴解ラジオ"
        case .translate: return "翻訳工房"
        case .story: return "今日の物語"
        }
    }
    var color: Color {
        switch self {
        case .review: return .orange
        case .words: return Theme.accent
        case .kanji: return .brown
        case .jlpt: return .teal
        case .grammar: return Theme.indigo
        case .reading: return Theme.matcha
        case .listening: return .purple
        case .translate: return .pink
        case .story: return Theme.gold
        }
    }
    /// 每天只出现一次的关卡类型（其余类型按剩余学习量动态生成）
    var oncePerDay: Bool { [.jlpt, .listening, .translate].contains(self) }
}

struct Lesson: Identifiable {
    let id = UUID()
    let kind: LessonKind
    var title: String
    var subtitle: String
    var steps: [SessionStep]
    var questionCount: Int { steps.filter(\.isQuestion).count }
    /// 粗估时长（分钟）
    var minutes: Int {
        var s = 0
        for st in steps {
            switch st {
            case .card: s += 20
            case .question: s += 25
            case .reading: s += 240
            case .story: s += 40
            case .section: break
            }
        }
        return max(1, Int((Double(s) / 60).rounded()))
    }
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

// MARK: - 生成今天的关卡

extension Planner {
    static func todayLessons() -> [Lesson] {
        let steps = dailySession()
        let today = store.today.lessonList
        let doneKinds = Set(today.map(\.kind))
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let now = Date()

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
                // 复习：今天已经复习过、且还没到期的题（例如妖怪）不再重复出现，否则关卡永远做不完
                if k == .review, case .question(let q) = s, let key = q.itemKey, let c = store.state.cards[key],
                   let last = c.lastReview, last >= startOfDay, c.due > now { continue }
                if let i = segments.indices.last, segments[i].0 == k { segments[i].1.append(s) }
                else { segments.append((k, [s])) }
            }
        }

        // 2) 每段切成小关
        var lessons: [Lesson] = []
        var readingsLeft = max(0, readingPerDay - today.filter { $0.kind == LessonKind.reading.rawValue }.count)
        for (k, ss) in segments {
            if k.oncePerDay && doneKinds.contains(k.rawValue) { continue }
            if k == .reading { if readingsLeft == 0 { continue }; readingsLeft -= 1 }
            let chunks: [[SessionStep]]
            switch k {
            case .review: chunks = ss.chunked(10)
            case .words: chunks = split(ss, minSteps: 8)
            case .kanji: chunks = split(ss, minSteps: 6)
            case .grammar: chunks = split(ss, minSteps: 6)
            default: chunks = [ss]
            }
            for c in chunks where !c.isEmpty {
                lessons.append(Lesson(kind: k, title: k.name, subtitle: subtitle(k, c), steps: c))
            }
        }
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

    /// 在“卡片开始新一组”的位置切开，保证每关至少 minSteps 步；太短的尾巴并进上一关
    static func split(_ ss: [SessionStep], minSteps: Int) -> [[SessionStep]] {
        var out: [[SessionStep]] = []
        var cur: [SessionStep] = []
        var sawQuestion = false
        for s in ss {
            if case .card = s, sawQuestion, cur.count >= minSteps {
                out.append(cur); cur = []; sawQuestion = false
            }
            if case .question = s { sawQuestion = true }
            cur.append(s)
        }
        if !cur.isEmpty {
            if cur.count < minSteps / 2, !out.isEmpty { out[out.count - 1] += cur } else { out.append(cur) }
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
            case .story(let ep): return "第 \(ep.day) 話「\(ep.title)」"
            case .question: q += 1
            default: break
            }
        }
        if !words.isEmpty { return words.prefix(4).joined(separator: "・") + (words.count > 4 ? "…" : "") }
        return "\(q) 题"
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
