import Foundation

enum KotonohaAppGroup {
    static let id = "group.com.isaac.kotonoha"
    static let snapshotKey = "kotonoha.widget.snapshot.v1"
}

enum WidgetMood: String, Codable {
    case done      // 今日已完成打卡：开心/兴奋
    case daytime   // 白天未打卡：自然/元气打招呼
    case evening   // 19:00–21:59 未打卡：有点着急（惊讶）
    case urgent    // 22:00+ 且有连胜未打卡：委屈流泪催打卡
    case fresh     // 还没有连胜且未打卡：温和邀请
}

struct WidgetSnapshot: Codable, Equatable {
    var updatedAt: Date
    var streak: Int
    var lastStudyDay: String
    var todayDayKey: String
    var todayMinutes: Int
    var dailyGoalMinutes: Int
    var dueCount: Int
    var yokaiCount: Int
    var scene: Int
    var sceneName: String
    var sceneEmoji: String
    var hostID: String
    var hostName: String
    var learnerLevel: Int
    var level: Int
    var levelTitle: String

    static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: date)
    }

    func studied(on date: Date) -> Bool {
        lastStudyDay == Self.dayKey(date)
    }

    func todayMinutes(on date: Date) -> Int {
        todayDayKey == Self.dayKey(date) ? todayMinutes : 0
    }

    func mood(at date: Date) -> WidgetMood {
        if studied(on: date) { return .done }
        let hour = Calendar.current.component(.hour, from: date)
        if streak > 0 {
            if hour >= 22 { return .urgent }
            if hour >= 19 { return .evening }
            return .daytime
        }
        return hour >= 21 ? .evening : .fresh
    }

    func callout(at date: Date) -> (ja: String, zh: String) {
        let m = mood(at: date)
        switch m {
        case .done:
            if streak >= 7 {
                return ("\(streak)日連続や！最高やん！", String(localized: "widget.callout.doneHot", defaultValue: "已连胜 \(streak) 天，今天也稳稳拿下！"))
            }
            return ("今日もお疲れさま！", String(localized: "widget.callout.done", defaultValue: "今日打卡完成，明天继续保持！"))
        case .urgent:
            return ("\(streak)日の炎が消えそう…！", String(localized: "widget.callout.urgent", defaultValue: "\(streak) 天连胜快断啦，快来学 3 分钟救一下！"))
        case .evening:
            if streak > 0 {
                return ("そろそろ今日の分いこか？", String(localized: "widget.callout.eveningStreak", defaultValue: "连胜第 \(streak) 天，睡前顺手刷几题吧"))
            }
            return ("寝る前にちょっとだけ！", String(localized: "widget.callout.eveningFresh", defaultValue: "睡前花几分钟，点亮今天的小火焰"))
        case .daytime:
            if dueCount > 0 {
                return ("復習が\(dueCount)件待ってるよ", String(localized: "widget.callout.daytimeDue", defaultValue: "有 \(dueCount) 题到期复习等你来收"))
            }
            return ("今日も一緒にやろう！", String(localized: "widget.callout.daytime", defaultValue: "今天也来小镇逛逛，延续 \(streak) 天连胜"))
        case .fresh:
            return ("ようこそ、言の葉町へ！", String(localized: "widget.callout.fresh", defaultValue: "每天几分钟，从生活场景开始学日语"))
        }
    }

    static let placeholder = WidgetSnapshot(
        updatedAt: Date(),
        streak: 7,
        lastStudyDay: "",
        todayDayKey: dayKey(Date()),
        todayMinutes: 12,
        dailyGoalMinutes: 30,
        dueCount: 6,
        yokaiCount: 2,
        scene: 1,
        sceneName: String(localized: "widget.placeholder.sceneName", defaultValue: "家庭"),
        sceneEmoji: "🏠",
        hostID: "kotone",
        hostName: "コトネ",
        learnerLevel: 4,
        level: 6,
        levelTitle: "町の新顔"
    )
}

enum WidgetSnapshotStore {
    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: KotonohaAppGroup.id)
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let defaults else { return }
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        if let data = try? enc.encode(snapshot) {
            defaults.set(data, forKey: KotonohaAppGroup.snapshotKey)
        }
    }

    static func load() -> WidgetSnapshot {
        guard let defaults,
              let data = defaults.data(forKey: KotonohaAppGroup.snapshotKey) else {
            return .placeholder
        }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return (try? dec.decode(WidgetSnapshot.self, from: data)) ?? .placeholder
    }
}
