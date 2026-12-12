import SwiftUI
import UserNotifications

enum NavItem: String, CaseIterable, Identifiable, Hashable {
    case home, map, mock, yokai, vocab, grammar, readingLib, tadoku, wordDrill, sentenceDrill, particles, listening, translate, notebook, stats, settings
    var id: String { rawValue }
    var label: String {
        switch self {
        case .home: return L10n.tr("root.homeTab", "今日")
        case .map: return L10n.tr("root.288e4de1", "场景地图")
        case .yokai: return L10n.tr("home.36d01b9a", "错题本")
        case .vocab: return L10n.tr("library.3a54411e", "词汇本")
        case .grammar: return L10n.tr("root.3a76990f", "语法辞典")
        case .readingLib: return L10n.tr("library.bafdde9a", "阅读训练")
        case .tadoku: return L10n.tr("root.01915b0e", "多读")
        case .wordDrill: return L10n.tr("drill.c6666c76", "记单词")
        case .sentenceDrill: return L10n.tr("drill.c802b5d0", "排列句子")
        case .particles: return L10n.tr("extra.937cb75d", "格助词")
        case .listening: return L10n.tr("library.86107ccf", "听力训练")
        case .translate: return L10n.tr("root.81dedddd", "翻译工坊")
        case .mock: return L10n.tr("root.4fe8959a", "JLPT 模考")
        case .notebook: return L10n.tr("notebook.favoritesTitle", "收藏本")
        case .stats: return L10n.tr("practice.158430f2", "学习统计")
        case .settings: return L10n.tr("root.7debf9cb", "设置")
        }
    }
    var icon: String {
        switch self {
        case .home: return "sun.max.fill"
        case .map: return "map.fill"
        case .yokai: return "exclamationmark.bubble.fill"
        case .vocab: return "book.closed.fill"
        case .grammar: return "text.book.closed.fill"
        case .readingLib: return "doc.richtext.fill"
        case .tadoku: return "books.vertical.fill"
        case .wordDrill: return "rectangle.on.rectangle.angled"
        case .sentenceDrill: return "arrow.left.arrow.right.square"
        case .particles: return "character.cursor.ibeam"
        case .listening: return "headphones"
        case .translate: return "character.bubble.fill"
        case .mock: return "graduationcap.fill"
        case .notebook: return "star.fill"
        case .stats: return "chart.xyaxis.line"
        case .settings: return "gearshape.fill"
        }
    }
    static let sections: [(String, [NavItem])] = [
        (L10n.tr("root.6e73c986", "每日闯关"), [.home, .map, .yokai]),
        (L10n.tr("root.68e16b6c", "资料库"), [.vocab, .grammar]),
        (L10n.tr("root.888168ac", "专项训练"), [.wordDrill, .sentenceDrill, .particles, .readingLib, .tadoku, .listening, .translate]),
        (L10n.tr("root.0aa84966", "模拟考试"), [.mock]),
        (L10n.tr("root.a82c993d", "我的"), [.notebook, .stats, .settings]),
    ]
}

/// 连胜火焰弹框状态（点击查看提示 / 做完题连胜增长庆祝动画）
struct StreakModalState: Identifiable, Equatable {
    let id = UUID()
    let fromStreak: Int
    let toStreak: Int
    let celebrating: Bool
}

/// 升级庆祝动画状态（回到主界面时从 Lv 1 攀升至当前等级并飞向左上角）
struct LevelUpCelebrationState: Identifiable, Equatable {
    let id = UUID()
    let fromLevel: Int
    let toLevel: Int
}

/// 全局会话路由（学习会话以全屏覆盖方式进入）
@MainActor
final class Router: ObservableObject {
    static let shared = Router()
    @Published var nav: NavItem = .home
    @Published var session: ActiveSession? {
        didSet { if session == nil { LessonPlan.shared.invalidate() } }
    }
    /// 模考会话（与普通学习会话一样在当前窗口内覆盖绘制）
    @Published var mockExam: MockRunner.Exam?
    /// 非 nil 时在主窗口上显示转圈和这段文字
    @Published var loading: String?
    /// 连胜火焰弹框
    @Published var streakModal: StreakModalState?
    /// 等级与经验详情弹框
    @Published var showLevelModal = false
    /// 升级庆祝全屏动画
    @Published var levelUpModal: LevelUpCelebrationState?
    /// 升级徽章飞回左上角后触发 HUD 弹跳与发光脉冲
    @Published var levelBadgePulse = UUID()
    /// 升级徽章落位后在左上角胶囊下方短暂提示「可点击查看详情」
    @Published var levelBadgeHint = false
    /// 触发今日页滚动到最顶部
    @Published var homeScrollTop = UUID()

    private var hintHideTask: Task<Void, Never>?

