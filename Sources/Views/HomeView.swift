import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var speech: SpeechService
    @ObservedObject private var plan = LessonPlan.shared
    @Environment(\.isCompact) private var compact

    var body: some View {
        let rep = Readiness.report()
        let week = Planner.currentWeek
        let area = ContentLibrary.shared.area(week: week)
        let today = store.today
        let goal = store.state.settings.dailyMinutes
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heroBanner(week: week, area: area, today: today, rep: rep)

                DailyBulletinCard()

                AdaptiveStack {
                    // 今日任务：闯关路线
                    CardBox(padding: compact ? 16 : 20) { todayQuest(today: today, goal: goal) }
                    // 生活力（原 N2 就绪度）
                    CardBox(padding: compact ? 16 : 20) { LifeSkillCard(rep: rep) }
                        .adaptiveWidth(330)
                }

                ScenePicker()

                // 记忆负荷：今天复习多少、能学几个新的、未来一周的负担
                if store.state.placementDone && !store.state.cards.isEmpty { MemoryLoadCard() }
                if !speech.hasVoiceSource {
                    CardBox {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("⚙️ 开启语音功能").font(.headline)
                            Text("· 听力训练需要可用语音：请在「设置 → 语音」中开启系统日语语音。").font(.callout)
                            Button("打开设置") { router.nav = .settings }
                        }
                    }
                }
            }
            .pagePadding()
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .onAppear { plan.ensure(); StudyLoad.computeFrequencyIfNeeded(); TownLife.syncTickets() }
        .onChange(of: router.session == nil) { _, idle in if idle { plan.ensure() } }
        .onChange(of: store.state.settings.dailyMinutes) { _, _ in plan.invalidate(); plan.ensure() }
        .onChange(of: store.state.settings.startLevel) { _, _ in Planner.resetVocabOrder(); plan.invalidate(); plan.rebuildNow() }
        .onChange(of: store.state.settings.voiceOn) { _, _ in plan.invalidate(); plan.rebuildNow() }
    }

    /// 今日の委託：进度、主持 NPC 的招呼、闯关路线、开始按钮
    func todayQuest(today: DayLog, goal: Int) -> some View {
        let doneN = today.lessonList.count
        let total = doneN + plan.lessons.count
        let dueCount = Planner.dueKeys().count
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                RibbonTitle(text: "📜 今日の委託", color: Theme.accent)
                Spacer()
                if dueCount > 0 {
                    Button { reviewDueLesson() } label: {
                        HUDChip(color: Theme.accent.opacity(0.16)) {
                            Text("待复习").foregroundStyle(Theme.accent)
                            Text("\(dueCount)").foregroundStyle(Theme.accent)
                        }
                    }
                    .buttonStyle(.gamePlain)
                    .help("点击立即复习当前到期的 \(dueCount) 项")
                }
                HUDChip { Text("关卡"); Text("\(min(doneN + 1, max(total, 1)))/\(max(total, 1))") }
                HUDChip { Text("⭐"); Text("\(today.lessonStars)").foregroundStyle(Theme.gold) }
            }
            GameBar(value: Double(doneN) / Double(max(total, 1)), height: 10)
            LessonPathView(done: today.lessonList, upcoming: plan.lessons, ready: plan.ready) { l in
                startLesson(l)
            }
            .padding(.vertical, 6)
            Divider()
            let minutes = VStack(alignment: .leading, spacing: 4) {
                Text("今日已学 \(today.seconds / 60) / \(goal) 分钟").font(.callout.weight(.semibold))
                GameBar(value: Double(min(today.seconds, goal * 60)) / Double(max(1, goal * 60)), height: 8)
            }
            minutes
        }
    }

    @ViewBuilder func startButton(doneN: Int) -> some View {
        let dueCount = Planner.dueKeys().count
        if let n = plan.next {
            Button { startLesson(n) } label: {
                Label(doneN == 0 ? "开始第 1 关：\(n.title)" : "继续第 \(doneN + 1) 关：\(n.title)", systemImage: "play.fill")
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
            .keyboardShortcut(.defaultAction)
        } else if plan.ready && dueCount > 0 {
            Button { reviewDueLesson() } label: {
                Label("还有 \(dueCount) 项到期复习，点此开始复习", systemImage: "arrow.clockwise.circle.fill")
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
            .keyboardShortcut(.defaultAction)
        } else if plan.ready {
            Button { bonusLesson() } label: {
                Label("今天的关卡都过了，再加练一关", systemImage: "plus.circle.fill")
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(store.state.cards.isEmpty)
        }
    }

    func startLesson(_ l: Lesson) {
        router.session = ActiveSession(mode: .lesson(l.kind), title: l.title, steps: l.steps)
    }

    /// 立即复习当前已到期的卡片（与侧边栏「今日」角标一致）
    func reviewDueLesson() {
        router.start(.lesson(.review), "到期复习") {
            let keys = Array(Planner.dueKeys().prefix(20))
            return Planner.reviewSteps(Planner.interleave(keys))
        }
    }

    /// 全部通关后的加练：优先抽到期项，否则随机抽 10 个已学的知识点
    func bonusLesson() {
        router.start(.lesson(.review), "加练关") {
            let due = Array(Planner.dueKeys().prefix(10))
            let keys = due.isEmpty ? Array(store.state.cards.keys.shuffled().prefix(10)) : due
            return keys.compactMap { Planner.question(for: $0) }.map { .question($0) }
        }
    }

    var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 5..<11: return "おはようございます ☀️"
        case 11..<18: return "こんにちは 🌤"
        default: return "こんばんは 🌙"
        }
    }

    func kotoneLine(today: DayLog, rep: ReadinessReport) -> String {
        let studied = store.state.lastStudyDay == UserStore.todayKey
        if !studied && store.state.streak > 0 {
            return "已经连续学了 \(store.state.streak) 天，就差今天了！花 3 分钟过一关，别让它断了 🔥"
        }
        if today.completedSession {
            return "今天的都学完啦，辛苦了！还想练的话，可以再加一关，或者把错题再看一遍。"
        }
        if store.activeYokai.count >= 10 { return "你攒了 \(store.activeYokai.count) 道错题，今天复习时先把它们拿出来，咱们一起解决掉吧！" }
        let h = Planner.sceneHost
        let sched = TownSchedule.status(for: h)
        return sched.line.ja + "（" + sched.line.zh + "）"
    }

    func row(_ e: String, _ t: String, _ v: String) -> some View {
        HStack { Text(e); Text(t).frame(width: 90, alignment: .leading); Text(v).foregroundStyle(.secondary).lineLimit(1); Spacer() }
    }

    var streakView: some View {
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { i in
                let d = Calendar.current.date(byAdding: .day, value: i - 6, to: Date())!
                let k = UserStore.dayKey(d)
                let log = store.state.days[k]
                VStack(spacing: 2) {
                    if log?.completedSession == true {
                        AnimatedFlame(size: 16)
                    } else {
                        Text((log?.seconds ?? 0) > 0 ? "✨" : "・")
                    }
                    Text(d.formatted(.dateTime.weekday(.narrow))).font(.caption2).foregroundStyle(.secondary)
                }.frame(width: 26)
            }
        }
    }

    /// 顶部横幅：玻璃质感 + 场景微着色 + 问候 + RPG 对话 + 红色闯关按钮
    func heroBanner(week: Int, area: TownArea?, today: DayLog, rep: ReadinessReport) -> some View {
        let c = Color(platform: Color.hex(Self.areaPalette(week)[0]))
        let sched = TownSchedule.status(for: Planner.sceneHost)
        let ticketsGot = TownLife.unlockedCount()
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                Text(area?.emoji ?? "🏮").font(.system(size: compact ? 34 : 44))
                    .frame(width: compact ? 56 : 70, height: compact ? 56 : 70)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(c.opacity(0.22)))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(c.opacity(0.45), lineWidth: 1.5))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("SCENE \(week) · \(Planner.sceneHost.name)").font(.system(size: 11, weight: .heavy, design: .rounded)).tracking(1.5).foregroundStyle(c).readableShadow()
                        Text(sched.badge)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(c)
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(c.opacity(0.16)))
                    }
                    Text(area?.nameJa ?? "言の葉町").font(.custom(Theme.jpFont, size: compact ? 24 : 30).weight(.heavy)).foregroundStyle(GameColors.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .readableShadow()
                    Text("\(area?.name ?? "") · \(greeting)").font(.callout.weight(.bold)).foregroundStyle(GameColors.ink.opacity(0.8)).readableShadow()
                }
                Spacer(minLength: 4)
                Button { router.nav = .notebook } label: {
                    HUDChip {
                        Text("🎫")
                        Text(compact ? "\(ticketsGot)/\(TownLife.tickets.count)" : "手账 \(ticketsGot)/\(TownLife.tickets.count)")
                            .foregroundStyle(c)
                    }
                }
                .buttonStyle(.gamePlain)
                .help("查看言の葉手账票根收集")
            }
            RPGDialog(t: Planner.sceneHost, expr: today.completedSession ? .excited : .happy, text: kotoneLine(today: today, rep: rep))
            // 开始按钮放在首屏：红色主按钮，打开 App 不用滚动就能点
            startButton(doneN: today.lessonList.count)
        }
        .padding(compact ? 16 : 20)
        .background {
            GlassShape(shape: RoundedRectangle(cornerRadius: 24, style: .continuous), color: c)
        }
        .padding(.bottom, 4)
    }

    /// 每个场景一套配色：1 家庭 2 邻居 3 学校 4 便利店 5 餐厅 6 役所 7 公司 8 商场 9 医院
    static func areaPalette(_ week: Int) -> [UInt32] {
        let all: [[UInt32]] = [
            [0xFF4D8D, 0xFF6FA3, 0xFFB8D1],   // 1 家庭：玫红
            [0x6DBE2E, 0x82CC45, 0xC4EDA0],   // 2 邻居：青柠
            [0x18B26B, 0x22C77C, 0x7EE0AE],   // 3 学校：薄荷绿
            [0x00B3A4, 0x14C7B8, 0x86E8DF],   // 4 便利店：青绿
            [0xD99A00, 0xE8AE20, 0xF8DD84],   // 5 餐厅：暖金黄
            [0xFF6B3D, 0xFF8257, 0xFFC1A8],   // 6 役所：橘红
            [0x5B5FEF, 0x7275F5, 0xB3B5FF],   // 7 公司：电光紫
            [0xA94DFF, 0xB86BFF, 0xDDB8FF],   // 8 商场：葡萄紫
            [0x2D9CFF, 0x4DAEFF, 0x9FD3FF],   // 9 医院：天蓝
        ]
        return all[(max(1, week) - 1) % all.count]
    }

    func bossCard(week: Int, area: TownArea?) -> some View {
        let avail = Planner.bossAvailable(week: week) || (week > 1 && Planner.bossAvailable(week: week - 1))
        let bw = Planner.bossAvailable(week: week) ? week : week - 1
        let pct = Int(Planner.sceneProgress(week) * 100)
        return EventTile(emoji: "🎓", title: "场景结业考", color: Theme.accent,
                         text: avail ? "「\(ContentLibrary.shared.area(week: bw)?.boss ?? "")」可以挑战了！" : "本场景已学 \(pct)%，学到 40% 开放：\(area?.boss ?? "")",
                         button: "挑战", enabled: avail) {
            router.start(.boss(week: bw), "结业考 · \(ContentLibrary.shared.area(week: bw)?.name ?? "")") { Planner.bossQuestions(week: bw) }
        }
    }

    var mistakeCard: some View {
        EventTile(emoji: "📝", title: "错题本", color: Theme.indigo,
                  text: "待复习 \(store.activeYokai.count) 道 · 已掌握 \(store.state.yokai.values.filter(\.sealed).count) 道",
                  button: "重练错题", enabled: !store.activeYokai.isEmpty) {
            router.start(.practice("yokai"), "错题重练") {
                let qs = store.activeYokai.prefix(20).compactMap { Planner.question(for: $0.key) }
                return qs.map { .question($0) }
            }
        }
    }

    var storyCard: some View {
        let w = Planner.currentWeek
        let unlocked = store.state.unlockedStoryCount(for: w)
        let next = ContentLibrary.shared.story(week: w, ep: unlocked + 1)
        return EventTile(emoji: "📜", title: "物語", color: Theme.sky,
                         text: next.map { "下一话（第 \($0.ep) 话）：「\($0.title)」" } ?? "本场景剧情已全部解锁",
                         button: "重温剧情", enabled: true) { router.nav = .map }
    }
}

