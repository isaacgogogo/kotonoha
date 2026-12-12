import SwiftUI

// MARK: - 排行联赛（多邻国式周联赛）：每周一开赛，20 人同组，前 7 名升段、后 5 名降段

struct LeagueState: Codable {
    var tier: Int = 0
    var week: String = ""            // 当前赛季的周一日期 yyyy-MM-dd
    var baseline: Double = 0         // 本周对手强度基准（开赛时按你最近的经验固定）
    var maxTier: Int = 0
    var history: [LeagueResult] = []
    var pending: LeagueResult? = nil // 待展示的上周结算
}

struct LeagueResult: Codable, Identifiable {
    var id: String { week }
    var week: String
    var tier: Int
    var rank: Int
    var xp: Int
    var newTier: Int
}

struct LeagueTier {
    let name: String, ja: String, emoji: String, color: Color
}

struct LeagueEntry: Identifiable {
    let id: String
    let name: String
    let avatar: String
    let xp: Int
    let isMe: Bool
}

/// 可复现的随机数（同一周、同一段位的对手每次算出来都一样）
struct StringRNG: RandomNumberGenerator {
    var state: UInt64
    init(_ s: String) {
        var h: UInt64 = 0xcbf29ce484222325
        for b in s.utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
        state = h
    }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

@MainActor
enum League {
    static let size = 20
    static let promote = 7
    static let demote = 5

    static let tiers: [LeagueTier] = [
        .init(name: L10n.tr("league.bronze", "青铜"), ja: "ブロンズ", emoji: "🥉", color: Color(red: 0.72, green: 0.45, blue: 0.25)),
        .init(name: L10n.tr("league.bc916383", "白银"), ja: "シルバー", emoji: "🥈", color: Color(red: 0.62, green: 0.65, blue: 0.70)),
        .init(name: L10n.tr("league.3713947f", "黄金"), ja: "ゴールド", emoji: "🥇", color: Color(red: 0.93, green: 0.72, blue: 0.15)),
        .init(name: L10n.tr("league.005b51fa", "蓝宝石"), ja: "サファイア", emoji: "💎", color: Color(red: 0.20, green: 0.45, blue: 0.95)),
        .init(name: L10n.tr("league.039a97d0", "红宝石"), ja: "ルビー", emoji: "❤️‍🔥", color: Color(red: 0.88, green: 0.18, blue: 0.35)),
        .init(name: L10n.tr("league.43ab8e63", "翡翠"), ja: "エメラルド", emoji: "🍀", color: Color(red: 0.15, green: 0.70, blue: 0.40)),
        .init(name: L10n.tr("league.ae629391", "紫水晶"), ja: "アメジスト", emoji: "🔮", color: Color(red: 0.60, green: 0.35, blue: 0.85)),
        .init(name: L10n.tr("league.869423c7", "珍珠"), ja: "パール", emoji: "🦪", color: Color(red: 0.90, green: 0.70, blue: 0.80)),
        .init(name: L10n.tr("league.288efd22", "黑曜石"), ja: "オブシディアン", emoji: "🌑", color: Color(red: 0.35, green: 0.30, blue: 0.45)),
        .init(name: L10n.tr("league.a768735a", "钻石"), ja: "ダイヤモンド", emoji: "👑", color: Color(red: 0.35, green: 0.85, blue: 0.95)),
    ]
    static func tier(_ i: Int) -> LeagueTier { tiers[min(max(0, i), tiers.count - 1)] }

