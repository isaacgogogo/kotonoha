import Foundation

// MARK: - 内容数据结构

struct VocabItem: Identifiable, Codable, Hashable {
    let id: String
    let word: String
    let reading: String
    let meaning: String
    let week: Int
    let pos: String
    let exJa: String
    let exZh: String
    var level: Int? = nil
    var key: String { "v:\(id)" }
    var jlpt: Int { level ?? 2 }
}

struct KanjiWord: Codable, Hashable {
    let word: String
    let reading: String
    let meaning: String
}

struct KanjiItem: Identifiable, Codable, Hashable {
    let char: String
    let on: String
    let kun: String
    let meaning: String
    let week: Int
    let parts: String
    let story: String
    let words: [KanjiWord]
    var level: Int? = nil
    var jlpt: Int { level ?? 2 }
    var id: String { char }
    var key: String { "k:\(char)" }
}

struct GrammarExample: Codable, Hashable {
    let ja: String
    let zh: String
    let hit: String  // 句中体现该语法的片段，用于挖空
}

struct GrammarMistake: Codable, Hashable {
    let wrong: String
    let right: String
    let note: String
}

struct GrammarItem: Identifiable, Codable, Hashable {
    let id: String
    let pattern: String
    let meaning: String
    let connection: String
    let nuance: String
    let week: Int
    let group: String
    let examples: [GrammarExample]
    let mistake: GrammarMistake?
    var level: Int? = nil
    var jlpt: Int { level ?? 2 }
    var key: String { "g:\(id)" }
}

struct ReadingQuestion: Codable, Hashable {
    let q: String
    let choices: [String]
    let answer: Int
    let evidence: Int?   // 证据句序号（按句号切分后的下标）
    let explain: String
}

struct ReadingPassage: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let week: Int
    let kind: String     // 短文/中文/長文/情報検索/統合理解
    let text: String
    let questions: [ReadingQuestion]
    let summaryHint: String
    var level: Int? = nil
    var jlpt: Int { level ?? 2 }

    var sentences: [String] { JapaneseText.splitSentences(text) }

    var displayKind: String { Self.displayKind(kind) }

    static func displayKind(_ kind: String) -> String {
        switch kind {
        case "短文": return L10n.tr("reading.kind.short", "短篇")
        case "中文": return L10n.tr("reading.kind.medium", "中篇")
        case "長文": return L10n.tr("reading.kind.long", "长篇")
        default: return kind
        }
    }
}

struct ListeningLine: Codable, Hashable {
    let speaker: String  // M / F / N(旁白)
    let text: String
    var voice: String? = nil

    init(speaker: String, text: String, voice: String? = nil) {
        self.speaker = speaker
        self.text = text
        self.voice = voice
    }
}

struct ListeningItem: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let week: Int
    let kind: String     // 課題理解/ポイント理解/概要理解/即時応答
    let lines: [ListeningLine]
    let question: String
    let choices: [String]
    let answer: Int
    let explain: String
    let translation: String
    var level: Int? = nil
    var jlpt: Int { level ?? 2 }
}

struct KeigoItem: Codable, Hashable, Identifiable {
    let plain: String
    let target: String   // 尊敬 / 謙譲 / 丁寧
    let answers: [String]
    let note: String
    var id: String { plain + target }
}

struct StoryChoice: Codable, Hashable {
    let text: String
    let zh: String
    let reply: String
    let replyZh: String
}

struct StoryScene: Codable, Hashable {
    let speaker: String
    let text: String
    let zh: String
    var choices: [StoryChoice]? = nil
}

struct StoryEpisode: Codable, Hashable, Identifiable {
    let day: Int
    let week: Int
    let ep: Int
    let title: String
    let scenes: [StoryScene]
    var id: Int { day }
}

struct TownArea: Codable, Hashable, Identifiable {
    let week: Int
    let name: String
    let nameJa: String
    let emoji: String
    let theme: String
    let npc: String
    let boss: String
    let chatScenario: String
    let essayTopic: String
    var id: Int { week }
}

// MARK: - N2 题型专用素材（語形成・言い換え類義・用法）

/// 語形成 / 言い換え類義：s 为题干（含（　）或【】），a 为正确答案，c 为四个选项
struct JLPTChoiceItem: Codable, Hashable {
    let s: String
    let a: String
    let c: [String]
    let ex: String
}

