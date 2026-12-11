import SwiftUI

// MARK: - 每日任务（多邻国式 Daily Quests）

enum QuestKind: String, Codable {
    case xp, lessons, stars3, combo, correct, newItems, yokai, minutes
}

struct QuestSpec: Codable, Identifiable, Hashable {
    var id: String { kind.rawValue }
    var kind: QuestKind
    var target: Int
}

struct QuestStatus: Identifiable {
    let spec: QuestSpec
    let progress: Int
    var id: String { spec.id }
    var done: Bool { progress >= spec.target }
    var title: String {
        switch spec.kind {
        case .xp: return "获得 \(spec.target) XP"
        case .lessons: return "通关 \(spec.target) 关"
        case .stars3: return "\(spec.target) 关拿到三星"
        case .combo: return "达成 \(spec.target) 连击"
        case .correct: return "答对 \(spec.target) 题"
        case .newItems: return "新学 \(spec.target) 个知识点"
        case .yokai: return "掌握 \(spec.target) 道错题"
        case .minutes: return "学习 \(spec.target) 分钟"
        }
    }
    var emoji: String {
        switch spec.kind {
        case .xp: return "⚡️"
        case .lessons: return "🎯"
        case .stars3: return "⭐️"
        case .combo: return "🔥"
        case .correct: return "✅"
        case .newItems: return "📚"
        case .yokai: return "📝"
        case .minutes: return "⏱"
        }
    }
    var rewardXP: Int { spec.kind == .xp ? 10 : 20 }
}

/// 一次检查后新发生的好事，交给结算页展示
struct MotivationEvents {
    var questsDone: [QuestStatus] = []
    var allQuestsBonus = false          // 三个任务全部完成 → 双倍经验
    var monthBadge: String? = nil
    var achievements: [AchievementUnlock] = []
}

@MainActor
enum Quests {
    static var store: UserStore { .shared }
    static let monthTarget = 40
    static let boostMinutes = 15

    /// 今天的三个任务：第一个固定是 XP，其余按日期随机，生成后当天固定
    static func today() -> [QuestSpec] {
        if let q = store.today.quests, !q.isEmpty { return q }
        return generate()
    }

    /// 在界面绘制之外调用：把今天的任务固定下来
    static func ensureToday() {
        guard store.today.quests?.isEmpty ?? true else { return }
        var d = store.today; d.quests = generate(); store.today = d
    }

    static func generate() -> [QuestSpec] {
        let m = Planner.minutes
        var rng = StringRNG("quest#" + UserStore.todayKey)
        let xpTarget = max(30, min(300, Int((Double(m) * 2.5 / 10).rounded()) * 10))
        var pool: [QuestSpec] = [
            QuestSpec(kind: .lessons, target: max(2, min(6, m / 10))),
            QuestSpec(kind: .stars3, target: m >= 30 ? 2 : 1),
            QuestSpec(kind: .combo, target: [5, 8, 10].randomElement(using: &rng)!),
            QuestSpec(kind: .correct, target: max(15, min(60, m))),
            QuestSpec(kind: .minutes, target: max(10, min(60, m / 2))),
        ]
        // 新学配额由复习负荷决定：配额太少的日子（复习积压）不出“学新词”任务
        let quota = StudyLoad.quota().total
        if Planner.unlearned(ContentLibrary.shared.orderedVocabKeys).count > 20 && quota >= 4 {
            pool.append(QuestSpec(kind: .newItems, target: max(2, min(12, quota / 2))))
        }
        if store.activeYokai.count >= 3 { pool.append(QuestSpec(kind: .yokai, target: min(3, store.activeYokai.count / 3 + 1))) }
        return [QuestSpec(kind: .xp, target: xpTarget)] + Array(pool.shuffled(using: &rng).prefix(2))
    }

    static func progress(_ q: QuestSpec, _ d: DayLog) -> Int {
        switch q.kind {
        case .xp: return d.xp ?? 0
        case .lessons: return d.lessonList.count
        case .stars3: return d.lessonList.filter { $0.stars == 3 }.count
        case .combo: return d.maxCombo ?? 0
        case .correct: return d.correct
        case .newItems: return d.newItems
        case .yokai: return d.sealedCount ?? 0
        case .minutes: return d.seconds / 60
        }
    }

    static func statuses() -> [QuestStatus] {
        let d = store.today
        return today().map { QuestStatus(spec: $0, progress: progress($0, d)) }
    }

    static var monthKey: String { String(UserStore.todayKey.prefix(7)) }
    static var monthCount: Int { store.state.monthQuests[monthKey] ?? 0 }

    /// 领取新完成的任务奖励；全部完成 → 双倍经验 15 分钟
    static func claim(into ev: inout MotivationEvents) {
        ensureToday()
        let st = statuses()
        var d = store.today
        var claimed = Set(d.questsDone ?? [])
        for s in st where s.done && !claimed.contains(s.id) {
            claimed.insert(s.id)
            ev.questsDone.append(s)
            store.update {
                $0.questTotal += 1
                $0.monthQuests[monthKey, default: 0] += 1
            }
        }
        guard !ev.questsDone.isEmpty else { return }
        d = store.today
        d.questsDone = Array(claimed)
        store.today = d
        for s in ev.questsDone { store.gainXP(s.rewardXP) }
        if st.allSatisfy(\.done) {
            ev.allQuestsBonus = true
            store.update { $0.boostUntil = Date().addingTimeInterval(Double(boostMinutes) * 60) }
        }
        if monthCount >= monthTarget, !store.state.monthBadges.contains(monthKey) {
            store.update { $0.monthBadges.append(monthKey) }
            ev.monthBadge = monthKey
        }
    }
}

