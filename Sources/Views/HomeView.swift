import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var speech: SpeechService
    @EnvironmentObject var ai: ClaudeService
    @ObservedObject private var plan = LessonPlan.shared

    var body: some View {
        let rep = Readiness.report()
        let week = Planner.currentWeek
        let area = ContentLibrary.shared.area(week: week)
        let today = store.today
        let goal = store.state.settings.dailyMinutes
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroBanner(week: week, area: area, today: today, rep: rep)

                ScenePicker()

                AdaptiveStack {
                    // 今日任务：闯关路线
                    CardBox(padding: 20) {
                        VStack(alignment: .leading, spacing: 12) {
                            let doneN = today.lessonList.count
                            let total = doneN + plan.lessons.count
                            HStack(alignment: .center) {
                                RibbonTitle(text: "📜 今日の委託", color: Theme.accent)
                                Spacer()
                                HUDChip { Text("STAGE"); Text("\(min(doneN + 1, max(total, 1)))/\(max(total, 1))") }
                                HUDChip { Text("⭐"); Text("\(today.lessonStars)").foregroundStyle(Theme.gold) }
                            }
                            ProgressView(value: Double(doneN), total: Double(max(total, 1))).tint(Theme.matcha)
                            if let n = plan.next {
                                let h = Cast.host(for: n.kind)
                                let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
                                TownieSays(t: h, expr: .happy, line: h.greet[day % h.greet.count], size: 44)
                            }
                            LessonPathView(done: today.lessonList, upcoming: plan.lessons, ready: plan.ready) { l in
                                startLesson(l)
                            }
                            .padding(.vertical, 6)
                            Divider()
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("今日已学 \(today.seconds / 60) / \(goal) 分钟").font(.callout)
                                    ProgressView(value: Double(min(today.seconds, goal * 60)), total: Double(goal * 60)).tint(Theme.matcha)
                                }
                                Spacer(minLength: 20)
                                if let n = plan.next {
                                    Button { startLesson(n) } label: {
                                        Label(doneN == 0 ? "开始第 1 关" : "继续第 \(doneN + 1) 关", systemImage: "play.fill").frame(minWidth: 150)
                                    }
                                    .buttonStyle(.game).tint(n.kind.color).controlSize(.large)
                                    .keyboardShortcut(.defaultAction)
                                } else if plan.ready {
                                    Button { bonusLesson() } label: {
                                        Label("加练一关", systemImage: "plus.circle.fill").frame(minWidth: 150)
                                    }
                                    .buttonStyle(.game).tint(Theme.accent).controlSize(.large)
                                    .keyboardShortcut(.defaultAction)
                                    .disabled(store.state.cards.isEmpty)
                                }
                            }
                        }
                    }
                    // N2 就绪度
                    CardBox(padding: 20) {
                        VStack(spacing: 10) {
                            RibbonTitle(text: "📈 N2 就绪度", color: Theme.indigo)
                            ZStack {
                                RingView(value: rep.overall, lineWidth: 18)
                                VStack(spacing: 0) {
                                    Text(String(format: "%.1f", rep.overall * 100)).font(.system(size: 36, weight: .black, design: .rounded).monospacedDigit())
                                        + Text("%").font(.system(size: 18, weight: .heavy, design: .rounded))
                                    Text("JLPT N2").font(.system(size: 10, weight: .heavy, design: .rounded)).tracking(1).foregroundStyle(.secondary)
                                }
                            }.frame(width: 160, height: 160)
                            Text(rep.distanceText).font(.headline)
                            if rep.estimatedDays > 0 {
                                Text("预计还需 \(rep.estimatedDays) 天").font(.callout).foregroundStyle(.secondary)
                            }
                            ForEach(rep.parts) { p in
                                HStack(spacing: 6) {
                                    Text(p.skill.label).font(.caption.weight(.heavy)).frame(width: 52, alignment: .leading)
                                    GameBar(value: p.value, height: 10).tint(Theme.skillColor(p.skill))
                                    Text("\(Int(p.value * 100))").font(.caption.weight(.heavy).monospacedDigit()).frame(width: 28, alignment: .trailing)
                                }
                            }
                        }
                    }
                    .adaptiveWidth(280)
                }

                // 记忆负荷：今天复习多少、能学几个新的、未来一周的负担
                if store.state.placementDone && !store.state.cards.isEmpty { MemoryLoadCard() }

                AdaptiveStack(alignment: .center) {
                    bossCard(week: week, area: area)
                    mistakeCard
                    storyCard
                }
                if !speech.naturalAvailable || !ai.available {
                    CardBox {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("⚙️ 解锁完整功能").font(.headline)
                            if !speech.naturalAvailable { Text("· 听力训练需要自然人声：在设置中填写 Azure 语音 Key（免费额度足够日常使用），或允许使用系统 Premium 日语语音。").font(.callout) }
                            if !ai.available { Text("· 汉译日/作文/NPC 对话的 AI 批改需要 Claude API Key。没有 Key 时使用离线对比评分。").font(.callout) }
                            Button("打开设置") { router.nav = .settings }
                        }
                    }
                }
            }
            .pagePadding()
        }
        .onAppear { plan.ensure(); StudyLoad.computeFrequencyIfNeeded() }
        .onChange(of: router.session == nil) { _, idle in if idle { plan.ensure() } }
        .onChange(of: store.state.settings.dailyMinutes) { _, _ in plan.invalidate(); plan.ensure() }
    }

    func startLesson(_ l: Lesson) {
        router.session = ActiveSession(mode: .lesson(l.kind), title: l.title, steps: l.steps)
    }

    /// 全部通关后的加练：随机抽 10 个已学的知识点
    func bonusLesson() {
        router.start(.lesson(.review), "加练关") {
            store.state.cards.keys.shuffled().prefix(10).compactMap { Planner.question(for: $0) }.map { .question($0) }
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
            return "连胜 \(store.state.streak) 天就差今天这一关了！先打一关（3 分钟）把火焰保住 🔥"
        }
        if today.completedSession {
            return "今天的闯关全部完成！想多练的话可以加练一关，或者把错题再过一遍。"
        }
        if store.activeYokai.count >= 10 { return "错题攒了 \(store.activeYokai.count) 道，今天的复习里会优先出现，一起消灭它们吧！" }
        let h = Planner.sceneHost
        let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        return h.greet[day % max(1, h.greet.count)].ja + "（" + h.greet[day % max(1, h.greet.count)].zh + "）"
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
                    Text(log?.completedSession == true ? "🔥" : (log?.seconds ?? 0) > 0 ? "✨" : "・")
                    Text(d.formatted(.dateTime.weekday(.narrow))).font(.caption2).foregroundStyle(.secondary)
                }.frame(width: 26)
            }
        }
    }

    /// 顶部横幅：区域场景 + 问候 + コトネ的 RPG 对话
    func heroBanner(week: Int, area: TownArea?, today: DayLog, rep: ReadinessReport) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                Text(area?.emoji ?? "🏮").font(.system(size: 46))
                    .frame(width: 72, height: 72)
                    .background(Circle().fill(.white.opacity(0.18)))
                    .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 2))
                VStack(alignment: .leading, spacing: 4) {
                    Text("SCENE \(week) · \(Planner.sceneHost.name)").font(.system(size: 11, weight: .heavy, design: .rounded)).tracking(2).foregroundStyle(Theme.gold)
                    Text(area?.nameJa ?? "言の葉町").font(.custom(Theme.jpFont, size: 30).weight(.heavy)).foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 0, y: 2)
                    Text("\(area?.name ?? "") · \(greeting)").font(.callout.weight(.bold)).foregroundStyle(.white.opacity(0.8))
                }
                Spacer()
            }
            RPGDialog(t: Planner.sceneHost, expr: today.completedSession ? .excited : .happy, text: kotoneLine(today: today, rep: rep))
        }
        .padding(20)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(platform: Color.hex(0x161A3A))).offset(y: 6)
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: Self.areaPalette(week).map { Color(platform: Color.hex($0)) },
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                // 背景里的大号区域图标，像场景插画
                Text(area?.emoji ?? "🏮").font(.system(size: 180)).opacity(0.12)
                    .rotationEffect(.degrees(-12))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: -10, y: -30)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: 2.5)
            }
        }
        .padding(.bottom, 6)
    }

    /// 每个场景一套配色：1 学校 2 医院 3 公司 4 便利店 5 饭店 6 邻居 7 家庭 8 商场
    static func areaPalette(_ week: Int) -> [UInt32] {
        let all: [[UInt32]] = [
            [0x2F6B4F, 0x4E8A5F, 0xC9B458],   // 学校：黑板绿 → 粉笔黄
            [0x3D7FB0, 0x5FA8C9, 0xA8DCD9],   // 医院：清蓝
            [0x2B3A67, 0x3E5C8F, 0x8A9CC2],   // 公司：藏青西装
            [0x2E8A5E, 0x3FB27F, 0xF2B544],   // 便利店：绿 → 橙
            [0x8A3A22, 0xC8643B, 0xF2B544],   // 饭店：暖帘赭红
            [0x6B8F3F, 0x9CBF5A, 0xF0D98A],   // 邻居：住宅街的树
            [0xC2557A, 0xE07A5F, 0xF6C38A],   // 家庭：温暖橙粉
            [0x6A3D8F, 0xB1488A, 0xF28A6B],   // 商场：紫 → 珊瑚
        ]
        return all[(max(1, week) - 1) % all.count]
    }

    func bossCard(week: Int, area: TownArea?) -> some View {
        let avail = Planner.bossAvailable(week: week) || (week > 1 && Planner.bossAvailable(week: week - 1))
        let bw = Planner.bossAvailable(week: week) ? week : week - 1
        let pct = Int(Planner.sceneProgress(week) * 100)
        return EventTile(emoji: "🎓", title: "场景结业考", color: Color(platform: Color.hex(0xC8434B)),
                         text: avail ? "「\(ContentLibrary.shared.area(week: bw)?.boss ?? "")」可以挑战了！" : "本场景已学 \(pct)%，学到 40% 开放：\(area?.boss ?? "")",
                         button: "挑战", enabled: avail) {
            router.start(.boss(week: bw), "结业考 · \(ContentLibrary.shared.area(week: bw)?.name ?? "")") { Planner.bossQuestions(week: bw) }
        }
    }

    var mistakeCard: some View {
        EventTile(emoji: "📝", title: "错题本", color: Color(platform: Color.hex(0x7A4FB5)),
                  text: "待消灭 \(store.activeYokai.count) 道 · 已掌握 \(store.state.yokai.values.filter(\.sealed).count) 道",
                  button: "重练错题", enabled: !store.activeYokai.isEmpty) {
            router.start(.practice("yokai"), "错题重练") {
                let qs = store.activeYokai.prefix(20).compactMap { Planner.question(for: $0.key) }
                return qs.map { .question($0) }
            }
        }
    }

    var storyCard: some View {
        let next = ContentLibrary.shared.stories.first { $0.day == store.state.storyUnlocked + 1 }
        return EventTile(emoji: "📜", title: "物語", color: Color(platform: Color.hex(0x2F8F7B)),
                         text: next.map { "下一话：「\($0.title)」（学得越多解锁越多）" } ?? "已看完全部剧情",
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
                    .buttonStyle(.game).tint(Theme.gold).controlSize(.small)
                    .disabled(!enabled)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(color).overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.black.opacity(0.35))).offset(y: 5)
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LinearGradient(colors: [color.opacity(0.85), color], startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: 2)
            }
        }
        .padding(.bottom, 5)
        .onHover { h in withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { hover = h } }
    }
}