    func showStreakInfo(_ streak: Int) {
        SFX.play(.tap)
        streakModal = StreakModalState(fromStreak: streak, toStreak: streak, celebrating: false)
    }

    func showLevelInfo() {
        SFX.play(.tap)
        levelBadgeHint = false
        hintHideTask?.cancel()
        showLevelModal = true
    }

    func pulseLevelBadge() {
        levelBadgePulse = UUID()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
            levelBadgeHint = true
        }
        hintHideTask?.cancel()
        hintHideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) {
                levelBadgeHint = false
            }
        }
    }

    func previewLevelUp(to level: Int) {
        let target = max(2, level)
        levelUpModal = LevelUpCelebrationState(fromLevel: max(1, target - 1), toLevel: target)
    }

    /// 先显示转圈、让界面刷新，再执行可能较慢的准备工作，完成后交给 then
    func load<T>(_ message: String, build: @escaping () -> T, then: @escaping (T) -> Void) {
        guard loading == nil else { return }
        loading = message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 60_000_000)   // 让转圈先画出来
            let r = build()
            self.loading = nil
            then(r)
        }
    }

    /// 准备题目后进入学习会话
    func start(_ mode: SessionMode, _ title: String, build: @escaping () -> [SessionStep]) {
        load(L10n.tr("root.8c82abef", "正在准备「{0}」…", title), build: build) { steps in
            guard !steps.isEmpty else { return }
            self.session = ActiveSession(mode: mode, title: title, steps: steps)
        }
    }
}

struct ActiveSession: Identifiable {
    let id = UUID()
    let mode: SessionMode
    let title: String
    let steps: [SessionStep]
}

struct RootView: View {
    @EnvironmentObject var store: UserStore
    @ObservedObject private var router = Router.shared
    @State private var askGoal = false
    /// 记录上次在主界面看到的连胜天数，做完题回到主界面时若增加则触发庆祝动画
    @State private var lastStreak: Int?
    /// 记录上次在主界面看到的等级，升级后回到主界面时触发炫酷升级动画
    @State private var lastLevel: Int?
    /// 若连胜弹框正在展示，先暂存升级动画，等连胜弹框关闭后自动衔接播放
    @State private var pendingLevelUp: LevelUpCelebrationState?
    /// 调试：-resultDemo 用假数据预览结算页（不写入学习记录）
    @State private var resultDemo = false
    /// 调试：-lightningDemo 预览守关妖怪、波次横幅和闪电挑战（不写入学习记录）
    @State private var lightningDemo = false

    @Environment(\.isCompact) private var compact

