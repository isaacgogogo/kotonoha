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
    static let levelNames = ["", "N4 入门", "N3 轻松", "N3+ 稍难", "N2 标准", "N2+ 挑战"]

    static func levelName(_ l: Double) -> String { levelNames[min(5, max(1, Int(l.rounded())))] }

    /// 写给 AI 的难度说明
    static func levelSpec(_ l: Double) -> String {
        switch Int(l.rounded()) {
        case ...1: return "JLPT N4 水平：只用最基础的词汇和语法，句子短（20 字以内），です・ます体为主"
        case 2: return "JLPT N3 水平：常用词汇，句子较短，少量 N3 语法，几乎不用 N2 词汇"
        case 3: return "JLPT N3 到 N2 之间：以 N3 为主，适度加入 N2 词汇和语法"
        case 4: return "JLPT N2 水平：正常使用 N2 词汇和语法，句子长短自然"
        default: return "JLPT N2 上限：较多 N2 词汇、书面表达和较长的复句"
        }
    }

    static let themes = ["推理・法庭", "日常生活", "职场", "校园", "奇幻冒险", "温馨治愈", "旅行美食"]
    static let lengths: [(label: String, chars: Int)] = [("短 ~600字", 600), ("中 ~1200字", 1200), ("长 ~2000字", 2000)]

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
    static func mined(_ m: MinedSentence, mastery: Int) -> Question {
        let ch = JapaneseText.chunks(m.ja, target: 5)
        let explain = "\(m.ja)\n\(m.zh)\n出处：\(m.source)"
        if !m.zh.isEmpty && (mastery >= 2 || ch.count < 3) {
            return Question(kind: .translateZhJa, skill: .translation, itemKey: m.key, title: "摘句 · 汉译日",
                            prompt: m.zh, subPrompt: "还记得原句吗？出处：\(m.source)",
                            reference: m.ja, placeholder: "输入日语原句", xp: 18)
        }
        return Question(kind: .reorder, skill: .reading, itemKey: m.key, title: "摘句 · 排列",
                        prompt: m.zh.isEmpty ? "把词块排成原句" : m.zh, subPrompt: "出处：\(m.source)",
                        answers: [m.ja], explanation: explain, chunks: ch.count >= 2 ? ch : [m.ja], xp: 12)
    }
}
