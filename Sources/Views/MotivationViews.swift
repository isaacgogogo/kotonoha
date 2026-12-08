import SwiftUI

// MARK: - 联赛页

struct LeagueView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router

    var body: some View {
        let lg = store.state.league
        let t = League.tier(lg.tier)
        let list = League.standings()
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 段位条
                    HStack(spacing: 8) {
                        ForEach(League.tiers.indices, id: \.self) { i in
                            let tt = League.tiers[i]
                            VStack(spacing: 3) {
                                Text(i <= lg.maxTier || i == lg.tier ? tt.emoji : "🔒").font(.system(size: i == lg.tier ? 40 : 24))
                                    .grayscale(i > lg.tier ? 0.9 : 0)
                                    .opacity(i > lg.tier ? 0.5 : 1)
                                if i == lg.tier { Circle().fill(tt.color).frame(width: 6, height: 6) }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 6)
                    VStack(spacing: 4) {
                        Text("\(t.name)联赛 · \(t.ja)リーグ").font(.title.bold())
                        Text(lg.tier < League.tiers.count - 1 ? "前 \(League.promote) 名升入\(League.tier(lg.tier + 1).name)联赛" : "最高段位！争夺周冠军吧 👑")
                            .foregroundStyle(.secondary)
                        Text("⏳ " + League.timeLeftText).font(.callout.bold()).foregroundStyle(.orange)
                    }
                    .frame(maxWidth: .infinity)

                    CardBox(padding: 8) {
                        VStack(spacing: 0) {
                            ForEach(Array(list.enumerated()), id: \.element.id) { i, e in
                                let rank = i + 1
                                if rank == League.promote + 1 && lg.tier < League.tiers.count - 1 {
                                    zoneLine("▲ 升段区", .green)
                                }
                                if rank == League.size - League.demote + 1 && lg.tier > 0 {
                                    zoneLine("▼ 降段区", .red)
                                }
                                row(rank: rank, e: e, tier: lg.tier)
                            }
                        }
                    }
                    if !lg.history.isEmpty {
                        Text("往期战绩").font(.headline).padding(.top, 6)
                        ForEach(lg.history.suffix(8).reversed()) { r in
                            HStack {
                                Text(League.tier(r.tier).emoji)
                                Text("\(r.week) 那周 · \(League.tier(r.tier).name)联赛 第 \(r.rank) 名 · \(r.xp) XP")
                                Spacer()
                                Text(r.newTier > r.tier ? "升段 ▲" : r.newTier < r.tier ? "降段 ▼" : "保级")
                                    .foregroundStyle(r.newTier > r.tier ? .green : r.newTier < r.tier ? .red : .secondary)
                            }
                            .font(.callout)
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear { League.settleIfNeeded() }
    }

    func zoneLine(_ text: String, _ c: Color) -> some View {
        HStack {
            Rectangle().fill(c.opacity(0.5)).frame(height: 1)
            Text(text).font(.caption.bold()).foregroundStyle(c)
            Rectangle().fill(c.opacity(0.5)).frame(height: 1)
        }
        .padding(.vertical, 6)
    }

    func row(rank: Int, e: LeagueEntry, tier: Int) -> some View {
        let z = League.zone(rank: rank, tier: tier)
        return HStack(spacing: 12) {
            Group {
                if rank <= 3 { Text(["🥇", "🥈", "🥉"][rank - 1]).font(.title3) }
                else { Text("\(rank)").font(.headline.monospacedDigit()).foregroundStyle(z == 1 ? .green : z == -1 ? .red : .secondary) }
            }
            .frame(width: 34)
            Group {
                if let t = Cast.byName(e.name) { TownieAvatar(t: t, expr: e.isMe ? .neutral : (rank <= 3 ? .smug : .happy), size: 34) }
                else { Text(e.avatar).font(.title2) }
            }.frame(width: 36)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.secondary.opacity(0.12)))
            Text(e.name).font(e.isMe ? .headline : .body)
            Spacer()
            Text("\(e.xp) XP").font(.callout.monospacedDigit().bold()).foregroundStyle(e.isMe ? Theme.accent : .primary)
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10).fill(e.isMe ? Theme.accent.opacity(0.14) : .clear))
    }
}

