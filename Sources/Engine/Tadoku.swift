import Foundation

// MARK: - 多读：故事数据

struct TadokuSentence: Codable, Hashable {
    let ja: String
    let zh: String
}

struct TadokuStory: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let theme: String
    let level: Double
    var date = Date()
    let paragraphs: [[TadokuSentence]]

    init(id: String, title: String, theme: String, level: Double, date: Date = Date(), paragraphs: [[TadokuSentence]]) {
        self.id = id; self.title = title; self.theme = theme; self.level = level; self.date = date; self.paragraphs = paragraphs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        theme = try c.decode(String.self, forKey: .theme)
        level = try c.decode(Double.self, forKey: .level)
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        paragraphs = try c.decode([[TadokuSentence]].self, forKey: .paragraphs)
    }

    var sentences: [TadokuSentence] { paragraphs.flatMap { $0 } }
    var text: String { paragraphs.map { $0.map(\.ja).joined() }.joined(separator: "\n") }
    var chars: Int { JapaneseText.charCount(text) }
}

/// 多读书架：生成过的故事保存在 tadoku_stories.json（最多 60 篇）
@MainActor
final class TadokuShelf: ObservableObject {
    static let shared = TadokuShelf()
    @Published private(set) var stories: [TadokuStory] = []
    private let file = Persistence.dir.appendingPathComponent("tadoku_stories.json")

    private init() {
        if let d = try? Data(contentsOf: file), let s = try? JSONDecoder.iso.decode([TadokuStory].self, from: d) {
            stories = s
        }
    }

    func add(_ s: TadokuStory) {
        stories.insert(s, at: 0)
        if stories.count > 60 { stories.removeLast(stories.count - 60) }
        save()
    }

    func remove(_ id: String) {
        stories.removeAll { $0.id == id }
        save()
    }

    private func save() {
        if let d = try? JSONEncoder.iso.encode(stories) { try? d.write(to: file, options: .atomic) }
    }
}

// MARK: - 难度

enum Tadoku {
    static let levelNames = ["", L10n.tr("tadoku.lvN5", "N5 入门"), L10n.tr("tadoku.lvN4", "N4 基础"), L10n.tr("tadoku.lvN3", "N3 进阶"), L10n.tr("tadoku.lvN2", "N2 标准"), L10n.tr("tadoku.lvN1", "N1 挑战")]

    static func levelName(_ l: Double) -> String { levelNames[min(5, max(1, Int(l.rounded())))] }

    /// 将多读难度（1–5）映射为 JLPT 等级（5–1，对应 N5–N1）
    static func jlptLevel(_ l: Double) -> Int {
        6 - min(5, max(1, Int(l.rounded())))
    }

    /// 写给 AI 的难度说明
    static func levelSpec(_ l: Double) -> String {
        switch Int(l.rounded()) {
        case ...1: return L10n.tr("tadoku.specN5", "JLPT N5 水平：只用最基础的日常词汇和句型，句子简短（15 字左右），です・ます体")
        case 2: return L10n.tr("tadoku.168b6606", "JLPT N4 水平：常用基础词汇和语法，句子简短自然，です・ます体为主")
        case 3: return L10n.tr("tadoku.13fca5f2", "JLPT N3 水平：日常与叙事词汇，自然使用 N3 语法，情节完整")
        case 4: return L10n.tr("tadoku.6d159413", "JLPT N2 水平：正常使用 N2 词汇和语法，句子长短自然")
        default: return L10n.tr("tadoku.specN1", "JLPT N1 水平：丰富书面语、精准词汇和复杂长句，富有文学或思辨色彩")
        }
    }

    /// 内置离线精选长篇多读故事（带分段与逐句中文翻译）
    static let builtinStories: [TadokuStory] = {
        let url = Bundle.main.url(forResource: "tadoku", withExtension: "json", subdirectory: "Content")
            ?? Bundle.main.url(forResource: "tadoku", withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url),
              let arr = try? JSONDecoder().decode([TadokuStory].self, from: data) else { return [] }
        return arr
    }()

    static let themes = [L10n.tr("tadoku.a058ad11", "推理・法庭"), L10n.tr("tadoku.dailyLife", "日常生活"), L10n.tr("tadoku.20dc4e44", "职场"), L10n.tr("tadoku.d2eb0e3e", "校园"), L10n.tr("tadoku.c6c881a2", "奇幻冒险"), L10n.tr("tadoku.dbb39330", "温馨治愈"), L10n.tr("tadoku.2fd72fbd", "旅行美食")]
    static let lengths: [(label: String, chars: Int)] = [(L10n.tr("tadoku.lenShort", "短 ~600字"), 600), (L10n.tr("tadoku.lenMedium", "中 ~1200字"), 1200), (L10n.tr("tadoku.62931715", "长 ~2000字"), 2000)]

    /// 读后感调整难度：轻松 +0.5，刚好不变，吃力 −1
    static func adjusted(_ l: Double, rating: Int) -> Double {
        switch rating {
        case 0: return min(5, l + 0.5)
        case 2: return max(1, l - 1)
        default: return l
        }
    }

    /// 最近学过的语法（用来自然地写进故事里）
    @MainActor
    static func recentGrammar(_ n: Int) -> [GrammarItem] {
        let st = UserStore.shared.state
        return st.cards.filter { $0.key.hasPrefix("g:") }
            .sorted { $0.value.learnedAt > $1.value.learnedAt }
            .prefix(n).compactMap { ContentLibrary.shared.grammarItem($0.key) }
    }

