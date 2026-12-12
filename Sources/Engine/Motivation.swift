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
        case .xp: return L10n.tr("motivation.1c616ffb", "获得 {0} XP", spec.target)
        case .lessons: return L10n.tr("motivation.d59bea0c", "通关 {0} 关", spec.target)
        case .stars3: return L10n.tr("motivation.acad9e2c", "{0} 关拿到三星", spec.target)
        case .combo: return L10n.tr("motivation.ce7803a0", "达成 {0} 连击", spec.target)
        case .correct: return L10n.tr("motivation.651659ac", "答对 {0} 题", spec.target)
        case .newItems: return L10n.tr("motivation.735f51ef", "新学 {0} 个知识点", spec.target)
        case .yokai: return L10n.tr("motivation.a58750dc", "掌握 {0} 道错题", spec.target)
        case .minutes: return L10n.tr("motivation.fabe78b2", "学习 {0} 分钟", spec.target)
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
        .init(id: "streak", name: L10n.tr("motivation.flameKeeper", "火焰守护者"), emoji: "🔥", unit: L10n.tr("motivation.6baf0899", "天连续学习"), thresholds: [3, 7, 14, 30, 60, 100, 200, 365]) { $0.bestStreak },
        .init(id: "xp", name: L10n.tr("motivation.0d767a09", "经验猎人"), emoji: "⚡️", unit: "XP", thresholds: [500, 2000, 5000, 10000, 25000, 50000]) { $0.xp },
        .init(id: "words", name: L10n.tr("motivation.3868dd07", "词汇收藏家"), emoji: "📚", unit: L10n.tr("motivation.037334b1", "个单词"), thresholds: [50, 200, 500, 1000, 1500, 2300]) { s in s.cards.keys.filter { $0.hasPrefix("v:") }.count },
        .init(id: "kanji", name: L10n.tr("motivation.cbb4b436", "汉字达人"), emoji: "🀄️", unit: L10n.tr("motivation.f96430a2", "个汉字"), thresholds: [20, 80, 160, 260, 370]) { s in s.cards.keys.filter { $0.hasPrefix("k:") }.count },
        .init(id: "grammar", name: L10n.tr("motivation.364cd61f", "文法道场主"), emoji: "🥋", unit: L10n.tr("motivation.146f8d01", "个语法"), thresholds: [10, 40, 80, 140, 200]) { s in s.cards.keys.filter { $0.hasPrefix("g:") }.count },
        .init(id: "perfect", name: L10n.tr("motivation.b96cb21f", "完美主义者"), emoji: "🌟", unit: L10n.tr("motivation.d70f22c2", "次三星通关"), thresholds: [5, 20, 50, 100, 250]) { s in Achievements.allLessons(s).filter { $0.stars == 3 }.count },
        .init(id: "lessons", name: L10n.tr("motivation.b52c4881", "闯关王"), emoji: "🎯", unit: L10n.tr("motivation.a3332f1c", "关"), thresholds: [10, 50, 150, 400, 1000]) { s in Achievements.allLessons(s).count },
        .init(id: "yokai", name: L10n.tr("motivation.3102f6a5", "错题克星"), emoji: "📝", unit: L10n.tr("motivation.c234cc5d", "道错题已掌握"), thresholds: [5, 20, 50, 100, 200]) { s in s.yokai.values.filter(\.sealed).count },
        .init(id: "quests", name: L10n.tr("motivation.03fd7a40", "任务达人"), emoji: "📜", unit: L10n.tr("motivation.ed15d9cd", "个每日任务"), thresholds: [10, 50, 150, 300, 600]) { $0.questTotal },
        .init(id: "league", name: L10n.tr("motivation.0873f8d5", "联赛新星"), emoji: "🏆", unit: L10n.tr("motivation.1279939a", "段位"), thresholds: [1, 3, 5, 7, 9]) { $0.league.maxTier },
        .init(id: "champion", name: L10n.tr("motivation.3c6b68ac", "周冠军"), emoji: "👑", unit: L10n.tr("motivation.5e301cf0", "次联赛第一"), thresholds: [1, 3, 10, 25]) { s in s.league.history.filter { $0.rank == 1 }.count },
        .init(id: "combo", name: L10n.tr("motivation.e2f5b476", "连击大师"), emoji: "💥", unit: L10n.tr("motivation.519b65e7", "连击"), thresholds: [10, 20, 30, 50]) { $0.bestCombo },
        .init(id: "early", name: L10n.tr("motivation.cc76b7dd", "早起鸟"), emoji: "🐦", unit: L10n.tr("motivation.1adc2c18", "天在 8 点前学习"), thresholds: [1, 5, 20, 50]) { s in s.days.values.filter { ($0.studiedHours ?? []).contains { $0 < 8 } }.count },
        .init(id: "owl", name: L10n.tr("motivation.90383694", "夜猫子"), emoji: "🦉", unit: L10n.tr("motivation.e6a6ca22", "天在 22 点后学习"), thresholds: [1, 5, 20, 50]) { s in s.days.values.filter { ($0.studiedHours ?? []).contains { $0 >= 22 } }.count },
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
        case 1: return L10n.tr("motivation.f5596eb9", "连胜开始了！明天再来就能延续 🔥")
        case 2..<7: return L10n.tr("motivation.2adcc389", "坚持就是胜利！再 {0} 天达成一周连胜", 7 - n)
        case 7..<14: return L10n.tr("motivation.e2d60732", "一周以上了！習慣になってきたね")
        case 14..<30: return L10n.tr("motivation.269d296f", "两周以上！你已经是镇上的常客了")
        case 30..<100: return L10n.tr("motivation.ddc2ea77", "一个月以上的连胜！本気だね")
        default: return L10n.tr("motivation.c909452f", "传说级连胜！言の葉マスターへの道")
        }
    }
}