/// 用法：四个例句中只有一个用法正确
struct JLPTUsageItem: Codable, Hashable {
    let w: String
    let r: String
    let c: [String]
    let a: Int
    let ex: String
}

struct JLPTVocabSet: Codable {
    var goukei: [JLPTChoiceItem] = []
    var iikae: [JLPTChoiceItem] = []
    var youhou: [JLPTUsageItem] = []
}

/// 文章の文法：一篇短文中挖 5 个空，每空四选一
struct BunshouBlank: Codable, Hashable {
    let choices: [String]
    let answer: Int
    let explain: String
}
struct BunshouItem: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let text: String        // 空格写作（１）（２）…
    let blanks: [BunshouBlank]
}

/// N3 专用题型素材
struct N3JLPTSet: Codable {
    var iikae: [JLPTChoiceItem] = []
    var youhou: [JLPTUsageItem] = []
    var bunshou: [BunshouItem] = []
}

/// 一个级别的全部内容（N3 补强线使用）
struct LevelPack {
    var vocab: [VocabItem] = []
    var kanji: [KanjiItem] = []
    var grammar: [GrammarItem] = []
    var readings: [ReadingPassage] = []
    var listening: [ListeningItem] = []
    var jlpt = N3JLPTSet()
    var orderedVocabKeys: [String] = []
    var orderedKanjiKeys: [String] = []
    var orderedGrammarKeys: [String] = []
}

// MARK: - 内容库

/// 小游戏词表：自他动词对、拟声拟态词
struct VerbPair: Codable, Hashable, Identifiable {
    let id: String
    let ji: String, jiR: String, ta: String, taR: String
    let zh: String, jiEx: String, taEx: String
}
struct Onomatopoeia: Codable, Hashable, Identifiable {
    let id: String
    let w: String, g: String, zh: String, ex: String, exZh: String
}
struct MiniGameSet: Codable {
    var verbPairs: [VerbPair] = []
    var onomatopoeia: [Onomatopoeia] = []
}

final class ContentLibrary {
    static let shared = ContentLibrary()

    private(set) var vocab: [VocabItem] = []
    private(set) var kanji: [KanjiItem] = []
    private(set) var grammar: [GrammarItem] = []
    private(set) var readings: [ReadingPassage] = []
    private(set) var listening: [ListeningItem] = []
    private(set) var keigo: [KeigoItem] = []
    private(set) var stories: [StoryEpisode] = []
    private(set) var areas: [TownArea] = []
    private(set) var jlpt = JLPTVocabSet()
    private(set) var mini = MiniGameSet()
    /// N3 内容（N3 模考与 N3 题型用：主内容中 level == 3 的子集）
    private(set) var n3 = LevelPack()
    private var vocabByLevel: [Int: [VocabItem]] = [:]
    private var grammarByLevel: [Int: [GrammarItem]] = [:]
    private var kanjiByLevel: [Int: [KanjiItem]] = [:]

    /// 学习顺序（按周排列），加载时计算一次
    private(set) var orderedVocabKeys: [String] = []
    private(set) var orderedKanjiKeys: [String] = []
    private(set) var orderedGrammarKeys: [String] = []

    private var vocabMap: [String: VocabItem] = [:]
    private(set) var kanjiMap: [String: KanjiItem] = [:]
    private var grammarMap: [String: GrammarItem] = [:]

    private init() { load() }