// MARK: - 小镇地图

struct TownMapView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var replay: StoryEpisode?
    @State private var selected: Int?
    @State private var bob = false
    @Environment(\.isCompact) private var compact

    /// 8 个场景在地图上的位置（宽高的比例），沿一条 S 形小路排开
    static let spots: [CGPoint] = [
        CGPoint(x: 0.11, y: 0.24), CGPoint(x: 0.37, y: 0.16), CGPoint(x: 0.63, y: 0.24), CGPoint(x: 0.88, y: 0.18),
        CGPoint(x: 0.86, y: 0.74), CGPoint(x: 0.62, y: 0.82), CGPoint(x: 0.37, y: 0.74), CGPoint(x: 0.12, y: 0.82),
    ]

    var body: some View {
        let lib = ContentLibrary.shared
        let cur = Planner.currentWeek
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AdaptiveRow {
                    Text("🗾 言の葉町マップ").font(.largeTitle.weight(.heavy))
                    Spacer()
                    HUDChip { Text("🎓"); Text("结业 \(store.state.bossCleared.count)/\(lib.areas.count)") }
                }
                mapBoard(lib: lib, cur: cur)
                if let a = lib.areas.first(where: { $0.week == (selected ?? cur) }) {
                    areaInfo(a, cur: cur)
                }
                RibbonTitle(text: "📜 已解锁剧情", color: Color(platform: Color.hex(0x2F8F7B))).padding(.top, 6)
                ForEach(lib.stories.filter { $0.day <= store.state.storyUnlocked }) { ep in
                    Button { replay = ep } label: {
                        HStack {
                            Text("第 \(ep.day) 話").font(.caption.weight(.heavy)).foregroundStyle(.white)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Capsule().fill(Color(platform: Color.hex(0x2F8F7B))))
                            Text(ep.title).font(.custom(Theme.jpFont, size: 15).weight(.bold))
                            Spacer()
                            Image(systemName: "play.circle.fill").font(.title3).foregroundStyle(Color(platform: Color.hex(0x2F8F7B)))
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(GamePanelBackground(radius: 14, depth: 3))
                        .padding(.bottom, 3)
                    }.buttonStyle(.gamePlain)
                }
                if store.state.storyUnlocked == 0 { Text("学会第一批单词后解锁第 1 话。").foregroundStyle(.secondary) }
            }
            .pagePadding()
        }
        .onAppear { bob = true }
        .sheet(item: $replay) { ep in
            ScrollView { StoryView(episode: ep) { replay = nil }.pagePadding() }.sheetFrame(width: 700, height: 560)
        }
    }

    // MARK: 地图

    func mapBoard(lib: ContentLibrary, cur: Int) -> some View {
        GeometryReader { geo in
            let size = geo.size
            // 手机竖屏：把横向的 S 形小路转成竖向
            let pts = Self.spots.map { compact ? CGPoint(x: $0.y * size.width, y: $0.x * size.height)
                                               : CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
            let n = min(lib.areas.count, pts.count)
            ZStack {
                MapGround(points: Array(pts.prefix(n)), reached: min(n, max(1, cur)))
                ForEach(Array(lib.areas.prefix(n).enumerated()), id: \.element.id) { i, a in
                    node(a, cur: cur)
                        .position(pts[i])
                }
            }
        }
        .aspectRatio(compact ? 0.62 : 1.75, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .background(GamePanelBackground(radius: 22, depth: 6))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(GameColors.rim, lineWidth: 3))
        .padding(.bottom, 6)
    }

    func node(_ a: TownArea, cur: Int) -> some View {
        let unlocked = true
        let cleared = store.state.bossCleared.contains(a.week)
        let here = a.week == cur
        let isSel = (selected ?? cur) == a.week
        let tint = Color(platform: Color.hex(HomeView.areaPalette(a.week)[0]))
        return Button {
            SFX.play(.tap)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { selected = a.week }
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    Circle().fill(tint.opacity(0.55)).offset(y: 4)
                    Circle().fill(unlocked ? AnyShapeStyle(LinearGradient(colors: [.white, GameColors.cream], startPoint: .top, endPoint: .bottom))
                                           : AnyShapeStyle(Color.gray.opacity(0.5)))
                    Circle().strokeBorder(unlocked ? tint : Color.gray, lineWidth: 4)
                    Text(a.emoji).font(.system(size: 32)).grayscale(unlocked ? 0 : 1).opacity(unlocked ? 1 : 0.5)
                    if !unlocked { FogPuff().frame(width: 92, height: 70) }
                    if cleared {
                        Text("🚩").font(.system(size: 24)).offset(x: 26, y: -26)
                    }
                }
                .frame(width: 66, height: 66)
                .scaleEffect(isSel ? 1.12 : 1)
                .shadow(color: isSel ? tint.opacity(0.8) : .clear, radius: 10)
                Text(unlocked ? a.nameJa : "？？？")
                    .font(.custom(Theme.jpFont, size: 12).weight(.heavy))
                    .foregroundStyle(GameColors.ink)
                    .lineLimit(1).fixedSize()
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(GamePanelBackground(radius: 10, depth: 2))
            }
            .overlay(alignment: .top) {
                if here {
                    VStack(spacing: 0) {
                        Text("現在地").font(.system(size: 10, weight: .heavy)).foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Theme.accent))
                        TownieAvatar(t: Cast.host(scene: a.week), expr: .happy, size: 40)
                    }
                    .offset(y: bob ? -66 : -58)
                    .animation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: bob)
                }
            }
        }
        .buttonStyle(.gamePlain)
        .help("\(a.name) · \(Cast.host(scene: a.week).name)")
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
        .buttonStyle(.game).tint(Color(platform: Color.hex(0xC8434B))).controlSize(.large)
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
                    Text("NPC：\(Cast.host(scene: a.week).name)（\(Cast.host(scene: a.week).role)）　·　结业考：\(a.boss)").font(.caption).foregroundStyle(.secondary)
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

