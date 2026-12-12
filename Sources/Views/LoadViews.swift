import SwiftUI
import Charts

// MARK: - 记忆负荷：首页卡片 / 统计页详情 / 设置

/// 首页：今天复习多少、能学几个新的、学了之后未来每天多多少，以及真实的掌握度
struct MemoryLoadCard: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @Environment(\.isCompact) private var compact
    @State private var showWhy = false

    struct DayBar: Identifiable { let day: Int; let minutes: Double; var id: Int { day } }

    var body: some View {
        let snap = StudyLoad.snapshot()
        let quota = StudyLoad.quota()
        let fc = StudyLoad.forecast()
        let budget = Double(store.state.settings.reviewBudgetMinutes)
        let total = ContentLibrary.shared.vocab.count + ContentLibrary.shared.kanji.count + ContentLibrary.shared.grammar.count
        let bars = (0..<7).map { DayBar(day: $0, minutes: StudyLoad.pendingMinutes(fc, day: $0)) }
        CardBox(padding: compact ? 16 : 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    RibbonTitle(text: "🧠 記憶の負荷")
                    Spacer()
                    Button(showWhy ? L10n.tr("home.5d581564", "收起") : L10n.tr("load.9b0c6c78", "更多")) { withAnimation(.easeOut(duration: 0.2)) { showWhy.toggle() } }
                        .buttonStyle(.gameLink)
                    Button(L10n.tr("load.4f55ee1e", "详情")) { router.nav = .stats }.buttonStyle(.gameLink)
                }
                // 四个数字：手机两行两列，宽屏一行四个；只放数字和极短的说明
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: compact ? 2 : 4), spacing: 10) {
                    stat(L10n.tr("load.a0f8af18", "今天复习"), "\(snap.inBudget)", L10n.tr("lesson.70112e86", "约 {0} 分钟", Int(snap.reviewMinutesToday.rounded())), Theme.indigo)
                    stat(L10n.tr("load.e736ac06", "今天新学"), "\(quota.total)", quota.total > 0 ? L10n.tr("load.90142496", "每天多 {0} 分钟", String(format: "%.1f", quota.addedMinutesPerDay)) : L10n.tr("load.aa2405aa", "今天先巩固"), Theme.accent)
                    stat(L10n.tr("load.a3f72a70", "稳定掌握"), "\(snap.stable)", L10n.tr("load.totalCount", "共 {0}", total), Theme.matcha)
                    stat(L10n.tr("load.905fdfaa", "难点"), "\(snap.leeches)", L10n.tr("load.06e29816", "会换讲法"), Theme.tangerine)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("load.28809c49", "未来 7 天复习（分钟）")).font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    Chart {
                        ForEach(bars) { b in
                            BarMark(x: .value("日", dayLabel(b.day)), y: .value(L10n.tr("load.28bf227b", "分钟"), b.minutes))
                                .foregroundStyle(b.minutes > budget * 1.01 ? Theme.tangerine : Theme.accent)
                                .cornerRadius(4)
                        }
                        RuleMark(y: .value(L10n.tr("load.0dcf0e01", "预算"), budget))
                            .foregroundStyle(Theme.accent.opacity(0.6)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                            .annotation(position: .top, alignment: .trailing) { Text(L10n.tr("load.a737e110", "预算 {0}", Int(budget))).font(.caption2).foregroundStyle(.secondary) }
                    }
                    .chartYScale(domain: 0...max(budget * 1.15, (bars.map(\.minutes).max() ?? 0) * 1.1))
                    .frame(height: compact ? 110 : 130)
                }
                activeReviewBar
                // 详细的安排理由默认收起，点「为什么这样安排」才展开
                if showWhy {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(quota.summary).font(.callout.weight(.semibold))
                        Text(quota.reason).font(.callout).foregroundStyle(.secondary)
                        if snap.deferred > 0 {
                            Text(L10n.tr("load.72ed0df7", "还有 {0} 项到期但超出今天预算，按遗忘风险排好，顺延到之后几天。", snap.deferred))
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile))
                    .transition(.opacity)
                }
            }
        }
    }

    @ViewBuilder var activeReviewBar: some View {
        let dueKeys = Planner.dueKeys()
        let eligibleKeys = store.state.cards
            .filter { !$0.value.retired && Planner.reviewEligible($0.key) }
            .sorted { $0.value.stability < $1.value.stability }
            .map(\.key)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(dueKeys.isEmpty ? L10n.tr("load.ce364412", "主动巩固") : L10n.tr("drill.98268c41", "到期复习"))
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(dueKeys.isEmpty ? Theme.indigo : Theme.accent)
                Text(dueKeys.isEmpty
                     ? (eligibleKeys.isEmpty ? L10n.tr("load.8327f11b", "当前场景暂无可复习卡片") : L10n.tr("load.e75e9457", "当前无到期项，可随时主动巩固"))
                     : L10n.tr("load.192859d6", "有 {0} 项到期待复习", dueKeys.count))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if !dueKeys.isEmpty {
                Button {
                    let keys = Array(dueKeys.prefix(20))
                    router.start(.lesson(.review), L10n.tr("drill.98268c41", "到期复习")) {
                        Planner.reviewSteps(Planner.interleave(keys))
                    }
                } label: {
                    Label(L10n.tr("load.0d7d942a", "立即复习"), systemImage: "arrow.clockwise.circle.fill")
                }
                .buttonStyle(.game)
                .tint(Theme.accent)
                .controlSize(.small)
            } else {
                Button {
                    let keys = Array(eligibleKeys.prefix(15))
                    router.start(.lesson(.review), L10n.tr("load.2c48ccd1", "主动复习")) {
                        Planner.reviewSteps(Planner.interleave(keys))
                    }
                } label: {
                    Label(L10n.tr("load.2c48ccd1", "主动复习"), systemImage: "bolt.circle.fill")
                }
                .buttonStyle(.game)
                .tint(Theme.indigo)
                .controlSize(.small)
                .disabled(eligibleKeys.isEmpty)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GameColors.tile))
    }

    func stat(_ title: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption.weight(.heavy)).foregroundStyle(color)
            Text(value).font(.system(size: 26, weight: .black, design: .rounded).monospacedDigit())
            Text(sub).font(.caption2.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(color.opacity(0.08)))
    }

    func dayLabel(_ d: Int) -> String {
        switch d {
        case 0: return L10n.tr("load.aac8d0e0", "今天剩")
        case 1: return L10n.tr("load.b76ce230", "明天")
        default:
            let date = Calendar.current.date(byAdding: .day, value: d, to: Date())!
            let f = DateFormatter(); f.dateFormat = "M/d"
            return f.string(from: date)
        }
    }
}

