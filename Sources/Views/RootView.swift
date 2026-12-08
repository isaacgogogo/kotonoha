import SwiftUI

enum NavItem: String, CaseIterable, Identifiable, Hashable {
    case home, map, cast, mock, n3, yokai, vocab, grammar, readingLib, tadoku, wordDrill, sentenceDrill, particles, listening, translate, chat, essay, stats, settings
    var id: String { rawValue }
    var label: String {
        switch self {
        case .home: return "今日"
        case .cast: return "场景 NPC"
        case .map: return "场景地图"
        case .n3: return "N3 模考"
        case .yokai: return "错题本"
        case .vocab: return "词汇本"
        case .grammar: return "语法辞典"
        case .readingLib: return "阅读训练"
        case .tadoku: return "多读"
        case .wordDrill: return "记单词"
        case .sentenceDrill: return "排列句子"
        case .particles: return "格助词"
        case .listening: return "听力训练"
        case .translate: return "翻译工坊"
        case .chat: return "场景对话"
        case .essay: return "场景作文"
        case .mock: return "N2 模考"
        case .stats: return "学习统计"
        case .settings: return "设置"
        }
    }
    var icon: String {
        switch self {
        case .home: return "sun.max.fill"
        case .cast: return "person.3.fill"
        case .map: return "map.fill"
        case .n3: return "leaf.fill"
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
        case .chat: return "bubble.left.and.bubble.right.fill"
        case .essay: return "pencil.and.scribble"
        case .mock: return "graduationcap.fill"
        case .stats: return "chart.xyaxis.line"
        case .settings: return "gearshape.fill"
        }
    }
    static let sections: [(String, [NavItem])] = [
        ("每日闯关", [.home, .map, .cast, .yokai]),
        ("模拟考试", [.mock, .n3]),
        ("资料库", [.vocab, .grammar]),
        ("专项训练", [.wordDrill, .sentenceDrill, .particles, .readingLib, .tadoku, .listening, .translate, .chat, .essay]),
        ("我的", [.stats, .settings]),
    ]
}