    var body: some View {
        Group {
            if compact {
                // 手机：顶部资源栏 + 页面 + 底部标签栏
                VStack(spacing: 0) {
                    GameHUD()
                    page
                    GameTabBar(badge: badge)
                        .zIndex(3)
                }
            } else {
                HStack(spacing: 0) {
                    GameSidebar(badge: badge)
                        .frame(width: 232)
                    VStack(spacing: 0) {
                        GameHUD()
                        page
                    }
                }
            }
        }
        .background {
            if router.nav == .home && store.state.placementDone {
                SceneBackdrop(scene: Planner.currentWeek)
            } else {
                GameBackdrop()
            }
        }
        .fontDesign(.rounded)
        .tint(Theme.accent)
        .environment(\.glassOpacity, store.state.settings.glassOpacity)
        .environment(\.lowPowerAppearance, store.state.settings.lowPowerAppearance)
        .environment(\.sceneAccent, Theme.accent)
        .animation(.easeInOut(duration: 0.35), value: Planner.currentWeek)
        .buttonStyle(.gameSecondary)
        .progressViewStyle(GameProgressStyle())
        .toggleStyle(GameToggleStyle())
        .environmentObject(router)
        .overlay {
            if askGoal && router.session == nil && router.mockExam == nil {
                ZStack {
                    Color.black.opacity(0.35).ignoresSafeArea()
                    DailyGoalSheet { askGoal = false }
                        .background(GamePanelBackground(radius: 22))
                        .shadow(color: .black.opacity(0.3), radius: 20)
                }
                .transition(.opacity)
            }
        }
        .overlay {
            if let msg = router.loading {
                ZStack {
                    Color.black.opacity(0.12).ignoresSafeArea()
                    VStack(spacing: 12) {
                        Spinner(size: 32)
                        Text(msg).font(.callout).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 28).padding(.vertical, 22)
                    .background(GamePanelBackground(radius: 18))
                    .shadow(color: .black.opacity(0.25), radius: 12)
                }
                .transition(.opacity)
            }
        }
        .overlay {
            if let modal = router.streakModal, router.session == nil && router.mockExam == nil {
                StreakModalView(
                    fromStreak: modal.fromStreak,
                    toStreak: modal.toStreak,
                    celebrating: modal.celebrating,
                    close: { router.streakModal = nil },
                    goStudy: router.nav == .home ? nil : { router.nav = .home }
                )
                .id(modal.id)
                .zIndex(50)
            }
        }
        .overlay {
            if router.showLevelModal && router.session == nil && router.mockExam == nil {
                LevelDetailModalView(close: { router.showLevelModal = false })
                    .zIndex(50)
            }
        }
        .overlayPreferenceValue(LevelBadgeAnchorKey.self) { anchor in
            GeometryReader { geo in
                if let modal = router.levelUpModal, router.session == nil && router.mockExam == nil {
                    let rect = anchor.map { geo[$0] }
                    LevelUpCelebrationView(
                        fromLevel: modal.fromLevel,
                        toLevel: modal.toLevel,
                        targetRect: rect,
                        onDocked: { router.pulseLevelBadge() },
                        onFinish: { router.levelUpModal = nil }
                    )
                    .id(modal.id)
                }
            }
            .ignoresSafeArea()
        }
        .onAppear {
            lastStreak = store.state.streak
            lastLevel = store.level
            CloudSync.shared.start()
            QuestionReporter.shared.flushPendingIfNeeded()
            WidgetBridge.sync()
            syncAppBadge()
            DispatchQueue.main.async { checkDailyGoal()
            #if DEBUG
            // 调试：-forceDark / -forceLight 强制外观，方便检查两种配色
            #if os(macOS)
            if CommandLine.arguments.contains("-forceDark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
            if CommandLine.arguments.contains("-forceLight") { NSApp.appearance = NSAppearance(named: .aqua) }
            IconSheet.renderIfRequested()
            #endif
            // 调试：-nav <页面> 直接打开某一页；-skipPlacement 跳过入学诊断
            let args = CommandLine.arguments
            if args.contains("-skipPlacement") && !store.state.placementDone { store.update { $0.placementDone = true; $0.minutesAskedDay = UserStore.todayKey } }
            if let i = args.firstIndex(of: "-nav"), i + 1 < args.count, let item = NavItem(rawValue: args[i + 1]) { router.nav = item }
            if CommandLine.arguments.contains("-resultDemo") { resultDemo = true }
            if CommandLine.arguments.contains("-lightningDemo") { lightningDemo = true }
            // 调试：-questionDemo 直接打开几道单词题，检查答题页排版
            if CommandLine.arguments.contains("-questionDemo") {
                let qs = ContentLibrary.shared.vocab.prefix(40).shuffled().prefix(4).compactMap { Planner.question(for: $0.key) }
                router.session = ActiveSession(mode: .lesson(.words), title: L10n.tr("root.e752dd7e", "答题演示"), steps: qs.map { .question($0) })
            }
            // 调试：-lessonResultDemo 用空关卡直接进入带场景背景的结算画面
            if CommandLine.arguments.contains("-lessonResultDemo") { router.session = ActiveSession(mode: .lesson(.translate), title: L10n.tr("root.43a61351", "翻訳工房 1"), steps: []) }
            SpeakingCoach.selfTestIfRequested()
            StateMerge.selfTestIfRequested()
            AvatarSheet.renderIfRequested()
            SpeechAudit.runIfRequested()
            if CommandLine.arguments.contains("-speakDemo") {
                let vs = ContentLibrary.shared.vocab.filter { !$0.exJa.isEmpty && $0.exJa.count <= 30 }.shuffled().prefix(2)
                let qs = vs.map { QuestionFactory.speak($0.exJa, zh: $0.exZh, skill: .vocab, key: nil, title: L10n.tr("planner.29d8eab7", "口语 · 读句子"), explanation: $0.word) }
                router.session = ActiveSession(mode: .lesson(.words), title: L10n.tr("root.0bd4070b", "口语演示"), steps: qs.map { .question($0) })
            }
            #endif
        } }
        .onReceive(NotificationCenter.default.publisher(for: appWillResignActive)) { _ in
            CloudSync.shared.pushNow()
            WidgetBridge.sync()
            syncAppBadge()
        }
        .onReceive(NotificationCenter.default.publisher(for: appDidBecomeActive)) { _ in
            CloudSync.shared.pull()
            QuestionReporter.shared.flushPendingIfNeeded()
            WidgetBridge.sync()
            checkDailyGoal()
            syncAppBadge()
        }
        .onChange(of: store.revision) { _, _ in syncAppBadge() }
        .onChange(of: store.state.streak) { old, new in
            // 学习会话进行中不打断，等回到主界面时再统一弹庆祝动画
            guard router.session == nil else { return }
            let prev = lastStreak ?? old
            lastStreak = new
            if new > prev { triggerStreakCelebration(from: prev, to: new) }
        }
        .onChange(of: store.level) { old, new in
            guard router.session == nil && router.mockExam == nil else { return }
            let prev = lastLevel ?? old
            lastLevel = new
            // 开发模式下在等级详情弹窗内手动切换等级时不打断弹窗
            guard !router.showLevelModal else { return }
            if new > prev { scheduleLevelUpCelebration(from: prev, to: new) }
        }
        .onChange(of: router.session == nil) { _, idle in
            guard idle else { return }
            WidgetBridge.sync()
            syncAppBadge()
            let prevS = lastStreak ?? store.state.streak
            let curS = store.state.streak
            lastStreak = curS
            let streakUp = curS > prevS
            if streakUp { triggerStreakCelebration(from: prevS, to: curS) }

            let prevL = lastLevel ?? store.level
            let curL = store.level
            lastLevel = curL
            if curL > prevL {
                if streakUp || router.streakModal != nil {
                    pendingLevelUp = LevelUpCelebrationState(fromLevel: prevL, toLevel: curL)
                } else {
                    scheduleLevelUpCelebration(from: prevL, to: curL)
                }
            }
        }
        .onChange(of: router.mockExam == nil) { _, idle in
            guard idle else { return }
            let prevL = lastLevel ?? store.level
            let curL = store.level
            lastLevel = curL
            if curL > prevL { scheduleLevelUpCelebration(from: prevL, to: curL) }
        }
        .onChange(of: router.streakModal == nil) { _, closed in
            guard closed, let pending = pendingLevelUp else { return }
            pendingLevelUp = nil
            scheduleLevelUpCelebration(from: pending.fromLevel, to: pending.toLevel, delay: 0.25)
        }
        #if DEBUG
        .sheet(isPresented: $lightningDemo) {
            VStack(spacing: 16) {
                GuardianBar(name: L10n.tr("root.613d6efd", "重点难点"), emoji: "📌", hp: 3, maxHP: 5, hearts: 2, fled: false)
                LightningRound(pool: Array(ContentLibrary.shared.vocab.prefix(30))) { _, _, _ in lightningDemo = false }
                    .padding(26).background(GamePanelBackground(radius: 24))
            }
            .padding(28)
            .sheetFrame(width: 760, height: 640)
            .background(GameBackdrop())
            .overlay { WaveBanner(info: WaveBannerInfo(title: "WAVE 2 CLEAR!", sub: "🎁 💰 +25 XP", next: L10n.tr("root.65e1a477", "📌 难点检验「重点难点」开始！"), color: .red)) }
            .fontDesign(.rounded).tint(Theme.accent).buttonStyle(.gameSecondary)
        }
        #endif
        .sheet(isPresented: $resultDemo) {
            ScrollView {
                LessonResultView(kind: .words, title: "結算デモ", stars: 3, correct: 12, answered: 12, xp: 180, bestCombo: 12,
                                 sealed: [], seconds: 245, next: nil, dayDone: false, streakExtended: false, milestone: false,
                                 rankBefore: 0, rankAfter: 0, events: MotivationEvents(), host: Cast.kotone, affinityUp: nil,
                                 close: { resultDemo = false }, startNext: { _ in })
                .padding(28)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
            .background(GameBackdrop())
            .fontDesign(.rounded)
            .tint(Theme.accent)
            .buttonStyle(.gameSecondary)
            .sheetFrame(width: 900, height: 720)
        }
        .sessionCover(item: $router.session) { s in
            SessionView(session: s)
                .id(s.id)   // 换下一关时重置整个会话状态
                .environmentObject(router)
                .environment(\.glassOpacity, store.state.settings.glassOpacity)
                .environment(\.lowPowerAppearance, store.state.settings.lowPowerAppearance)
                .environment(\.sceneAccent, Theme.accent)
                .fontDesign(.rounded)
                .tint(Theme.accent)
                .buttonStyle(.gameSecondary)
                .progressViewStyle(GameProgressStyle())
                .toggleStyle(GameToggleStyle())
        }
        .sessionCover(item: $router.mockExam) { e in
            MockRunner(exam: e) { rec in
                if let rec {
                    store.update {
                        $0.mocks.append(rec)
                        if let p = rec.paper { let k = MockRecord.paperKey(p, level: rec.jlpt); $0.paperResults[k] = max($0.paperResults[k] ?? 0, rec.total) }
                    }
                }
                router.mockExam = nil
            }
            .id(e.id)
            .environmentObject(router)
            .environment(\.glassOpacity, store.state.settings.glassOpacity)
            .environment(\.lowPowerAppearance, store.state.settings.lowPowerAppearance)
            .environment(\.sceneAccent, Theme.accent)
            .fontDesign(.rounded)
            .tint(Theme.accent)
            .buttonStyle(.gameSecondary)
            .progressViewStyle(GameProgressStyle())
            .toggleStyle(GameToggleStyle())
        }
    }

    /// 连胜天数增加后回到主界面：稍等过场收起再弹出炫酷增长动画
    func triggerStreakCelebration(from: Int, to: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
            guard router.session == nil else { return }
            router.streakModal = StreakModalState(fromStreak: from, toStreak: to, celebrating: true)
        }
    }

    /// 升级后回到主界面：稍等过场收起再播放从 Lv 1 攀升至当前等级并飞向左上角的动画
    func scheduleLevelUpCelebration(from: Int, to: Int, delay: Double = 0.42) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard router.session == nil && router.mockExam == nil else { return }
            if router.streakModal != nil {
                pendingLevelUp = LevelUpCelebrationState(fromLevel: from, toLevel: to)
                return
            }
            router.levelUpModal = LevelUpCelebrationState(fromLevel: from, toLevel: to)
        }
    }

    /// 每天第一次打开（或跨天后回到 App）时询问今天学多久；入学诊断前、学习会话中不打扰
    func checkDailyGoal() {
        guard store.state.placementDone, router.session == nil, !askGoal,
              store.state.minutesAskedDay != UserStore.todayKey else { return }
        askGoal = true
    }

    /// 当前页面（切换时一团云飘过）
    var page: some View {
            Group {
                switch router.nav {
                case .home:
                    if store.state.placementDone { HomeView() }
                    else if compact { ScrollView { WelcomeView() } }
                    else { ScrollView { WelcomeView().frame(maxWidth: 680).frame(maxWidth: .infinity) } }
                case .map: TownMapView()
                case .yokai: YokaiView()
                case .vocab: VocabLibraryView()
                case .grammar: GrammarDictView()
                case .readingLib: ReadingLibraryView()
                case .tadoku: TadokuView()
                case .wordDrill: WordDrillView()
                case .sentenceDrill: SentenceDrillView()
                case .particles: ParticleDrillView()
                case .listening: ListeningCenterView()
                case .translate: TranslateWorkshopView()
                case .mock: MockExamView()
                case .notebook: NotebookView()
                case .stats: StatsView()
                case .settings: SettingsView().gamePanelList().pagePadding(20)
                }
            }
            .id(router.nav)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 24)).animation(.easeOut(duration: 0.3).delay(0.16)),
                                    removal: .opacity.animation(.easeIn(duration: 0.12))))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // 切换页面时一团云飘过，盖住页面替换的瞬间
            .overlay { CloudWipe().id(router.nav) }
            .clipped()
    }

    func badge(_ i: NavItem) -> Int {
        switch i {
        case .yokai: return store.activeYokai.count
        case .home: return Planner.dueKeys().count
        default: return 0
        }
    }

    /// 把导航栏上的角标数字相加后同步到 App 图标角标
    func syncAppBadge() {
        let total = badge(.home) + badge(.yokai)
        #if os(iOS)
        UNUserNotificationCenter.current().requestAuthorization(options: [.badge]) { _, _ in
            Task { @MainActor in
                try? await UNUserNotificationCenter.current().setBadgeCount(total)
            }
        }
        #elseif os(macOS)
        NSApp.dockTile.badgeLabel = total > 0 ? "\(total)" : nil
        #endif
    }
}