/// 地图底图：草地、河、树、连接各区域的小路（已走过的一段是金色）
struct MapGround: View {
    let points: [CGPoint]
    let reached: Int
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: dark ? [GameBackdrop.c(0x24365A), GameBackdrop.c(0x1C2A47)] : [GameBackdrop.c(0xCDE8B0), GameBackdrop.c(0xA9D68E)]),
                startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            // 草丛斑点
            var rng = SplitMix(seed: 3)
            for _ in 0..<60 {
                let x = rng.next() * w, y = rng.next() * h, r = 20 + rng.next() * 50
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 1.6, height: r)), with: .color((dark ? Color.white : Color(platform: Color.hex(0x7FB86A))).opacity(dark ? 0.03 : 0.25)))
            }
            // 河
            var river = Path()
            river.move(to: CGPoint(x: w * 0.62, y: -10))
            river.addCurve(to: CGPoint(x: w * 0.52, y: h * 0.66), control1: CGPoint(x: w * 0.5, y: h * 0.25), control2: CGPoint(x: w * 0.7, y: h * 0.45))
            river.addCurve(to: CGPoint(x: w * 0.72, y: h + 10), control1: CGPoint(x: w * 0.38, y: h * 0.82), control2: CGPoint(x: w * 0.6, y: h * 0.9))
            ctx.stroke(river, with: .color(dark ? GameBackdrop.c(0x2F4F86) : GameBackdrop.c(0x8CC9E8)), style: StrokeStyle(lineWidth: 26, lineCap: .round))
            ctx.stroke(river, with: .color(.white.opacity(dark ? 0.08 : 0.35)), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [14, 22]))
            // 树
            for _ in 0..<34 {
                let x = rng.next() * w, y = rng.next() * h
                if points.contains(where: { hypot($0.x - x, $0.y - y) < 70 }) { continue }
                let r = 10 + rng.next() * 9
                ctx.fill(Path(CGRect(x: x - 2, y: y + r * 0.6, width: 4, height: r * 0.7)), with: .color(GameBackdrop.c(dark ? 0x3A2E3E : 0x8A5A34)))
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.6, width: r * 2, height: r * 1.8)), with: .color(GameBackdrop.c(dark ? 0x2E5A55 : 0x5FA052)))
                ctx.fill(Path(ellipseIn: CGRect(x: x - r * 0.6, y: y - r * 0.5, width: r * 0.8, height: r * 0.6)), with: .color(.white.opacity(dark ? 0.05 : 0.25)))
            }
            // 小路
            guard points.count > 1 else { return }
            func road(_ pts: ArraySlice<CGPoint>) -> Path {
                var p = Path()
                guard let f = pts.first else { return p }
                p.move(to: f)
                var prev = f
                for q in pts.dropFirst() {
                    let mid = CGPoint(x: (prev.x + q.x) / 2, y: (prev.y + q.y) / 2)
                    p.addQuadCurve(to: mid, control: CGPoint(x: prev.x, y: mid.y))
                    p.addQuadCurve(to: q, control: CGPoint(x: q.x, y: mid.y))
                    prev = q
                }
                return p
            }
            let all = road(points[...])
            ctx.stroke(all, with: .color(GameBackdrop.c(dark ? 0x141C33 : 0xB98F5E).opacity(0.6)), style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
            ctx.stroke(all, with: .color(GameBackdrop.c(dark ? 0x3A4570 : 0xEFD9AE)), style: StrokeStyle(lineWidth: 14, lineCap: .round, lineJoin: .round))
            let done = road(points[..<max(1, reached)])
            ctx.stroke(done, with: .color(Theme.gold.opacity(0.9)), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round, dash: [2, 10]))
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
        .offset(x: drift ? 3 : -3)
        .animation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true), value: drift)
        .onAppear { drift = true }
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
                Text("📝 错题本").font(.largeTitle.weight(.heavy))
                Spacer()
                GameSegmented(selection: $tab, options: [
                    ("待消灭 \(store.activeYokai.count)", 0),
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
                          : "已经掌握的错题。点击可以再复习一次。").foregroundStyle(.secondary)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(200)), spacing: 12)], spacing: 12) {
                    ForEach(list) { y in
                        Button { fight(y) } label: { yokaiCard(y) }
                            .buttonStyle(.gamePlain)
                            .help(y.sealed ? "再复习一次" : "单独重练这道错题")
                    }
                }
                if list.isEmpty { Text(tab == 1 ? "还没有掌握的错题。" : "目前没有错题 ✨").foregroundStyle(.secondary).padding() }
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
                Text("共 \(list.count) 条").foregroundStyle(.secondary)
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
                .font(.callout).foregroundStyle(.secondary)
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(list) { m in mistakeRow(m) }
                }
                if list.isEmpty { Text("还没有错题记录 ✨").foregroundStyle(.secondary).padding() }
            }
        }
        .confirmationDialog("清空全部 \(all.count) 条错题记录？", isPresented: $confirmClear) {
            Button("清空", role: .destructive) { store.deleteMistakes(Set(all.map(\.id))); selected = [] }
        } message: { Text("删除后无法恢复。待消灭的错题不受影响。") }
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
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    RibbonTitle(text: "🗺 今日の場面", color: Theme.indigo)
                    Spacer()
                    Text(auto ? "自动轮换中：按进度自动换场景" : "已固定场景，点「自动轮换」恢复")
                        .font(.caption).foregroundStyle(.secondary)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        autoTile(on: auto)
                        ForEach(1...Planner.sceneCount, id: \.self) { w in
                            tile(w, selected: !auto && w == cur, current: auto && w == cur)
                        }
                    }
                    .padding(.vertical, 6).padding(.horizontal, 4)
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
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: on ? [Color(platform: Color.hex(0xF5A623)), Color(platform: Color.hex(0xE0533C))]
                                                : [Color.gray.opacity(0.55), Color.gray.opacity(0.4)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(on ? Theme.gold : .white.opacity(0.3), lineWidth: on ? 3.5 : 1.5))
            .shadow(color: on ? Theme.gold.opacity(0.6) : .clear, radius: 8)
            .scaleEffect(on ? 1.05 : 1)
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
                TownieAvatar(t: h, expr: selected ? .happy : .neutral, size: 46)
                Text("\(a?.emoji ?? "") \(a?.name ?? "")").font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Text(h.name).font(.custom(Theme.jpFont, size: 11)).foregroundStyle(.white.opacity(0.85))
                GameBar(value: pct, height: 5).tint(.white).frame(width: 70)
            }
            .overlay(alignment: .topTrailing) {
                if current {
                    Text("当前").font(.system(size: 10, weight: .heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.gold))
                        .offset(x: 6, y: -4)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .frame(width: 104)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: pal, startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(selected ? Theme.gold : .white.opacity(0.3), lineWidth: selected ? 3 : 1.5))
            .scaleEffect(selected ? 1.04 : 1)
        }
        .buttonStyle(.gamePlain)
        .help("\(a?.nameJa ?? "") · \(h.role)")
    }

    func choose(_ w: Int) {
        guard store.state.settings.scene != w else { return }
        SFX.play(.flip)
        store.update { $0.settings.scene = w }
        Planner.resetVocabOrder()
        plan.invalidate(); plan.ensure()
    }
}