/// 首页底部的活动卡：彩色渐变底 + 大号图标，像游戏里的活动入口
struct EventTile: View {
    let emoji: String
    let title: String
    let color: Color
    let text: String
    let button: String
    let enabled: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(emoji).font(.system(size: 44))
                .scaleEffect(hover && enabled ? 1.12 : 1)
                .rotationEffect(.degrees(hover && enabled ? -8 : 0))
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.custom(Theme.jpFont, size: 17).weight(.heavy)).foregroundStyle(.white)
                Text(text).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.85)).lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Button(button, action: action)
                    .buttonStyle(.gameSecondary).controlSize(.small)
                    .disabled(!enabled)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(color).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.black.opacity(0.22))).offset(y: 4)
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(color)
            }
        }
        .padding(.bottom, 4)
        .onHover { h in withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { hover = h } }
    }
}

// MARK: - 小镇地图

struct TownMapView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var replay: StoryEpisode?
    @State private var selected: Int?
    @State private var hovered: Int?
    @Environment(\.isCompact) private var compact
    @Environment(\.colorScheme) private var scheme

    /// 横屏手绘水彩地图（town_map_h，16:9）中 9 栋真实建筑的归一化坐标（week 1...9）
    static let spotsH: [CGPoint] = [
        CGPoint(x: 0.35, y: 0.81), // 1 家庭：左下暖红瓦庭院住宅
        CGPoint(x: 0.15, y: 0.45), // 2 邻居：左岸传统日式邻里街区
        CGPoint(x: 0.66, y: 0.30), // 3 学校：上方带椭圆操场的校园
        CGPoint(x: 0.65, y: 0.54), // 4 便利店：中央街角彩条招牌便利店
        CGPoint(x: 0.50, y: 0.53), // 5 餐厅：樱花河畔商店街定食屋
        CGPoint(x: 0.86, y: 0.51), // 6 役所：右侧浅米色市役所与旗杆广场
        CGPoint(x: 0.44, y: 0.38), // 7 公司：中上四层米色办公楼
        CGPoint(x: 0.58, y: 0.64), // 8 商场：临桥街角商业楼
        CGPoint(x: 0.29, y: 0.26), // 9 医院：左上安静河畔浅顶建筑群
    ]

    /// 竖屏手绘水彩地图（town_map_v，9:16）中 9 栋真实建筑的归一化坐标（week 1...9）
    static let spotsV: [CGPoint] = [
        CGPoint(x: 0.26, y: 0.89), // 1 家庭
        CGPoint(x: 0.16, y: 0.59), // 2 邻居
        CGPoint(x: 0.65, y: 0.31), // 3 学校
        CGPoint(x: 0.41, y: 0.52), // 4 便利店
        CGPoint(x: 0.29, y: 0.50), // 5 餐厅
        CGPoint(x: 0.83, y: 0.57), // 6 役所
        CGPoint(x: 0.75, y: 0.40), // 7 公司
        CGPoint(x: 0.51, y: 0.50), // 8 商场
        CGPoint(x: 0.81, y: 0.77), // 9 医院
    ]

    var body: some View {
        let lib = ContentLibrary.shared
        let cur = Planner.currentWeek
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AdaptiveRow {
                    PageTitle(.map, "言の葉町マップ")
                    Spacer()
                    HUDChip { Text("🎓"); Text("结业 \(store.state.bossCleared.count)/\(lib.areas.count)") }
                }
                mapBoard(lib: lib, cur: cur)
                if let a = lib.areas.first(where: { $0.week == (selected ?? cur) }) {
                    areaInfo(a, cur: cur)
                }
                let selWeek = selected ?? cur
                let sceneEps = lib.stories(week: selWeek)
                let unlocked = store.state.unlockedStoryCount(for: selWeek)
                let areaName = lib.area(week: selWeek)?.name ?? ""
                let selTint = Color(platform: Color.hex(HomeView.areaPalette(selWeek)[0]))
                CardBox(padding: compact ? 14 : 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        RibbonTitle(text: "📜 \(areaName)剧情（\(unlocked)/\(sceneEps.count)）", color: selTint)
                        ForEach(sceneEps.filter { $0.ep <= unlocked }) { ep in
                            Button { replay = ep } label: {
                                HStack {
                                    Text("第 \(ep.ep) 話").font(.caption.weight(.heavy)).foregroundStyle(.white)
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(Capsule().fill(selTint))
                                    Text(ep.title).font(.custom(Theme.jpFont, size: 15).weight(.bold))
                                        .foregroundStyle(GameColors.ink)
                                    Spacer()
                                    Image(systemName: "play.circle.fill").font(.title3).foregroundStyle(selTint)
                                }
                                .padding(.horizontal, 14).padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GameColors.tile))
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(GameColors.rim, lineWidth: 1.5))
                            }.buttonStyle(.gamePlain)
                        }
                        if unlocked == 0 {
                            Text("在「\(areaName)」学习后解锁第 1 话。")
                                .font(.callout)
                                .foregroundStyle(GameColors.ink.opacity(0.75))
                                .padding(.top, 2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .pagePadding()
        }
        .onChange(of: cur) { _, _ in selected = nil }
        .sheet(item: $replay) { ep in
            let epAccent = Theme.sceneColor(for: ep.week)
            let dark = scheme == .dark
            ScrollView {
                StoryView(episode: ep, onClose: { replay = nil }) { replay = nil }
                    .pagePadding()
            }
            .sheetFrame(width: 700, height: 560)
            .background(
                LinearGradient(
                    colors: dark
                        ? [epAccent.opacity(0.28), epAccent.opacity(0.12), GameColors.bg.opacity(0.95)]
                        : [epAccent.opacity(0.18), epAccent.opacity(0.08), Color.white.opacity(0.92)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .tint(epAccent)
            .environment(\.sceneAccent, epAccent)
            .environment(\.sceneErrorAccent, Theme.sceneErrorColor(for: ep.week))
        }
    }

    // MARK: 地图

    func mapBoard(lib: ContentLibrary, cur: Int) -> some View {
        GeometryReader { geo in
            let size = geo.size
            let spots = compact ? Self.spotsV : Self.spotsH
            let n = min(lib.areas.count, spots.count)
            let areas = Array(lib.areas.prefix(n))
            ZStack {
                MapGround()

                // 9 个真实建筑地标（含建筑焦点光环 + 游戏风看板标签）
                ForEach(Array(areas.enumerated()), id: \.element.id) { i, a in
                    let norm = spots[i]
                    let pt = CGPoint(x: norm.x * size.width, y: norm.y * size.height)
                    let isHov = hovered == a.week
                    let isSel = (selected ?? cur) == a.week
                    let isHere = a.week == cur
                    let dimmed = hovered != nil && !isHov
                    buildingPin(a, cur: cur, isHovered: isHov, isSelected: isSel, isHere: isHere)
                        .opacity(dimmed ? 0.68 : 1.0)
                        .zIndex(isHov ? 30 : (isSel ? 20 : (isHere ? 15 : 10)))
                        .position(pt)
                }

                // 鼠标悬停时的游戏风建筑预览浮卡（独立顶层，不遮挡鼠标命中且自动避开边缘裁切）
                if let hw = hovered,
                   let idx = areas.firstIndex(where: { $0.week == hw }) {
                    let a = areas[idx]
                    let norm = spots[idx]
                    let px = norm.x * size.width
                    let py = norm.y * size.height
                    let cardW: CGFloat = 224
                    let clampedX = min(max(px, cardW / 2 + 12), max(cardW / 2 + 12, size.width - cardW / 2 - 12))
                    let showBelow = norm.y < 0.34
                    let cardY = showBelow ? min(size.height - 58, py + 64) : max(58, py - 86)
                    hoverPreviewCard(a, cur: cur, lib: lib)
                        .frame(width: cardW)
                        .position(x: clampedX, y: cardY)
                        .zIndex(50)
                        .allowsHitTesting(false)
                        .transition(.opacity.combined(with: .scale(scale: 0.94)))
                }
            }
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: hovered)
        }
        .aspectRatio(compact ? 9.0 / 16.0 : 16.0 / 9.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .background(GamePanelBackground(radius: 22, depth: 6))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(GameColors.rim, lineWidth: 3))
        .padding(.bottom, 6)
    }

    func buildingPin(_ a: TownArea, cur: Int, isHovered: Bool, isSelected: Bool, isHere: Bool) -> some View {
        let cleared = store.state.bossCleared.contains(a.week)
        let tint = Color(platform: Color.hex(HomeView.areaPalette(a.week)[0]))
        let focused = isHovered || isSelected
        let ringW: CGFloat = isHovered ? 78 : (isSelected ? 64 : 30)
        let ringH: CGFloat = isHovered ? 44 : (isSelected ? 36 : 18)

        return Button {
            SFX.play(.tap)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) { selected = a.week }
        } label: {
            ZStack {
                // 建筑底座透视焦点光环（直接落在实际屋顶/院落上）
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                tint.opacity(isHovered ? 0.45 : (isSelected ? 0.30 : 0.22)),
                                tint.opacity(0.0)
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: ringW * 0.55
                        )
                    )
                    .frame(width: ringW, height: ringH)

                Ellipse()
                    .strokeBorder(
                        isHovered ? Color.white.opacity(0.95) : tint.opacity(isSelected ? 0.9 : 0.65),
                        lineWidth: isHovered ? 2.8 : (isSelected ? 2.2 : 1.5)
                    )
                    .frame(width: ringW * 0.82, height: ringH * 0.82)
                    .shadow(color: tint.opacity(focused ? 0.85 : 0.35), radius: isHovered ? 10 : 5)

                if focused {
                    Ellipse()
                        .strokeBorder(tint, lineWidth: 2)
                        .frame(width: ringW * 0.96, height: ringH * 0.96)
                        .opacity(isHovered ? 0.95 : 0.6)
                }

                // 中心锚点圆珠
                Circle()
                    .fill(focused ? tint : Color.white)
                    .frame(width: focused ? 10 : 7, height: focused ? 10 : 7)
                    .overlay(Circle().strokeBorder(focused ? Color.white : tint, lineWidth: 2))
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)

                // 建筑上方悬浮的游戏风看板
                VStack(spacing: 0) {
                    if isHere && !isHovered {
                        HStack(spacing: 3) {
                            TownieAvatar(t: Cast.host(scene: a.week), expr: .happy, size: 22, animated: false)
                            Text("現在地")
                                .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .padding(.leading, 3).padding(.trailing, 7).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.accent))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.85), lineWidth: 1.2))
                        .shadow(color: .black.opacity(0.28), radius: 4, y: 2)
                        .padding(.bottom, 3)
                    }

                    HStack(spacing: 5) {
                        Text(a.emoji)
                            .font(.system(size: compact ? 13 : 15))
                            .fixedSize()
                        Text(a.nameJa)
                            .font(.custom(Theme.jpFont, size: compact ? 11 : 12.5).weight(.heavy))
                            .foregroundStyle(isHovered ? .white : GameColors.ink)
                            .lineLimit(1)
                            .fixedSize()
                        if cleared {
                            Text("🚩")
                                .font(.system(size: 11))
                                .fixedSize()
                        }
                    }
                    .fixedSize()
                    .padding(.horizontal, compact ? 8 : 10)
                    .padding(.vertical, compact ? 4 : 5)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(isHovered ? tint : GameColors.tile.opacity(0.96))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(isHovered ? Color.white : tint, lineWidth: focused ? 2.4 : 1.8)
                    )
                    .shadow(color: (isHovered ? tint : Color.black).opacity(isHovered ? 0.55 : 0.28), radius: isHovered ? 10 : 4, y: isHovered ? 4 : 2)

                    // 指向建筑本体的下三角箭头
                    MapPinPointer()
                        .fill(isHovered ? tint : tint.opacity(0.92))
                        .frame(width: 10, height: 6)
                }
                .fixedSize()
                .scaleEffect(isHovered ? 1.12 : (isSelected ? 1.05 : 1.0))
                .offset(y: isHovered ? -30 : (isHere ? -34 : -24))
            }
            .frame(minWidth: 96, minHeight: 84)
            .contentShape(Rectangle())
        }
        .buttonStyle(.gamePlain)
        .onHover { inside in
            withAnimation(.spring(response: 0.22, dampingFraction: 0.76)) {
                if inside {
                    hovered = a.week
                } else if hovered == a.week {
                    hovered = nil
                }
            }
        }
    }

    func hoverPreviewCard(_ a: TownArea, cur: Int, lib: ContentLibrary) -> some View {
        let host = Cast.host(scene: a.week)
        let tint = Color(platform: Color.hex(HomeView.areaPalette(a.week)[0]))
        let cleared = store.state.bossCleared.contains(a.week)
        let gk = lib.grammar.filter { $0.week == a.week }.map(\.key)
        let vk = lib.vocab.filter { $0.week == a.week }.map(\.key)
        let total = max(1, gk.count + vk.count)
        let learned = (gk + vk).filter { store.state.cards[$0] != nil }.count
        let pct = Double(learned) / Double(total)

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 9) {
                TownieAvatar(t: host, expr: .happy, size: 38, animated: false)
                    .background(Circle().fill(tint.opacity(0.16)))
                    .overlay(Circle().strokeBorder(tint.opacity(0.6), lineWidth: 1.5))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(a.name)
                            .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(GameColors.ink)
                        if cleared {
                            Text("結業済")
                                .font(.system(size: 9.5, weight: .heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 1.5)
                                .background(Capsule().fill(Color.green))
                        } else if a.week == cur {
                            Text("現在地")
                                .font(.system(size: 9.5, weight: .heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 1.5)
                                .background(Capsule().fill(Theme.accent))
                        }
                    }
                    Text("\(host.name) · \(host.role)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 6) {
                GameBar(value: pct, height: 6).tint(tint)
                Text("\(learned)/\(total)")
                    .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(GameColors.tile.opacity(0.97))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(tint, lineWidth: 2)
        )
        .shadow(color: .black.opacity(0.28), radius: 12, y: 5)
    }

    func areaInfo(_ a: TownArea, cur: Int) -> some View {
        let lib = ContentLibrary.shared
        let unlocked = true
        let cleared = store.state.bossCleared.contains(a.week)
        let gk = lib.grammar.filter { $0.week == a.week }.map(\.key)
        let vk = lib.vocab.filter { $0.week == a.week }.map(\.key)
        let learned = (gk + vk).filter { store.state.cards[$0] != nil }.count
        let tint = Color(platform: Color.hex(HomeView.areaPalette(a.week)[0]))
        let canBoss = unlocked && Planner.bossAvailable(week: a.week)
        let bossButton = Button {
            router.start(.boss(week: a.week), "结业考 · \(a.name)") { Planner.bossQuestions(week: a.week) }
        } label: { Label(cleared ? "再考一次" : "结业考", systemImage: "graduationcap.fill").frame(maxWidth: compact ? .infinity : nil) }
        .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
        .disabled(!canBoss)
        .help(canBoss ? "" : "这个场景学到 40% 后开放结业考")
        return VStack(spacing: 14) {
        HStack(alignment: .center, spacing: compact ? 12 : 16) {
            Text(unlocked ? a.emoji : "🔒").font(.system(size: compact ? 38 : 54))
                .frame(width: compact ? 60 : 84, height: compact ? 60 : 84)
                .background(Circle().fill(tint.opacity(0.18)))
                .overlay(Circle().strokeBorder(tint, lineWidth: 3))
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("SCENE \(a.week)").font(.system(size: 11, weight: .heavy, design: .rounded)).tracking(1.5).foregroundStyle(tint)
                    if cleared { Pill(text: "結業済", color: .green) }
                    if a.week == cur { Pill(text: "現在地") }
                }
                Text(unlocked ? a.nameJa : "？？？").font(.custom(Theme.jpFont, size: 22).weight(.heavy))
                Text(unlocked ? "\(a.name) · \(a.theme)" : "").font(.callout).foregroundStyle(.secondary).lineLimit(2)
                if unlocked {
                    HStack(spacing: 8) {
                        GameBar(value: Double(learned) / Double(max(1, gk.count + vk.count)), height: 10).tint(tint)
                        Text("\(learned)/\(gk.count + vk.count)").font(.caption.weight(.heavy).monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Text("在这里遇到：\(Cast.host(scene: a.week).name)（\(Cast.host(scene: a.week).role)）　·　结业考：\(a.boss)").font(.caption).foregroundStyle(.secondary)
                    if a.week != cur {
                        Button("在这个场景学习") {
                            store.update { $0.settings.scene = a.week }
                            Planner.resetVocabOrder(); LessonPlan.shared.invalidate(); LessonPlan.shared.ensure()
                        }.buttonStyle(.gameLink)
                    }
                }
            }
            Spacer(minLength: 0)
            if unlocked && !compact { bossButton }
        }
        if unlocked && compact { bossButton }
        }
        .padding(compact ? 14 : 18)
        .background(GamePanelBackground(radius: 20))
        .padding(.bottom, 5)
        .id(a.week)
        .transition(.opacity.combined(with: .scale(scale: 0.97)))
    }
}