// MARK: - 游戏菜单（左侧）

extension NavItem {
    /// 选中高亮色统一跟随当前场景主题色
    @MainActor
    var color: Color { Theme.accent }
}

struct GameSidebar: View {
    let badge: (NavItem) -> Int
    @EnvironmentObject var store: UserStore
    @ObservedObject private var router = Router.shared

    var body: some View {
        VStack(spacing: 0) {
            // 标志
            VStack(spacing: 2) {
                Text("言の葉町")
                    .font(.custom(Theme.jpFont, size: 26).weight(.heavy))
                    .foregroundStyle(GameColors.ink)
                Text(L10n.tr("root.a2ce89d7", "KOTONOHA TOWN · {0}篇", ContentLibrary.shared.area(week: Planner.currentWeek)?.name ?? ""))
                    .font(.system(size: 10, weight: .heavy, design: .rounded)).tracking(1.5)
                    .foregroundStyle(Theme.gold)
            }
            .padding(.top, 34).padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(NavItem.sections, id: \.0) { sec in
                        HStack(spacing: 6) {
                            Text("✦").foregroundStyle(Theme.gold)
                            Text(sec.0).foregroundStyle(GameColors.ink.opacity(0.45))
                            Rectangle().fill(GameColors.rim).frame(height: 1)
                        }
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .padding(.top, 12).padding(.bottom, 2).padding(.horizontal, 6)
                        ForEach(sec.1) { item in
                            GameMenuRow(item: item, badge: badge(item), selected: router.nav == item) {
                                if router.nav == item {
                                    if item == .home {
                                        SFX.play(.tap)
                                        router.homeScrollTop = UUID()
                                    }
                                    return
                                }
                                SFX.play(.flip)
                                withAnimation(.easeOut(duration: 0.15)) { router.nav = item }
                            }
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.bottom, 16)
            }
        }
        .background {
            GlassShape(shape: Rectangle())
                .ignoresSafeArea()
        }
    }
}

