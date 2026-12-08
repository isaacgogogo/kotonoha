import SwiftUI

// MARK: - 关卡结算：星级 → 连胜 → 每日任务 → 联赛名次 → 成就，依次弹出

struct LessonResultView: View {
    let kind: LessonKind
    let title: String
    let stars: Int
    let correct: Int, answered: Int, xp: Int, bestCombo: Int
    let sealed: [String]
    let seconds: Int
    let next: Lesson?
    let dayDone: Bool
    let streakExtended: Bool
    let milestone: Bool
    let rankBefore: Int, rankAfter: Int
    let events: MotivationEvents
    var host: Townie = Cast.kotone
    var affinityUp: Int? = nil
    var loot: [String] = []
    let close: () -> Void
    let startNext: (Lesson) -> Void

    @EnvironmentObject var store: UserStore
    @State private var shownStars = 0
    @State private var shownXP = 0
    @State private var bounce = false
    @State private var stage = 0          // 依次显示各块
    @State private var hostLine: Line?
    @State private var shownAcc = 0
    @State private var stamp = false

    /// 评级：全对 S，三星 A，两星 B，其余 C
    var rank: (String, Color) {
        if answered > 0 && correct == answered && stars == 3 { return ("S", Color(red: 0.85, green: 0.2, blue: 0.25)) }
        switch stars {
        case 3: return ("A", Color(red: 0.9, green: 0.45, blue: 0.1))
        case 2: return ("B", Color(red: 0.2, green: 0.5, blue: 0.8))
        default: return ("C", .gray)
        }
    }

    var headline: String {
        if dayDone { return "今日の委託、全部クリア！" }
        switch stars {
        case 3: return "完璧！"
        case 2: return "クリア！"
        default: return "クリア！次は星3つを狙おう"
        }
    }

    var body: some View {
        VStack(spacing: 20) {
            // 主持角色上台评价
            HStack(spacing: 14) {
                TownieAvatar(t: host, expr: stars == 3 || dayDone ? .excited : stars == 2 ? .happy : .smug, size: 110)
                    .offset(y: bounce ? -10 : 0)
                    .animation(.easeInOut(duration: 0.35).repeatCount(5, autoreverses: true), value: bounce)
                if let l = hostLine {
                    TownieSays(t: host, line: l, size: 64, showAvatar: false)
                        .frame(maxWidth: 360, alignment: .leading)
                }
            }
            Text(kind.emoji + " " + title).font(.headline).foregroundStyle(.secondary)
            ZStack {
                HStack(spacing: 14) {
                    ForEach(0..<3, id: \.self) { i in
                        let got = i < shownStars
                        ZStack {
                            // 空槽
                            Image(systemName: "star.fill")
                                .font(.system(size: i == 1 ? 64 : 50))
                                .foregroundStyle(GameColors.track)
                            // 落下的金星：从上方旋转砸下，落地时弹一下
                            Image(systemName: "star.fill")
                                .font(.system(size: i == 1 ? 64 : 50))
                                .foregroundStyle(LinearGradient(colors: [Color(red: 1, green: 0.88, blue: 0.45), Theme.gold, Color(red: 0.85, green: 0.5, blue: 0.1)], startPoint: .top, endPoint: .bottom))
                                .overlay(Image(systemName: "star").font(.system(size: i == 1 ? 64 : 50, weight: .bold)).foregroundStyle(Color(red: 0.6, green: 0.35, blue: 0.05)))
                                .shadow(color: Theme.gold.opacity(0.8), radius: got ? 10 : 0)
                                .scaleEffect(got ? 1 : 2.4)
                                .rotationEffect(.degrees(got ? 0 : -160))
                                .offset(y: got ? 0 : -140)
                                .opacity(got ? 1 : 0)
                        }
                        .offset(y: i == 1 ? -12 : 0)
                    }
                }
                // 评级印章：星星落完后砸下来
                SealStamp(text: rank.0, color: rank.1, size: 40)
                    .background(Circle().fill(GameColors.panel.opacity(0.85)).padding(-6))
                    .rotationEffect(.degrees(stamp ? -12 : -40))
                    .scaleEffect(stamp ? 1 : 3)
                    .opacity(stamp ? 1 : 0)
                    .offset(x: 190, y: -6)
            }
            Text(headline).font(.custom(Theme.jpFont, size: 30).weight(.heavy))
                .shadow(color: Theme.gold.opacity(0.5), radius: 0, y: 2)

            HStack(spacing: 12) {
                stat("正确率", answered == 0 ? "—" : "\(shownAcc)%", .green)
                stat("用时", seconds < 60 ? "\(seconds) 秒" : "\(seconds / 60) 分 \(seconds % 60) 秒", .blue)
                stat("最大连击", "\(bestCombo)", .orange)
                stat(store.boostActive ? "经验 ⚡️2倍" : "经验", "+\(shownXP)", Theme.gold)
            }
            if !sealed.isEmpty {
                Text("🧿 封印了妖怪：" + sealed.joined(separator: "、")).font(.headline)
            }
            if !loot.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("🎁 本关战利品").font(.headline.weight(.heavy))
                    ForEach(Array(loot.enumerated()), id: \.offset) { _, l in
                        Text(l).font(.callout.weight(.semibold))
                    }
                }
                .padding(14)
                .frame(maxWidth: 460, alignment: .leading)
                .background(GamePanelBackground(radius: 16, fill: GameColors.tile))
            }