/// 新一周开始时弹出的上周结算
struct LeagueSettlementView: View {
    let r: LeagueResult
    let close: () -> Void
    var body: some View {
        let up = r.newTier > r.tier, down = r.newTier < r.tier
        let nt = League.tier(r.newTier)
        VStack(spacing: 16) {
            Text(up ? "🎉" : down ? "😿" : "💪").font(.system(size: 60))
            Text(up ? "升段成功！" : down ? "降段了…" : "成功保级！").font(.largeTitle.weight(.heavy))
            Text("上周在\(League.tier(r.tier).name)联赛获得第 \(r.rank) 名（\(r.xp) XP）")
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Text(League.tier(r.tier).emoji).font(.system(size: 40)).opacity(up || down ? 0.5 : 1)
                if up || down { Image(systemName: "arrow.right").font(.title) ; Text(nt.emoji).font(.system(size: 56)) }
            }
            Text(up ? "本周进入\(nt.name)联赛，对手更强了！" : down ? "本周在\(nt.name)联赛，多拿点 XP 就能杀回去" : "本周继续在\(nt.name)联赛，冲进前 \(League.promote) 名就能升段")
                .font(.callout)
            Button { close() } label: { Text("出发 ⏎").frame(minWidth: 140) }
                .buttonStyle(ChunkyButtonStyle(color: nt.color))
                .keyboardShortcut(.defaultAction)
        }
        .padding(30)
        .frame(width: 460)
        .overlay { if up || r.rank == 1 { ConfettiView() } }
    }
}

// MARK: - 成就页