/// 建筑看板底部指向屋顶的小三角
struct MapPinPointer: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// 地图底图：使用手绘水彩俯视地图（Assets 里的 town_map_h / town_map_v），保留原画街道与河道，仅叠加柔和暗色夜幕与边缘暗角
struct MapGround: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        GeometryReader { g in
            let portrait = g.size.height > g.size.width
            ZStack {
                if let name = Self.art(portrait: portrait) {
                    Image(name)
                        .resizable()
                        .scaledToFill()
                        .frame(width: g.size.width, height: g.size.height)
                        .clipped()
                        .overlay(
                            dark
                                ? Color(platform: Color.hex(0x0E162B)).opacity(0.42)
                                : Color.clear
                        )
                        .overlay(
                            RadialGradient(
                                colors: [.clear, .black.opacity(dark ? 0.34 : 0.14)],
                                center: .center,
                                startRadius: min(g.size.width, g.size.height) * 0.36,
                                endRadius: max(g.size.width, g.size.height) * 0.72
                            )
                        )
                } else {
                    LinearGradient(
                        colors: dark
                            ? [GameBackdrop.c(0x24365A), GameBackdrop.c(0x1C2A47)]
                            : [GameBackdrop.c(0xCDE8B0), GameBackdrop.c(0xA9D68E)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }

    /// 地图插画：竖屏优先 town_map_v，横屏优先 town_map_h；尚未放入时回退到首页小镇插画
    static func art(portrait: Bool) -> String? {
        let order = portrait
            ? ["town_map_v", "town_map_h", "home_v", "home_h"]
            : ["town_map_h", "town_map_v", "home_h", "home_v"]
        return order.first { name in
            #if os(macOS)
            NSImage(named: name) != nil
            #else
            UIImage(named: name) != nil
            #endif
        }
    }
}

/// 未解锁区域上的云雾
struct FogPuff: View {
    @State private var drift = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                Circle().fill(scheme == .dark ? Color(platform: Color.hex(0x4A5080)).opacity(0.92) : Color.white.opacity(0.85))
                    .frame(width: [44, 52, 40, 36, 46][i], height: [44, 52, 40, 36, 46][i])
                    .offset(x: [-26, 0, 26, -12, 14][i], y: [6, -4, 6, 16, 16][i])
            }
            Text("🔒").font(.system(size: 18)).offset(y: 6)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 错题本

struct YokaiView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var tab = 0              // 0 游荡中 1 已封印 2 错题记录
    @State private var skillFilter: Skill?
    @State private var selected: Set<UUID> = []
    @State private var expanded: Set<UUID> = []
    @State private var confirmClear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            AdaptiveRow {
                PageTitle(.yokai, "错题本")
                Spacer()
                GameSegmented(selection: $tab, options: [
                    ("待复习 \(store.activeYokai.count)", 0),
                    ("已掌握 \(store.state.yokai.values.filter(\.sealed).count)", 1),
                    ("答错记录 \(store.state.mistakes.count)", 2),
                ])
                .adaptiveWidth(400)
                if tab == 0 {
                    Button("全部重练") {
                        router.start(.practice("yokai"), "错题重练") {
                            let qs = store.activeYokai.prefix(30).compactMap { Planner.question(for: $0.key) }
                            return qs.map { .question($0) }
                        }
                    }.buttonStyle(.game).tint(Theme.accent).disabled(store.activeYokai.isEmpty)
                }
            }
            if tab == 2 { mistakesView } else { yokaiGrid }
        }
        .pagePadding()
    }

