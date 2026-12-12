import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var speech: SpeechService
    @ObservedObject private var plan = LessonPlan.shared
    @Environment(\.isCompact) private var compact
    @Environment(\.colorScheme) private var scheme

    @State private var showQuestPath = false
    @State private var showSceneSheet = false
    @State private var pokeLine: Line?
    @State private var pokeExpr: Expr?
    @State private var pokeWeek: Int = 0
    @State private var pokeResetTask: Task<Void, Never>?

    var body: some View {
        let rep = Readiness.report()
        let week = Planner.currentWeek
        let area = ContentLibrary.shared.area(week: week)
        let host = Planner.sceneHost
        let today = store.today
        let goal = store.state.settings.dailyMinutes
        let tint = Color(platform: Color.hex(Self.areaPalette(week)[0]))

        GeometryReader { geo in
            let isWideLobby = !compact && geo.size.width >= 1120
            let avatarSize: CGFloat = compact
                ? 156
                : min(340, max(190, geo.size.height * (isWideLobby ? 0.36 : 0.33)))
            let stageMaxWidth: CGFloat = compact
                ? .infinity
                : (isWideLobby ? min(640, max(500, geo.size.width * 0.56)) : min(680, max(560, geo.size.width * 0.60)))
            let sidePanelWidth: CGFloat = min(380, max(320, geo.size.width * 0.28))

            ZStack {
                // 底部柔和电影感暗角：上半屏水彩风景完全通透，下半屏对话与主按钮清晰可读
                VStack(spacing: 0) {
                    Color.clear
                    LinearGradient(
                        colors: [
                            .clear,
                            Color.black.opacity(scheme == .dark ? 0.35 : 0.14),
                            Color.black.opacity(scheme == .dark ? 0.62 : 0.34)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: compact ? 320 : max(340, geo.size.height * 0.48))
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)

                VStack(spacing: 0) {
                    // 顶部悬浮栏：铺满全宽，左侧场景地标名牌 + 右侧游戏角标按钮贴合四角
                    lobbyTopBar(week: week, area: area, host: host, today: today, tint: tint, hideQuestButton: isWideLobby)
                        .padding(.horizontal, compact ? 14 : 26)
                        .padding(.top, compact ? 4 : 8)

                    if isWideLobby {
                        // 宽屏双区大厅：左侧大号立绘与操作台，右侧常驻「今日の委託」路线浮板
                        HStack(alignment: .bottom, spacing: 24) {
                            VStack(spacing: 0) {
                                Spacer(minLength: 16)
                                voiceHintPill
                                npcStage(host: host, today: today, rep: rep, tint: tint, avatarSize: avatarSize, maxWidth: stageMaxWidth)
                                lobbyActionDock(week: week, area: area, today: today, goal: goal, tint: tint, maxWidth: stageMaxWidth, hideQuestButton: true)
                                    .padding(.top, 12)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)

                            dockedQuestPanel(today: today, tint: tint, maxHeight: min(geo.size.height - 110, 560))
                                .frame(width: sidePanelWidth)
                        }
                        .padding(.horizontal, 26)
                        .padding(.bottom, 22)
                    } else {
                        // 默认/窄屏单列大厅：上半屏通透风景，下半屏立绘与操作台
                        Spacer(minLength: compact ? 16 : 24)

                        voiceHintPill

                        npcStage(host: host, today: today, rep: rep, tint: tint, avatarSize: avatarSize, maxWidth: stageMaxWidth)
                            .padding(.horizontal, compact ? 14 : 24)

                        lobbyActionDock(week: week, area: area, today: today, goal: goal, tint: tint, maxWidth: stageMaxWidth, hideQuestButton: false)
                            .padding(.horizontal, compact ? 14 : 24)
                            .padding(.top, compact ? 10 : 12)
                            .padding(.bottom, compact ? 10 : 18)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            plan.ensure()
            StudyLoad.computeFrequencyIfNeeded()
            TownLife.syncTickets()
        }
        .onChange(of: week) { _, newWeek in
            if pokeWeek != newWeek {
                pokeResetTask?.cancel()
                pokeLine = nil
                pokeExpr = nil
            }
        }
        .onDisappear {
            pokeResetTask?.cancel()
        }
        .onChange(of: router.session == nil) { _, idle in if idle { plan.ensure() } }
        .onChange(of: store.state.settings.dailyMinutes) { _, _ in plan.invalidate(); plan.ensure() }
        .onChange(of: store.state.settings.startLevel) { _, _ in Planner.resetVocabOrder(); plan.invalidate(); plan.rebuildNow() }
        .onChange(of: store.state.settings.scene) { _, _ in Planner.resetVocabOrder(); plan.invalidate(); plan.rebuildNow() }
        .onChange(of: store.state.settings.voiceOn) { _, _ in plan.invalidate(); plan.rebuildNow() }
        .sheet(isPresented: $showQuestPath) {
            questPathSheet(today: today, goal: goal)
        }
        .sheet(isPresented: $showSceneSheet) {
            sceneSwitchSheet
        }
    }

    @ViewBuilder
    var voiceHintPill: some View {
        // 语音未开启时的轻量提示胶囊（不打断大厅舞台感）
        if !speech.hasVoiceSource {
            Button { router.nav = .settings } label: {
                HStack(spacing: 6) {
                    Image(systemName: "speaker.slash.fill").font(.caption)
                    Text(L10n.tr("home.1be29c78", "· 听力训练需要可用语音：请在「设置 → 语音」中开启系统日语语音。"))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(GameColors.ink)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(GlassShape(shape: Capsule(), tint: 0.55))
            }
            .buttonStyle(.gamePlain)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    /// 宽屏右侧常驻的「今日の委託」半透明浮板
    func dockedQuestPanel(today: DayLog, tint: Color, maxHeight: CGFloat) -> some View {
        let doneN = today.lessonList.count
        let total = doneN + plan.lessons.count
        let progress = Double(doneN) / Double(max(total, 1))

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 6) {
                RibbonTitle(text: "📜 今日の委託", color: tint)
                Spacer(minLength: 4)
                Text("\(min(doneN, max(total, 1)))/\(max(total, 1))")
                    .font(.caption.weight(.heavy).monospacedDigit())
                    .foregroundStyle(GameColors.ink.opacity(0.75))
                Text("⭐ \(today.lessonStars)")
                    .font(.caption.weight(.heavy).monospacedDigit())
                    .foregroundStyle(Theme.gold)
            }
            GameBar(value: progress, height: 7).tint(tint)
            ScrollView(.vertical, showsIndicators: false) {
                LessonPathView(done: today.lessonList, upcoming: plan.lessons, ready: plan.ready) { l in
                    startLesson(l)
                }
                .padding(.vertical, 4)
            }
        }
        .padding(16)
        .frame(maxHeight: max(260, maxHeight))
        .background(GlassShape(shape: RoundedRectangle(cornerRadius: 24, style: .continuous), tint: 0.64))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(tint.opacity(0.30), lineWidth: 1.2)
        )
    }

    // MARK: - 顶部悬浮地标栏 + 游戏角标

    func lobbyTopBar(week: Int, area: TownArea?, host: Townie, today: DayLog, tint: Color, hideQuestButton: Bool = false) -> some View {
        let sched = TownSchedule.status(for: host)
        let doneN = today.lessonList.count
        let total = doneN + plan.lessons.count
        let bookmarkCount = store.totalBookmarksCount

        return HStack(alignment: .top, spacing: 10) {
            // 左侧：场景地标名牌（点击切换场景）
            Button {
                SFX.play(.tap)
                showSceneSheet = true
            } label: {
                HStack(spacing: compact ? 8 : 11) {
                    Text(area?.emoji ?? "🏮")
                        .font(.system(size: compact ? 22 : 28))
                        .frame(width: compact ? 38 : 46, height: compact ? 38 : 46)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tint.opacity(0.22)))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(tint.opacity(0.45), lineWidth: 1.2))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text("SCENE \(week)")
                                .font(.system(size: 10, weight: .heavy, design: .rounded))
                                .tracking(1.0)
                                .foregroundStyle(tint)
                            Text(sched.badge)
                                .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(tint)
                                .padding(.horizontal, 6).padding(.vertical, 1.5)
                                .background(Capsule().fill(tint.opacity(0.16)))
                        }
                        HStack(spacing: 4) {
                            Text(area?.nameJa ?? "言の葉町")
                                .font(.custom(Theme.jpFont, size: compact ? 17 : 21).weight(.heavy))
                                .foregroundStyle(GameColors.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .black))
                                .foregroundStyle(GameColors.ink.opacity(0.55))
                        }
                        if !compact {
                            Text("\(area?.name ?? "") · \(greeting)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(GameColors.ink.opacity(0.72))
                        }
                    }
                }
                .padding(.horizontal, compact ? 10 : 14)
                .padding(.vertical, compact ? 7 : 9)
                .background(GlassShape(shape: RoundedRectangle(cornerRadius: 18, style: .continuous), color: tint))
            }
            .buttonStyle(.gamePlain)
            .help(L10n.tr("home.b91a9df7", "按进度自动换场景"))

            Spacer(minLength: 6)

            // 右侧：紧凑游戏角标（委托路线 / 收藏本）
            HStack(spacing: compact ? 6 : 8) {

                if !hideQuestButton {
                    Button {
                        SFX.play(.tap)
                        showQuestPath = true
                    } label: {
                        lobbyCornerButton(
                            icon: "📜",
                            label: "\(min(doneN, max(total, 1)))/\(max(total, 1))",
                            badgeDot: false
                        )
                    }
                    .buttonStyle(.gamePlain)
                    .help("📜 今日の委託")
                }

                Button {
                    SFX.play(.tap)
                    router.nav = .notebook
                } label: {
                    lobbyCornerButton(
                        icon: "⭐",
                        label: "\(bookmarkCount)",
                        badgeDot: false
                    )
                }
                .buttonStyle(.gamePlain)
                .help(L10n.tr("home.075f5010", "打开收藏本"))
            }
        }
    }

    func lobbyCornerButton(icon: String, label: String?, badgeDot: Bool) -> some View {
        HStack(spacing: 4) {
            Text(icon).font(.system(size: compact ? 15 : 17))
            if let label {
                Text(label)
                    .font(.system(size: compact ? 11.5 : 12.5, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(GameColors.ink)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, compact ? 9 : 11)
        .padding(.vertical, compact ? 7 : 8)
        .background(GlassShape(shape: Capsule(), tint: 0.55))
        .overlay(alignment: .topTrailing) {
            if badgeDot {
                Circle()
                    .fill(Color.red)
                    .frame(width: 9, height: 9)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                    .offset(x: 1, y: -1)
            }
        }
    }

    // MARK: - 中央角色立绘与互动对话

    func npcStage(host: Townie, today: DayLog, rep: ReadinessReport, tint: Color, avatarSize: CGFloat, maxWidth: CGFloat) -> some View {
        let currentExpr: Expr = pokeExpr ?? .neutral
        let activeLine = pokeLine ?? defaultLobbyLine(host: host, today: today, rep: rep)

        return VStack(spacing: 0) {
            // 半身立绘：100% 实色贴齐对话条上沿，零重叠不穿帮，保留下方毛玻璃对话框通透感
            Button {
                tapHost(host)
            } label: {
                ZStack(alignment: .bottom) {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [tint.opacity(0.20), .clear],
                                center: .center,
                                startRadius: 10,
                                endRadius: avatarSize * 0.5
                            )
                        )
                        .frame(width: avatarSize, height: avatarSize)
                        .allowsHitTesting(false)

                    TownieAvatar(t: host, expr: currentExpr, size: avatarSize, fullBody: false)
                }
                .frame(width: avatarSize, height: avatarSize, alignment: .bottom)
                .clipped()
            }
            .buttonStyle(.gamePlain)
            .help(L10n.tr("home.531280c2", "点击和 {0} 打招呼", host.name))

            // 精致 RPG 对话条（与立绘零重叠，毛玻璃仅透出背景水彩）
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(host.name)
                            .font(.custom(Theme.jpFont, size: 12.5).weight(.heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(Capsule().fill(tint))
                        Text(host.role)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(GameColors.ink.opacity(0.65))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if store.state.settings.voiceOn && !activeLine.ja.isEmpty {
                            Button {
                                TownieVoice.shared.say(host, activeLine)
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(tint)
                            }
                            .buttonStyle(.gamePlain)
                            .help(L10n.tr("townieAvatar.3d6f0ecb", "点一下听{0}说", host.name))
                        }
                    }

                    if !activeLine.ja.isEmpty {
                        Text(activeLine.ja)
                            .font(.custom(Theme.jpFont, size: compact ? 14.5 : 16).weight(.bold))
                            .foregroundStyle(GameColors.ink)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !activeLine.zh.isEmpty {
                        Text(activeLine.zh)
                            .font(.system(size: compact ? 12 : 13, weight: .medium))
                            .foregroundStyle(GameColors.ink.opacity(0.75))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, compact ? 14 : 18)
            .padding(.vertical, compact ? 10 : 12)
            .frame(maxWidth: maxWidth, alignment: .leading)
            .background(GlassShape(shape: RoundedRectangle(cornerRadius: 20, style: .continuous), tint: 0.65))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(tint.opacity(0.35), lineWidth: 1.2)
            )
            .contentShape(Rectangle())
            .onTapGesture { tapHost(host) }
        }
    }

    func defaultLobbyLine(host: Townie, today: DayLog, rep: ReadinessReport) -> Line {
        let studied = store.state.lastStudyDay == UserStore.todayKey
        if !studied && store.state.streak > 0 {
            return Line("", L10n.tr("home.1b368876", "已经连续学了 {0} 天，就差今天了！花 3 分钟过一关，别让它断了 🔥", store.state.streak))
        }
        if today.completedSession {
            return Line("", L10n.tr("home.abb2e4e7", "今天的都学完啦，辛苦了！还想练的话，可以再加一关，或者把错题再看一遍。"))
        }
        if store.activeYokai.count >= 10 {
            return Line("", L10n.tr("home.881a1f53", "你攒了 {0} 道错题，今天复习时先把它们拿出来，咱们一起解决掉吧！", store.activeYokai.count))
        }
        return TownSchedule.status(for: host).line
    }

    func tapHost(_ host: Townie) {
        SFX.play(.tap)
        let sched = TownSchedule.status(for: host)
        let reactAccent: Expr = (host.id == "gonda" || host.id == "shizuku" || host.id == "gen") ? .smug : .excited
        let pool: [(Expr, [Line])] = [
            (.happy, [sched.line]),
            (.happy, host.greet),
            (reactAccent, host.combo),
            (.happy, host.intro),
            (.happy, host.correct)
        ].filter { !$0.1.isEmpty }
        guard let pick = pool.randomElement(), let line = pick.1.randomElement() else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
            pokeWeek = Planner.currentWeek
            pokeExpr = pick.0
            pokeLine = line
        }
        // 互动表情保持约 2.6 秒后自然回到各自灵动的常态神态
        pokeResetTask?.cancel()
        pokeResetTask = Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.25)) {
                    pokeExpr = nil
                }
            }
        }
        if store.state.settings.voiceOn {
            TownieVoice.shared.say(host, line)
        }
    }

    // MARK: - 底部主操作台（单一进度条 + 主出击按钮 + 轻入口）

    func lobbyActionDock(week: Int, area: TownArea?, today: DayLog, goal: Int, tint: Color, maxWidth: CGFloat, hideQuestButton: Bool = false) -> some View {
        let doneN = today.lessonList.count
        let total = doneN + plan.lessons.count
        let dueCount = Planner.dueKeys().count
        let progress = Double(doneN) / Double(max(total, 1))
        let bossReady = Planner.bossAvailable(week: week)
        let yokaiCount = store.activeYokai.count

        return VStack(spacing: 10) {
            // 极简一行状态 + 单一细进度条
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Text(L10n.tr("home.ddf3566a", "今日已学 {0} / {1} 分钟", today.seconds / 60, goal))
                        .font(.caption.weight(.heavy).monospacedDigit())
                        .foregroundStyle(GameColors.ink)
                    Spacer()
                    if dueCount > 0 {
                        Button { reviewDueLesson() } label: {
                            HStack(spacing: 4) {
                                Text(L10n.tr("home.cbca8e6a", "待复习"))
                                Text("\(dueCount)").monospacedDigit()
                            }
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(tint.opacity(0.16)))
                        }
                        .buttonStyle(.gamePlain)
                        .help(L10n.tr("home.cfac0132", "点击立即复习当前到期的 {0} 项", dueCount))
                    }
                    Button {
                        SFX.play(.tap)
                        showQuestPath = true
                    } label: {
                        HStack(spacing: 4) {
                            Text("⭐ \(today.lessonStars)")
                                .foregroundStyle(Theme.gold)
                            Text("· \(min(doneN, max(total, 1)))/\(max(total, 1))")
                                .foregroundStyle(GameColors.ink.opacity(0.75))
                        }
                        .font(.caption.weight(.heavy).monospacedDigit())
                    }
                    .buttonStyle(.gamePlain)
                    .disabled(hideQuestButton)
                }

                GameBar(value: progress, height: 6).tint(tint)
            }

            // 核心主按钮
            startButton(doneN: doneN)

            // 底部轻量快捷入口
            HStack(spacing: 8) {
                Button {
                    SFX.play(.flip)
                    router.nav = .map
                } label: {
                    Label(L10n.tr("mobileNav.46e1efeb", "地图"), systemImage: "map.fill")
                        .font(.caption.weight(.heavy))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.gameSecondary)
                .controlSize(.small)

                Button {
                    SFX.play(.flip)
                    router.nav = .yokai
                } label: {
                    Label(
                        yokaiCount > 0
                            ? "\(L10n.tr("mobileNav.e1502c70", "错题")) \(yokaiCount)"
                            : L10n.tr("mobileNav.e1502c70", "错题"),
                        systemImage: "exclamationmark.bubble.fill"
                    )
                    .font(.caption.weight(.heavy))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.gameSecondary)
                .controlSize(.small)

                if bossReady {
                    Button {
                        router.start(.boss(week: week), L10n.tr("home.01f6eda0", "结业考 · {0}", area?.name ?? "")) {
                            Planner.bossQuestions(week: week)
                        }
                    } label: {
                        Label(L10n.tr("home.8777e4dc", "结业考"), systemImage: "graduationcap.fill")
                            .font(.caption.weight(.heavy))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.game)
                    .tint(Theme.gold)
                    .controlSize(.small)
                } else if !hideQuestButton {
                    Button {
                        SFX.play(.tap)
                        showQuestPath = true
                    } label: {
                        Label("📜 今日の委託", systemImage: "list.bullet.rectangle.portrait")
                            .font(.caption.weight(.heavy))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.gameSecondary)
                    .controlSize(.small)
                }
            }
        }
        .padding(compact ? 14 : 16)
        .frame(maxWidth: maxWidth)
        .background(GlassShape(shape: RoundedRectangle(cornerRadius: 24, style: .continuous), tint: 0.68))
    }

    // MARK: - 弹出层：委托路线 / 场景切换

    func questPathSheet(today: DayLog, goal: Int) -> some View {
        let doneN = today.lessonList.count
        let total = doneN + plan.lessons.count
        let dueCount = Planner.dueKeys().count
        return VStack(spacing: 12) {
            HStack(spacing: 8) {
                RibbonTitle(text: "📜 今日の委託", color: Theme.accent)
                Spacer()
                if dueCount > 0 {
                    Button { showQuestPath = false; reviewDueLesson() } label: {
                        HUDChip(color: Theme.accent.opacity(0.16)) {
                            Text(L10n.tr("home.cbca8e6a", "待复习")).foregroundStyle(Theme.accent)
                            Text("\(dueCount)").foregroundStyle(Theme.accent)
                        }
                    }
                    .buttonStyle(.gamePlain)
                    .help(L10n.tr("home.cfac0132", "点击立即复习当前到期的 {0} 项", dueCount))
                }
                HUDChip { Text("⭐"); Text("\(today.lessonStars)").foregroundStyle(Theme.gold) }
                Button(L10n.tr("practice.6c14bd7f", "关闭")) { showQuestPath = false }
                    .buttonStyle(.gameSecondary)
                    .controlSize(.small)
            }

            VStack(spacing: 6) {
                HStack {
                    Text(L10n.tr("home.ddf3566a", "今日已学 {0} / {1} 分钟", today.seconds / 60, goal))
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(min(doneN, max(total, 1)))/\(max(total, 1))")
                        .font(.caption.weight(.heavy).monospacedDigit())
                        .foregroundStyle(Theme.accent)
                }
                GameBar(value: Double(doneN) / Double(max(total, 1)), height: 8).tint(Theme.accent)
            }

            ScrollView(showsIndicators: false) {
                LessonPathView(done: today.lessonList, upcoming: plan.lessons, ready: plan.ready) { l in
                    showQuestPath = false
                    startLesson(l)
                }
                .padding(.vertical, 4)
            }
        }
        .padding(18)
        .sheetFrame(width: 540, height: 620)
        .background(GameBackdrop())
        .fontDesign(.rounded)
        .tint(Theme.accent)
    }

    var sceneSwitchSheet: some View {
        let auto = store.state.settings.scene == 0
        return VStack(spacing: 14) {
            HStack(spacing: 10) {
                RibbonTitle(text: "🗺 今日の場面")
                Text(auto ? L10n.tr("home.b91a9df7", "按进度自动换场景") : L10n.tr("home.d56cf8e1", "已固定场景"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Button(L10n.tr("practice.6c14bd7f", "关闭")) { showSceneSheet = false }
                    .buttonStyle(.gameSecondary)
                    .controlSize(.small)
            }
            ScenePicker()
        }
        .padding(18)
        .sheetFrame(width: 660, height: 344)
        .background(GameBackdrop())
        .fontDesign(.rounded)
        .tint(Theme.accent)
    }

    @ViewBuilder func startButton(doneN: Int) -> some View {
        let dueCount = Planner.dueKeys().count
        if let n = plan.next {
            Button { startLesson(n) } label: {
                Label(doneN == 0 ? L10n.tr("home.5afbe0db", "开始第 1 关：{0}", n.title) : L10n.tr("home.fe246aed", "继续第 {0} 关：{1}", doneN + 1, n.title), systemImage: "play.fill")
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
            .keyboardShortcut(.defaultAction)
        } else if plan.ready && dueCount > 0 {
            Button { reviewDueLesson() } label: {
                Label(L10n.tr("home.01ecae7d", "还有 {0} 项到期复习，点此开始复习", dueCount), systemImage: "arrow.clockwise.circle.fill")
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
            .keyboardShortcut(.defaultAction)
        } else if plan.ready {
            Button { bonusLesson() } label: {
                Label(L10n.tr("home.5ad3eff4", "今天的关卡都过了，再加练一关"), systemImage: "plus.circle.fill")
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
        router.start(.lesson(.review), L10n.tr("drill.98268c41", "到期复习")) {
            let keys = Array(Planner.dueKeys().prefix(20))
            return Planner.reviewSteps(Planner.interleave(keys))
        }
    }

    /// 全部通关后的加练：优先抽到期项，否则从当前等级允许范围内的已学知识点抽 10 个，不足时用当前等级推荐题补齐
    func bonusLesson() {
        router.start(.lesson(.review), L10n.tr("home.8e1c1e8d", "加练关")) {
            let due = Array(Planner.dueKeys().prefix(10))
            var keys = due
            if keys.isEmpty {
                let eligible = store.state.cards
                    .filter { !$0.value.retired && Planner.reviewEligible($0.key) }
                    .map(\.key)
                    .shuffled()
                keys = Array(eligible.prefix(10))
            }
            if keys.count < 10 {
                let extra = (Planner.vocabOrder + Planner.grammarOrder)
                    .filter { !keys.contains($0) }
                    .prefix(10 - keys.count)
                keys.append(contentsOf: extra)
            }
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

    /// 每个场景一套和风水彩色盘：1 家庭 2 邻居 3 学校 4 便利店 5 餐厅 6 役所 7 公司 8 商场 9 医院
    static func areaPalette(_ week: Int) -> [UInt32] {
        let all: [[UInt32]] = [
            [0xD95B7A, 0xE57A96, 0xF5B8C8],   // 1 家庭：樱桃红
            [0x6A9E3B, 0x82B555, 0xC6E0A8],   // 2 邻居：若草绿
            [0x2F966D, 0x45AD84, 0x9BD8BF],   // 3 学校：青竹绿
            [0x27938C, 0x3DAAA3, 0x9CDCD7],   // 4 便利店：浅葱青
            [0xC98D24, 0xDBA542, 0xF3D89A],   // 5 餐厅：琥珀金
            [0xD96A43, 0xE58462, 0xF5C2AE],   // 6 役所：柿橘红
            [0x5462B8, 0x6E7CCC, 0xB5BEEB],   // 7 公司：绀青蓝
            [0x8E5BB5, 0xA676CA, 0xD6BCEB],   // 8 商场：藤花紫
            [0x3B86C4, 0x579FD8, 0xA8D1F0],   // 9 医院：晴空蓝
        ]
        return all[(max(1, week) - 1) % all.count]
    }

    func bossCard(week: Int, area: TownArea?) -> some View {
        let avail = Planner.bossAvailable(week: week) || (week > 1 && Planner.bossAvailable(week: week - 1))
        let bw = Planner.bossAvailable(week: week) ? week : week - 1
        let pct = Int(Planner.sceneProgress(week) * 100)
        return EventTile(emoji: "🎓", title: L10n.tr("home.107ebb71", "场景结业考"), color: Theme.accent,
                         text: avail ? L10n.tr("home.92f7930e", "「{0}」可以挑战了！", ContentLibrary.shared.area(week: bw)?.boss ?? "") : L10n.tr("home.4f40d47a", "本场景已学 {0}%，学到 40% 开放：{1}", pct, area?.boss ?? ""),
                         button: L10n.tr("home.9294c931", "挑战"), enabled: avail) {
            router.start(.boss(week: bw), L10n.tr("home.01f6eda0", "结业考 · {0}", ContentLibrary.shared.area(week: bw)?.name ?? "")) { Planner.bossQuestions(week: bw) }
        }
    }

    var mistakeCard: some View {
        EventTile(emoji: "📝", title: L10n.tr("home.36d01b9a", "错题本"), color: Theme.indigo,
                  text: L10n.tr("home.1d95eb59", "待复习 {0} 道 · 已掌握 {1} 道", store.activeYokai.count, store.state.yokai.values.filter(\.sealed).count),
                  button: L10n.tr("home.89e62920", "重练错题"), enabled: !store.activeYokai.isEmpty) {
            router.start(.practice("yokai"), L10n.tr("home.a583f6e4", "错题重练")) {
                let qs = store.activeYokai.prefix(20).compactMap { Planner.question(for: $0.key) }
                return qs.map { .question($0) }
            }
        }
    }

    var storyCard: some View {
        let w = Planner.currentWeek
        let unlocked = store.state.unlockedStoryCount(for: w)
        let next = ContentLibrary.shared.story(week: w, ep: unlocked + 1)
        return EventTile(emoji: "📜", title: L10n.tr("home.67076c4d", "物語"), color: Theme.sky,
                         text: next.map { L10n.tr("home.2a5a5278", "下一话（第 {0} 话）：「{1}」", $0.ep, $0.title) } ?? L10n.tr("home.37112591", "本场景剧情已全部解锁"),
                         button: L10n.tr("home.ca41a1cd", "重温剧情"), enabled: true) { router.nav = .map }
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
    @State private var poke: [String: (Expr, Line)] = [:]
    @State private var selectedTicket: TownTicket?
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
        CGPoint(x: 0.26, y: 0.89), // 1 家庭：左下庭院住宅
        CGPoint(x: 0.20, y: 0.74), // 2 邻居：左岸下方民宅区
        CGPoint(x: 0.62, y: 0.30), // 3 学校：上方带操场的校园
        CGPoint(x: 0.24, y: 0.59), // 4 便利店：左岸商业街下方街角
        CGPoint(x: 0.22, y: 0.43), // 5 餐厅：左岸上方商店街入口
        CGPoint(x: 0.80, y: 0.59), // 6 役所：右侧市役所大楼
        CGPoint(x: 0.79, y: 0.41), // 7 公司：右侧上方办公建筑
        CGPoint(x: 0.52, y: 0.50), // 8 商场：中央河畔商业楼
        CGPoint(x: 0.79, y: 0.77), // 9 医院：右下河畔建筑群
    ]

    var body: some View {
        let lib = ContentLibrary.shared
        let cur = Planner.currentWeek
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AdaptiveRow {
                    PageTitle(.map, "言の葉町マップ")
                    Spacer()
                    HStack(spacing: 8) {
                        HUDChip { Text("🎫"); Text(L10n.tr("home.fe74ea2f", "徽章 {0}/{1}", TownLife.unlockedCount(), TownLife.tickets.count)) }
                        HUDChip { Text("🎓"); Text(L10n.tr("home.e02fcbba", "结业 {0}/{1}", store.state.bossCleared.count, lib.areas.count)) }
                    }
                }
                mapBoard(lib: lib, cur: cur)
                if let a = lib.areas.first(where: { $0.week == (selected ?? cur) }) {
                    areaInfo(a, cur: cur)
                }
                let selWeek = selected ?? cur
                let sceneEps = lib.stories(week: selWeek)
                let unlocked = store.state.unlockedStoryCount(for: selWeek)
                let unlockedEps = sceneEps.filter { $0.ep <= unlocked }
                let areaName = lib.area(week: selWeek)?.name ?? ""
                let selTint = Color(platform: Color.hex(HomeView.areaPalette(selWeek)[0]))
                CardBox(padding: compact ? 14 : 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        RibbonTitle(text: L10n.tr("home.659a839b", "📜 {0}剧情（{1}/{2}）", areaName, unlockedEps.count, sceneEps.count), color: selTint)
                        if unlockedEps.isEmpty {
                            Text(L10n.tr("home.630f8049", "在「{0}」完成今日关卡后，会逐步解锁这里的剧情。", areaName))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(unlockedEps) { ep in
                                Button { replay = ep } label: {
                                    HStack {
                                        Text(L10n.tr("home.11a9a6df", "第 {0} 話", ep.ep)).font(.caption.weight(.heavy)).foregroundStyle(.white)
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
                            if unlockedEps.count < sceneEps.count {
                                Text(L10n.tr("home.326e8fe4", "还有 {0} 话待解锁，继续在「{1}」学习即可解锁下一话。", sceneEps.count - unlockedEps.count, areaName))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .pagePadding()
        }
        .onAppear { TownLife.syncTickets() }
        .onChange(of: cur) { _, _ in selected = nil; selectedTicket = nil }
        .onChange(of: selected) { _, _ in selectedTicket = nil }
        .sheet(item: $replay) { ep in
            let epAccent = Theme.sceneColor(for: ep.week)
            StoryView(episode: ep, embedded: false, onClose: { replay = nil }) { replay = nil }
                .sheetFrame(width: 780, height: 560)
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
            let sceneTickets = TownLife.tickets.filter { $0.scene == a.week }
            HStack(spacing: 6) {
                ForEach(sceneTickets) { t in
                    let got = store.state.tickets[t.id] != nil
                    HStack(spacing: 3) {
                        Text(got ? t.emoji : "🔒")
                            .font(.system(size: 11))
                        Text(t.tier.label)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(got ? tint : .secondary)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(got ? tint.opacity(0.14) : GameColors.track.opacity(0.6)))
                    .opacity(got ? 1 : 0.65)
                }
                Spacer(minLength: 0)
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
        let pal = HomeView.areaPalette(a.week).map { Color(platform: Color.hex($0)) }
        let tint = pal[0]
        let host = Cast.host(scene: a.week)
        let sched = TownSchedule.status(for: host)
        let p = poke[host.id]
        let canBoss = unlocked && Planner.bossAvailable(week: a.week)
        let bossButton = Button {
            router.start(.boss(week: a.week), L10n.tr("home.01f6eda0", "结业考 · {0}", a.name)) { Planner.bossQuestions(week: a.week) }
        } label: { Label(cleared ? L10n.tr("home.aa6a0873", "再考一次") : L10n.tr("home.8777e4dc", "结业考"), systemImage: "graduationcap.fill").frame(maxWidth: compact ? .infinity : nil) }
        .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
        .disabled(!canBoss)
        .help(canBoss ? "" : L10n.tr("home.f839a920", "这个场景学到 40% 后开放结业考"))
        return VStack(alignment: .leading, spacing: 14) {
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
                        Text(L10n.tr("home.29395389", "结业考：{0}", a.boss)).font(.caption).foregroundStyle(.secondary)
                        if a.week != cur {
                            Button(L10n.tr("home.035047b6", "在这个场景学习")) {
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
            if unlocked {
                Divider()
                sceneBadgesSection(week: a.week, tint: tint)
                Divider()
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center, spacing: 12) {
                        Button { tapResident(host) } label: {
                            TownieAvatar(t: host, expr: p?.0 ?? .neutral, size: compact ? 68 : 78)
                        }
                        .buttonStyle(.gamePlain)
                        .help(L10n.tr("home.531280c2", "点击和 {0} 打招呼", host.name))

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(host.name).font(.custom(Theme.jpFont, size: 19).bold())
                                Text(host.zhName).font(.caption).foregroundStyle(.secondary)
                                Spacer(minLength: 4)
                                Text(sched.badge)
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(tint)
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Capsule().fill(tint.opacity(0.14)))
                            }
                            Text(host.role).font(.caption.weight(.semibold)).foregroundStyle(tint)
                            Text(host.bio)
                                .font(.callout)
                                .foregroundStyle(.primary.opacity(0.88))
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(L10n.tr("home.4e50fd70", "点一下头像，跟 {0} 打个招呼", host.name))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    if let p {
                        TownieSays(t: host, expr: p.0, line: p.1, showName: false, showAvatar: false, tail: .top, tailAt: compact ? 36 : 42)
                    }
                }
            }
        }
        .padding(compact ? 14 : 18)
        .background(GamePanelBackground(radius: 20))
        .padding(.bottom, 5)
        .id(a.week)
        .transition(.opacity.combined(with: .scale(scale: 0.97)))
    }

    @ViewBuilder
    func sceneBadgesSection(week: Int, tint: Color) -> some View {
        let list = TownLife.tickets.filter { $0.scene == week }
        let gotCount = list.filter { store.state.tickets[$0.id] != nil }.count
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(L10n.tr("home.12d578b7", "🎫 场景徽章"))
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(tint)
                Text("\(gotCount)/\(list.count)")
                    .font(.caption2.weight(.heavy).monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Text(L10n.tr("home.cdd65356", "点击查看详情"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                ForEach(list) { t in
                    let unlockedAt = store.state.tickets[t.id]
                    let got = unlockedAt != nil
                    let isSel = selectedTicket?.id == t.id
                    Button {
                        SFX.play(.tap)
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                            selectedTicket = isSel ? nil : t
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(got ? t.emoji : "🔒")
                                .font(.system(size: 16))
                                .grayscale(got ? 0 : 1)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(t.tier.label)
                                    .font(.caption.weight(.heavy))
                                    .foregroundStyle(got ? GameColors.ink : .secondary)
                                Text(got ? t.titleZh : t.tier.hint)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            if got {
                                SealStamp(text: t.tier.stamp, color: tint, size: 9)
                                    .rotationEffect(.degrees(-8))
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(got ? tint.opacity(isSel ? 0.18 : 0.09) : GameColors.tile.opacity(0.65))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(isSel ? tint : (got ? tint.opacity(0.42) : GameColors.rim), lineWidth: isSel ? 1.8 : 1)
                        )
                    }
                    .buttonStyle(.gamePlain)
                }
            }
            if let t = selectedTicket, t.scene == week {
                let unlockedAt = store.state.tickets[t.id]
                let got = unlockedAt != nil
                HStack(alignment: .center, spacing: 10) {
                    Text(got ? t.emoji : "🔒")
                        .font(.system(size: 26))
                        .frame(width: 40, height: 40)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(got ? tint.opacity(0.16) : GameColors.track.opacity(0.6)))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(got ? t.titleJa : "？？？")
                                .font(.custom(Theme.jpFont, size: 13.5).weight(.heavy))
                                .foregroundStyle(got ? GameColors.ink : .secondary)
                            if got {
                                Text("· \(t.titleZh)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            if let d = unlockedAt {
                                Text(d.formatted(date: .numeric, time: .omitted))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Text(got ? t.memo : t.tier.hint)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile.opacity(0.9)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(tint.opacity(0.35), lineWidth: 1))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    func tapResident(_ t: Townie) {
        SFX.play(.tap)
        let sched = TownSchedule.status(for: t)
        let pool: [(Expr, [Line])] = [(.happy, [sched.line]), (.happy, t.greet), (.excited, t.combo), (.happy, t.intro), (.happy, t.correct)].filter { !$0.1.isEmpty }
        guard let pick = pool.randomElement(), let l = pick.1.randomElement() else { return }
        withAnimation { poke[t.id] = (pick.0, l) }
        TownieVoice.shared.say(t, l)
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
                PageTitle(.yokai, L10n.tr("home.36d01b9a", "错题本"))
                Spacer()
                GameSegmented(selection: $tab, options: [
                    (L10n.tr("home.37be2be1", "待复习 {0}", store.activeYokai.count), 0),
                    (L10n.tr("home.d6a4b9f9", "已掌握 {0}", store.state.yokai.values.filter(\.sealed).count), 1),
                    (L10n.tr("home.75aad5d0", "答错记录 {0}", store.state.mistakes.count), 2),
                ])
                .adaptiveWidth(400)
                if tab == 0 {
                    Button(L10n.tr("home.14dbd7a7", "全部重练")) {
                        router.start(.practice("yokai"), L10n.tr("home.a583f6e4", "错题重练")) {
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
            Text(tab == 0 ? L10n.tr("home.d7660759", "答错的知识点会记在这里，连续答对 3 次就算掌握。点击某一项可以单独重练。")
                          : L10n.tr("home.283c0e1e", "已经掌握的错题。点击可以再复习一次。")).foregroundStyle(.secondary).readableShadow()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(200)), spacing: 12)], spacing: 12) {
                    ForEach(list) { y in
                        Button { fight(y) } label: { yokaiCard(y) }
                            .buttonStyle(.gamePlain)
                            .help(y.sealed ? L10n.tr("home.41eb5ca2", "再复习一次") : L10n.tr("home.16bb50fd", "单独重练这道错题"))
                    }
                }
                if list.isEmpty { Text(tab == 1 ? L10n.tr("home.30158cae", "还没有掌握的错题。") : L10n.tr("home.67aa6db0", "目前没有错题 ✨")).foregroundStyle(.secondary).readableShadow().padding() }
            }
        }
    }

    func yokaiCard(_ y: Yokai) -> some View {
        let band = y.sealed ? Color.gray : Color(platform: Color.hex([0x7A4FB5, 0xC8434B, 0x2F8F7B, 0x3E6EA8, 0xE07A3F][y.key.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % 5]))
        return VStack(alignment: .leading, spacing: 0) {
            // 卡头：类型 + 掌握进度
            HStack {
                Text(y.key.hasPrefix("g:") ? L10n.tr("questions.b3e49bde", "语法") : y.key.hasPrefix("k:") ? L10n.tr("wordBank.c06ce2d7", "汉字") : y.key.hasPrefix("v:") ? L10n.tr("userData.f36d707c", "词汇") : L10n.tr("home.bfd7c939", "题目"))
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
                if !y.lastWrong.isEmpty { Text(L10n.tr("home.0efeb983", "你曾答：{0}", y.lastWrong)).font(.caption).foregroundStyle(.red.opacity(0.8)).lineLimit(1) }
                HStack {
                    Spacer()
                    Label(y.sealed ? L10n.tr("home.09703f32", "复习") : L10n.tr("home.d893ef27", "重练"), systemImage: y.sealed ? "arrow.clockwise" : "bolt.fill")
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
                SealStamp(text: L10n.tr("home.1323b7fc", "掌握")).rotationEffect(.degrees(-14)).offset(x: 30, y: 4)
            }
        }
        .padding(.bottom, 4)
        .contentShape(Rectangle())
    }

    /// 单独重练一道错题：同一个知识点出 3 道不同题型
    func fight(_ y: Yokai) {
        let key = y.key
        let n = y.sealed ? 1 : max(1, 3 - y.hits)
        router.start(.practice("yokai"), L10n.tr("home.2334982e", "重练「{0}」", y.name)) {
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
                Picker(L10n.tr("home.ed9f6d4d", "类别"), selection: $skillFilter) {
                    Text(L10n.tr("kotonohaApp.778fc8f9", "全部")).tag(Skill?.none)
                    ForEach(Skill.allCases) { s in Text(s.label).tag(Skill?.some(s)) }
                }.adaptiveWidth(160)
                Text(L10n.tr("home.c3ba901c", "共 {0} 条", list.count)).foregroundStyle(.secondary).readableShadow()
                Spacer()
                if !selected.isEmpty {
                    Button(L10n.tr("home.217858ce", "重做选中的 {0} 题", selected.count)) { redo(list.filter { selected.contains($0.id) }) }
                    Button(role: .destructive) { store.deleteMistakes(selected); selected = [] } label: { Label(L10n.tr("home.42b7a0e0", "删除选中"), systemImage: "trash") }
                } else {
                    Button(L10n.tr("home.23821756", "重做最近 20 题")) { redo(Array(list.prefix(20))) }.disabled(list.isEmpty)
                }
                Button(L10n.tr("home.fb540492", "清空全部")) { confirmClear = true }.disabled(all.isEmpty)
            }
            Text(L10n.tr("home.f07d3c8c", "答错或点了「显示答案」的题都会记在这里（模考除外）。勾选后可删除或重做；重做答对不会自动删除，确认掌握后手动删掉即可。"))
                .font(.callout).foregroundStyle(.secondary).readableShadow()
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(list) { m in mistakeRow(m) }
                }
                if list.isEmpty { Text(L10n.tr("home.f7ca53fd", "还没有错题记录 ✨")).foregroundStyle(.secondary).readableShadow().padding() }
            }
        }
        .confirmationDialog(L10n.tr("home.6d352dab", "清空全部 {0} 条错题记录？", all.count), isPresented: $confirmClear) {
            Button(L10n.tr("home.84fcd70d", "清空"), role: .destructive) { store.deleteMistakes(Set(all.map(\.id))); selected = [] }
        } message: { Text(L10n.tr("home.8c6202fb", "删除后无法恢复。待复习的错题不受影响。")) }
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
                        if m.count > 1 { Text(L10n.tr("home.f31efade", "错 {0} 次", m.count)).font(.caption.bold()).foregroundStyle(.red) }
                        if m.revealed { Text(L10n.tr("home.4e110338", "看了答案")).font(.caption).foregroundStyle(.orange) }
                        Spacer()
                        Text(m.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                    }
                    if m.audio.isEmpty || m.kind != "listen" {
                        JPText(text: m.prompt, size: 18, furigana: false)
                    } else { Text(L10n.tr("home.5ed9df10", "🎧 听力题：{0}", m.prompt)).font(.callout) }
                    if !m.subPrompt.isEmpty {
                        Text(m.subPrompt).font(.callout).foregroundStyle(.secondary).lineLimit(open ? nil : 2)
                    }
                    HStack(alignment: .top) {
                        Text(L10n.tr("home.4e022c0c", "正确答案")).font(.caption).foregroundStyle(.secondary).frame(width: 56, alignment: .leading)
                        Text(m.correct).font(.custom(Theme.jpFont, size: 16)).foregroundStyle(.green).textSelection(.enabled)
                    }
                    HStack(alignment: .top) {
                        Text(L10n.tr("home.056c409e", "你的答案")).font(.caption).foregroundStyle(.secondary).frame(width: 56, alignment: .leading)
                        Text(m.yourAnswer.isEmpty ? "—" : m.yourAnswer).font(.custom(Theme.jpFont, size: 16)).foregroundStyle(.red.opacity(0.85))
                    }
                    if open && !m.explanation.isEmpty {
                        Divider()
                        Text(m.explanation).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    HStack {
                        if !m.explanation.isEmpty || m.subPrompt.count > 60 {
                            Button(open ? L10n.tr("home.5d581564", "收起") : L10n.tr("home.c4de8796", "展开解析")) { toggle(&expanded, m.id) }.buttonStyle(.gameLink)
                        }
                        Spacer()
                        Button(L10n.tr("home.1238f0d3", "重做")) { redo([m]) }.buttonStyle(.gameLink)
                        Button(role: .destructive) { store.deleteMistakes([m.id]); selected.remove(m.id) } label: { Image(systemName: "trash") }
                            .buttonStyle(.gameLink).help(L10n.tr("home.271ada32", "删除这条记录"))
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
        router.start(.practice(L10n.tr("home.16bfa933", "错题重做")), L10n.tr("home.16bfa933", "错题重做")) { ms.map { .question(Question(record: $0)) } }
    }
}

// MARK: - 场景选择：自动轮换 + 9 个生活场景（双行网格一览）

struct ScenePicker: View {
    @EnvironmentObject var store: UserStore
    @ObservedObject private var plan = LessonPlan.shared
    @Environment(\.isCompact) private var compact

    var body: some View {
        let cur = Planner.currentWeek
        let auto = store.state.settings.scene == 0
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: compact ? 2 : 5)

        let grid = LazyVGrid(columns: cols, spacing: 10) {
            autoTile(on: auto).id(0)
            ForEach(1...Planner.sceneCount, id: \.self) { w in
                tile(w, selected: !auto && w == cur).id(w)
            }
        }
        .padding(2)

        if compact {
            ScrollView(showsIndicators: false) {
                grid
            }
        } else {
            grid
        }
    }

    /// 自动轮换：放在首位，选中时高亮描边 + 勾选角标
    func autoTile(on: Bool) -> some View {
        Button { choose(0) } label: {
            VStack(spacing: 5) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 28, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                Text(L10n.tr("home.362f4bbc", "自动轮换"))
                    .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(on ? L10n.tr("cloudSync.d78cde07", "已开启") : L10n.tr("home.508cad4c", "点此开启"))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 118)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(on ? Theme.accent : GameColors.tile.opacity(0.75))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(on ? Color.white : GameColors.rim, lineWidth: on ? 3 : 1.2)
            )
            .overlay(alignment: .topTrailing) {
                if on {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.gold, .white)
                        .padding(7)
                }
            }
        }
        .buttonStyle(.gamePlain)
        .help(L10n.tr("home.6dd2add6", "按学习进度自动选择还没学完的场景"))
    }

    func tile(_ w: Int, selected: Bool) -> some View {
        let a = ContentLibrary.shared.area(week: w)
        let h = Cast.host(scene: w)
        let pal = HomeView.areaPalette(w).map { Color(platform: Color.hex($0)) }
        let pct = Planner.sceneProgress(w)
        return Button { choose(w) } label: {
            VStack(spacing: 4) {
                TownieAvatar(t: h, expr: selected ? .happy : .neutral, size: 46, animated: false)
                Text("\(a?.emoji ?? "") \(a?.name ?? "")")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(h.name)
                    .font(.custom(Theme.jpFont, size: 11))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
                GameBar(value: pct, height: 5)
                    .tint(.white)
                    .padding(.horizontal, 6)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .frame(height: 118)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(pal[0])
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(selected ? Color.white : .clear, lineWidth: 3)
            )
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.gold, .white)
                        .padding(7)
                }
            }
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
