import SwiftUI

@main
struct KotonohaApp: App {
    @StateObject private var store = UserStore.shared
    @StateObject private var speech = SpeechService.shared

    init() {
        #if os(iOS)
        AudioSessionSetup.configure()
        #endif
    }

    var body: some Scene {
        WindowGroup("言の葉町") {
            RootView()
                .modifier(CompactDetector())
                .environmentObject(store)
                .environmentObject(speech)
                #if os(macOS)
                .frame(minWidth: 1000, minHeight: 700)
                #endif
                .onAppear {
                    let s = store.state.settings
                    Reminders.schedule(hour: s.reminderHour, minute: s.reminderMinute, on: s.remindersOn)
                }
                .onOpenURL { url in
                    handleWidgetURL(url)
                }
        }
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu(L10n.tr("kotonohaApp.23926d61", "前往")) {
                ForEach(Array(NavItem.allCases.enumerated()), id: \.element) { i, item in
                    if i < 9 {
                        Button(item.label) { Router.shared.nav = item }
                            .keyboardShortcut(KeyEquivalent(Character(String(i + 1))), modifiers: .command)
                    } else {
                        Button(item.label) { Router.shared.nav = item }
                    }
                }
            }
        }
        #endif

        #if os(macOS)
        MenuBarExtra {
            let _ = store.state.settings.scene
            QuickReviewView()
                .fontDesign(.rounded)
                .tint(Theme.accent)
                .buttonStyle(.gameSecondary)
                .toggleStyle(GameToggleStyle())
                .progressViewStyle(GameProgressStyle())
                .environmentObject(store)
                .environmentObject(speech)
        } label: {
            Label("言の葉町", systemImage: "character.book.closed.ja")
        }
        .menuBarExtraStyle(.window)

        Settings {
            let _ = store.state.settings.scene
            SettingsView()
                .fontDesign(.rounded)
                .tint(Theme.accent)
                .buttonStyle(.gameSecondary)
                .toggleStyle(GameToggleStyle())
                .progressViewStyle(GameProgressStyle())
                .environmentObject(store)
                .environmentObject(speech)
                .frame(width: 560, height: 620)
        }
        #endif
    }

    @MainActor
    private func handleWidgetURL(_ url: URL) {
        guard url.scheme == "kotonoha" else { return }
        switch url.host {
        case "review":
            Router.shared.nav = .home
            let keys = StudyLoad.reviewQueue() + Planner.dueKeys()
            var seen = Set<String>()
            let unique = keys.filter { seen.insert($0).inserted }.prefix(12)
            if !unique.isEmpty {
                let title = "到期复习"
                let list = Array(unique)
                Router.shared.start(.quick, title) {
                    list.compactMap { Planner.question(for: $0) }.map { .question($0) }
                }
            }
        default:
            Router.shared.nav = .home
        }
    }
}

// MARK: - 主题

enum Theme {
    // 活力扁平：高饱和纯色；全局主题色 accent 跟随当前场景 NPC 动态切换
    static let coral = Color(platform: Color.hex(0xFF4D6D))    // 固定珊瑚粉（词汇技能 / 彩带等）
    static let indigo = Color(platform: Color.hex(0x5B5FEF))   // 电光紫
    static let matcha = Color(platform: Color.hex(0x1FC47E))   // 薄荷绿
    static let gold = Color(platform: Color.hex(0xFFB400))     // 向日葵黄
    static let sky = Color(platform: Color.hex(0x2D9CFF))      // 天蓝
    static let tangerine = Color(platform: Color.hex(0xFF8A1F)) // 橘
    static let paper = Color.textBackground
    static let jpFont = "Hiragino Maru Gothic ProN"   // 圆体：更有游戏感

    /// 全局主题色：跟随当前所在场景的 NPC 配色（区分浅色/暗色模式保证对比度）
    @MainActor
    static var accent: Color { sceneColor(for: Planner.currentWeek) }

    /// 9 个生活场景对应的主题色（浅色模式略深保证白字清晰，暗色模式略亮更通透）
    static func sceneColor(for week: Int) -> Color {
        let pairs: [(UInt32, UInt32)] = [
            (0xE83E7D, 0xFF6B9D),   // 1 家庭：玫红
            (0x559E1F, 0x82CC45),   // 2 邻居：青柠
            (0x129B5C, 0x2AD184),   // 3 学校：薄荷绿
            (0x00998C, 0x1FD4C5),   // 4 便利店：青绿
            (0xC98A00, 0xF2BE38),   // 5 餐厅：暖金黄
            (0xE85A2A, 0xFF8257),   // 6 役所：橘红
            (0x5256E6, 0x7A7EFF),   // 7 公司：电光紫
            (0x933CEB, 0xBE7AFF),   // 8 商场：葡萄紫
            (0x1D8AE8, 0x52B2FF),   // 9 医院：天蓝
        ]
        let pair = pairs[(max(1, week) - 1) % pairs.count]
        return Color.dyn(Color.hex(pair.0), Color.hex(pair.1))
    }