struct AchievementsView: View {
    @EnvironmentObject var store: UserStore
    var body: some View {
        let s = store.state
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("🏅 成就").font(.largeTitle.weight(.heavy))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                    ForEach(Achievements.defs) { d in
                        let lv = Achievements.level(d, s)
                        let v = d.value(s)
                        let nextT = d.thresholds.first { $0 > v }
                        CardBox {
                            HStack(spacing: 14) {
                                BadgeIcon(emoji: d.emoji, level: lv, size: 70, locked: lv == 0)
                                    .shadow(color: nextT == nil ? Theme.gold.opacity(0.8) : .clear, radius: 10)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(d.name).font(.headline)
                                    if let n = nextT {
                                        Text("\(v) / \(n) \(d.unit)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                        FatProgressBar(value: Double(v) / Double(n)).frame(height: 10)
                                    } else {
                                        Text("已满级！\(v) \(d.unit)").font(.caption.bold()).foregroundStyle(Theme.gold)
                                    }
                                    Text("等级 \(lv)/\(d.thresholds.count)").font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }
                RibbonTitle(text: "🗓 月度挑战徽章", color: Theme.gold).padding(.top, 8)
                Text("每月完成 \(Quests.monthTarget) 个每日任务即可获得当月徽章。本月进度 \(Quests.monthCount)/\(Quests.monthTarget)。")
                    .foregroundStyle(.secondary)
                HStack(spacing: 14) {
                    ForEach(lastMonths(6), id: \.self) { m in
                        let got = s.monthBadges.contains(m)
                        VStack(spacing: 4) {
                            BadgeIcon(emoji: monthEmoji(m), level: 0, size: 60, locked: !got)
                            Text(m).font(.caption).foregroundStyle(got ? .primary : .secondary)
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    func lastMonths(_ n: Int) -> [String] {
        let cal = Calendar.current
        return (0..<n).reversed().compactMap { i in
            cal.date(byAdding: .month, value: -i, to: Date()).map { String(UserStore.dayKey($0).prefix(7)) }
        }
    }
    func monthEmoji(_ m: String) -> String {
        let month = Int(m.suffix(2)) ?? 1
        return ["🎍", "👹", "🌸", "🌷", "🎏", "☔️", "🎋", "🎆", "🎑", "🍁", "🍂", "🎄"][(month - 1) % 12]
    }
}

// MARK: - 首页卡片

struct StreakHomeCard: View {
    @EnvironmentObject var store: UserStore
    var body: some View {
        let n = store.state.streak
        let studiedToday = store.state.lastStudyDay == UserStore.todayKey
        CardBox(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    Text("🔥").font(.system(size: 44)).grayscale(studiedToday ? 0 : 0.8).opacity(studiedToday ? 1 : 0.6)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(n)").font(.system(size: 34, weight: .heavy).monospacedDigit()).foregroundStyle(studiedToday ? .orange : .secondary)
                        Text("天连胜").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("🧿 × \(store.state.omamori)").font(.callout.bold())
                        Text("断签保护").font(.caption2).foregroundStyle(.secondary)
                    }
                    .help("御守り：漏学一天时自动消耗，保住连胜。连胜里程碑（3/7/14/30…天）会奖励")
                }
                WeekDots()
                Text(studiedToday ? "今天的连胜已保住 ✓" : "⚠️ 今天还没学！完成 1 关保住连胜")
                    .font(.caption.bold()).foregroundStyle(studiedToday ? .green : .orange)
            }
        }
    }
}

struct QuestHomeCard: View {
    @EnvironmentObject var store: UserStore
    var body: some View {
        let st = Quests.statuses()
        CardBox(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("📜 每日任务").font(.headline)
                    Spacer()
                    if store.boostActive, let until = store.state.boostUntil {
                        Text("⚡️2倍 至 \(until.formatted(date: .omitted, time: .shortened))").font(.caption.bold())
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Capsule().fill(Color.purple.opacity(0.2)))
                    } else {
                        Text("全完成 → ⚡️双倍经验 \(Quests.boostMinutes) 分").font(.caption).foregroundStyle(.secondary)
                    }
                }
                ForEach(st) { QuestRow(q: $0) }
                Divider()
                HStack(spacing: 8) {
                    Text("🗓 \(Int(Quests.monthKey.suffix(2)) ?? 0) 月挑战").font(.caption.bold())
                    FatProgressBar(value: Double(Quests.monthCount) / Double(Quests.monthTarget)).frame(height: 10)
                    Text("\(Quests.monthCount)/\(Quests.monthTarget)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct LeagueHomeCard: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    var body: some View {
        let t = League.tier(store.state.league.tier)
        let s = League.standings()
        let r = League.myRank(s)
        let z = League.zone(rank: r, tier: store.state.league.tier)
        Button { router.nav = .league } label: {
            CardBox(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("\(t.emoji) \(t.name)联赛").font(.headline)
                        Spacer()
                        Text(League.timeLeftText).font(.caption).foregroundStyle(.secondary)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("第").foregroundStyle(.secondary)
                        Text("\(r)").font(.system(size: 34, weight: .heavy).monospacedDigit()).foregroundStyle(t.color)
                        Text("名").foregroundStyle(.secondary)
                        Spacer()
                        Text(z == 1 ? "升段区 ▲" : z == -1 ? "降段区 ▼" : "保级区").font(.caption.bold())
                            .foregroundStyle(z == 1 ? .green : z == -1 ? .red : .secondary)
                    }
                    // 你上下的对手
                    ForEach(neighbors(s, r), id: \.element.id) { i, e in
                        HStack(spacing: 6) {
                            Text("\(i + 1)").font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 18)
                            if let tw = Cast.byName(e.name) { TownieAvatar(t: tw, expr: .happy, size: 22) } else { Text(e.avatar) }
                            Text(e.name).font(e.isMe ? .caption.bold() : .caption).lineLimit(1)
                            Spacer()
                            Text("\(e.xp)").font(.caption.monospacedDigit())
                        }
                        .foregroundStyle(e.isMe ? Theme.accent : .primary)
                    }
                    Text(League.gapText(s)).font(.caption.bold()).foregroundStyle(.orange)
                    // 排在你前面的如果是小镇伙伴，会来挑衅一下
                    if r > 1, let rival = Cast.byName(s[r - 2].name), let l = rival.taunt.first {
                        TownieSays(t: rival, expr: .smug, line: l, size: 36)
                    }
                }
            }
        }
        .buttonStyle(.gamePlain)
    }

    func neighbors(_ s: [LeagueEntry], _ r: Int) -> [(offset: Int, element: LeagueEntry)] {
        let lo = max(0, min(r - 2, s.count - 3))
        return Array(Array(s.enumerated())[lo..<min(s.count, lo + 3)])
    }
}