    /// 对手：言の葉町的居民（含小镇伙伴）和其他学习者
    static let people: [(String, String)] = [
        ("大家の佐藤さん", "👵"), ("権田部長", "👨‍💼"), ("八百屋の店長", "🧑‍🌾"), ("看護師のミキ", "👩‍⚕️"), ("区役所の森", "🧑‍💼"),
        (L10n.tr("league.6bd6acc2", "編集長"), "🧔"), ("千代さん", "👘"), (L10n.tr("league.bb8304c1", "田中教授"), "👨‍🏫"), ("茶道の先生", "🍵"), (L10n.tr("league.09776e78", "学芸員のレン"), "🎨"),
        ("さくら", "🌸"), ("ハル", "⚽️"), ("ミナミ", "🎤"), ("けんじ", "🍜"), ("雫", "📚"), ("リン", "🐼"),
        ("たける", "🏀"), ("あおい", "🌊"), ("ソウタ", "🎮"), ("ひなた", "☀️"), ("コトネ", "⛩️"), ("こうへい", "🚲"),
        ("Emma", "🇬🇧"), ("Lucas", "🇧🇷"), (L10n.tr("league.32522e1b", "小林"), "🏮"), ("王さん", "🥟"), ("Minh", "🇻🇳"), ("Jin", "🇰🇷"),
        ("つばさ", "✈️"), ("まどか", "🎀"), ("ユキ", "❄️"), ("だいち", "⛰️"), ("Sofia", "🇪🇸"), ("Tom", "🇺🇸"),
    ]

    static var store: UserStore { .shared }

    // MARK: 日期

    static func monday(of d: Date) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        return cal.dateInterval(of: .weekOfYear, for: d)?.start ?? cal.startOfDay(for: d)
    }
    static var currentWeek: String { UserStore.dayKey(monday(of: Date())) }
    static func date(_ key: String) -> Date? {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        return f.date(from: key)
    }
    /// 本周剩余时间文字
    static var timeLeftText: String {
        let end = monday(of: Date()).addingTimeInterval(7 * 86400)
        let s = Int(end.timeIntervalSinceNow)
        let d = s / 86400, h = (s % 86400) / 3600
        return d > 0 ? L10n.tr("league.eac47b78", "还剩 {0} 天 {1} 小时", d, h) : L10n.tr("league.c1e5b042", "还剩 {0} 小时 {1} 分", h, (s % 3600) / 60)
    }

    // MARK: 经验

    static func userXP(week: String) -> Int {
        guard let start = date(week) else { return 0 }
        return (0..<7).reduce(0) { acc, i in
            let k = UserStore.dayKey(start.addingTimeInterval(Double(i) * 86400 + 3600))
            return acc + (store.state.days[k]?.xp ?? 0)
        }
    }

    /// 你最近每天的经验（定对手强度用）
    static func recentDailyXP() -> Double {
        let vals = (1...14).compactMap { i -> Int? in
            let k = UserStore.dayKey(Date().addingTimeInterval(-Double(i) * 86400))
            return store.state.days[k]?.xp
        }.filter { $0 > 0 }
        if vals.count >= 2 { return Double(vals.reduce(0, +)) / Double(vals.count) }
        return Double(store.state.settings.dailyMinutes) * 25   // 还没有记录时按每天学习时长估算（约每分钟 2–3 题）
    }

    // MARK: 对手

    struct Rival { let name: String, avatar: String, skill: Double, activity: Double, owl: Double }

    static func rivals(week: String, tier: Int) -> [Rival] {
        var rng = StringRNG("\(week)#\(tier)")
        let picked = people.shuffled(using: &rng).prefix(size - 1)
        return picked.enumerated().map { i, p in
            // 强弱均匀铺开，保证排名有悬念
            let spread = 0.25 + 1.5 * Double(i) / Double(size - 2)
            return Rival(name: p.0, avatar: p.1,
                         skill: spread * Double.random(in: 0.85...1.15, using: &rng),
                         activity: Double.random(in: 0.45...0.97, using: &rng),
                         owl: Double.random(in: 0...1, using: &rng))
        }
    }

    static func rivalXP(_ r: Rival, week: String, tier: Int, baseline: Double, now: Date) -> Int {
        guard let start = date(week) else { return 0 }
        let tierFactor = 0.85 + 0.07 * Double(tier)
        var total = 0.0
        for day in 0..<7 {
            let dayStart = start.addingTimeInterval(Double(day) * 86400)
            if dayStart > now { break }
            var rng = StringRNG("\(week)#\(tier)#\(r.name)#\(day)")
            guard Double.random(in: 0...1, using: &rng) < r.activity else { continue }
            let full = baseline * r.skill * tierFactor * Double.random(in: 0.55...1.45, using: &rng)
            // 当天还没过完：按时间推进（夜猫子型的人晚上才学）
            let elapsedHours = now.timeIntervalSince(dayStart) / 3600
            let startH = 7 + r.owl * 10, endH = startH + 6
            let frac = min(1, max(0, (elapsedHours - startH) / (endH - startH)))
            total += full * frac
        }
        return Int(total.rounded())
    }