            // 所有卡片一开始就参与布局（先透明占位），窗口高度一次到位；之后只做淡入动画，不再撑高窗口
            if streakExtended { streakCard.reveal(stage >= 1, pop: true) }
            affinityCard.reveal(stage >= 1)
            questCard.reveal(stage >= 2)
            leagueCard.reveal(stage >= 3)
            if !events.achievements.isEmpty { achievementCard.reveal(stage >= 4, pop: true) }

            HStack(spacing: 12) {
                if let n = next {
                    Button { close() } label: { Text("休息一下").frame(width: 110) }
                        .controlSize(.large)
                    Button { startNext(n) } label: {
                        HStack(spacing: 6) {
                            TownieAvatar(t: Cast.host(for: n.kind), expr: .happy, size: 26)
                            Text("下一关：\(n.kind.emoji) \(n.title)  ⏎")
                        }.frame(minWidth: 220)
                    }
                    .buttonStyle(ChunkyButtonStyle(color: n.kind.color))
                    .keyboardShortcut(.defaultAction)
                } else {
                    Button { close() } label: { Text("回到小镇 ⏎").frame(width: 160) }
                        .buttonStyle(ChunkyButtonStyle(color: Theme.accent))
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.top, 4)
            if next != nil {
                Text("趁热打铁！按 ⏎ 直接进入下一关").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
        .overlay(alignment: .top) {
            if stars >= 2 || dayDone || milestone || !events.achievements.isEmpty {
                ConfettiView().frame(height: 700).offset(y: -40)
            }
        }
        .onAppear(perform: animateIn)
    }

    func animateIn() {
        bounce = true
        if hostLine == nil {
            hostLine = (stars == 3 || dayDone ? host.perfect : host.okay).randomElement()
            if let l = hostLine { let h = host; DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { TownieVoice.shared.say(h, l) } }
        }
        let acc = correct * 100 / max(1, answered)
        for i in 1...20 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2 + Double(i) * 0.04) {
                withAnimation(.easeOut(duration: 0.04)) { shownXP = xp * i / 20; shownAcc = acc * i / 20 }
            }
        }
        for i in 0..<stars {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 + Double(i) * 0.35) {
                SFX.play(.coin)
                withAnimation(.spring(response: 0.42, dampingFraction: 0.52)) { shownStars = i + 1 }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45 + Double(stars) * 0.35) {
            SFX.play(.seal)
            withAnimation(.spring(response: 0.28, dampingFraction: 0.5)) { stamp = true }
        }
        for st in 1...4 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9 + Double(st) * 0.45) {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { stage = st }
                if st == 1 && streakExtended { SFX.play(milestone ? .victory : .combo) }
                if st == 2 && !events.questsDone.isEmpty { SFX.play(.seal) }
                if st == 4 && !events.achievements.isEmpty { SFX.play(.levelup) }
            }
        }
    }

    // MARK: 连胜

    /// 羁绊：这一关的经验也加到主持角色的羁绊上
    var affinityCard: some View {
        let total = store.state.affinity[host.id] ?? 0
        let lv = Cast.affinityLevel(total)
        return CardBox(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    TownieAvatar(t: host, expr: affinityUp != nil ? .excited : .happy, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("💗 和\(host.name)的羁绊 +\(xp)").font(.headline)
                        Text(affinityUp != nil ? "羁绊升到 Lv\(lv)！解锁了新的身世故事，去「小镇伙伴」看看吧" : "羁绊 Lv\(lv)" + (lv < Cast.affinityLevels.count ? " · 升到 Lv\(lv + 1) 能解锁\(host.name)的下一段故事" : " · 已满级"))
                            .font(.caption).foregroundStyle(affinityUp != nil ? .pink : .secondary)
                    }
                    Spacer()
                    Text("Lv\(lv)").font(.title2.bold()).foregroundStyle(.pink)
                }
                if let p = Cast.affinityProgress(total) {
                    FatProgressBar(value: Double(p.cur) / Double(p.need)).frame(height: 10)
                }
                if affinityUp != nil, lv >= 2, lv - 2 < host.stories.count {
                    let st = host.stories[lv - 2]
                    VStack(alignment: .leading, spacing: 2) {
                        Text("「\(st.ja)」").font(.custom(Theme.jpFont, size: 15))
                        Text(st.zh).font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.pink.opacity(0.1)))
                }
            }
        }
        .frame(maxWidth: 560)
    }

    var streakCard: some View {
        let n = store.state.streak
        return HStack(spacing: 16) {
            Text("🔥").font(.system(size: 54))
                .scaleEffect(stage >= 1 ? 1 : 0.3)
            VStack(alignment: .leading, spacing: 4) {
                Text(milestone ? "\(n) 天连胜里程碑！" : "连胜 \(n) 天！").font(.title2.bold()).foregroundStyle(.orange)
                Text(milestone ? "奖励一个御守り（断签保护）🧿" : StreakInfo.message(n)).font(.callout).foregroundStyle(.secondary)
                WeekDots().padding(.top, 2)
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: 560)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.orange.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.orange.opacity(0.4), lineWidth: 2))
    }

    // MARK: 每日任务

    var questCard: some View {
        let st = Quests.statuses()
        let newly = Set(events.questsDone.map(\.id))
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("📜 每日任务").font(.headline)
                Spacer()
                Text("\(st.filter(\.done).count)/\(st.count)").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            }
            ForEach(st) { q in
                QuestRow(q: q, highlight: newly.contains(q.id))
            }
            if events.allQuestsBonus {
                Text("🎉 今日任务全部完成！双倍经验 \(Quests.boostMinutes) 分钟开始 ⚡️")
                    .font(.callout.bold()).foregroundStyle(.purple)
            }
            if let m = events.monthBadge {
                Text("🏅 获得 \(m) 月度挑战徽章！").font(.callout.bold()).foregroundStyle(Theme.gold)
            }
        }
        .padding(16)
        .frame(maxWidth: 560)
        .background(RoundedRectangle(cornerRadius: 16).fill(GameColors.tile))
    }

    // MARK: 联赛

    var leagueCard: some View {
        let t = League.tier(store.state.league.tier)
        let s = League.standings()
        let up = rankBefore - rankAfter
        return HStack(spacing: 14) {
            Text(t.emoji).font(.system(size: 40))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("\(t.name)联赛").font(.headline)
                    Text("第 \(rankAfter) 名").font(.headline.monospacedDigit()).foregroundStyle(t.color)
                    if up > 0 {
                        Text("▲\(up)").font(.callout.bold()).foregroundStyle(.green)
                    }
                }
                Text(up > 0 ? "超过了 \(up) 个人！" + League.gapText(s) : League.gapText(s))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: 560)
        .background(RoundedRectangle(cornerRadius: 16).fill(t.color.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(t.color.opacity(0.4), lineWidth: 2))
    }

    // MARK: 成就

    var achievementCard: some View {
        VStack(spacing: 10) {
            Text("🏅 解锁成就").font(.headline)
            HStack(spacing: 14) {
                ForEach(events.achievements) { a in
                    VStack(spacing: 4) {
                        BadgeIcon(emoji: a.def.emoji, level: a.level, size: 64)
                        Text("\(a.def.name) \(Achievements.roman(a.level))").font(.caption.bold())
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: 560)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.gold.opacity(0.12)))
    }

    func stat(_ t: String, _ v: String, _ c: Color) -> some View {
        VStack(spacing: 0) {
            Text(t).font(.caption.weight(.heavy)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 4)
                .background(c)
            Text(v).font(.system(size: 22, weight: .black, design: .rounded).monospacedDigit()).foregroundStyle(c)
                .contentTransition(.numericText())
                .padding(.vertical, 10)
        }
        .frame(maxWidth: .infinity)
        .background(GameColors.tile)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(c, lineWidth: 2.5))
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(c.opacity(0.5)).offset(y: 4))
        .padding(.bottom, 4)
    }
}

