import SwiftUI

@main
struct KotonohaApp: App {
    @StateObject private var store = UserStore.shared
    @StateObject private var speech = SpeechService.shared
    @StateObject private var ai = ClaudeService.shared


    var body: some Scene {
        WindowGroup("言の葉町") {
            RootView()
                .environmentObject(store)
                .environmentObject(speech)
                .environmentObject(ai)
                .frame(minWidth: 1000, minHeight: 700)
                .onAppear {
                    let s = store.state.settings
                    Reminders.schedule(hour: s.reminderHour, minute: s.reminderMinute, on: s.remindersOn)
                }
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("前往") {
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

        MenuBarExtra {
            QuickReviewView()
                .environmentObject(store)
                .environmentObject(speech)
                .environmentObject(ai)
        } label: {
            Label("言の葉", systemImage: "character.book.closed.ja")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(store)
                .environmentObject(speech)
                .environmentObject(ai)
                .frame(width: 560, height: 620)
        }
    }
}

// MARK: - 主题

enum Theme {
    static let accent = Color(red: 0.85, green: 0.33, blue: 0.35)      // 朱色
    static let indigo = Color(red: 0.20, green: 0.27, blue: 0.52)      // 藍色
    static let matcha = Color(red: 0.45, green: 0.62, blue: 0.36)
    static let gold = Color(red: 0.90, green: 0.68, blue: 0.20)
    static let paper = Color(nsColor: .textBackgroundColor)
    static let jpFont = "Hiragino Mincho ProN"

    static func skillColor(_ s: Skill) -> Color {
        switch s {
        case .vocab: return accent
        case .kanji: return .orange
        case .grammar: return indigo
        case .reading: return matcha
        case .listening: return .purple
        case .translation: return .teal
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
            .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.06)))
    }
}

struct Pill: View {
    let text: String
    var color: Color = Theme.accent
    var body: some View {
        Text(text).font(.caption.bold())
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.15)))
            .foregroundStyle(color)
    }
}

/// JLPT 级别标签：N3 青色、N2 藍色
struct LevelPill: View {
    let text: String
    init(text: String) { self.text = text }
    init(level: Int) { self.text = "N\(level)" }
    var body: some View { Pill(text: text, color: text == "N3" ? .teal : Theme.indigo) }
}

/// 级别筛选：0 全部 / 2 N2 / 3 N3
struct LevelFilter: View {
    @Binding var level: Int
    var body: some View {
        Picker("", selection: $level) {
            Text("全部").tag(0); Text("N2").tag(2); Text("N3").tag(3)
        }.pickerStyle(.segmented).frame(width: 150).help("按 JLPT 级别筛选")
    }
}

extension Array {
    /// 按级别筛选时合并 N2 与 N3 两个数组
    static func byLevel(_ lv: Int, n2: [Element], n3: [Element]) -> [Element] { (lv == 3 ? [] : n2) + (lv == 2 ? [] : n3) }
}

struct RingView: View {
    let value: Double
    var lineWidth: CGFloat = 12
    var color: Color = Theme.accent
    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.15), lineWidth: lineWidth)
            Circle().trim(from: 0, to: max(0.001, min(1, value)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.8), value: value)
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
        HStack(alignment: .top, spacing: 10) {
            TownieAvatar(t: Cast.kotone, expr: Self.expr(mood), size: 46)
            Text(line)
                .font(.callout)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.gold.opacity(0.15)))
        }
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
            WrapLayout(spacing: 0) {
                ForEach(Array(segs.enumerated()), id: \.offset) { _, seg in
                    VStack(spacing: 0) {
                        Text(show(seg, mode) ? (seg.ruby ?? " ") : " ")
                            .font(.system(size: max(9, size * 0.42)))
                            .foregroundStyle(.secondary)
                            .lineLimit(1).fixedSize()
                        Text(seg.text).font(.custom(Theme.jpFont, size: size)).fixedSize()
                    }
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
    @EnvironmentObject var speech: SpeechService
    var body: some View {
        // 中文不朗读（日语语音读中文是一串怪音）
        if !JapaneseText.looksChinese(text) {
            Button { speech.speak(text, speaker: speaker, seed: text) } label: {
                Image(systemName: "speaker.wave.2.fill")
            }
            .buttonStyle(.borderless)
            .help(speech.naturalAvailable ? "朗读" : "朗读（系统语音，建议在设置中配置自然语音）")
        }
    }
}
