import Foundation

/// FSRS-5 间隔重复算法（默认参数）
struct SRSCard: Codable {
    var stability: Double = 0
    var difficulty: Double = 5
    var due: Date = Date()
    var lastReview: Date? = nil
    var reps: Int = 0
    var lapses: Int = 0
    var learnedAt: Date = Date()
    /// 最近一次在“产出”题型（汉译日、听写、说日语、改错、口语等）上独立答对的时间
    var produced: Date? = nil
    /// 最近一次在阅读中遇到（隐性复习）的时间，每天最多算一次
    var passive: Date? = nil

    /// 熟练度 0 认识 / 1 会读 / 2 会写 / 3 会用
    var mastery: Int {
        switch stability {
        case ..<2: return 0
        case ..<7: return 1
        case ..<21: return 2
        default: return 3
        }
    }
    var isMastered: Bool { stability >= 7 }
    /// 稳定掌握：记忆稳定性 ≥ 21 天，并且至少在一种产出题型上独立答对过
    var isStable: Bool { stability >= 21 && produced != nil }
    /// 难点（leech）：反复遗忘，光重复已经不管用，需要换讲法
    var isLeech: Bool { lapses >= 4 && stability < 21 }
    /// 毕业：记得很牢、也能用出来，不再专门复习，交给阅读维持
    var retired: Bool { stability >= 120 && produced != nil }

    func retrievability(at now: Date = Date()) -> Double {
        guard let last = lastReview, stability > 0 else { return 0 }
        let t = max(0, now.timeIntervalSince(last) / 86400)
        return FSRS.retrievability(t: t, s: stability)
    }
}

enum Rating: Int { case again = 1, hard, good, easy }

enum FSRS {
    static let w: [Double] = [0.40255, 1.18385, 3.173, 15.69105, 7.1949, 0.5345, 1.4604, 0.0046,
                              1.54575, 0.1192, 1.01925, 1.9395, 0.11, 0.29605, 2.2698, 0.2315,
                              2.9898, 0.51655, 0.6621]
    static let decay = -0.5
    static let factor = 19.0 / 81.0
    /// 目标记忆率：到期时希望还记得的概率。越低复习越少（设置里可调，默认 85%）
    nonisolated(unsafe) static var desiredRetention = 0.85

    static func retrievability(t: Double, s: Double) -> Double {
        pow(1 + factor * t / s, decay)
    }

    static func interval(for s: Double) -> Double {
        let i = s / factor * (pow(desiredRetention, 1 / decay) - 1)
        return min(max(i, 0.0), 365)
    }

    static func initDifficulty(_ g: Rating) -> Double {
        clampD(w[4] - exp(w[5] * Double(g.rawValue - 1)) + 1)
    }

    static func clampD(_ d: Double) -> Double { min(10, max(1, d)) }

    static func review(_ card: SRSCard, rating g: Rating, now: Date = Date()) -> SRSCard {
        var c = card
        if c.reps == 0 || c.stability == 0 {
            c.stability = w[g.rawValue - 1]
            c.difficulty = initDifficulty(g)
        } else {
            let elapsed = max(0, now.timeIntervalSince(c.lastReview ?? now) / 86400)
            let r = retrievability(t: elapsed, s: c.stability)
            // 难度更新
            let delta = -w[6] * Double(g.rawValue - 3)
            let linear = c.difficulty + delta * (10 - c.difficulty) / 9 // 线性阻尼
            c.difficulty = clampD(w[7] * initDifficulty(.easy) + (1 - w[7]) * linear)
            if g == .again {
                let sf = w[11] * pow(c.difficulty, -w[12]) * (pow(c.stability + 1, w[13]) - 1) * exp(w[14] * (1 - r))
                c.stability = max(0.1, min(sf, c.stability))
                c.lapses += 1
            } else if elapsed < 0.5 {
                // 同日复习：短期稳定性
                c.stability = c.stability * exp(w[17] * (Double(g.rawValue) - 3 + w[18]))
            } else {
                let hard = g == .hard ? w[15] : 1
                let easy = g == .easy ? w[16] : 1
                let inc = exp(w[8]) * (11 - c.difficulty) * pow(c.stability, -w[9]) * (exp(w[10] * (1 - r)) - 1) * hard * easy
                c.stability = c.stability * (1 + max(inc, 0.05))
            }
        }
        c.reps += 1
        c.lastReview = now
        var days = interval(for: c.stability)
        if g == .again { days = min(days, 10.0 / 1440) }   // 答错：10 分钟后再出现
        else if c.reps <= 1 && days < 1 { days = max(days, 0.4) }
        c.due = now.addingTimeInterval(days * 86400)
        return c
    }
}