// MARK: - 共用小组件

extension View {
    /// 占住位置的出场动画：未显示时透明且略微下移/缩小，但仍占据布局空间
    func reveal(_ shown: Bool, pop: Bool = false) -> some View {
        self.opacity(shown ? 1 : 0)
            .scaleEffect(shown || !pop ? 1 : 0.6)
            .offset(y: shown || pop ? 0 : 30)
            .accessibilityHidden(!shown)
            .allowsHitTesting(shown)
    }
}

struct QuestRow: View {
    let q: QuestStatus
    var highlight = false
    var body: some View {
        HStack(spacing: 10) {
            Text(q.emoji).font(.title3).frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(q.title).font(.callout)
                    Spacer()
                    if q.done {
                        Text(highlight ? "达成！+\(q.rewardXP) XP" : "✓ 已完成").font(.caption.bold())
                            .foregroundStyle(highlight ? Theme.gold : .green)
                    } else {
                        Text("\(min(q.progress, q.spec.target))/\(q.spec.target)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                FatProgressBar(value: Double(min(q.progress, q.spec.target)) / Double(max(1, q.spec.target)))
                    .frame(height: 12)
            }
        }
        .padding(highlight ? 6 : 0)
        .background(RoundedRectangle(cornerRadius: 10).fill(highlight ? Theme.gold.opacity(0.15) : .clear))
    }
}

/// 本周七天的打卡圆点
struct WeekDots: View {
    @EnvironmentObject var store: UserStore
    var body: some View {
        let mon = League.monday(of: Date())
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let d = mon.addingTimeInterval(Double(i) * 86400 + 3600)
                let k = UserStore.dayKey(d)
                let studied = (store.state.days[k]?.xp ?? 0) > 0 || (store.state.days[k]?.seconds ?? 0) > 60
                let isToday = k == UserStore.todayKey
                VStack(spacing: 2) {
                    Text(["一", "二", "三", "四", "五", "六", "日"][i]).font(.caption2).foregroundStyle(.secondary)
                    ZStack {
                        Circle().fill(studied ? Color.orange : Color.secondary.opacity(0.15)).frame(width: 22, height: 22)
                        if studied { Image(systemName: "checkmark").font(.caption2.bold()).foregroundStyle(.white) }
                    }
                    .overlay(Circle().strokeBorder(isToday ? Color.orange : .clear, lineWidth: 2).frame(width: 26, height: 26))
                }
            }
        }
    }
}