    /// 9 个场景主题色对应的专属错误色（用于答错按钮和反馈背景，既醒目又不与场景主题色撞色）
    static func sceneErrorColor(for week: Int) -> Color {
        let pairs: [(UInt32, UInt32)] = [
            (0xB8222B, 0xFF5C66),   // 1 家庭（玫红）→ 深绛红
            (0xD63038, 0xFF646B),   // 2 邻居（青柠）→ 绯红
            (0xD93848, 0xFF6B78),   // 3 学校（薄荷绿）→ 朱红
            (0xDC3E3E, 0xFF6F6F),   // 4 便利店（青绿）→ 珊瑚红
            (0xC9342B, 0xF5655C),   // 5 餐厅（暖金黄）→ 焦砖红
            (0xB81D4E, 0xF55884),   // 6 役所（橘红）→ 梅子红
            (0xD92E54, 0xFF6285),   // 7 公司（电光紫）→ 玫赤红
            (0xD42A42, 0xFF5E75),   // 8 商场（葡萄紫）→ 猩红
            (0xD9323B, 0xFF646C),   // 9 医院（天蓝）→ 警示红
        ]
        let pair = pairs[(max(1, week) - 1) % pairs.count]
        return Color.dyn(Color.hex(pair.0), Color.hex(pair.1))
    }

    static func skillColor(_ s: Skill) -> Color {
        switch s {
        case .vocab: return coral
        case .kanji: return tangerine
        case .grammar: return indigo
        case .reading: return matcha
        case .listening: return Color(platform: Color.hex(0xB14DFF))
        case .translation: return sky
        }
    }
}

struct CardBox<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GamePanelBackground())
            .padding(.bottom, 5)
    }
}

struct Pill: View {
    let text: String
    var color: Color? = nil
    @Environment(\.sceneAccent) private var envAccent
    var body: some View {
        let c = color ?? envAccent ?? Theme.accent
        Text(text).font(.caption.weight(.heavy))
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(Capsule().fill(c.opacity(0.14)))
            .foregroundStyle(c)
    }
}

/// JLPT 级别标签：高对比实心胶囊，各级别区分清晰易读
struct LevelPill: View {
    let text: String
    init(text: String) { self.text = text }
    init(level: Int) { self.text = "N\(level)" }
    private var badgeColor: Color {
        switch text {
        case "N5": return Color(platform: Color.hex(0x18A86B))
        case "N4": return Color(platform: Color.hex(0x1E88E5))
        case "N3": return Color(platform: Color.hex(0x00897B))
        case "N2": return Color(platform: Color.hex(0x4F46E5))
        case "N1": return Color(platform: Color.hex(0xD9385A))
        default: return Theme.indigo
        }
    }
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(badgeColor))
            .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
            .shadow(color: badgeColor.opacity(0.35), radius: 2, y: 1)
    }
}

/// 级别筛选：0 全部 / 2 N2 / 3 N3
struct LevelFilter: View {
    @Binding var level: Int
    var body: some View {
        GameSegmented(selection: $level, options: [(L10n.tr("kotonohaApp.778fc8f9", "全部"), 0), ("N5", 5), ("N4", 4), ("N3", 3), ("N2", 2), ("N1", 1)])
            .frame(width: 340).help(L10n.tr("kotonohaApp.a8ead020", "按 JLPT 级别筛选"))
    }
}

protocol Leveled { var jlpt: Int { get } }
extension VocabItem: Leveled {}
extension KanjiItem: Leveled {}
extension GrammarItem: Leveled {}
extension ReadingPassage: Leveled {}
extension ListeningItem: Leveled {}

extension Array where Element: Leveled {
    /// 按 JLPT 级别筛选（0 = 全部）
    func level(_ lv: Int) -> [Element] { lv == 0 ? self : filter { $0.jlpt == lv } }
}

