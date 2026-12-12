import WidgetKit
import SwiftUI

struct KotonohaWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct KotonohaWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> KotonohaWidgetEntry {
        KotonohaWidgetEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (KotonohaWidgetEntry) -> Void) {
        let snap = context.isPreview ? .placeholder : WidgetSnapshotStore.load()
        completion(KotonohaWidgetEntry(date: Date(), snapshot: snap))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<KotonohaWidgetEntry>) -> Void) {
        let now = Date()
        let snap = WidgetSnapshotStore.load()
        let cal = Calendar.current

        var dates: [Date] = [now]
        // 傍晚 19:00 切换着急表情、22:00 切换委屈保连胜表情、次日 00:05 跨天重置
        for hour in [19, 22] {
            if let d = cal.date(bySettingHour: hour, minute: 0, second: 0, of: now), d > now {
                dates.append(d)
            }
        }
        if let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)),
           let refresh = cal.date(byAdding: .minute, value: 5, to: tomorrow) {
            dates.append(refresh)
        }

        let entries = dates.map { KotonohaWidgetEntry(date: $0, snapshot: snap) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct KotonohaWidgetView: View {
    let entry: KotonohaWidgetEntry
    @Environment(\.widgetFamily) private var family

    private var snap: WidgetSnapshot { entry.snapshot }
    private var mood: WidgetMood { snap.mood(at: entry.date) }
    private var studied: Bool { snap.studied(on: entry.date) }
    private var callout: (ja: String, zh: String) { snap.callout(at: entry.date) }
    private var mins: Int { snap.todayMinutes(on: entry.date) }

    private var expr: WidgetExpr {
        switch mood {
        case .done: return snap.streak >= 7 ? .excited : .happy
        case .urgent: return .sad
        case .evening: return .surprised
        case .daytime: return .happy
        case .fresh: return .neutral
        }
    }

    private var sceneAccent: Color {
        let palette: [Color] = [
            Color(red: 0.91, green: 0.24, blue: 0.49), // 1 家庭
            Color(red: 0.33, green: 0.62, blue: 0.12), // 2 邻居
            Color(red: 0.07, green: 0.61, blue: 0.36), // 3 学校
            Color(red: 0.00, green: 0.60, blue: 0.55), // 4 便利店
            Color(red: 0.79, green: 0.54, blue: 0.00), // 5 餐厅
            Color(red: 0.91, green: 0.35, blue: 0.16), // 6 役所
            Color(red: 0.32, green: 0.34, blue: 0.90), // 7 公司
            Color(red: 0.58, green: 0.24, blue: 0.92), // 8 商场
            Color(red: 0.11, green: 0.54, blue: 0.91), // 9 医院
        ]
        return palette[(max(1, snap.scene) - 1) % palette.count]
    }

    private var primaryURL: URL {
        URL(string: (!studied && snap.dueCount > 0) ? "kotonoha://review" : "kotonoha://home")!
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                mediumView
            #if os(iOS)
            case .accessoryRectangular:
                lockRectangularView
            case .accessoryCircular:
                lockCircularView
            #endif
            default:
                smallView
            }
        }
        .fontDesign(.rounded)
    }

    // MARK: 小号主屏小组件

    private var smallView: some View {
        let progress = min(1.0, Double(mins) / Double(max(1, snap.dailyGoalMinutes)))
        let statusText = studied
            ? String(localized: "widget.small.done", defaultValue: "今日済 ✓")
            : (snap.dueCount > 0
                ? String(localized: "widget.small.due", defaultValue: "待复习 \(snap.dueCount)")
                : String(localized: "widget.small.waiting", defaultValue: "等你打卡"))

        return VStack(alignment: .leading, spacing: 7) {
            // 顶部：连胜天数 + JLPT 等级
            HStack(alignment: .center, spacing: 6) {
                HStack(spacing: 3) {
                    Text(studied ? "🔥" : (mood == .urgent ? "🥺" : "⏳"))
                        .font(.system(size: 12))
                    Text("\(snap.streak)")
                        .font(.system(size: 15, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(studied ? Color.orange : (mood == .urgent ? Color.red : Color.primary))
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(Capsule().fill(Color.primary.opacity(0.08)))

                Spacer(minLength: 4)

                Text("N\(snap.learnerLevel)")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(sceneAccent))
            }

            // 中部：伙伴头像 + 名字与状态胶囊（禁用系统双重边距，留足横向空间避免截断）
            HStack(alignment: .center, spacing: 8) {
                WidgetTownieAvatar(hostID: snap.hostID, expr: expr, size: 50)
                VStack(alignment: .leading, spacing: 4) {
                    Text(snap.hostName)
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(sceneAccent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(statusText)
                        .font(.system(size: 10.5, weight: .heavy))
                        .foregroundStyle(studied ? Color.green : (snap.dueCount > 0 ? sceneAccent : Color.secondary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill((studied ? Color.green : (snap.dueCount > 0 ? sceneAccent : Color.primary)).opacity(0.14))
                        )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 0)

            // 底部：伙伴台词 + 今日进度细条
            VStack(alignment: .leading, spacing: 5) {
                Text(callout.zh)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.88)
                    .fixedSize(horizontal: false, vertical: true)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.10))
                        Capsule().fill(studied ? Color.orange : sceneAccent)
                            .frame(width: max(progress > 0 ? 5 : 0, geo.size.width * progress))
                    }
                }
                .frame(height: 4)
            }
        }
        .padding(12)
        .widgetURL(primaryURL)
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: mood == .urgent
                    ? [Color.red.opacity(0.18), Color.orange.opacity(0.08), Color.clear]
                    : [sceneAccent.opacity(0.16), Color.clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    // MARK: 中号主屏小组件

    private var mediumView: some View {
        HStack(spacing: 14) {
            // 左侧：场景伙伴 + 连胜状态
            VStack(spacing: 6) {
                WidgetTownieAvatar(hostID: snap.hostID, expr: expr, size: 78)
                HStack(spacing: 4) {
                    Text(studied ? "🔥" : (mood == .urgent ? "🥺" : "⏳"))
                        .font(.system(size: 12))
                    Text(String(localized: "widget.streakDays", defaultValue: "\(snap.streak) 天"))
                        .font(.system(size: 13, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(studied ? Color.orange : (mood == .urgent ? Color.red : Color.primary))
                }
                .padding(.horizontal, 9).padding(.vertical, 3)
                .background(Capsule().fill(Color.primary.opacity(0.08)))
            }
            .frame(width: 92)

            // 右侧：气泡台词 + 进度 + 快捷入口
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text("\(snap.sceneEmoji) \(snap.sceneName) · \(snap.hostName)")
                        .font(.system(size: 11.5, weight: .heavy))
                        .foregroundStyle(sceneAccent)
                        .lineLimit(1)
                    Spacer()
                    Text("N\(snap.learnerLevel)")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(sceneAccent))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(callout.ja)
                        .font(.system(size: 13.5, weight: .heavy))
                        .lineLimit(1)
                    Text(callout.zh)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)

                // 今日进度条
                let progress = min(1.0, Double(mins) / Double(max(1, snap.dailyGoalMinutes)))
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(String(localized: "widget.todayProgress", defaultValue: "今日 \(mins)/\(snap.dailyGoalMinutes) 分"))
                            .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                            .foregroundStyle(.secondary)
                        Spacer()
                        HStack(spacing: 8) {
                            if snap.dueCount > 0 {
                                Link(destination: URL(string: "kotonoha://review")!) {
                                    Text(String(localized: "widget.reviewAction", defaultValue: "复习 \(snap.dueCount) →"))
                                        .font(.system(size: 10.5, weight: .heavy))
                                        .foregroundStyle(sceneAccent)
                                }
                            } else {
                                Link(destination: URL(string: "kotonoha://home")!) {
                                    Text(String(localized: "widget.studyAction", defaultValue: "去学习 →"))
                                        .font(.system(size: 10.5, weight: .heavy))
                                        .foregroundStyle(sceneAccent)
                                }
                            }
                        }
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.10))
                            Capsule().fill(studied ? Color.orange : sceneAccent)
                                .frame(width: max(6, geo.size.width * progress))
                        }
                    }
                    .frame(height: 6)
                }
            }
        }
        .padding(14)
        .widgetURL(primaryURL)
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: mood == .urgent
                    ? [Color.red.opacity(0.18), Color.orange.opacity(0.08), Color.clear]
                    : [sceneAccent.opacity(0.15), Color.clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    // MARK: iOS 锁屏小组件

    #if os(iOS)
    private var lockRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(studied ? "🔥" : "⏳")
                Text(String(localized: "widget.lock.title", defaultValue: "言の葉町 · \(snap.streak)天"))
                    .font(.headline.weight(.heavy))
            }
            Text(studied ? String(localized: "widget.lock.done", defaultValue: "今日打卡已完成 ✓") : (snap.dueCount > 0 ? String(localized: "widget.lock.due", defaultValue: "待复习 \(snap.dueCount) 题 · 点此速刷") : callout.zh))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .widgetURL(primaryURL)
        .containerBackground(for: .widget) { Color.clear }
    }

    private var lockCircularView: some View {
        let progress = min(1.0, Double(mins) / Double(max(1, snap.dailyGoalMinutes)))
        return Gauge(value: progress) {
            Text(studied ? "🔥" : "⏳")
        } currentValueLabel: {
            Text("\(snap.streak)")
                .font(.system(size: 14, weight: .black, design: .rounded).monospacedDigit())
        }
        .gaugeStyle(.accessoryCircular)
        .widgetURL(primaryURL)
        .containerBackground(for: .widget) { Color.clear }
    }
    #endif
}

struct KotonohaWidget: Widget {
    let kind = "KotonohaWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: KotonohaWidgetProvider()) { entry in
            KotonohaWidgetView(entry: entry)
        }
        .contentMarginsDisabled()
        .configurationDisplayName(String(localized: "widget.config.name", defaultValue: "言の葉町 · 学习伙伴"))
        .description(String(localized: "widget.config.desc", defaultValue: "随时查看连胜火焰与到期复习，小镇伙伴会按时间提醒你保住连胜。"))
        .supportedFamilies(supportedFamilies)
    }

    private var supportedFamilies: [WidgetFamily] {
        #if os(iOS)
        return [.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular]
        #else
        return [.systemSmall, .systemMedium]
        #endif
    }
}

@main
struct KotonohaWidgetBundle: WidgetBundle {
    var body: some Widget {
        KotonohaWidget()
    }
}