    func load() {
        vocab = Self.loadVocabTSV("vocab") + loadUserJSON("ai_vocab.json", [VocabItem].self)
        kanji = Self.loadJSON("kanji", [KanjiItem].self)
        grammar = Self.loadJSON("grammar", [GrammarItem].self)
        readings = Self.loadJSON("reading", [ReadingPassage].self) + loadUserJSON("ai_reading.json", [ReadingPassage].self)
        listening = Self.loadJSON("listening", [ListeningItem].self) + loadUserJSON("ai_listening.json", [ListeningItem].self)
        keigo = Self.loadJSON("keigo", [KeigoItem].self)
        stories = Self.loadJSON("story", [StoryEpisode].self).sorted { $0.day < $1.day }
        areas = Self.loadJSON("areas", [TownArea].self).sorted { $0.week < $1.week }
        if let u = Self.url("jlpt_vocab", "json"), let d = try? Data(contentsOf: u),
           let j = try? JSONDecoder().decode(JLPTVocabSet.self, from: d) { jlpt = j }
        n3 = Self.loadN3(from: self)
        // 学习顺序：场景 → 级别由浅到深（N5→N1）→ id
        orderedVocabKeys = vocab.sorted { ($0.week, -$0.jlpt, $0.id) < ($1.week, -$1.jlpt, $1.id) }.map(\.key)
        orderedKanjiKeys = kanji.sorted { ($0.week, -$0.jlpt, $0.char) < ($1.week, -$1.jlpt, $1.char) }.map(\.key)
        orderedGrammarKeys = grammar.sorted { ($0.week, -$0.jlpt, $0.id) < ($1.week, -$1.jlpt, $1.id) }.map(\.key)
        vocabMap = Dictionary(vocab.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        kanjiMap = Dictionary(kanji.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        grammarMap = Dictionary(grammar.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        vocabByLevel = Dictionary(grouping: vocab, by: \.jlpt)
        grammarByLevel = Dictionary(grouping: grammar, by: \.jlpt)
        kanjiByLevel = Dictionary(grouping: kanji, by: \.jlpt)
        var lex: [(word: String, reading: String, key: String?)] = vocab.map { ($0.word, $0.reading, $0.key) }
        for k in kanji { for w in k.words { lex.append((w.word, w.reading, nil)) } }
        // JLPT 用法题的词（不在词汇表里的，如「食い違う」）也给出准确读音，避免分词器猜错
        for it in jlpt.youhou + n3.jlpt.youhou { lex.append((it.w, it.r, nil)) }
        JapaneseText.configureLexicon(lex)
    }

    /// 所有内容知识点的 key（用于清理旧版本留下的孤儿卡片）
    var allContentKeys: Set<String> { Set(vocabMap.keys).union(kanjiMap.keys).union(grammarMap.keys) }

    func vocabItem(_ key: String) -> VocabItem? { vocabMap[key] }
    func kanjiItem(_ key: String) -> KanjiItem? { kanjiMap[key] }
    func grammarItem(_ key: String) -> GrammarItem? { grammarMap[key] }

    /// 任意 key 对应的 JLPT 级别（1〜5）；摘句等返回 nil
    func level(forKey key: String?) -> Int? {
        guard let key else { return nil }
        if let v = vocabMap[key] { return v.jlpt }
        if let k = kanjiMap[key] { return k.jlpt }
        if let g = grammarMap[key] { return g.jlpt }
        return nil
    }

    /// 出干扰项用的同级别池（数量太少时退回全部）
    func vocabSet(_ v: VocabItem) -> [VocabItem] { let p = vocabByLevel[v.jlpt] ?? []; return p.count >= 20 ? p : vocab }
    func grammarSet(_ g: GrammarItem) -> [GrammarItem] { let p = grammarByLevel[g.jlpt] ?? []; return p.count >= 12 ? p : grammar }
    func kanjiSet(_ k: KanjiItem) -> [KanjiItem] { let p = kanjiByLevel[k.jlpt] ?? []; return p.count >= 10 ? p : kanji }

    /// 某一级别的内容（模考用）
    func vocab(level: Int) -> [VocabItem] { vocabByLevel[level] ?? [] }
    func grammar(level: Int) -> [GrammarItem] { grammarByLevel[level] ?? [] }
    func kanji(level: Int) -> [KanjiItem] { kanjiByLevel[level] ?? [] }
    func readings(level: Int) -> [ReadingPassage] { readings.filter { $0.jlpt == level } }
    func listening(level: Int) -> [ListeningItem] { listening.filter { $0.jlpt == level } }

    /// N3 线：主内容中的 N3 部分 + N3 专用题型
    static func loadN3(from lib: ContentLibrary) -> LevelPack {
        var p = LevelPack()
        p.vocab = lib.vocab.filter { $0.jlpt == 3 }
        p.kanji = lib.kanji.filter { $0.jlpt == 3 }
        p.grammar = lib.grammar.filter { $0.jlpt == 3 }
        p.readings = lib.readings.filter { $0.jlpt == 3 }
        p.listening = lib.listening.filter { $0.jlpt == 3 }
        if let u = url("n3_jlpt", "json"), let d = try? Data(contentsOf: u),
           let j = try? JSONDecoder().decode(N3JLPTSet.self, from: d) { p.jlpt = j }
        p.orderedVocabKeys = p.vocab.sorted { ($0.week, $0.id) < ($1.week, $1.id) }.map(\.key)
        p.orderedKanjiKeys = p.kanji.sorted { $0.week < $1.week }.map(\.key)
        p.orderedGrammarKeys = p.grammar.sorted { ($0.week, $0.id) < ($1.week, $1.id) }.map(\.key)
        return p
    }

    func area(week: Int) -> TownArea? { areas.first { $0.week == week } ?? areas.last }
    /// 场景短标签，如「🏫 学校」
    func sceneLabel(_ week: Int) -> String { areas.first { $0.week == week }.map { "\($0.emoji) \($0.name)" } ?? L10n.tr("content.068afb68", "场景 {0}", week) }
    func stories(week: Int) -> [StoryEpisode] { stories.filter { $0.week == week }.sorted { $0.ep < $1.ep } }
    func story(week: Int, ep: Int) -> StoryEpisode? { stories.first { $0.week == week && $0.ep == ep } }

    /// 学习顺序：按周排列的新知识点

    /// 显示用：任意 key 的标题
    func title(for key: String) -> String {
        if let v = vocabMap[key] { return "\(v.word)（\(v.reading)）" }
        if let k = kanjiMap[key] { return L10n.tr("content.28d73b75", "汉字「{0}」", k.char) }
        if let g = grammarMap[key] { return g.pattern }
        return key
    }

    func meaning(for key: String) -> String {
        if let v = vocabMap[key] { return v.meaning }
        if let k = kanjiMap[key] { return k.meaning }
        if let g = grammarMap[key] { return g.meaning }
        return ""
    }

    // MARK: 加载

    static func url(_ name: String, _ ext: String) -> URL? {
        L10n.activeBundle.url(forResource: name, withExtension: ext)
            ?? Bundle.main.url(forResource: name, withExtension: ext)
    }

    static func loadJSON<T: Decodable>(_ name: String, _ type: T.Type) -> T where T: RangeReplaceableCollection {
        guard let u = url(name, "json"), let data = try? Data(contentsOf: u) else {
            print("⚠️ 内容文件缺失: \(name).json")
            return T()
        }
        do { return try JSONDecoder().decode(T.self, from: data) } catch {
            print("⚠️ 解析失败 \(name).json: \(error)")
            return T()
        }
    }

    private func loadUserJSON<T: Decodable>(_ file: String, _ type: T.Type) -> T where T: RangeReplaceableCollection {
        let u = Persistence.dir.appendingPathComponent(file)
        guard let data = try? Data(contentsOf: u) else { return T() }
        return (try? JSONDecoder().decode(T.self, from: data)) ?? T()
    }

    /// vocab.tsv：id \t 単語 \t 読み \t 中文 \t 场景 \t 词性 \t 例句 \t 例句中文 \t 级别
    static func loadVocabTSV(_ name: String) -> [VocabItem] {
        guard let u = url(name, "tsv"), let s = try? String(contentsOf: u, encoding: .utf8) else { return [] }
        var out: [VocabItem] = []
        for line in s.split(separator: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.isEmpty || t.hasPrefix("#") { continue }
            let c = t.components(separatedBy: "\t")
            guard c.count >= 5 else { continue }
            out.append(VocabItem(id: c[0], word: c[1], reading: c[2], meaning: c[3],
                                 week: Int(c[4]) ?? 1, pos: c.count > 5 ? c[5] : "",
                                 exJa: c.count > 6 ? c[6] : "", exZh: c.count > 7 ? c[7] : "",
                                 level: c.count > 8 ? Int(c[8]) : nil))
        }
        return out
    }

    // MARK: AI 扩展内容保存

    func appendAIReading(_ p: ReadingPassage) {
        var arr = loadUserJSON("ai_reading.json", [ReadingPassage].self)
        arr.append(p)
        saveUser(arr, "ai_reading.json"); load()
    }

    func appendAIListening(_ l: ListeningItem) {
        var arr = loadUserJSON("ai_listening.json", [ListeningItem].self)
        arr.append(l)
        saveUser(arr, "ai_listening.json"); load()
    }

    func appendAIVocab(_ v: [VocabItem]) {
        var arr = loadUserJSON("ai_vocab.json", [VocabItem].self)
        let existing = Set(vocab.map(\.word))
        arr.append(contentsOf: v.filter { !existing.contains($0.word) })
        saveUser(arr, "ai_vocab.json"); load()
    }

    private func saveUser<T: Encodable>(_ v: T, _ file: String) {
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted]
        try? enc.encode(v).write(to: Persistence.dir.appendingPathComponent(file))
    }
}