    // MARK: 妖怪

    var yokaiGrid: some View {
        let list = store.state.yokai.values.filter { $0.sealed == (tab == 1) }.sorted { $0.born > $1.born }
        return VStack(alignment: .leading, spacing: 10) {
            Text(tab == 0 ? "答错的知识点会记在这里，连续答对 3 次就算掌握。点击某一项可以单独重练。"
                          : "已经掌握的错题。点击可以再复习一次。").foregroundStyle(.secondary).readableShadow()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(200)), spacing: 12)], spacing: 12) {
                    ForEach(list) { y in
                        Button { fight(y) } label: { yokaiCard(y) }
                            .buttonStyle(.gamePlain)
                            .help(y.sealed ? "再复习一次" : "单独重练这道错题")
                    }
                }
                if list.isEmpty { Text(tab == 1 ? "还没有掌握的错题。" : "目前没有错题 ✨").foregroundStyle(.secondary).readableShadow().padding() }
            }
        }
    }

    func yokaiCard(_ y: Yokai) -> some View {
        let band = y.sealed ? Color.gray : Color(platform: Color.hex([0x7A4FB5, 0xC8434B, 0x2F8F7B, 0x3E6EA8, 0xE07A3F][y.key.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % 5]))
        return VStack(alignment: .leading, spacing: 0) {
            // 卡头：类型 + 掌握进度
            HStack {
                Text(y.key.hasPrefix("g:") ? "语法" : y.key.hasPrefix("k:") ? "汉字" : y.key.hasPrefix("v:") ? "词汇" : "题目")
                    .font(.caption.weight(.heavy)).foregroundStyle(.white)
                Spacer()
                HStack(spacing: 1) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: y.sealed || i < y.hits ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(band)
            VStack(alignment: .leading, spacing: 4) {
                Text(ContentLibrary.shared.title(for: y.key)).font(.callout.weight(.bold))
                Text(ContentLibrary.shared.meaning(for: y.key)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                if !y.lastWrong.isEmpty { Text("你曾答：\(y.lastWrong)").font(.caption).foregroundStyle(.red.opacity(0.8)).lineLimit(1) }
                HStack {
                    Spacer()
                    Label(y.sealed ? "复习" : "重练", systemImage: y.sealed ? "arrow.clockwise" : "bolt.fill")
                        .font(.caption.weight(.heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(y.sealed ? Color.gray : Theme.accent))
                }
            }
            .padding(12)
        }
        .background(GameColors.tile)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(band.opacity(0.8), lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(band.opacity(0.5)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.black.opacity(0.3))).offset(y: 4))
        .overlay {
            if y.sealed {
                SealStamp(text: "掌握").rotationEffect(.degrees(-14)).offset(x: 30, y: 4)
            }
        }
        .padding(.bottom, 4)
        .contentShape(Rectangle())
    }

    /// 单独重练一道错题：同一个知识点出 3 道不同题型
    func fight(_ y: Yokai) {
        let key = y.key
        let n = y.sealed ? 1 : max(1, 3 - y.hits)
        router.start(.practice("yokai"), "重练「\(y.name)」") {
            var qs: [Question] = []
            var titles: Set<String> = []
            for _ in 0..<30 where qs.count < n {
                guard let q = Planner.question(for: key) else { break }
                if titles.insert(q.title).inserted { qs.append(q) }
            }
            while qs.count < n, let q = Planner.question(for: key) { qs.append(q) }
            return qs.map { .question($0) }
        }
    }

    // MARK: 错题记录

    var mistakesView: some View {
        let all = store.state.mistakes
        let list = all.filter { skillFilter == nil || $0.skill == skillFilter }
        return VStack(alignment: .leading, spacing: 10) {
            AdaptiveRow(spacing: 12) {
                Picker("类别", selection: $skillFilter) {
                    Text("全部").tag(Skill?.none)
                    ForEach(Skill.allCases) { s in Text(s.label).tag(Skill?.some(s)) }
                }.adaptiveWidth(160)
                Text("共 \(list.count) 条").foregroundStyle(.secondary).readableShadow()
                Spacer()
                if !selected.isEmpty {
                    Button("重做选中的 \(selected.count) 题") { redo(list.filter { selected.contains($0.id) }) }
                    Button(role: .destructive) { store.deleteMistakes(selected); selected = [] } label: { Label("删除选中", systemImage: "trash") }
                } else {
                    Button("重做最近 20 题") { redo(Array(list.prefix(20))) }.disabled(list.isEmpty)
                }
                Button("清空全部") { confirmClear = true }.disabled(all.isEmpty)
            }
            Text("答错或点了「显示答案」的题都会记在这里（模考除外）。勾选后可删除或重做；重做答对不会自动删除，确认掌握后手动删掉即可。")
                .font(.callout).foregroundStyle(.secondary).readableShadow()
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(list) { m in mistakeRow(m) }
                }
                if list.isEmpty { Text("还没有错题记录 ✨").foregroundStyle(.secondary).readableShadow().padding() }
            }
        }
        .confirmationDialog("清空全部 \(all.count) 条错题记录？", isPresented: $confirmClear) {
            Button("清空", role: .destructive) { store.deleteMistakes(Set(all.map(\.id))); selected = [] }
        } message: { Text("删除后无法恢复。待复习的错题不受影响。") }
    }

    func mistakeRow(_ m: MistakeRecord) -> some View {
        let open = expanded.contains(m.id)
        return CardBox {
            HStack(alignment: .top, spacing: 12) {
                Button { toggle(&selected, m.id) } label: {
                    Image(systemName: selected.contains(m.id) ? "checkmark.square.fill" : "square").font(.title3)
                }.buttonStyle(.gamePlain)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Pill(text: m.title, color: Theme.skillColor(m.skill))
                        if m.count > 1 { Text("错 \(m.count) 次").font(.caption.bold()).foregroundStyle(.red) }
                        if m.revealed { Text("看了答案").font(.caption).foregroundStyle(.orange) }
                        Spacer()
                        Text(m.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                    }
                    if m.audio.isEmpty || m.kind != "listen" {
                        JPText(text: m.prompt, size: 18, furigana: false)
                    } else { Text("🎧 听力题：\(m.prompt)").font(.callout) }
                    if !m.subPrompt.isEmpty {
                        Text(m.subPrompt).font(.callout).foregroundStyle(.secondary).lineLimit(open ? nil : 2)
                    }
                    HStack(alignment: .top) {
                        Text("正确答案").font(.caption).foregroundStyle(.secondary).frame(width: 56, alignment: .leading)
                        Text(m.correct).font(.custom(Theme.jpFont, size: 16)).foregroundStyle(.green).textSelection(.enabled)
                    }
                    HStack(alignment: .top) {
                        Text("你的答案").font(.caption).foregroundStyle(.secondary).frame(width: 56, alignment: .leading)
                        Text(m.yourAnswer.isEmpty ? "—" : m.yourAnswer).font(.custom(Theme.jpFont, size: 16)).foregroundStyle(.red.opacity(0.85))
                    }
                    if open && !m.explanation.isEmpty {
                        Divider()
                        Text(m.explanation).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    HStack {
                        if !m.explanation.isEmpty || m.subPrompt.count > 60 {
                            Button(open ? "收起" : "展开解析") { toggle(&expanded, m.id) }.buttonStyle(.gameLink)
                        }
                        Spacer()
                        Button("重做") { redo([m]) }.buttonStyle(.gameLink)
                        Button(role: .destructive) { store.deleteMistakes([m.id]); selected.remove(m.id) } label: { Image(systemName: "trash") }
                            .buttonStyle(.gameLink).help("删除这条记录")
                    }
                }
            }
        }
    }

    func toggle(_ set: inout Set<UUID>, _ id: UUID) {
        if set.contains(id) { set.remove(id) } else { set.insert(id) }
    }

    func redo(_ ms: [MistakeRecord]) {
        guard !ms.isEmpty else { return }
        router.start(.practice("错题重做"), "错题重做") { ms.map { .question(Question(record: $0)) } }
    }
}