// MARK: - 成就徽章（多邻国式分级成就）

struct AchievementDef: Identifiable {
    let id: String
    let name: String
    let emoji: String
    let unit: String
    let thresholds: [Int]
    let value: @MainActor (UserState) -> Int
}

struct AchievementUnlock: Identifiable {
    let def: AchievementDef
    let level: Int
    var id: String { "\(def.id)-\(level)" }
}

@MainActor
enum Achievements {
    static var store: UserStore { .shared }

    static func allLessons(_ s: UserState) -> [LessonRecord] { s.days.values.flatMap { $0.lessons ?? [] } }

    static let defs: [AchievementDef] = [
        .init(id: "streak", name: "火焰守护者", emoji: "🔥", unit: "天连续学习", thresholds: [3, 7, 14, 30, 60, 100, 200, 365]) { $0.bestStreak },
        .init(id: "xp", name: "经验猎人", emoji: "⚡️", unit: "XP", thresholds: [500, 2000, 5000, 10000, 25000, 50000]) { $0.xp },
        .init(id: "words", name: "词汇收藏家", emoji: "📚", unit: "个单词", thresholds: [50, 200, 500, 1000, 1500, 2300]) { s in s.cards.keys.filter { $0.hasPrefix("v:") }.count },
        .init(id: "kanji", name: "汉字达人", emoji: "🀄️", unit: "个汉字", thresholds: [20, 80, 160, 260, 370]) { s in s.cards.keys.filter { $0.hasPrefix("k:") }.count },
        .init(id: "grammar", name: "文法道场主", emoji: "🥋", unit: "个语法", thresholds: [10, 40, 80, 140, 200]) { s in s.cards.keys.filter { $0.hasPrefix("g:") }.count },
        .init(id: "perfect", name: "完美主义者", emoji: "🌟", unit: "次三星通关", thresholds: [5, 20, 50, 100, 250]) { s in Achievements.allLessons(s).filter { $0.stars == 3 }.count },
        .init(id: "lessons", name: "闯关王", emoji: "🎯", unit: "关", thresholds: [10, 50, 150, 400, 1000]) { s in Achievements.allLessons(s).count },
        .init(id: "yokai", name: "错题克星", emoji: "📝", unit: "道错题已掌握", thresholds: [5, 20, 50, 100, 200]) { s in s.yokai.values.filter(\.sealed).count },
        .init(id: "quests", name: "任务达人", emoji: "📜", unit: "个每日任务", thresholds: [10, 50, 150, 300, 600]) { $0.questTotal },
        .init(id: "league", name: "联赛新星", emoji: "🏆", unit: "段位", thresholds: [1, 3, 5, 7, 9]) { $0.league.maxTier },
        .init(id: "champion", name: "周冠军", emoji: "👑", unit: "次联赛第一", thresholds: [1, 3, 10, 25]) { s in s.league.history.filter { $0.rank == 1 }.count },
        .init(id: "combo", name: "连击大师", emoji: "💥", unit: "连击", thresholds: [10, 20, 30, 50]) { $0.bestCombo },
        .init(id: "early", name: "早起鸟", emoji: "🐦", unit: "天在 8 点前学习", thresholds: [1, 5, 20, 50]) { s in s.days.values.filter { ($0.studiedHours ?? []).contains { $0 < 8 } }.count },
        .init(id: "owl", name: "夜猫子", emoji: "🦉", unit: "天在 22 点后学习", thresholds: [1, 5, 20, 50]) { s in s.days.values.filter { ($0.studiedHours ?? []).contains { $0 >= 22 } }.count },
    ]

    static func level(_ d: AchievementDef, _ s: UserState) -> Int { d.thresholds.filter { d.value(s) >= $0 }.count }

    /// 检查新解锁的成就等级
    static func check(into ev: inout MotivationEvents) {
        let s = store.state
        var levels = s.achievementLevels
        for d in defs {
            let l = level(d, s)
            if l > (levels[d.id] ?? 0) {
                // 第一次运行时把已有的直接记下，不一次性弹一大堆
                if s.achievementLevels.isEmpty == false { ev.achievements.append(AchievementUnlock(def: d, level: l)) }
                levels[d.id] = l
            }
        }
        if s.achievementLevels.isEmpty { levels["_init"] = 1 }
        if levels != s.achievementLevels { store.update { $0.achievementLevels = levels } }
    }

    static func roman(_ n: Int) -> String { ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][min(n, 10)] }
}

// MARK: - 连胜

@MainActor
enum StreakInfo {
    static let milestones = [3, 7, 14, 30, 50, 100, 150, 200, 365]
    static let maxFreezes = 3

    /// 连胜里程碑：奖励一个御守り（断签保护）
    static func reward(streak: Int) -> Bool {
        guard milestones.contains(streak) else { return false }
        UserStore.shared.update { $0.omamori = min(maxFreezes, $0.omamori + 1) }
        return true
    }

    static func message(_ n: Int) -> String {
        switch n {
        case 1: return "连胜开始了！明天再来就能延续 🔥"
        case 2..<7: return "坚持就是胜利！再 \(7 - n) 天达成一周连胜"
        case 7..<14: return "一周以上了！習慣になってきたね"
        case 14..<30: return "两周以上！你已经是镇上的常客了"
        case 30..<100: return "一个月以上的连胜！本気だね"
        default: return "传说级连胜！言の葉マスターへの道"
        }
    }
}
