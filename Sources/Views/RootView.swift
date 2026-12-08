import SwiftUI

enum NavItem: String, CaseIterable, Identifiable, Hashable {
    case home, league, achievements, cast, map, n3, yokai, cards, vocab, grammar, readingLib, tadoku, wordDrill, sentenceDrill, particles, games, listening, translate, chat, essay, mock, stats, settings
    var id: String { rawValue }
    var label: String {
        switch self {
        case .home: return "今日"
        case .league: return "联赛排行"
        case .achievements: return "成就"
        case .cast: return "小镇伙伴"
        case .map: return "小镇地图"
        case .n3: return "N3 补强"
        case .yokai: return "妖怪图鉴"
        case .cards: return "汉字卡牌"
        case .vocab: return "词汇本"
        case .grammar: return "语法辞典"
        case .readingLib: return "阅读训练"
        case .tadoku: return "多读"
        case .wordDrill: return "记单词"
        case .sentenceDrill: return "排列句子"
        case .particles: return "格助词"
        case .games: return "小游戏"
        case .listening: return "听力训练"
        case .translate: return "翻译工坊"
        case .chat: return "NPC 对话"
        case .essay: return "周作文"
        case .mock: return "模考中心"
        case .stats: return "学习统计"
        case .settings: return "设置"
        }
    }
    var icon: String {
        switch self {
        case .home: return "sun.max.fill"
        case .league: return "trophy.fill"
        case .achievements: return "medal.fill"
        case .cast: return "person.3.fill"
        case .map: return "map.fill"
        case .n3: return "leaf.fill"
        case .yokai: return "theatermasks.fill"
        case .cards: return "rectangle.stack.fill"
        case .vocab: return "book.closed.fill"
        case .grammar: return "text.book.closed.fill"
        case .readingLib: return "doc.richtext.fill"
        case .tadoku: return "books.vertical.fill"
        case .wordDrill: return "rectangle.on.rectangle.angled"
        case .sentenceDrill: return "arrow.left.arrow.right.square"
        case .particles: return "character.cursor.ibeam"
        case .games: return "gamecontroller.fill"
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
        ("学习", [.home, .league, .map, .n3]),
        ("收集", [.cast, .achievements, .yokai, .cards]),
        ("资料库", [.vocab, .grammar]),
        ("专项训练", [.tadoku, .wordDrill, .sentenceDrill, .particles, .readingLib, .listening, .translate, .chat, .essay, .mock, .games]),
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

    var body: some View {
        NavigationSplitView {
            // 不依赖 List(selection:)：在本布局下系统选中机制不触发，改为每行一个按钮直接切换页面
            List {
                ForEach(NavItem.sections, id: \.0) { sec in
                    Section(sec.0) {
                        ForEach(sec.1) { item in
                            SidebarRow(item: item, badge: badge(item), selected: router.nav == item) {
                                router.nav = item
                            }
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
            .safeAreaInset(edge: .bottom) { SidebarFooter() }
        } detail: {
            Group {
                switch router.nav {
                case .home:
                    if store.state.placementDone { HomeView() } else { WelcomeView().frame(maxWidth: 640) }
                case .league: LeagueView()
                case .achievements: AchievementsView()
                case .cast: CastView()
                case .map: TownMapView()
                case .n3: N3View()
                case .yokai: YokaiView()
                case .cards: KanjiCardsView()
                case .vocab: VocabLibraryView()
                case .grammar: GrammarDictView()
                case .readingLib: ReadingLibraryView()
                case .tadoku: TadokuView()
                case .wordDrill: WordDrillView()
                case .sentenceDrill: SentenceDrillView()
                case .particles: ParticleDrillView()
                case .games: GamesView()
                case .listening: ListeningCenterView()
                case .translate: TranslateWorkshopView()
                case .chat: ChatView()
                case .essay: EssayView()
                case .mock: MockExamView()
                case .stats: StatsView()
                case .settings: SettingsView().padding()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .environmentObject(router)
        .overlay {
            if askGoal && router.session == nil {
                ZStack {
                    Color.black.opacity(0.35).ignoresSafeArea()
                    DailyGoalSheet { askGoal = false }
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .windowBackgroundColor)))
                        .shadow(radius: 20)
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
                    .background(RoundedRectangle(cornerRadius: 14).fill(.regularMaterial))
                    .shadow(radius: 12)
                }
                .transition(.opacity)
            }
        }
        .overlay {
            if let r = store.state.league.pending, router.session == nil, !askGoal {
                ZStack {
                    Color.black.opacity(0.35).ignoresSafeArea()
                    LeagueSettlementView(r: r) { store.update { $0.league.pending = nil } }
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color(nsColor: .windowBackgroundColor)))
                        .shadow(radius: 20)
                }
                .transition(.opacity)
            }
        }
        .onAppear { DispatchQueue.main.async { League.settleIfNeeded(); Quests.ensureToday(); var ev = MotivationEvents(); Quests.claim(into: &ev); Achievements.check(into: &ev); checkDailyGoal(); TownieVoice.shared.prefetchAll()
            #if DEBUG
            SpeakingCoach.selfTestIfRequested()
            AvatarSheet.renderIfRequested()
            if CommandLine.arguments.contains("-speakDemo") {
                let vs = ContentLibrary.shared.vocab.filter { !$0.exJa.isEmpty && $0.exJa.count <= 30 }.shuffled().prefix(2)
                let qs = vs.map { QuestionFactory.speak($0.exJa, zh: $0.exZh, skill: .vocab, key: nil, title: "口语 · 读句子", explanation: $0.word) }
                router.session = ActiveSession(mode: .lesson(.words), title: "口语演示", steps: qs.map { .question($0) })
            }
            #endif
        } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            League.settleIfNeeded(); Quests.ensureToday(); var ev = MotivationEvents(); Quests.claim(into: &ev); Achievements.check(into: &ev); checkDailyGoal()
        }
        .sheet(item: $router.session) { s in
            SessionView(session: s)
                .id(s.id)   // 换下一关时重置整个会话状态
                .environmentObject(router)
                .frame(minWidth: 900, minHeight: 680)
        }
    }

    /// 每天第一次打开（或跨天后回到 App）时询问今天学多久；入学诊断前、学习会话中不打扰
    func checkDailyGoal() {
        guard store.state.placementDone, router.session == nil, !askGoal,
              store.state.minutesAskedDay != UserStore.todayKey else { return }
        askGoal = true
    }

    func badge(_ i: NavItem) -> Int {
        switch i {
        case .yokai: return store.activeYokai.count
        case .home: return Planner.dueKeys().count
        default: return 0
        }
    }
}

/// 系统转圈（独立线程动画：主线程在准备题目时也不会停住）
struct Spinner: NSViewRepresentable {
    var size: CGFloat = 20
    func makeNSView(context: Context) -> NSProgressIndicator {
        let p = NSProgressIndicator()
        p.style = .spinning
        p.isIndeterminate = true
        p.usesThreadedAnimation = true
        p.controlSize = size >= 28 ? .large : .regular
        p.startAnimation(nil)
        return p
    }
    func updateNSView(_ p: NSProgressIndicator, context: Context) { p.startAnimation(nil) }
}

struct SidebarRow: View {
    let item: NavItem
    let badge: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: item.icon)
                    .frame(width: 18)
                    .foregroundStyle(selected ? Color.white : Theme.accent)
                Text(item.label)
                    .foregroundStyle(selected ? Color.white : Color.primary)
                Spacer(minLength: 4)
                if badge > 0 {
                    Text("\(badge)")
                        .font(.caption2.bold()).monospacedDigit()
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(Capsule().fill(selected ? Color.white.opacity(0.3) : Color.secondary.opacity(0.18)))
                        .foregroundStyle(selected ? Color.white : Color.secondary)
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Theme.accent : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 1, leading: 6, bottom: 1, trailing: 6))
        .accessibilityLabel(item.label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct SidebarFooter: View {
    @EnvironmentObject var store: UserStore
    var body: some View {
        let xp = store.xpForNext
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Lv.\(store.level)").font(.headline)
                Text(store.levelTitle).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("🔥\(store.state.streak)").font(.caption.bold())
            }
            ProgressView(value: Double(xp.cur), total: Double(max(1, xp.need))).tint(Theme.gold)
            HStack {
                let t = League.tier(store.state.league.tier)
                Text("\(t.emoji) \(t.name)联赛")
                Spacer()
                if store.boostActive { Text("⚡️2倍").foregroundStyle(.purple) }
                Text("🧿 \(store.state.omamori)").help("断签保护")
            }.font(.caption).foregroundStyle(.secondary)
        }
        .padding(12)
    }
}

// MARK: - 欢迎/入学

struct WelcomeView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var minutes = 60

    var body: some View {
        VStack(spacing: 18) {
            Text("🏮 ようこそ、言の葉町へ").font(.custom(Theme.jpFont, size: 30).bold())
            Kotone(mood: "😸", line: "我是コトネ（琴音），镇上神社家的高中生！接下来你要在言の葉町生活一段时间。每天来学一会儿，帮镇上的人解决问题，你的日语就会从 N3 慢慢升到 N2 哦～")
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
                    Text("诊断会测出你已经会的 N2 词汇和语法，会的内容直接进入复习，不必从头学。").font(.callout).foregroundStyle(.secondary)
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
                .buttonStyle(.borderedProminent).tint(Theme.accent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
    }
}