struct RingView: View {
    let value: Double
    var lineWidth: CGFloat = 12
    var color: Color? = nil
    @Environment(\.sceneAccent) private var envAccent
    @State private var animated: Double = 0
    var body: some View {
        let c = color ?? envAccent ?? Theme.accent
        let shown = max(0.001, min(1, animated))
        ZStack {
            Circle().stroke(GameColors.track, lineWidth: lineWidth)
            Circle().trim(from: 0, to: shown)
                .stroke(AngularGradient(colors: [c.opacity(0.75), c, Theme.gold], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * shown)),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .onAppear {
            animated = 0
            withAnimation(.spring(response: 0.95, dampingFraction: 0.80).delay(0.06)) {
                animated = value
            }
        }
        .onChange(of: value) { _, newVal in
            withAnimation(.spring(response: 0.75, dampingFraction: 0.82)) {
                animated = newVal
            }
        }
    }
}

/// 小镇向导コトネ（神社家的高中生）
struct Kotone: View {
    var mood: String = "😺"
    let line: String
    static func expr(_ m: String) -> Expr {
        switch m {
        case "😻", "😸", "🥳": return .happy
        case "😿": return .sad
        case "🙀": return .surprised
        case "😼": return .smug
        default: return .neutral
        }
    }
    var body: some View {
        RPGDialog(t: Cast.kotone, expr: Self.expr(mood), text: line)
    }
}

/// 日语文本，按设置显示振假名（0 全部 / 1 仅未掌握的 N2 词与汉字 / 2 不显示）
struct JPText: View {
    let text: String
    var size: CGFloat = 22
    var furigana: Bool = true
    @ObservedObject private var store = UserStore.shared

    var body: some View {
        let mode = store.state.settings.furigana
        if !furigana || mode == 2 || !JapaneseText.containsKanji(text) || JapaneseText.looksChinese(text) {
            Text(text).font(.custom(Theme.jpFont, size: size)).textSelection(.enabled)
        } else {
            let segs = JapaneseText.rubySegments(text)
            let hasVisibleRuby = segs.contains { show($0, mode) }
            if !hasVisibleRuby {
                Text(text).font(.custom(Theme.jpFont, size: size)).textSelection(.enabled)
            } else {
                let rubySize = max(9, size * 0.42)
                // 无振假名的片段按单字拆分，避免长假名块整体提前换行导致右侧大块留白
                let units: [(text: String, ruby: String?)] = segs.flatMap { seg -> [(String, String?)] in
                    if show(seg, mode), let r = seg.ruby {
                        return [(seg.text, r)]
                    }
                    return seg.text.map { (String($0), nil) }
                }
                WrapLayout(spacing: 0) {
                    ForEach(Array(units.enumerated()), id: \.offset) { _, u in
                        VStack(spacing: 0) {
                            Text(u.ruby ?? " ")
                                .font(.system(size: rubySize))
                                .foregroundStyle(.secondary)
                                .lineLimit(1).fixedSize()
                            Text(u.text).font(.custom(Theme.jpFont, size: size)).fixedSize()
                        }
                    }
                }
                .alignmentGuide(VerticalAlignment.center) { d in
                    d[VerticalAlignment.center] + rubySize * 0.6
                }
            }
        }
    }

    func show(_ seg: JapaneseText.RubySeg, _ mode: Int) -> Bool {
        guard seg.ruby != nil else { return false }
        if mode == 0 { return true }
        if let k = seg.key { return store.state.cards[k]?.isMastered != true }
        // 非 N2 词汇：其中含未掌握的 N2 汉字才标注
        return seg.text.contains { ch in
            let key = "k:\(ch)"
            return ContentLibrary.shared.kanjiMap[key] != nil && store.state.cards[key]?.isMastered != true
        }
    }
}

/// 带朗读按钮的日语
struct SpeakButton: View {
    let text: String
    var speaker = "F"
    var voice: String? = nil
    @ObservedObject private var speech = SpeechService.shared
    @ObservedObject private var store = UserStore.shared
    var body: some View {
        // 中文不朗读（日语语音读中文是一串怪音）；语音关闭时隐藏朗读按钮
        if store.state.settings.voiceOn && !JapaneseText.looksChinese(text) {
            Button { speech.speak(text, speaker: speaker, voice: voice, seed: text) } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .imageScale(.large)
            }
            .buttonStyle(.gameLink)
            .fixedSize()
            .contentShape(Rectangle().inset(by: -8))
            .help(speech.hasVoiceSource ? L10n.tr("kotonohaApp.8f84b8a0", "朗读") : L10n.tr("kotonohaApp.42b70993", "朗读（系统语音，建议在设置中配置自然语音）"))
        }
    }
}

/// 通用收藏按钮（词汇 / 语法 / 汉字）
struct BookmarkButton: View {
    let itemKey: String
    var lightOnDark: Bool = false
    @ObservedObject private var store = UserStore.shared

    var body: some View {
        let on = store.isBookmarked(itemKey)
        Button {
            store.toggleBookmark(itemKey)
        } label: {
            Image(systemName: on ? "star.fill" : "star")
                .imageScale(.medium)
                .foregroundStyle(on ? Theme.gold : (lightOnDark ? Color.white.opacity(0.75) : Color.secondary))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .contentShape(Rectangle().inset(by: -8))
        .help(on ? L10n.tr("bookmark.remove", "取消收藏") : L10n.tr("bookmark.add", "加入收藏本"))
    }
}
