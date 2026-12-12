import Foundation
import WidgetKit

/// 将主应用的连胜、场景伙伴、到期复习和今日进度同步到 App Group，供 WidgetKit 展示
@MainActor
enum WidgetBridge {
    static func sync() {
        let store = UserStore.shared
        let week = Planner.currentWeek
        let area = ContentLibrary.shared.area(week: week)
        let host = Cast.host(scene: week)
        let due = Planner.dueKeys().count
        let snap = WidgetSnapshot(
            updatedAt: Date(),
            streak: store.state.streak,
            lastStudyDay: store.state.lastStudyDay,
            todayDayKey: UserStore.todayKey,
            todayMinutes: store.today.seconds / 60,
            dailyGoalMinutes: max(5, store.state.settings.dailyMinutes),
            dueCount: due,
            yokaiCount: store.activeYokai.count,
            scene: week,
            sceneName: area?.name ?? L10n.tr("widgetBridge.7cc8d6a5", "家庭"),
            sceneEmoji: area?.emoji ?? "🏠",
            hostID: host.id,
            hostName: host.name,
            learnerLevel: Planner.learnerLevel,
            level: store.level,
            levelTitle: store.levelTitle
        )
        WidgetSnapshotStore.save(snap)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
