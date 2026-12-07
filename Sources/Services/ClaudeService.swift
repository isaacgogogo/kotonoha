import Foundation

/// Claude API（原始 HTTP 调用，Swift 无官方 SDK）
@MainActor
final class ClaudeService: ObservableObject {
    static let shared = ClaudeService()
    @Published var lastError: String = ""

    var available: Bool { !UserStore.shared.claudeKey.isEmpty }
    var model: String { UserStore.shared.state.settings.claudeModel }

    enum AIError: LocalizedError {
        case noKey, http(Int, String), refusal, badJSON(String)
        var errorDescription: String? {
            switch self {
            case .noKey: return "未设置 Claude API Key（设置 → AI）"
            case .http(let c, let m): return "API 错误 \(c)：\(m)"
            case .refusal: return "AI 拒绝了该请求"
            case .badJSON(let s): return "AI 返回格式异常：\(s.prefix(120))"
            }
        }
    }

    // MARK: 底层调用

    /// 发送请求，返回最终文本。schema 不为空时使用结构化输出。
    func send(system: String, messages: [[String: Any]], schema: [String: Any]? = nil,
              effort: String = "low", maxTokens: Int = 8000) async throws -> String {
        let key = UserStore.shared.claudeKey
        guard !key.isEmpty else { throw AIError.noKey }
        var body: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "system": [["type": "text", "text": system, "cache_control": ["type": "ephemeral"]]],
            "messages": messages,
        ]
        var output: [String: Any] = [:]
        if model.hasPrefix("claude-opus") || model.hasPrefix("claude-sonnet") || model.hasPrefix("claude-fable") {
            output["effort"] = effort
        }
        if let schema { output["format"] = ["type": "json_schema", "schema": schema] }
        if !output.isEmpty { body["output_config"] = output }
        let useFallback = model.hasPrefix("claude-opus-5") || model.hasPrefix("claude-sonnet-5-5") || model.hasPrefix("claude-fable")
        if useFallback { body["fallbacks"] = "default" }

        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        req.httpMethod = "POST"
        req.timeoutInterval = 180
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        if useFallback { req.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta") }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard code == 200 else {
            let msg = ((json["error"] as? [String: Any])?["message"] as? String) ?? String(decoding: data.prefix(300), as: UTF8.self)
            lastError = msg
            throw AIError.http(code, msg)
        }
        if (json["stop_reason"] as? String) == "refusal" { throw AIError.refusal }
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks.filter { ($0["type"] as? String) == "text" }.compactMap { $0["text"] as? String }.joined()
        return text
    }

    func sendJSON<T: Decodable>(_ type: T.Type, system: String, user: String, schema: [String: Any],
                                effort: String = "low", maxTokens: Int = 8000) async throws -> T {
        let text = try await send(system: system, messages: [["role": "user", "content": user]],
                                  schema: schema, effort: effort, maxTokens: maxTokens)
        guard let d = text.data(using: .utf8), let v = try? JSONDecoder().decode(T.self, from: d) else {
            throw AIError.badJSON(text)
        }
        return v
    }

    // MARK: Schema 工具

    static func obj(_ props: [String: Any]) -> [String: Any] {
        ["type": "object", "properties": props, "required": Array(props.keys), "additionalProperties": false]
    }
    static let str: [String: Any] = ["type": "string"]
    static let int: [String: Any] = ["type": "integer"]
    static let bool: [String: Any] = ["type": "boolean"]
    static func arr(_ item: [String: Any]) -> [String: Any] { ["type": "array", "items": item] }

    static let tutorSystem = """
    你是一位资深的日语老师，学生是中文母语者，日语水平在 N3 到 N2 之间，目标是通过 JLPT N2。
    评分要公正：语法正确、意思准确、表达自然即可给高分，不要求和参考答案一字不差。
    反馈一律用简体中文，简洁具体（指出哪里错、为什么、怎么改），日语例子保留日语。
    """

    // MARK: 翻译/改错评分

    struct Grade: Decodable { let score: Int; let correct: Bool; let corrected: String; let feedback: String }

    func gradeTranslation(_ q: Question, answer: String) async throws -> Verdict {
        let dir: String
        switch q.kind {
        case .translateZhJa: dir = "汉译日"
        case .translateJaZh: dir = "日译汉"
        default: dir = "改错（学生需把有语法错误的日语句子改写正确）"
        }
        let user = """
        题型：\(dir)
        原文：\(q.prompt)
        \(q.requiredPattern.isEmpty ? "" : "要求使用的语法/词：\(q.requiredPattern)")
        参考答案：\(q.reference)
        学生答案：\(answer)

        请给出 0–100 分（语法 40%、词汇 30%、自然度 20%、是否使用指定语法 10%），
        correct 表示是否可以算作答对（≥75 分且无明显语法错误）。
        corrected 给出在学生答案基础上修改后的最佳版本（若已完美则原样返回）。
        feedback 用中文 1–3 句点评。
        """
        let schema = Self.obj(["score": Self.int, "correct": Self.bool, "corrected": Self.str, "feedback": Self.str])
        let g = try await sendJSON(Grade.self, system: Self.tutorSystem, user: user, schema: schema)
        return Verdict(ok: g.correct, score: g.score, feedback: g.feedback, corrected: g.corrected)
    }

    // MARK: 作文批改

    struct EssayGrade: Decodable {
        let score: Int
        let corrected: String
        let feedback: String
        let goodPoints: [String]
        let mistakes: [String]
    }

    func gradeEssay(topic: String, text: String) async throws -> EssayGrade {
        let user = """
        作文题目：\(topic)
        要求：N2 水平的说明/议论文，300–400 字，である体或です・ます体统一。
        学生作文：
        \(text)

        请打 0–100 分（内容与结构 30、语法 30、词汇与 N2 表达 25、文体统一 15），
        corrected 给出修改后的全文，goodPoints 列出 1–3 个亮点，mistakes 列出主要错误（格式：错误 → 修改：原因）。
        feedback 是 2–4 句总评。
        """
        let schema = Self.obj(["score": Self.int, "corrected": Self.str, "feedback": Self.str,
                               "goodPoints": Self.arr(Self.str), "mistakes": Self.arr(Self.str)])
        return try await sendJSON(EssayGrade.self, system: Self.tutorSystem, user: user, schema: schema,
                                  effort: "medium", maxTokens: 16000)
    }

    // MARK: NPC 对话

    struct ChatTurn: Decodable { let reply: String; let replyZh: String; let correction: String; let goalAchieved: Bool }

    func chat(area: TownArea, history: [(role: String, text: String)]) async throws -> ChatTurn {
        let system = """
        你在一个日语学习游戏中扮演 NPC「\(area.npc)」，场景：\(area.chatScenario)。
        学生是中文母语者，N3–N2 水平。请全程用自然的日语（N2 难度，适度使用 N2 语法）回应，每次 1–3 句，推动对话朝任务目标发展。
        同时检查学生上一句日语：如果有错误或不自然的地方，在 correction 里用中文简要指出并给出改正后的说法；没有错误就给空字符串。
        replyZh 是你这句回复的中文翻译。当学生已经用日语完成了场景任务时 goalAchieved 为 true。
        """
        var msgs: [[String: Any]] = []
        for h in history { msgs.append(["role": h.role, "content": h.text]) }
        if msgs.isEmpty || (msgs.first?["role"] as? String) != "user" {
            msgs.insert(["role": "user", "content": "（对话开始，请你先开口）"], at: 0)
        }
        let schema = Self.obj(["reply": Self.str, "replyZh": Self.str, "correction": Self.str, "goalAchieved": Self.bool])
        let text = try await send(system: system, messages: msgs, schema: schema)
        guard let d = text.data(using: .utf8), let t = try? JSONDecoder().decode(ChatTurn.self, from: d) else {
            throw AIError.badJSON(text)
        }
        return t
    }

    // MARK: 追问解析

    func explain(question: Question, userAnswer: String) async throws -> String {
        let user = """
        题目（\(question.title)）：\(question.prompt)
        \(question.subPrompt)
        正确答案：\(question.answers.first ?? question.reference)
        学生答案：\(userAnswer)
        已有解析：\(question.explanation)

        学生不理解为什么错了。请用中文详细解释（150 字以内），必要时对比近义表达并给 1–2 个日语例句（附中文）。
        """
        return try await send(system: Self.tutorSystem, messages: [["role": "user", "content": user]], effort: "low")
    }

    func translateSentence(_ ja: String) async throws -> String {
        try await send(system: Self.tutorSystem, messages: [["role": "user", "content": "把下面的日语句子翻译成中文，并用一行简要说明其中 N2 级别的语法或词汇（若有）。\n\(ja)"]], effort: "low")
    }

    // MARK: 内容生成

    struct GenReading: Decodable {
        let title: String; let text: String; let summaryHint: String
        let questions: [GenRQ]
        struct GenRQ: Decodable { let q: String; let choices: [String]; let answer: Int; let evidence: Int; let explain: String }
    }

    func generateReading(theme: String, kind: String, week: Int) async throws -> ReadingPassage {
        let len = kind == "長文" ? "800–1000" : (kind == "中文" ? "450–550" : "200–250")
        let user = """
        请写一篇 JLPT N2 难度的原创日语阅读文章（\(kind)，\(len) 字），主题：\(theme)。
        文章用于阅读练习，适度使用 N2 语法和词汇，句子以「。」结尾。
        出 \(kind == "短文" ? 1 : 3) 道四选一理解题（题干和选项用日语），answer 为正确选项下标（0 开始），
        evidence 为支持正确答案的那一句在文章中的下标（按「。」切分，从 0 开始），explain 用中文解释。
        summaryHint 用中文写一句话的文章主旨。
        """
        let q = Self.obj(["q": Self.str, "choices": Self.arr(Self.str), "answer": Self.int, "evidence": Self.int, "explain": Self.str])
        let schema = Self.obj(["title": Self.str, "text": Self.str, "summaryHint": Self.str, "questions": Self.arr(q)])
        let g = try await sendJSON(GenReading.self, system: Self.tutorSystem, user: user, schema: schema, effort: "medium", maxTokens: 16000)
        let p = ReadingPassage(id: "ai-r-\(Int(Date().timeIntervalSince1970))", title: g.title, week: week, kind: kind, text: g.text,
                               questions: g.questions.map { ReadingQuestion(q: $0.q, choices: $0.choices, answer: $0.answer, evidence: $0.evidence, explain: $0.explain) },
                               summaryHint: g.summaryHint)
        ContentLibrary.shared.appendAIReading(p)
        return p
    }

    struct GenListening: Decodable {
        let title: String; let kind: String; let lines: [ListeningLine]
        let question: String; let choices: [String]; let answer: Int; let explain: String; let translation: String
    }

    func generateListening(theme: String, week: Int) async throws -> ListeningItem {
        let user = """
        请写一段 JLPT N2 听力风格的原创对话（男女两人，8–12 句，自然口语，含 N2 词汇），主题：\(theme)。
        第一行为旁白（speaker 为 "N"）介绍场景并提出问题，其余 speaker 为 "M" 或 "F"。
        kind 从 課題理解/ポイント理解/概要理解 中选。question 为日语问题，choices 4 个日语选项，answer 为正确下标。
        explain 用中文解析，translation 为全文中文翻译。
        """
        let line = Self.obj(["speaker": Self.str, "text": Self.str])
        let schema = Self.obj(["title": Self.str, "kind": Self.str, "lines": Self.arr(line), "question": Self.str,
                               "choices": Self.arr(Self.str), "answer": Self.int, "explain": Self.str, "translation": Self.str])
        let g = try await sendJSON(GenListening.self, system: Self.tutorSystem, user: user, schema: schema, effort: "medium", maxTokens: 16000)
        let item = ListeningItem(id: "ai-l-\(Int(Date().timeIntervalSince1970))", title: g.title, week: week, kind: g.kind,
                                 lines: g.lines, question: g.question, choices: g.choices, answer: g.answer,
                                 explain: g.explain, translation: g.translation)
        ContentLibrary.shared.appendAIListening(item)
        return item
    }

    struct GenVocab: Decodable { let items: [V]; struct V: Decodable { let word: String; let reading: String; let meaning: String; let pos: String; let exJa: String; let exZh: String } }

    func generateVocab(theme: String, count: Int, week: Int) async throws -> Int {
        let existing = ContentLibrary.shared.vocab.filter { $0.week == week }.map(\.word).prefix(80).joined(separator: "、")
        let user = """
        请列出 \(count) 个与「\(theme)」相关的 JLPT N2 级别日语词汇（不要 N3 及以下的基础词），不要与这些重复：\(existing)。
        每个词给出读音（平假名）、中文释义（简短）、词性（名词/动词/形容词/副词/形容动词/其他）、一个自然的短例句及中文翻译，例句中必须包含该词原形。
        """
        let v = Self.obj(["word": Self.str, "reading": Self.str, "meaning": Self.str, "pos": Self.str, "exJa": Self.str, "exZh": Self.str])
        let schema = Self.obj(["items": Self.arr(v)])
        let g = try await sendJSON(GenVocab.self, system: Self.tutorSystem, user: user, schema: schema, effort: "medium", maxTokens: 16000)
        let base = Int(Date().timeIntervalSince1970)
        let items = g.items.enumerated().map { i, x in
            VocabItem(id: "ai\(base)-\(i)", word: x.word, reading: x.reading, meaning: x.meaning, week: week,
                      pos: x.pos, exJa: x.exJa, exZh: x.exZh)
        }
        ContentLibrary.shared.appendAIVocab(items)
        return items.count
    }

    // MARK: 多读故事

    struct GenTadoku: Decodable {
        let title: String
        let paragraphs: [P]
        struct P: Decodable { let sentences: [TadokuSentence] }
    }

    func generateTadoku(theme: String, chars: Int, level: Double) async throws -> TadokuStory {
        let grammar = Tadoku.recentGrammar(4).map { "\($0.pattern)（\($0.meaning)）" }
        let words = Tadoku.learnedWords(60)
        let user = """
        请写一篇供「多读」练习的原创日语短篇故事，约 \(chars) 字。题材：\(theme)。
        难度：\(Tadoku.levelSpec(level))。
        多读的目标是轻松、快速地读下去：学生应能理解 98% 以上的词，生词尽量少，让读者能凭上下文猜出来。
        故事要有趣、有情节起伏和结尾，以对话和叙述混合，避免说教。
        \(words.isEmpty ? "" : "学生学过的部分词汇（可以自然地用一些）：\(words.joined(separator: "、"))")
        \(grammar.isEmpty ? "" : "请在不影响自然度的前提下，让以下最近学的语法各自然出现 1–2 次：\(grammar.joined(separator: "、"))")

        输出格式：按段落分组，每段 2–6 句；每句给出日语原文 ja（一句以「。」「！」「？」或「」」结尾，对话放在「」中）和自然的中文翻译 zh。
        title 为日语标题。
        """
        let sentence = Self.obj(["ja": Self.str, "zh": Self.str])
        let schema = Self.obj(["title": Self.str, "paragraphs": Self.arr(Self.obj(["sentences": Self.arr(sentence)]))])
        let g = try await sendJSON(GenTadoku.self, system: Self.tutorSystem, user: user, schema: schema,
                                   effort: "low", maxTokens: 16000)
        let paras = g.paragraphs.map { $0.sentences.filter { !$0.ja.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }.filter { !$0.isEmpty }
        guard !paras.isEmpty else { throw AIError.badJSON("故事为空") }
        return TadokuStory(id: "tdk-\(Int(Date().timeIntervalSince1970))", title: g.title, theme: theme, level: level, paragraphs: paras)
    }
}