/// 全局会话路由（学习会话以全屏覆盖方式进入）
@MainActor
final class Router: ObservableObject {
    static let shared = Router()
    @Published var nav: NavItem = .home
    @Published var session: ActiveSession? {
        didSet { if session == nil { LessonPlan.shared.invalidate() } }
    }
    /// 非 nil 时在主窗口上显示转圈和这段文字
    @Published var loading: String?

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
        load("正在准备「\(title)」…", build: build) { steps in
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
        .background(GameBackdrop())
        .fontDesign(.rounded)
        .tint(Theme.accent)
        .buttonStyle(.gameSecondary)
        .progressViewStyle(GameProgressStyle())
        .toggleStyle(GameToggleStyle())
        .environmentObject(router)
        .overlay {
            if askGoal && router.session == nil {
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
        .onAppear {
            #if os(macOS)
            GameCursor.install()
            #endif
            CloudSync.shared.start()
            DispatchQueue.main.async { checkDailyGoal(); TownieVoice.shared.prefetchAll()
            #if DEBUG
            // 调试：-forceDark / -forceLight 强制外观，方便检查两种配色
            #if os(macOS)
            if CommandLine.arguments.contains("-forceDark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
            if CommandLine.arguments.contains("-forceLight") { NSApp.appearance = NSAppearance(named: .aqua) }
            CursorSheet.renderIfRequested()
            #endif
            // 调试：-nav <页面> 直接打开某一页；-skipPlacement 跳过入学诊断
            let args = CommandLine.arguments
            if args.contains("-skipPlacement") && !store.state.placementDone { store.update { $0.placementDone = true; $0.minutesAskedDay = UserStore.todayKey } }
            if let i = args.firstIndex(of: "-nav"), i + 1 < args.count, let item = NavItem(rawValue: args[i + 1]) { router.nav = item }
            if CommandLine.arguments.contains("-resultDemo") { resultDemo = true }
            if CommandLine.arguments.contains("-lightningDemo") { lightningDemo = true }
            SpeakingCoach.selfTestIfRequested()
            StateMerge.selfTestIfRequested()
            AvatarSheet.renderIfRequested()
            if CommandLine.arguments.contains("-speakDemo") {
                let vs = ContentLibrary.shared.vocab.filter { !$0.exJa.isEmpty && $0.exJa.count <= 30 }.shuffled().prefix(2)
                let qs = vs.map { QuestionFactory.speak($0.exJa, zh: $0.exZh, skill: .vocab, key: nil, title: "口语 · 读句子", explanation: $0.word) }
                router.session = ActiveSession(mode: .lesson(.words), title: "口语演示", steps: qs.map { .question($0) })
            }
            #endif
        } }
        .onReceive(NotificationCenter.default.publisher(for: appWillResignActive)) { _ in
            CloudSync.shared.pushNow()
        }
        .onReceive(NotificationCenter.default.publisher(for: appDidBecomeActive)) { _ in
            CloudSync.shared.pull()
            checkDailyGoal()
        }
        #if DEBUG
        .sheet(isPresented: $lightningDemo) {
            VStack(spacing: 16) {
                GuardianBar(name: "契約入道", emoji: "👺", hp: 3, maxHP: 5, hearts: 2, fled: false)
                LightningRound(pool: Array(ContentLibrary.shared.vocab.prefix(30))) { _, _, _ in lightningDemo = false }
                    .padding(26).background(GamePanelBackground(radius: 24))
            }
            .padding(28)
            .sheetFrame(width: 760, height: 640)
            .background(GameBackdrop())
            .overlay { WaveBanner(info: WaveBannerInfo(title: "WAVE 2 CLEAR!", sub: "🎁 💰 +25 XP", next: "⚠️ 守关妖怪 👺「契約入道」出现！", color: .red)) }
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
                .fontDesign(.rounded)
                .tint(Theme.accent)
                .buttonStyle(.gameSecondary)
                .progressViewStyle(GameProgressStyle())
                .toggleStyle(GameToggleStyle())
                .sheetMinFrame(minWidth: 900, minHeight: 680)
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
                    else { WelcomeView().frame(maxWidth: 680) }
                case .cast: CastView()
                case .map: TownMapView()
                case .n3: N3View()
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
                case .chat: ChatView()
                case .essay: EssayView()
                case .mock: MockExamView()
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
}

// MARK: - 游戏菜单（左侧）

extension NavItem {
    /// 每个分组一种颜色，图标放在彩色小方块里
    var color: Color {
        switch self {
        case .home, .map, .cast, .yokai: return Theme.accent
        case .mock, .n3: return Color(platform: Color.hex(0xE89B2C))
        case .vocab, .grammar: return Color(platform: Color.hex(0x3E8ED0))
        case .stats, .settings: return Color(platform: Color.hex(0x8A8FA8))
        default: return Theme.matcha
        }
    }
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
                    .font(.custom(Theme.jpFont, size: 28).weight(.heavy))
                    .foregroundStyle(LinearGradient(colors: [.white, GameColors.cream], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Theme.accent.opacity(0.9), radius: 0, x: 0, y: 3)
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
                Text("KOTONOHA TOWN · \(ContentLibrary.shared.area(week: Planner.currentWeek)?.name ?? "")篇")
                    .font(.system(size: 10, weight: .heavy, design: .rounded)).tracking(1.5)
                    .foregroundStyle(Theme.gold)
            }
            .padding(.top, 34).padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(NavItem.sections, id: \.0) { sec in
                        HStack(spacing: 6) {
                            Text("✦").foregroundStyle(Theme.gold)
                            Text(sec.0).foregroundStyle(.white.opacity(0.55))
                            Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
                        }
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .padding(.top, 12).padding(.bottom, 2).padding(.horizontal, 6)
                        ForEach(sec.1) { item in
                            GameMenuRow(item: item, badge: badge(item), selected: router.nav == item) {
                                guard router.nav != item else { return }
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
            ZStack(alignment: .trailing) {
                LinearGradient(colors: [GameColors.menuTop, GameColors.menuBottom], startPoint: .top, endPoint: .bottom)
                // 右侧金色镶边
                HStack(spacing: 2) {
                    Rectangle().fill(Theme.gold.opacity(0.75)).frame(width: 2)
                    Rectangle().fill(Color.black.opacity(0.35)).frame(width: 3)
                }
            }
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
                Image(systemName: item.icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous).fill(item.color)
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white.opacity(0.3), lineWidth: 1.5))
                            .shadow(color: .black.opacity(0.3), radius: 0, y: 2)
                    }
                Text(item.label)
                    .font(.system(size: 14, weight: selected ? .heavy : .bold, design: .rounded))
                    .foregroundStyle(selected ? Color(platform: Color.hex(0x3A2E2A)) : .white.opacity(0.92))
                Spacer(minLength: 4)
                if badge > 0 {
                    Text("\(badge)")
                        .font(.system(size: 11, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Capsule().fill(Color.red))
                        .overlay(Capsule().strokeBorder(.white, lineWidth: 1.5))
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if selected {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(platform: Color.hex(0xC9A86A))).offset(y: 3)
                        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.cream)
                    }
                } else if hover {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.08))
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

    var body: some View {
        let xp = store.xpForNext
        let scene = Planner.currentWeek
        let area = ContentLibrary.shared.area(week: scene)
        let studied = store.state.lastStudyDay == UserStore.todayKey
        HStack(spacing: 10) {
            // 等级徽章 + 经验条
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(Color(platform: Color.hex(0xB07A12))).offset(y: 2)
                    Circle().fill(LinearGradient(colors: [Color(platform: Color.hex(0xFFD86B)), Theme.gold], startPoint: .top, endPoint: .bottom))
                    Circle().strokeBorder(.white.opacity(0.8), lineWidth: 2)
                    VStack(spacing: -3) {
                        Text("Lv").font(.system(size: 9, weight: .heavy, design: .rounded))
                        Text("\(store.level)").font(.system(size: 17, weight: .black, design: .rounded))
                            .contentTransition(.numericText(value: Double(store.level)))
                    }
                    .foregroundStyle(.white).shadow(color: .black.opacity(0.3), radius: 0, y: 1)
                }
                .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(store.levelTitle).font(.system(size: 12, weight: .heavy, design: .rounded)).foregroundStyle(GameColors.ink)
                        Spacer()
                        Text("\(xp.cur)/\(xp.need) XP").font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit()).foregroundStyle(.secondary)
                            .contentTransition(.numericText(value: Double(xp.cur)))
                    }
                    GameBar(value: Double(xp.cur) / Double(max(1, xp.need)), height: 10).tint(Theme.gold)
                        .shadow(color: Theme.gold.opacity(barGlow ? 0.9 : 0), radius: barGlow ? 8 : 0)
                }
                .frame(width: compact ? nil : 170)
                .frame(maxWidth: compact ? 120 : nil)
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
            .padding(.leading, 6).padding(.trailing, compact ? 10 : 14).padding(.vertical, 5)
            .background(GamePanelBackground(radius: 26, depth: 3))
            .padding(.bottom, 3)

            Spacer(minLength: compact ? 4 : 8)

            Button { router.nav = .map } label: {
                HUDChip {
                    TownieAvatar(t: Cast.host(scene: scene), expr: .happy, size: 22)
                    Text("\(area?.emoji ?? "") \(area?.name ?? "")")
                }
            }
            .buttonStyle(.gamePlain)
            .help("当前场景：\(area?.nameJa ?? "") · 点击切换场景")
            HUDChip { Text("🔥").grayscale(studied ? 0 : 0.9); Text("\(store.state.streak)").foregroundStyle(studied ? .orange : .secondary).contentTransition(.numericText(value: Double(store.state.streak))) }
                .help(studied ? "连续学习天数（今天已完成）" : "连续学习天数：今天还没学")
            if !compact {
                Button { router.nav = .settings } label: {
                    HUDChip { Image(systemName: "gearshape.fill") }
                }
                .buttonStyle(.gamePlain)
                .help("设置")
            }
        }
        .padding(.horizontal, compact ? 10 : 22).padding(.top, compact ? 4 : 10).padding(.bottom, 4)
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
            Kotone(mood: "😸", line: "欢迎来到言の葉町！这里有学校、医院、公司、便利店、饭店、邻居、家庭、商场 8 个生活场景，每个场景都有一位 NPC 陪你练习。词汇和语法从 N5 一直到 N1，每天来闯几关，日语就能在真实场景里用起来～")
            CardBox {
                VStack(alignment: .leading, spacing: 10) {
                    Text("每天打算学多久？").font(.headline)
                    MinutesPicker(minutes: $minutes)
                    Text("以后每天第一次打开 App 时，我都会再问你一次今天学多久。").font(.caption).foregroundStyle(.secondary)
                }
            }
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text("先做一个约 5 分钟的入学诊断").font(.headline)
                    Text("诊断会测出你已经会的词汇和语法，会的内容直接进入复习，不必从头学。").font(.callout).foregroundStyle(.secondary)
                }
            }
            HStack {
                Button("跳过诊断，从头开始") {
                    store.update { $0.settings.dailyMinutes = minutes; $0.minutesAskedDay = UserStore.todayKey; $0.placementDone = true }
                }
                Spacer()
                Button {
                    store.update { $0.settings.dailyMinutes = minutes; $0.minutesAskedDay = UserStore.todayKey }
                    router.start(.placement, "入学诊断") { Planner.placementSteps() }
                } label: { Text("开始诊断").frame(width: 120) }
                .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
        .pagePadding(28)
    }
}