    static func standings(week: String? = nil, tier: Int? = nil, now: Date = Date()) -> [LeagueEntry] {
        let lg = store.state.league
        let w = week ?? lg.week
        let t = tier ?? lg.tier
        let base = lg.baseline > 0 ? lg.baseline : recentDailyXP()
        var list = rivals(week: w, tier: t).map {
            LeagueEntry(id: $0.name, name: $0.name, avatar: $0.avatar, xp: rivalXP($0, week: w, tier: t, baseline: base, now: now), isMe: false)
        }
        list.append(LeagueEntry(id: "me", name: "你", avatar: "🧑‍💼", xp: userXP(week: w), isMe: true))
        // 同分时你排前面（鼓励感）
        return list.sorted { $0.xp != $1.xp ? $0.xp > $1.xp : $0.isMe }
    }

    static func myRank(_ s: [LeagueEntry]? = nil) -> Int {
        let list = s ?? standings()
        return (list.firstIndex { $0.isMe } ?? 0) + 1
    }

    static func zone(rank: Int, tier: Int) -> Int {   // 1 升段区，0 保级，-1 降段区
        if rank <= promote && tier < tiers.count - 1 { return 1 }
        if rank > size - demote && tier > 0 { return -1 }
        return 0
    }

    // MARK: 结算

    /// 每次打开首页时调用：跨周则结算上周、开新赛季
    static func settleIfNeeded() {
        let cur = currentWeek
        var lg = store.state.league
        if lg.week == cur {
            // 开赛时对你的水平估低了（例如刚有历史记录）：把对手调强，只升不降
            let r = recentDailyXP()
            if lg.baseline < r * 0.6 { store.update { $0.league.baseline = r } }
            return
        }
        if !lg.week.isEmpty, let start = date(lg.week) {
            let end = start.addingTimeInterval(7 * 86400 - 1)
            let s = standings(week: lg.week, tier: lg.tier, now: end)
            let rank = myRank(s)
            let xp = userXP(week: lg.week)
            var newTier = lg.tier
            if xp > 0 {   // 一整周没学的不升也不降
                switch zone(rank: rank, tier: lg.tier) {
                case 1: newTier += 1
                case -1: newTier -= 1
                default: break
                }
            }
            let r = LeagueResult(week: lg.week, tier: lg.tier, rank: rank, xp: xp, newTier: newTier)
            lg.history.append(r)
            if xp > 0 { lg.pending = r }
            lg.tier = newTier
            lg.maxTier = max(lg.maxTier, newTier)
        }
        lg.week = cur
        lg.baseline = recentDailyXP()
        store.update { $0.league = lg }
    }

    /// 文字：离上一名还差多少 / 是否在升段区
    static func gapText(_ s: [LeagueEntry]) -> String {
        let r = myRank(s)
        let me = s[r - 1]
        let t = store.state.league.tier
        if r == 1 { return L10n.tr("league.e79294ee", "目前第一！保持住 👑") }
        let ahead = s[r - 2]
        let gap = ahead.xp - me.xp + 1
        if zone(rank: r, tier: t) == 1 { return L10n.tr("league.fc17cfda", "在升段区！再拿 {0} XP 超过 {1}", gap, ahead.name) }
        let need = s[promote - 1].xp - me.xp + 1
        if t >= tiers.count - 1 { return L10n.tr("league.7bba0adc", "再拿 {0} XP 超过 {1}", gap, ahead.name) }
        return L10n.tr("league.9dcdb6d8", "再拿 {0} XP 进入升段区", need)
    }
}
