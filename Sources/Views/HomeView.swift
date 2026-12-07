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
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(greeting).font(.custom(Theme.jpFont, size: 30).bold())
                        Text("第 \(week) 周 · \(area?.emoji ?? "") \(area?.nameJa ?? "")（\(area?.name ?? "")）").foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                Kotone(mood: today.completedSession ? "😻" : "😺", line: kotoneLine(today: today, rep: rep))

                // 动力三件套：连胜 · 每日任务 · 联赛
                HStack(alignment: .top, spacing: 16) {
                    StreakHomeCard().frame(maxWidth: 300)
                    QuestHomeCard()
                    LeagueHomeCard().frame(maxWidth: 300)
                }

                HStack(alignment: .top, spacing: 16) {
                    // 今日任务：闯关路线
                    CardBox(padding: 20) {
                        VStack(alignment: .leading, spacing: 12) {
                            let doneN = today.lessonList.count
                            let total = doneN + plan.lessons.count
                            HStack(alignment: .firstTextBaseline) {
                                Text("今日の委託").font(.title3.bold())
                                Spacer()
                                Text("第 \(min(doneN + 1, max(total, 1)))/\(max(total, 1)) 关").font(.callout.monospacedDigit())
                                Text("⭐ \(today.lessonStars)").font(.callout.monospacedDigit()).foregroundStyle(Theme.gold)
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
                                    .buttonStyle(.borderedProminent).tint(n.kind.color).controlSize(.large)
                                    .keyboardShortcut(.defaultAction)
                                } else if plan.ready {
                                    Button { bonusLesson() } label: {
                                        Label("加练一关", systemImage: "plus.circle.fill").frame(minWidth: 150)
                                    }
                                    .buttonStyle(.borderedProminent).tint(Theme.accent).controlSize(.large)
                                    .keyboardShortcut(.defaultAction)
                                    .disabled(store.state.cards.isEmpty)
                                }
                            }
                        }
                    }
                    // N2 就绪度
                    CardBox(padding: 20) {
                        VStack(spacing: 10) {
                            ZStack {
                                RingView(value: rep.overall, lineWidth: 16)
                                VStack(spacing: 2) {
                                    Text(String(format: "%.1f%%", rep.overall * 100)).font(.title.bold().monospacedDigit())
                                    Text("N2 就绪度").font(.caption).foregroundStyle(.secondary)
                                }
                            }.frame(width: 150, height: 150)
                            Text(rep.distanceText).font(.headline)
                            if rep.estimatedDays > 0 {
                                Text("预计还需 \(rep.estimatedDays) 天").font(.callout).foregroundStyle(.secondary)
                            }
                            ForEach(rep.parts) { p in
                                HStack(spacing: 6) {
                                    Text(p.skill.label).font(.caption).frame(width: 52, alignment: .leading)
                                    ProgressView(value: p.value).tint(Theme.skillColor(p.skill))
                                    Text("\(Int(p.value * 100))%").font(.caption.monospacedDigit()).frame(width: 34, alignment: .trailing)
                                }
                            }
                        }
                    }
                    .frame(width: 280)
                }

                HStack(spacing: 16) {
                    bossCard(week: week, area: area)
                    yokaiCard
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
            .padding(24)
        }
        .onAppear { plan.ensure(); League.settleIfNeeded(); Quests.ensureToday() }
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
            let s = League.standings()
            return "今天的委托全部通关啦！还想冲联赛名次的话，可以加练一关或者去封印妖怪～ " + League.gapText(s)
        }
        let st = Quests.statuses()
        if let q = st.first(where: { !$0.done }) {
            return "今天的任务：\(q.title)（\(min(q.progress, q.spec.target))/\(q.spec.target)）。三个任务全完成就开启双倍经验！"
        }
        if store.activeYokai.count >= 10 { return "镇上的妖怪有 \(store.activeYokai.count) 只了……今天的复习里它们都会出现，一起封印它们吧！" }
        return "今天也一起加油吧！每关 3–5 分钟，打一关就能保住连胜、冲联赛名次。"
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

    func bossCard(week: Int, area: TownArea?) -> some View {
        let avail = Planner.bossAvailable(week: week) || (week > 1 && Planner.bossAvailable(week: week - 1))
        let bw = Planner.bossAvailable(week: week) ? week : week - 1
        return CardBox {
            VStack(alignment: .leading, spacing: 8) {
                Text("👹 周 Boss").font(.headline)
                Text(avail ? "「\(ContentLibrary.shared.area(week: bw)?.boss ?? "")」出现了！" : "学完本周全部语法后出现：\(area?.boss ?? "")")
                    .font(.callout).foregroundStyle(.secondary)
                Button("挑战") {
                    router.start(.boss(week: bw), "Boss 战 · 第 \(bw) 周") { Planner.bossQuestions(week: bw) }
                }.disabled(!avail)
            }
        }
    }

    var yokaiCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 8) {
                Text("🎭 妖怪图鉴").font(.headline)
                Text("游荡中 \(store.activeYokai.count) 只 · 已封印 \(store.state.yokai.values.filter(\.sealed).count) 只").font(.callout).foregroundStyle(.secondary)
                Button("去封印") {
                    router.start(.practice("yokai"), "妖怪退治") {
                        let qs = store.activeYokai.prefix(20).compactMap { Planner.question(for: $0.key) }
                        return qs.map { .question($0) }
                    }
                }.disabled(store.activeYokai.isEmpty)
            }
        }
    }

    var storyCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 8) {
                Text("📜 物語").font(.headline)
                let next = ContentLibrary.shared.stories.first { $0.day == store.state.storyUnlocked + 1 }
                Text(next.map { "下一话：「\($0.title)」（完成今日学习后解锁）" } ?? "已看完全部剧情").font(.callout).foregroundStyle(.secondary)
                Button("重温剧情") { router.nav = .map }
            }
        }
    }
}