// MARK: - 场景选择：8 个生活场景，每个场景一位 NPC

struct ScenePicker: View {
    @EnvironmentObject var store: UserStore
    @ObservedObject private var plan = LessonPlan.shared

    var body: some View {
        let cur = Planner.currentWeek
        let auto = store.state.settings.scene == 0
        CardBox(padding: 14) {
            ScrollViewReader { proxy in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        RibbonTitle(text: "🗺 今日の場面")
                        Spacer()
                        Text(auto ? "按进度自动换场景" : "已固定场景")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        #if os(macOS)
                        HStack(spacing: 4) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.28)) {
                                    proxy.scrollTo(0, anchor: .leading)
                                }
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 22, height: 22)
                            }
                            .buttonStyle(.gameSecondary)
                            .controlSize(.small)
                            .help("向左滚动")

                            Button {
                                withAnimation(.easeInOut(duration: 0.28)) {
                                    proxy.scrollTo(Planner.sceneCount, anchor: .trailing)
                                }
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 22, height: 22)
                            }
                            .buttonStyle(.gameSecondary)
                            .controlSize(.small)
                            .help("向右滚动")
                        }
                        #endif
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 10) {
                            autoTile(on: auto).id(0)
                            ForEach(1...Planner.sceneCount, id: \.self) { w in
                                tile(w, selected: !auto && w == cur, current: auto && w == cur).id(w)
                            }
                        }
                        .padding(.vertical, 6).padding(.horizontal, 4)
                    }
                }
                .onAppear {
                    if !auto && cur > 5 {
                        proxy.scrollTo(cur, anchor: .trailing)
                    }
                }
            }
        }
    }

    /// 自动轮换：放在最前面的大按钮，选中时金色描边 + 勾
    func autoTile(on: Bool) -> some View {
        Button { choose(0) } label: {
            VStack(spacing: 5) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                    if on {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Theme.gold, .white)
                            .offset(x: 10, y: -6)
                    }
                }
                Text("自动轮换").font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Text(on ? "已开启" : "点此开启").font(.system(size: 11, weight: .bold)).foregroundStyle(.white.opacity(0.9))
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .frame(width: 112, height: 112)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(on ? Theme.accent : Color.gray.opacity(0.45)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(on ? GameColors.ink : .clear, lineWidth: 3))
        }
        .buttonStyle(.gamePlain)
        .help("按学习进度自动选择还没学完的场景")
    }

    func tile(_ w: Int, selected: Bool, current: Bool = false) -> some View {
        let a = ContentLibrary.shared.area(week: w)
        let h = Cast.host(scene: w)
        let pal = HomeView.areaPalette(w).map { Color(platform: Color.hex($0)) }
        let pct = Planner.sceneProgress(w)
        return Button { choose(w) } label: {
            VStack(spacing: 4) {
                TownieAvatar(t: h, expr: selected ? .happy : .neutral, size: 46, animated: selected || current)
                Text("\(a?.emoji ?? "") \(a?.name ?? "")").font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Text(h.name).font(.custom(Theme.jpFont, size: 11)).foregroundStyle(.white.opacity(0.85))
                GameBar(value: pct, height: 5).tint(.white).frame(width: 70)
            }
            .overlay(alignment: .topTrailing) {
                if current {
                    Text("当前").font(.system(size: 10, weight: .heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(Color(platform: Color.hex(0x1D2033)).opacity(0.88)))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1))
                        .offset(x: 6, y: -4)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .frame(width: 104)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(pal[0]))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(selected ? GameColors.ink : .clear, lineWidth: 3))
        }
        .buttonStyle(.gamePlain)
        .help("\(a?.nameJa ?? "") · \(h.role)")
    }

    func choose(_ w: Int) {
        guard store.state.settings.scene != w else { return }
        SFX.play(.flip)
        withAnimation(.easeInOut(duration: 0.35)) {
            store.update { $0.settings.scene = w }
        }
        Planner.resetVocabOrder()
        plan.invalidate(); plan.ensure()
    }
}