/// 统计页：两周复习负荷、错因分布、难点清单
struct LoadDetailSection: View {
    @EnvironmentObject var store: UserStore
    @Environment(\.isCompact) private var compact

    struct DayBar: Identifiable { let day: Int; let minutes: Double; let count: Int; var id: Int { day } }
    struct Leech: Identifiable { let key: String; let label: String; let lapses: Int; var id: String { key } }

    var leeches: [Leech] {
        let lib = ContentLibrary.shared
        return store.state.cards.filter { $0.value.isLeech }
            .sorted { $0.value.lapses > $1.value.lapses }
            .prefix(16)
            .map { k, c in
                let label = lib.vocabItem(k).map { "\($0.word)（\($0.meaning)）" }
                    ?? lib.grammarItem(k).map { "\($0.pattern)（\($0.meaning)）" }
                    ?? lib.kanjiItem(k).map { "\($0.char)（\($0.meaning)）" }
                    ?? k
                return Leech(key: k, label: label, lapses: c.lapses)
            }
    }

    var body: some View {
        let fc = StudyLoad.forecast()
        let budget = Double(store.state.settings.reviewBudgetMinutes)
        let bars = (0..<StudyLoad.horizon).map { DayBar(day: $0, minutes: StudyLoad.pendingMinutes(fc, day: $0), count: fc.counts[$0]) }
        let errors = StudyLoad.errorBreakdown(days: 30)
        let errTotal = errors.reduce(0) { $0 + $1.count }
        VStack(alignment: .leading, spacing: 16) {
            CardBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.tr("load.62586a14", "复习负荷 · 未来 14 天（分钟）")).font(.headline)
                    Text(L10n.tr("load.310e5fde", "每天的复习量取决于每天新学多少，不取决于总共学了多少。新学数量会自动控制在预算线以下。"))
                        .font(.callout).foregroundStyle(.secondary)
                    Chart {
                        ForEach(bars) { b in
                            BarMark(x: .value(L10n.tr("load.c3304d1e", "天"), b.day), y: .value(L10n.tr("load.28bf227b", "分钟"), b.minutes))
                                .foregroundStyle(b.minutes > budget * 1.01 ? Color.orange : Theme.accent)
                                .annotation(position: .top) { if b.count > 0 { Text("\(b.count)").font(.caption2).foregroundStyle(.secondary) } }
                        }
                        RuleMark(y: .value(L10n.tr("load.0dcf0e01", "预算"), budget))
                            .foregroundStyle(.red.opacity(0.5)).lineStyle(StrokeStyle(dash: [4]))
                    }
                    .chartXAxis {
                        let ticks = compact ? Array(stride(from: 0, to: StudyLoad.horizon, by: 2)) : Array(0..<StudyLoad.horizon)
                        AxisMarks(values: ticks) { v in
                            AxisValueLabel {
                                if let d = v.as(Int.self) {
                                    Text(d == 0 ? (compact ? L10n.tr("lesson.d59e5fb2", "今天") : L10n.tr("load.aac8d0e0", "今天剩")) : "+\(d)")
                                        .font(.caption2)
                                }
                            }
                        }
                    }
                    .chartYScale(domain: 0...max(budget * 1.15, (bars.map(\.minutes).max() ?? 0) * 1.1))
                    .frame(height: 180)
                    let steady = StudyLoad.steadyNewPerDay()
                    Text(L10n.tr("load.be6bde8b", "按预算 {0} 分钟、目标记忆率 {1}%，长期每天约可学 {2} 个新知识点。柱子上的数字是当天到期数。", Int(budget), Int((store.state.settings.targetRetention * 100).rounded()), Int(steady.rounded())))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            AdaptiveStack(spacing: 16, alignment: .top) {
                CardBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.tr("load.cd6feed3", "错因分布 · 近 30 天")).font(.headline)
                        if errors.isEmpty {
                            Text(L10n.tr("load.17f907c7", "还没有错题记录。")).font(.callout).foregroundStyle(.secondary)
                        } else {
                            let maxErr = errors.map(\.count).max() ?? 1
                            Chart(errors, id: \.tag) { e in
                                BarMark(x: .value(L10n.tr("load.d4a97e75", "次数"), e.count), y: .value(L10n.tr("load.dd20c377", "错因"), e.tag))
                                    .foregroundStyle(Theme.accent)
                                    .annotation(position: .trailing) {
                                        Text("\(Int((Double(e.count) / Double(max(errTotal, 1)) * 100).rounded()))%").font(.caption2)
                                    }
                            }
                            .chartYAxis { AxisMarks(position: .leading) { _ in AxisValueLabel() } }
                            .chartXScale(domain: 0...max(1, Int(ceil(Double(maxErr) * 1.25))))
                            .frame(height: CGFloat(max(96, errors.count * 30)))
                            if let top = errors.first {
                                Text(L10n.tr("load.d7bb375c", "最多的是「{0}」，占 {1}%。", top.tag, Int((Double(top.count) / Double(max(errTotal, 1)) * 100).rounded())))
                                    .font(.callout).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                CardBox {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.tr("load.cdaf55dd", "难点（错 4 次以上）")).font(.headline)
                        Text(L10n.tr("load.fe172099", "复习时会先重新学一遍；语法会配一张易混对比卡和一道辨析题。")).font(.caption).foregroundStyle(.secondary)
                        if leeches.isEmpty {
                            Text(L10n.tr("load.671b8e91", "暂时没有。")).font(.callout).foregroundStyle(.secondary)
                        } else {
                            ForEach(leeches) { l in
                                HStack {
                                    Text(l.label).font(.callout).lineLimit(1)
                                    Spacer()
                                    Text(L10n.tr("home.f31efade", "错 {0} 次", l.lapses)).font(.caption.monospacedDigit()).foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                }
                .adaptiveMaxWidth(360, alignment: .leading)
            }
        }
    }
}

/// 设置：复习预算与目标记忆率
struct SRSSettingsSection: View {
    @EnvironmentObject var store: UserStore

    var body: some View {
        Section(L10n.tr("load.06b60e5d", "间隔重复")) {
            Stepper(value: Binding(get: { store.state.settings.reviewBudgetMinutes },
                                   set: { v in store.update { $0.settings.reviewBudgetMinutes = v }; LessonPlan.shared.invalidate() }),
                    in: 10...120, step: 5) {
                Text(L10n.tr("load.bbb42419", "每日复习预算：{0} 分钟", store.state.settings.reviewBudgetMinutes))
            }
            Text(L10n.tr("load.66981ac5", "复习和新学一起控制在这个时间内。按你最少能学的那天来定：哪天只有这么多时间，也能把复习做完，不欠账。"))
                .font(.caption).foregroundStyle(.secondary)
            Picker(L10n.tr("load.6712b946", "目标记忆率"), selection: Binding(get: { (store.state.settings.targetRetention * 100).rounded() / 100 },
                                                 set: { v in store.update { $0.settings.targetRetention = v }; LessonPlan.shared.invalidate() })) {
                Text(L10n.tr("load.679afaf2", "80%（复习最少）")).tag(0.80)
                Text(L10n.tr("load.c60e0f73", "85%（推荐）")).tag(0.85)
                Text(L10n.tr("load.5e578b0b", "90%（更稳，复习多约 40%）")).tag(0.90)
            }
            Text(L10n.tr("load.81d6d25f", "到期复习时希望还记得的概率。以实际使用为目标、平时还在大量阅读的话，85% 就够了。"))
                .font(.caption).foregroundStyle(.secondary)
            let steady = StudyLoad.steadyNewPerDay()
            Text(L10n.tr("load.895a2fae", "按当前设置：长期每天约学 {0} 个新知识点，约 {1} 天学完全部生活场景。学习时间超出预算的部分会安排阅读、听力和翻译。", Int(steady.rounded()), Planner.estimateDays()))
                .font(.callout)
        }
    }
}