// MARK: - 小镇地图

struct TownMapView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var replay: StoryEpisode?

    var body: some View {
        let lib = ContentLibrary.shared
        let cur = Planner.currentWeek
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("🗾 言の葉町マップ").font(.largeTitle.bold())
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                    ForEach(lib.areas) { a in
                        let unlocked = a.week <= cur
                        let cleared = store.state.bossCleared.contains(a.week)
                        let gk = lib.grammar.filter { $0.week == a.week }.map(\.key)
                        let vk = lib.vocab.filter { $0.week == a.week }.map(\.key)
                        let learned = (gk + vk).filter { store.state.cards[$0] != nil }.count
                        CardBox {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(unlocked ? a.emoji : "🔒").font(.system(size: 36))
                                    Spacer()
                                    if cleared { Pill(text: "Boss 討伐済", color: .green) }
                                    else if a.week == cur { Pill(text: "現在地") }
                                }
                                Text("第 \(a.week) 周").font(.caption).foregroundStyle(.secondary)
                                Text(a.nameJa).font(.custom(Theme.jpFont, size: 20).bold())
                                Text(a.name + " · " + a.theme).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                                ProgressView(value: Double(learned), total: Double(max(1, gk.count + vk.count))).tint(Theme.matcha)
                                Text("NPC：\(a.npc)").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .opacity(unlocked ? 1 : 0.55)
                    }
                }
                Text("📜 已解锁剧情").font(.title2.bold()).padding(.top, 10)
                ForEach(lib.stories.filter { $0.day <= store.state.storyUnlocked }) { ep in
                    Button { replay = ep } label: {
                        HStack { Text("第 \(ep.day) 話"); Text(ep.title).bold(); Spacer(); Image(systemName: "chevron.right") }
                            .padding(10).background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.07)))
                    }.buttonStyle(.plain)
                }
                if store.state.storyUnlocked == 0 { Text("完成第一次每日学习后解锁第 1 话。").foregroundStyle(.secondary) }
            }
            .padding(24)
        }
        .sheet(item: $replay) { ep in
            ScrollView { StoryView(episode: ep) { replay = nil }.padding(24) }.frame(width: 700, height: 560)
        }
    }
}