struct GameMenuRow: View {
    let item: NavItem
    let badge: Int
    let selected: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                NavIcon(item, size: 22)
                    .frame(width: 32, height: 30)
                    .background {
                        if !selected {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(GameColors.tile.opacity(0.75))
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(GameColors.rim.opacity(0.7), lineWidth: 0.8))
                        }
                    }
                Text(item.label)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(selected ? AnyShapeStyle(Color.white) : AnyShapeStyle(GameColors.ink.opacity(0.8)))
                Spacer(minLength: 4)
                if badge > 0 {
                    Text("\(badge)")
                        .font(.system(size: 11, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.accent))
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if selected {
                    GameTile(color: item.color, radius: 12, lip: 4)
                } else if hover {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile)
                }
            }
            .scaleEffect(hover && !selected ? 1.02 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.gamePlain)
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hover = h } }
        .accessibilityLabel(item.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - 顶部栏（等级、当前场景、连续学习天数）

struct GameHUD: View {
    @EnvironmentObject var store: UserStore
    @Environment(\.isCompact) private var compact
    @ObservedObject private var router = Router.shared
    @State private var xpPop: (n: Int, id: UUID)?
    @State private var barGlow = false
    @State private var lastXP: Int?
    @State private var levelHover = false
    @State private var dockBounce = false
    @State private var dockGlow = false

    var body: some View {
        let xp = store.xpForNext
        let studied = store.state.lastStudyDay == UserStore.todayKey
        let voiceOn = store.state.settings.voiceOn

        let levelBadge = Group {
            if compact {
                LevelPill(level: Planner.learnerLevel)
            } else {
                HUDChip {
                    LevelPill(level: Planner.learnerLevel)
                    Text(L10n.tr("root.1ee584e5", "当前等级"))
                }
            }
        }
        .help(L10n.tr("root.ca754093", "当前等级 N{0}", Planner.learnerLevel))
        .accessibilityLabel(L10n.tr("root.ca754093", "当前等级 N{0}", Planner.learnerLevel))

        let streakChip = Button { router.showStreakInfo(store.state.streak) } label: {
            HUDChip {
                if studied {
                    AnimatedFlame(size: compact ? 13 : 15, hot: store.state.streak >= 7)
                } else {
                    Text("🔥").grayscale(0.9)
                }
                Text("\(store.state.streak)").foregroundStyle(studied ? .orange : .secondary).contentTransition(.numericText(value: Double(store.state.streak)))
            }
        }
        .buttonStyle(.gamePlain)
        .help(studied ? L10n.tr("root.e73e9840", "连续学习天数（今天已完成）· 点击查看详情") : L10n.tr("root.db3b4f14", "连续学习天数：今天还没学 · 点击查看详情"))

        let voiceButton = Button {
            let next = !voiceOn
            store.update { $0.settings.voiceOn = next }
            if !next {
                SpeechService.shared.stop()
                TownieVoice.shared.stop()
            } else {
                Listening.clearSnooze()
                SFX.play(.tap)
            }
            SpeechService.shared.objectWillChange.send()
            LessonPlan.shared.invalidate()
            LessonPlan.shared.rebuildNow()
        } label: {
            if compact {
                Image(systemName: voiceOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(voiceOn ? Theme.matcha : .secondary)
                    .frame(width: 46, height: 46)
                    .background {
                        GlassShape(shape: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: 0.5)
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                HUDChip {
                    Image(systemName: voiceOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .foregroundStyle(voiceOn ? Theme.matcha : .secondary)
                }
            }
        }
        .buttonStyle(.gamePlain)
        .help(voiceOn ? L10n.tr("root.431456ca", "点击关闭语音（静音，且不再出现听力和语音题）") : L10n.tr("root.d434549f", "当前已静音，点击开启语音与听力/语音题"))
        .accessibilityLabel(voiceOn ? L10n.tr("root.55adcff1", "关闭语音") : L10n.tr("library.2627e9c3", "开启语音"))

        let compactStreak = Button { router.showStreakInfo(store.state.streak) } label: {
            HStack(spacing: 2) {
                if studied {
                    AnimatedFlame(size: 12, hot: store.state.streak >= 7)
                } else {
                    Text("🔥").font(.system(size: 11)).grayscale(0.9)
                }
                Text("\(store.state.streak)")
                    .font(.system(size: 11, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(studied ? .orange : .secondary)
                    .contentTransition(.numericText(value: Double(store.state.streak)))
            }
            .fixedSize()
            .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.gamePlain)
        .help(studied ? L10n.tr("root.e73e9840", "连续学习天数（今天已完成）· 点击查看详情") : L10n.tr("root.db3b4f14", "连续学习天数：今天还没学 · 点击查看详情"))

        HStack(alignment: .center, spacing: compact ? 8 : 10) {
            // 等级徽章 + 经验条
            HStack(spacing: compact ? 8 : 10) {
                LevelTierBadge(tier: store.currentTier, level: store.level, size: 38)
                    .anchorPreference(key: LevelBadgeAnchorKey.self, value: .bounds) { $0 }
                VStack(alignment: .leading, spacing: compact ? 4 : 3) {
                    HStack(spacing: 4) {
                        Text(store.levelTitle)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundStyle(GameColors.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if compact {
                            levelBadge
                            compactStreak
                        }
                        Spacer(minLength: 2)
                        Text(compact ? "\(xp.cur)/\(xp.need)" : "\(xp.cur)/\(xp.need) XP")
                            .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .contentTransition(.numericText(value: Double(xp.cur)))
                    }
                    GameBar(value: Double(xp.cur) / Double(max(1, xp.need)), height: compact ? 9 : 10).tint(Theme.gold)
                        .shadow(color: Theme.gold.opacity(barGlow ? 0.9 : 0), radius: barGlow ? 8 : 0)
                }
                .frame(width: compact ? nil : 170)
                .frame(maxWidth: compact ? .infinity : nil)
                .overlay(alignment: .bottomTrailing) {
                    // 拿到经验：「+N XP」从下方飞进经验条
                    if let p = xpPop {
                        Text("+\(p.n) XP")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundStyle(Theme.gold)
                            .shadow(color: .black.opacity(0.35), radius: 0, y: 1.5)
                            .id(p.id)
                            .transition(.asymmetric(insertion: .offset(y: 60).combined(with: .scale(scale: 1.8)).combined(with: .opacity),
                                                    removal: .offset(y: -6).combined(with: .scale(scale: 0.4)).combined(with: .opacity)))
                            .offset(y: 22)
                    }
                }
            }
            .padding(.leading, compact ? 7 : 6).padding(.trailing, compact ? 10 : 14).padding(.vertical, compact ? 7 : 5)
            .frame(maxWidth: compact ? .infinity : nil, alignment: .leading)
            .background {
                if compact {
                    GlassShape(shape: RoundedRectangle(cornerRadius: 18, style: .continuous), tint: 0.5)
                } else {
                    GlassShape(shape: Capsule(), tint: 0.5)
                }
            }
            .overlay {
                let glowColor = Color(platform: Color.hex(store.currentTier.colorTop))
                if compact {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(glowColor.opacity(dockGlow ? 0.95 : 0), lineWidth: dockGlow ? 2.6 : 0)
                        .shadow(color: glowColor.opacity(dockGlow ? 0.85 : 0), radius: 10)
                } else {
                    Capsule()
                        .strokeBorder(glowColor.opacity(dockGlow ? 0.95 : 0), lineWidth: dockGlow ? 2.6 : 0)
                        .shadow(color: glowColor.opacity(dockGlow ? 0.85 : 0), radius: 10)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: compact ? 18 : 26, style: .continuous))
            .scaleEffect(dockBounce ? 1.09 : (levelHover && !compact ? 1.02 : 1))
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { levelHover = h } }
            .onTapGesture { router.showLevelInfo() }
            .overlay(alignment: .bottomLeading) {
                if router.levelBadgeHint {
                    Button { router.showLevelInfo() } label: {
                        HStack(spacing: 5) {
                            Text("👆")
                            Text(L10n.tr("root.levelTapHint", "点击查看等级与称号详情"))
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11).padding(.vertical, 6)
                        .background(
                            Capsule().fill(
                                LinearGradient(
                                    colors: [
                                        Color(platform: Color.hex(store.currentTier.colorTop)),
                                        Color(platform: Color.hex(store.currentTier.colorBottom))
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                        )
                        .shadow(color: .black.opacity(0.32), radius: 8, y: 4)
                    }
                    .buttonStyle(.gamePlain)
                    .fixedSize()
                    .offset(x: 6, y: 34)
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.8, anchor: .topLeading).combined(with: .opacity),
                        removal: .opacity
                    ))
                }
            }
            .onChange(of: router.levelBadgePulse) { _, _ in
                SFX.play(.coin)
                withAnimation(.spring(response: 0.28, dampingFraction: 0.48)) {
                    dockBounce = true
                    dockGlow = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                        dockBounce = false
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    withAnimation(.easeOut(duration: 0.45)) {
                        dockGlow = false
                    }
                }
            }
            .help(L10n.tr("root.levelDetailHelp", "点击查看等级与经验详情"))
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(L10n.tr("root.levelDetailA11y", "等级 Lv {0} {1}，点击查看详情", store.level, store.levelTitle))

            if compact {
                voiceButton
            } else {
                Spacer(minLength: 8)
                if store.state.bestTowerFloor > 0 {
                    Button { router.showLevelInfo() } label: {
                        HUDChip {
                            Text("🗼")
                            Text("\(store.state.bestTowerFloor)F")
                                .foregroundStyle(LessonKind.tower.color)
                                .contentTransition(.numericText(value: Double(store.state.bestTowerFloor)))
                        }
                    }
                    .buttonStyle(.gamePlain)
                    .help(L10n.tr("root.towerBestHelp", "試練の塔 历史最高纪录：{0}F · 点击查看荣誉详情", store.state.bestTowerFloor))
                }
                levelBadge
                streakChip
                voiceButton
                Button { router.nav = .settings } label: {
                    HUDChip { Image(systemName: "gearshape.fill") }
                }
                .buttonStyle(.gamePlain)
                .help(L10n.tr("root.7debf9cb", "设置"))
            }
        }
        .padding(.horizontal, compact ? 12 : 22).padding(.top, compact ? 4 : 10).padding(.bottom, compact ? 6 : 4)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: store.state.xp)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: store.state.streak)
        .zIndex(2)
        .onAppear { lastXP = store.state.xp }
        .onChange(of: store.state.xp) { old, new in
            // 学习会话进行中时不弹，回到主界面那一刻统一弹出本次获得的总经验
            guard router.session == nil else { return }
            popXP(new - (lastXP ?? old))
        }
        .onChange(of: router.session == nil) { _, idle in if idle { popXP(store.state.xp - (lastXP ?? store.state.xp)) } }
    }

    func popXP(_ gained: Int) {
        lastXP = store.state.xp
        guard gained > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            SFX.play(.coin)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) { xpPop = (gained, UUID()); barGlow = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                withAnimation(.easeIn(duration: 0.35)) { xpPop = nil; barGlow = false }
            }
        }
    }
}

// MARK: - 欢迎/入学

struct WelcomeView: View {
    @EnvironmentObject var store: UserStore
    @Environment(\.isCompact) private var compact
    @EnvironmentObject var router: Router
    @State private var minutes = 60

    var body: some View {
        VStack(spacing: 18) {
            Text("🏮 ようこそ、言の葉町へ").font(.custom(Theme.jpFont, size: compact ? 24 : 30).bold())
            Kotone(mood: "😸", line: L10n.tr("root.33a8c0ac", "欢迎来到言の葉町！家庭、邻居、学校、便利店、餐厅、役所、公司、商场、医院，到处都有住在这儿的人。每天来走走，跟他们说说话，从 N5 到 N1 的日语，慢慢就能用在真实生活里了～"))
            CardBox {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.tr("root.7bf7d6ca", "每天打算学多久？")).font(.headline)
                    MinutesPicker(minutes: $minutes)
                    Text(L10n.tr("root.f69aa188", "以后每天第一次打开 App 时，我都会再问你一次今天学多久。")).font(.caption).foregroundStyle(.secondary)
                }
            }
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("root.e5c0f8f4", "先做一个约 5 分钟的入学诊断")).font(.headline)
                    Text(L10n.tr("root.a38f72ac", "从 N5 到 N1 由浅到深约 20 题，测出你的大致水平，从合适的级别开始学；会的内容直接进入复习。做完也可以自己改起点。")).font(.callout).foregroundStyle(.secondary)
                }
            }
            HStack {
                Button(L10n.tr("root.07baf33a", "跳过诊断，从头开始")) {
                    store.update { $0.settings.dailyMinutes = minutes; $0.minutesAskedDay = UserStore.todayKey; $0.placementDone = true }
                }
                Spacer()
                Button {
                    store.update { $0.settings.dailyMinutes = minutes; $0.minutesAskedDay = UserStore.todayKey }
                    router.start(.placement, L10n.tr("planner.4b9f48a5", "入学诊断")) { Planner.placementSteps() }
                } label: { Text(L10n.tr("root.5cbf6730", "开始诊断")).frame(width: 120) }
                .buttonStyle(.game).tint(Theme.accent)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .pagePadding(28)
    }
}