    /// 学过的词（随机抽一些给 AI 参考）
    @MainActor
    static func learnedWords(_ n: Int) -> [String] {
        let st = UserStore.shared.state
        return st.cards.keys.filter { $0.hasPrefix("v:") }.shuffled().prefix(n)
            .compactMap { ContentLibrary.shared.vocabItem($0)?.word }
    }
}

// MARK: - 摘句复习题

extension QuestionFactory {
    /// 去掉对话里的说话人标记（「A：」「Ｂ：」「店員：」之类），出题只用句子本身
    static func minedText(_ ja: String) -> String {
        ja.replacingOccurrences(of: "^[^。、！？「」]{1,6}[：:]\\s*", with: "", options: .regularExpression)
    }

    /// 摘句复习：在排列、填空、选词块、汉译日之间轮换，不会每次都是同一种题
    @MainActor static func mined(_ m: MinedSentence, mastery: Int) -> Question {
        let ja = minedText(m.ja)
        let ch = JapaneseText.chunks(ja, target: 5)
        let explain = L10n.tr("tadoku.d61ca0e9", "{0}{1}\n出处：{2}", ja, m.zh.isEmpty ? "" : "\n\(m.zh)", m.source)
        let hintZh = m.zh.isEmpty ? L10n.tr("tadoku.ee64faed", "出处：{0}", m.source) : m.zh
        var forms = [0, 1, 2]                        // 0 排列 1 填空 2 选词块
        if ch.count < 3 { forms = [1] }
        if mastery >= 1 { forms.removeAll { $0 == 0 } }
        if !m.zh.isEmpty && mastery >= 1 { forms += [3, 3] }   // 3 汉译日
        if forms.isEmpty { forms = [1] }
        // 挖空：挑一个不在句首、长度适中的词块
        let gapIdx = ch.indices.filter { $0 > 0 && ch[$0].count >= 2 }.randomElement() ?? (ch.count > 1 ? 1 : 0)
        let gap = ch.indices.contains(gapIdx) ? ch[gapIdx].trimmingCharacters(in: CharacterSet(charactersIn: "、。")) : ja
        let blanked = ch.enumerated().map { i, c in
            guard i == gapIdx else { return c }
            return "（　　）" + (c.hasSuffix("、") ? "、" : c.hasSuffix("。") ? "。" : "")
        }.joined()
        switch forms.randomElement()! {
        case 3:
            return Question(kind: .translateZhJa, skill: .translation, itemKey: m.key, title: L10n.tr("tadoku.e4f87511", "摘句 · 汉译日"),
                            prompt: m.zh, subPrompt: L10n.tr("tadoku.fc67d58c", "还记得原句吗？出处：{0}", m.source),
                            reference: ja, placeholder: L10n.tr("tadoku.15e287b5", "输入日语原句"), xp: 18)
        case 1 where !gap.isEmpty && gap != ja:
            return Question(kind: .input, skill: .reading, itemKey: m.key, title: L10n.tr("tadoku.ec520c55", "摘句 · 填空"),
                            prompt: blanked, subPrompt: hintZh, hint: L10n.tr("tadoku.91a143d1", "提示：{0} 个字，以「{1}」开头", gap.count, gap.prefix(1)),
                            answers: [gap], explanation: explain, placeholder: L10n.tr("questions.88b503fb", "填入空格部分"), xp: 14)
        case 2 where !gap.isEmpty && gap != ja:
            // 干扰项：其他摘句或阅读文章里的词块
            let others = UserStore.shared.state.mined.filter { $0.id != m.id }.flatMap { JapaneseText.chunks(minedText($0.ja), target: 5) }
                + ContentLibrary.shared.readings.shuffled().prefix(6).flatMap { JapaneseText.chunks(JapaneseText.splitSentences($0.text).randomElement() ?? "", target: 5) }
            let ds = others.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "、。")) }
                .filter { !$0.isEmpty && $0 != gap && !ja.contains($0) }.uniqued().shuffled().prefix(3)
            if ds.count == 3 {
                return Question(kind: .choice, skill: .reading, itemKey: m.key, title: L10n.tr("tadoku.8836b864", "摘句 · 选词块"),
                                prompt: blanked, subPrompt: hintZh, choices: ([gap] + ds).shuffled(), answers: [gap],
                                explanation: explain, xp: 12)
            }
            fallthrough
        default:
            if ch.count >= 3 {
                return Question(kind: .reorder, skill: .reading, itemKey: m.key, title: L10n.tr("tadoku.77b2820a", "摘句 · 排列"),
                                prompt: m.zh.isEmpty ? L10n.tr("tadoku.39c1ceb7", "把词块排成原句") : m.zh, subPrompt: L10n.tr("tadoku.ee64faed", "出处：{0}", m.source),
                                answers: [ja], explanation: explain, chunks: ch, xp: 12)
            }
            return Question(kind: .input, skill: .reading, itemKey: m.key, title: L10n.tr("tadoku.ec520c55", "摘句 · 填空"),
                            prompt: blanked, subPrompt: hintZh, answers: [gap], explanation: explain,
                            placeholder: L10n.tr("questions.88b503fb", "填入空格部分"), xp: 14)
        }
    }
}