// MARK: - 妖怪图鉴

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
            HStack {
                Text("🎭 妖怪图鉴").font(.largeTitle.bold())
                Spacer()
                Picker("", selection: $tab) {
                    Text("游荡中 \(store.activeYokai.count)").tag(0)
                    Text("已封印 \(store.state.yokai.values.filter(\.sealed).count)").tag(1)
                    Text("错题记录 \(store.state.mistakes.count)").tag(2)
                }.pickerStyle(.segmented).frame(width: 380)
                if tab == 0 {
                    Button("全部退治") {
                        router.start(.practice("yokai"), "妖怪退治") {
                            let qs = store.activeYokai.prefix(30).compactMap { Planner.question(for: $0.key) }
                            return qs.map { .question($0) }
                        }
                    }.buttonStyle(.borderedProminent).tint(Theme.accent).disabled(store.activeYokai.isEmpty)
                }
            }
            if tab == 2 { mistakesView } else { yokaiGrid }
        }
        .padding(24)
    }

    // MARK: 妖怪

    var yokaiGrid: some View {
        let list = store.state.yokai.values.filter { $0.sealed == (tab == 1) }.sorted { $0.born > $1.born }
        return VStack(alignment: .leading, spacing: 10) {
            Text(tab == 0 ? "每道错题都会生出一只妖怪。连续答对 3 次即可封印它（计入每日任务和成就）。点击某只妖怪可以单独退治它。"
                          : "已封印的妖怪。点击可以再复习一次。").foregroundStyle(.secondary)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                    ForEach(list) { y in
                        Button { fight(y) } label: { yokaiCard(y) }
                            .buttonStyle(.plain)
                            .help(y.sealed ? "再复习一次" : "单独退治这只妖怪（3 道题，全对即封印）")
                    }
                }
                if list.isEmpty { Text(tab == 1 ? "还没有封印任何妖怪。" : "镇上很平静，没有妖怪 ✨").foregroundStyle(.secondary).padding() }
            }
        }
    }

    func yokaiCard(_ y: Yokai) -> some View {
        CardBox {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(y.emoji).font(.system(size: 40)).grayscale(y.sealed ? 1 : 0)
                    Spacer()
                    if !y.sealed {
                        HStack(spacing: 2) { ForEach(0..<3, id: \.self) { i in Image(systemName: i < y.hits ? "seal.fill" : "seal").foregroundStyle(Theme.gold) } }
                    } else { Text("🧿") }
                }
                Text(y.name).font(.custom(Theme.jpFont, size: 18).bold())
                Text(ContentLibrary.shared.title(for: y.key)).font(.callout)
                Text(ContentLibrary.shared.meaning(for: y.key)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                if !y.lastWrong.isEmpty { Text("你曾答：\(y.lastWrong)").font(.caption).foregroundStyle(.red.opacity(0.8)).lineLimit(1) }
                HStack {
                    Spacer()
                    Label(y.sealed ? "复习" : "退治", systemImage: y.sealed ? "arrow.clockwise" : "bolt.fill")
                        .font(.caption.bold()).foregroundStyle(Theme.accent)
                }
            }
            .contentShape(Rectangle())
        }
    }

    /// 单独退治一只：同一个知识点出 3 道不同题型
    func fight(_ y: Yokai) {
        let key = y.key
        let n = y.sealed ? 1 : max(1, 3 - y.hits)
        router.start(.practice("yokai"), "退治「\(y.name)」") {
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
            HStack(spacing: 12) {
                Picker("类别", selection: $skillFilter) {
                    Text("全部").tag(Skill?.none)
                    ForEach(Skill.allCases) { s in Text(s.label).tag(Skill?.some(s)) }
                }.frame(width: 160)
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
        } message: { Text("删除后无法恢复。妖怪不受影响。") }
    }

    func mistakeRow(_ m: MistakeRecord) -> some View {
        let open = expanded.contains(m.id)
        return CardBox {
            HStack(alignment: .top, spacing: 12) {
                Button { toggle(&selected, m.id) } label: {
                    Image(systemName: selected.contains(m.id) ? "checkmark.square.fill" : "square").font(.title3)
                }.buttonStyle(.plain)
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
                            Button(open ? "收起" : "展开解析") { toggle(&expanded, m.id) }.buttonStyle(.borderless)
                        }
                        Spacer()
                        Button("重做") { redo([m]) }.buttonStyle(.borderless)
                        Button(role: .destructive) { store.deleteMistakes([m.id]); selected.remove(m.id) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless).help("删除这条记录")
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

// MARK: - 汉字卡牌

struct KanjiCardsView: View {
    @EnvironmentObject var store: UserStore
    @State private var sel: KanjiItem?
    @State private var lv = 0

    var body: some View {
        let all: [KanjiItem] = .byLevel(lv, n2: ContentLibrary.shared.kanji, n3: ContentLibrary.shared.n3.kanji)
        let owned = all.filter { store.state.cards[$0.key] != nil }.count
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("🀄 汉字卡牌").font(.largeTitle.bold())
                Spacer()
                LevelFilter(level: $lv)
                Text("收集 \(owned)/\(all.count)").font(.title3.monospacedDigit())
            }
            Text("学会一个汉字获得一张卡牌；熟练度越高，卡牌越稀有（铜 → 银 → 金 → 虹）。").foregroundStyle(.secondary)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 10)], spacing: 10) {
                    ForEach(all) { k in
                        let c = store.state.cards[k.key]
                        Button { if c != nil { sel = k } } label: {
                            VStack(spacing: 2) {
                                Text(c == nil ? "？" : k.char).font(.custom(Theme.jpFont, size: 38))
                                Text(c == nil ? "N\(k.jlpt)·第\(k.week)周" : k.meaning).font(.caption2).lineLimit(1)
                            }
                            .frame(width: 84, height: 96)
                            .background(RoundedRectangle(cornerRadius: 10).fill(rarity(c)))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.1)))
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(24)
        .sheet(item: $sel) { k in
            VStack {
                StudyCardView(card: .kanji(k)) { sel = nil }
            }.padding(24).frame(width: 640)
        }
    }

    func rarity(_ c: SRSCard?) -> AnyShapeStyle {
        guard let c else { return AnyShapeStyle(Color.secondary.opacity(0.08)) }
        switch c.mastery {
        case 0: return AnyShapeStyle(Color.brown.opacity(0.25))
        case 1: return AnyShapeStyle(Color.gray.opacity(0.35))
        case 2: return AnyShapeStyle(Theme.gold.opacity(0.45))
        default: return AnyShapeStyle(LinearGradient(colors: [.pink.opacity(0.4), .yellow.opacity(0.4), .mint.opacity(0.4), .blue.opacity(0.4)], startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }
}