/// 成就徽章图标（六边形 + 等级）
struct BadgeIcon: View {
    let emoji: String
    let level: Int
    var size: CGFloat = 56
    var locked = false
    var body: some View {
        ZStack(alignment: .bottom) {
            if locked {
                // 未获得：深色剪影
                Hexagon().fill(GameColors.track).frame(width: size, height: size)
                    .overlay(Hexagon().stroke(GameColors.rim, style: StrokeStyle(lineWidth: 2.5, dash: [5, 4])))
                Text(emoji).font(.system(size: size * 0.42))
                    .colorMultiply(.black).opacity(0.28)
                    .frame(width: size, height: size)
            } else {
                // 金属徽章：厚边 + 斜向渐变 + 内圈高光 + 定时扫过的反光
                Hexagon().fill(color.opacity(0.6)).overlay(Hexagon().fill(.black.opacity(0.35)))
                    .frame(width: size, height: size).offset(y: 3)
                Hexagon()
                    .fill(LinearGradient(colors: [.white.opacity(0.9), color, color.opacity(0.75), .white.opacity(0.5), color],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: size, height: size)
                Hexagon().inset(by: size * 0.1)
                    .fill(LinearGradient(colors: [color.opacity(0.95), color.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    .overlay(Hexagon().inset(by: size * 0.1).stroke(.white.opacity(0.55), lineWidth: 1.5))
                    .frame(width: size, height: size)
                Shine().mask(Hexagon()).frame(width: size, height: size)
                Text(emoji).font(.system(size: size * 0.4))
                    .shadow(color: .black.opacity(0.3), radius: 0, y: 1.5)
                    .frame(width: size, height: size)
            }
            if level > 0 {
                Text(Achievements.roman(level)).font(.system(size: size * 0.2, weight: .heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                    .offset(y: 6)
            }
        }
    }
    var color: Color {
        switch level {
        case 0, 1: return Color(red: 0.75, green: 0.5, blue: 0.3)
        case 2: return Color(red: 0.65, green: 0.68, blue: 0.74)
        case 3: return Theme.gold
        case 4: return .blue
        case 5: return .purple
        default: return .pink
        }
    }
}

/// 定时从左上扫到右下的一道反光
struct Shine: View {
    var period: Double = 3.5
    @State private var go = false
    var body: some View {
        GeometryReader { g in
            LinearGradient(colors: [.clear, .white.opacity(0.65), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: g.size.width * 0.35)
                .rotationEffect(.degrees(25))
                .offset(x: go ? g.size.width * 1.2 : -g.size.width * 0.6)
                .animation(.easeInOut(duration: 0.9).delay(period).repeatForever(autoreverses: false), value: go)
        }
        .allowsHitTesting(false)
        .onAppear { go = true }
    }
}

struct Hexagon: InsettableShape {
    var insetAmount: CGFloat = 0
    func inset(by amount: CGFloat) -> Hexagon { var h = self; h.insetAmount += amount; return h }
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), rad = max(0, min(r.width, r.height) / 2 - insetAmount)
        for i in 0..<6 {
            let a = Double(i) * .pi / 3 - .pi / 2
            let pt = CGPoint(x: c.x + rad * cos(a), y: c.y + rad * sin(a))
            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }
}
