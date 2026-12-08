import SwiftUI

/// 每日学习时长选择器（5 分钟〜4 小时）：常用时长快捷按钮 + 滑杆微调
struct MinutesPicker: View {
    @Binding var minutes: Int
    var showEstimate = true

    static let presets = [5, 15, 30, 45, 60, 90, 120, 180, 240]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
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
            HStack {
                Slider(value: Binding(get: { Double(minutes) }, set: { minutes = Int(($0 / 5).rounded()) * 5 }),
                       in: Double(Planner.minMinutes)...Double(Planner.maxMinutes))
                Text(Planner.minutesText(minutes)).monospacedDigit().bold().lineLimit(1).fixedSize().frame(minWidth: 70, alignment: .trailing)
            }
            Text(detail).font(.callout).foregroundStyle(.secondary)
        }
    }

    private var detail: String {
        let budget = UserStore.shared.state.settings.reviewBudgetMinutes
        var s = "新学数量由复习预算（\(budget) 分钟）自动决定，时间长短不影响，避免复习越积越多。"
        if minutes < 20 { s += "\n只做复习和新知识点，不排阅读/听力。" }
        else if minutes > budget { s += "\n多出的约 \(Planner.minutesText(minutes - budget)) 安排阅读、听力和翻译，它们不会产生复习负担。" }
        if showEstimate { s += "\n按预算的长期节奏，预计约 \(Planner.estimateDays()) 天学完 N2 内容。" }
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
            Text("🌸 おはよう！今天打算学多久？").font(.custom(Theme.jpFont, size: 24).bold())
            Kotone(mood: "😺", line: "选好时长：复习和新学按预算安排，多出来的时间给阅读、听力和翻译。上次设的是 \(Planner.minutesText(store.state.settings.dailyMinutes))。")
            MinutesPicker(minutes: $minutes)
            HStack {
                Button("和上次一样（\(Planner.minutesText(store.state.settings.dailyMinutes))）") { save(store.state.settings.dailyMinutes) }
                Spacer()
                Button { save(minutes) } label: { Text("就学 \(Planner.minutesText(minutes))").frame(minWidth: 140) }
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
