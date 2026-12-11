import SwiftUI

// MARK: - 关卡结算：星级 → 正确率 → 连续学习天数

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
    var cameo: CameoEvent? = nil
    let close: () -> Void
    let startNext: (Lesson) -> Void

    @EnvironmentObject var store: UserStore
    @Environment(\.sceneAccent) private var envAccent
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
        if dayDone { return L10n.tr("result.3c443e40", "今日の委託、全部クリア！") }
        switch stars {
        case 3: return L10n.tr("result.c2d3227b", "完璧！")
        case 2: return "クリア！"
        default: return L10n.tr("result.b279ac6d", "クリア！次は星3つを狙おう")
        }
    }

    var body: some View {
        VStack(spacing: 20) {
            // 主持角色上台评价
            // 宽屏头像和气泡并排；窄屏（iPhone）头像在上、气泡在下，避免互相遮挡
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { hostAvatar; hostBubble(.leading).frame(width: 320, alignment: .leading) }
                VStack(spacing: 0) { hostAvatar; hostBubble(.top) }
            }
            Text(kind.emoji + " " + title).font(.headline).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            VStack(spacing: 10) {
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
                // 评级印章：星星落完后盖在星星下方
                SealStamp(text: rank.0, color: rank.1, size: 40)
                    .background(Circle().fill(GameColors.panel.opacity(0.85)).padding(-6))
                    .rotationEffect(.degrees(stamp ? -8 : -40))
                    .scaleEffect(stamp ? 1 : 3)
                    .opacity(stamp ? 1 : 0)
            }
            Text(headline).font(.custom(Theme.jpFont, size: 30).weight(.heavy))
                .foregroundStyle(GameColors.ink)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .shadow(color: Theme.gold.opacity(0.5), radius: 0, y: 2)

            // 自适应网格：每张卡片保留充足宽度不折行，空间不足时自然换行
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 12)], spacing: 12) {
                statCells
            }
            if !sealed.isEmpty {
                Text(L10n.tr("result.eba30146", "✅ 掌握了错题：") + sealed.joined(separator: "、")).font(.headline)
            }
            if !loot.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("result.d916382a", "🎁 本关收获")).font(.headline.weight(.heavy))
                    ForEach(Array(loot.enumerated()), id: \.offset) { _, l in
                        Text(l).font(.callout.weight(.semibold))
                    }
                }
                .padding(14)
                .frame(maxWidth: 460, alignment: .leading)
                .background(GamePanelBackground(radius: 16, fill: GameColors.tile))
            }
            if let cameo {
                CameoCard(event: cameo)
            }

            // 所有卡片一开始就参与布局（先透明占位），窗口高度一次到位；之后只做淡入动画，不再撑高窗口
            if streakExtended { streakCard.reveal(stage >= 1, pop: true) }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { actionButtons(stacked: false) }
                VStack(spacing: 10) { actionButtons(stacked: true) }
            }
            .padding(.top, 4)
            if next != nil {
                Text(L10n.tr("result.d692bd28", "趁热打铁！按 ⏎ 直接进入下一关")).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
        .overlay(alignment: .top) {
            if stars == 3 || dayDone || milestone {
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
            }
        }
    }

    // MARK: 连胜

    var streakCard: some View {
        let n = store.state.streak
        return HStack(spacing: 16) {
            AnimatedFlame(size: 48, hot: true)
                .scaleEffect(stage >= 1 ? 1 : 0.3)
            VStack(alignment: .leading, spacing: 4) {
                Text(milestone ? L10n.tr("result.1595af66", "连续学习 {0} 天里程碑！", n) : L10n.tr("result.f5f16a3c", "连续学习 {0} 天！", n)).font(.title2.bold()).foregroundStyle(.orange)
                Text(StreakInfo.message(n)).font(.callout).foregroundStyle(.secondary)
                WeekDots().padding(.top, 2)
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: 560)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.orange.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.orange.opacity(0.4), lineWidth: 2))
    }

    var hostAvatar: some View {
        TownieAvatar(t: host, expr: stars == 3 || dayDone ? .excited : stars == 2 ? .happy : .smug, size: 110)
            .offset(y: bounce ? -10 : 0)
            .animation(.easeInOut(duration: 0.35).repeatCount(5, autoreverses: true), value: bounce)
    }

    @ViewBuilder func hostBubble(_ tail: Edge) -> some View {
        if let l = hostLine { TownieSays(t: host, line: l, size: 64, showAvatar: false, tail: tail) }
    }

    /// stacked（竖排，手机）时下一关在上、休息一下在下
    @ViewBuilder func actionButtons(stacked: Bool) -> some View {
                if let n = next {
                    if !stacked {
                        Button { close() } label: { Text(L10n.tr("result.e8907986", "休息一下")).frame(width: 110) }
                            .controlSize(.large)
                    }
                    Button { startNext(n) } label: {
                        HStack(spacing: 6) {
                            TownieAvatar(t: Cast.host(for: n.kind), expr: .happy, size: 26, animated: false)
                            Text(L10n.tr("result.bcc1a29f", "下一关：{0} {1}  ⏎", n.kind.emoji, n.title))
                        }.frame(minWidth: 220)
                    }
                    .buttonStyle(ChunkyButtonStyle(color: n.kind.color))
                    .keyboardShortcut(.defaultAction)
                    if stacked {
                        Button { close() } label: { Text(L10n.tr("result.e8907986", "休息一下")).frame(width: 110) }
                            .controlSize(.large)
                    }
                } else {
                    Button { close() } label: { Text(L10n.tr("result.8ff04912", "回到首页 ⏎")).frame(width: 160) }
                        .buttonStyle(ChunkyButtonStyle(color: envAccent ?? Theme.accent))
                        .keyboardShortcut(.defaultAction)
                }
    }

    var accText: String { answered == 0 ? "—" : "\(shownAcc)%" }
    var timeText: String { seconds < 60 ? "\(seconds) 秒" : L10n.tr("result.76dfb6ee", "{0} 分 {1} 秒", seconds / 60, seconds % 60) }

    @ViewBuilder var statCells: some View {
        stat(L10n.tr("practice.8dc15950", "正确率"), accText, .green)
        stat(L10n.tr("result.e4b6477e", "用时"), timeText, .blue)
        stat(L10n.tr("result.1cb43828", "连续正确"), "\(bestCombo)", .orange)
        stat(L10n.tr("result.dd5a3ee9", "经验"), "+\(shownXP)", Theme.gold)
    }

    func stat(_ t: String, _ v: String, _ c: Color) -> some View {
        VStack(spacing: 0) {
            Text(t).font(.caption.weight(.heavy)).foregroundStyle(.white)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity).padding(.vertical, 4)
                .background(c)
            Text(v).font(.system(size: 22, weight: .black, design: .rounded).monospacedDigit()).foregroundStyle(c)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                .contentTransition(.numericText())
                .padding(.horizontal, 10).padding(.vertical, 10)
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
                        Text(highlight ? L10n.tr("result.53e1cb51", "达成！+{0} XP", q.rewardXP) : L10n.tr("result.ae6466f6", "✓ 已完成")).font(.caption.bold())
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
                .animation(.easeInOut(duration: 0.9).delay(0.4), value: go)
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

struct SealStamp: View {
    let text: String
    var color: Color = Color(red: 0.82, green: 0.15, blue: 0.18)
    var size: CGFloat = 18
    var body: some View {
        Text(text)
            .font(.custom(Theme.jpFont, size: size).weight(.heavy))
            .foregroundStyle(color)
            .padding(.horizontal, size * 0.6).padding(.vertical, size * 0.3)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(color, lineWidth: size * 0.15))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(color.opacity(0.6), lineWidth: 1).padding(size * 0.2))
            .opacity(0.88)
            .allowsHitTesting(false)
    }
}

