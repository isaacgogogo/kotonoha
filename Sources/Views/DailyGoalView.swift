import SwiftUI

/// 每日学习时长选择器（5 分钟〜4 小时）：常用时长快捷按钮 + 滑杆微调
struct MinutesPicker: View {
    @Binding var minutes: Int
    var showEstimate = true
    var showPresets = true
    var label: String? = nil

    static let presets = [5, 15, 30, 45, 60, 90, 120, 180, 240]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showPresets {
                WrapLayout(spacing: 6) {
                    ForEach(Self.presets, id: \.self) { m in
                        Button { minutes = m } label: {
                            Text(Planner.minutesText(m))
                                .font(.callout)
                                .lineLimit(1).fixedSize()
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .frame(minWidth: 52)
                                .background(Capsule().fill(minutes == m ? Theme.accent : Color.secondary.opacity(0.12)))
                                .foregroundStyle(minutes == m ? Color.white : Color.primary)
                        }
                        .buttonStyle(.gamePlain)
                    }
                }
            }
            HStack {
                if let label { Text(label) }
                Slider(value: Binding(get: { Double(minutes) }, set: { minutes = Int(($0 / 5).rounded()) * 5 }),
                       in: Double(Planner.minMinutes)...Double(Planner.maxMinutes))
                Text(Planner.minutesText(minutes)).monospacedDigit().bold().lineLimit(1).fixedSize().frame(minWidth: 70, alignment: .trailing)
            }
            Text(detail).font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var detail: String {
        let budget = UserStore.shared.state.settings.reviewBudgetMinutes
        let capMinutes = Int((Double(budget) / 0.9).rounded(.up))
        var s: String
        if minutes < budget {
            s = L10n.tr("dailyGoal.5c5e1af6", "时间少于复习预算（{0} 分钟），新学会相应放慢，保证每天能把复习做完。", budget)
        } else if minutes < capMinutes {
            s = L10n.tr("dailyGoal.838b1354", "时间接近复习预算（{0} 分钟），新学会按预算稳步推进，保证每天能把复习做完。", budget)
        } else {
            s = L10n.tr("dailyGoal.ec9b5d19", "新学数量由复习预算（{0} 分钟）决定：超过约 {1} 后，加时间不会加快新学，避免复习越积越多。想学得更快，请在设置里调高复习预算。", budget, Planner.minutesText(capMinutes))
        }
        if minutes < 20 { s += L10n.tr("dailyGoal.89f5a869", "\n只做复习和新知识点，不排阅读/听力。") }
        else if minutes > budget { s += L10n.tr("dailyGoal.f6c80d8e", "\n多出的约 {0} 安排阅读、听力和翻译，它们不会产生复习负担。", Planner.minutesText(minutes - budget)) }
        if showEstimate { s += L10n.tr("dailyGoal.8f549e89", "\n按这个时长的长期节奏，预计约 {0} 天学完全部生活场景。", Planner.estimateDays(dailyMinutes: minutes)) }
        return s
    }
}

/// 每天第一次打开 App 时询问今天打算学多久（以浮层形式盖在主窗口上）
struct DailyGoalSheet: View {
    @EnvironmentObject var store: UserStore
    var onDone: () -> Void = {}
    @State private var minutes: Int

    init(onDone: @escaping () -> Void = {}) {
        self.onDone = onDone
        _minutes = State(initialValue: UserStore.shared.state.settings.dailyMinutes)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(L10n.tr("dailyGoal.9d6db941", "🌸 おはよう！今天打算学多久？")).font(.custom(Theme.jpFont, size: 24).bold())
            Kotone(mood: "😺", line: L10n.tr("dailyGoal.7633304c", "选好时长：复习和新学按预算安排，多出来的时间给阅读、听力和翻译。上次设的是 {0}。", Planner.minutesText(store.state.settings.dailyMinutes)))
            MinutesPicker(minutes: $minutes)
            HStack {
                Button(L10n.tr("dailyGoal.3914b44a", "和上次一样（{0}）", Planner.minutesText(store.state.settings.dailyMinutes))) { save(store.state.settings.dailyMinutes) }
                Spacer()
                Button { save(minutes) } label: { Text(L10n.tr("dailyGoal.30bf6d6d", "就学 {0}", Planner.minutesText(minutes))).frame(minWidth: 140) }
                    .buttonStyle(.game).tint(Theme.accent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .adaptiveWidth(640)
    }

    private func save(_ m: Int) {
        store.update {
            $0.settings.dailyMinutes = m
            $0.minutesAskedDay = UserStore.todayKey
        }
        onDone()
    }
}

/// 学习起点级别：N5…N1。比它简单的级别不再安排新学（已会的词照常复习）
struct StartLevelPicker: View {
    @EnvironmentObject var store: UserStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach([5, 4, 3, 2, 1], id: \.self) { l in
                    let on = Planner.startLevel == l
                    Button { set(l) } label: {
                        Text("N\(l)").font(.callout.weight(.heavy))
                            .padding(.horizontal, 12).padding(.vertical, 5)
                            .background(Capsule().fill(on ? Theme.accent : Color.secondary.opacity(0.12)))
                            .foregroundStyle(on ? Color.white : Color.primary)
                    }
                    .buttonStyle(.gamePlain)
                }
            }
            Text(Planner.startLevel == 5 ? L10n.tr("dailyGoal.68d325e3", "从 N5 开始，由浅到深学。") : L10n.tr("dailyGoal.1bd0ad0a", "从 N{0} 开始：更简单的级别不再安排新学，已经会的照常复习。", Planner.startLevel))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func set(_ l: Int) {
        store.update { $0.settings.startLevel = l == 5 ? 0 : l }
        Planner.resetVocabOrder()
        LessonPlan.shared.invalidate()
        LessonPlan.shared.rebuildNow()
    }
}
