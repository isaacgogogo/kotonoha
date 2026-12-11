import Foundation

/// 支持的主流 AI 服务商
enum AIProvider: String, Codable, CaseIterable, Identifiable {
    case claude
    case openai
    case gemini
    case zhipu
    case deepseek
    case qwen
    case moonshot
    case doubao
    case xai
    case custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .claude: return "Claude（Anthropic）"
        case .openai: return "OpenAI（ChatGPT）"
        case .gemini: return "Gemini（Google）"
        case .zhipu: return L10n.tr("claude.9c507efa", "智谱 GLM（BigModel）")
        case .deepseek: return "DeepSeek"
        case .qwen: return L10n.tr("claude.2a5ede23", "通义千问（阿里云百炼）")
        case .moonshot: return "Kimi（Moonshot）"
        case .doubao: return L10n.tr("claude.ac3e6133", "豆包（火山方舟）")
        case .xai: return "Grok（xAI）"
        case .custom: return L10n.tr("claude.9397a2b5", "自定义（OpenAI 兼容）")
        }
    }

    var keychainAccount: String {
        self == .claude ? "claude" : "ai_\(rawValue)"
    }

    var defaultBaseURL: String {
        switch self {
        case .claude: return "https://api.anthropic.com/v1/messages"
        case .openai: return "https://api.openai.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta/openai"
        case .zhipu: return "https://open.bigmodel.cn/api/paas/v4"
        case .deepseek: return "https://api.deepseek.com/v1"
        case .qwen: return "https://dashscope.aliyuncs.com/compatible-mode/v1"
        case .moonshot: return "https://api.moonshot.cn/v1"
        case .doubao: return "https://ark.cn-beijing.volces.com/api/v3"
        case .xai: return "https://api.x.ai/v1"
        case .custom: return ""
        }
    }

    var models: [(id: String, name: String)] {
        switch self {
        case .claude:
            return [
                ("claude-opus-5-5", L10n.tr("claude.6bea4b87", "Claude Opus 5.5（最准确）")),
                ("claude-sonnet-5-5", L10n.tr("claude.04c837ad", "Claude Sonnet 5.5（更快更省）")),
                ("claude-haiku-5-5", L10n.tr("claude.ec3724d2", "Claude Haiku 5.5（最便宜）")),
                ("claude-sonnet-4-5", "Claude Sonnet 4.5"),
            ]
        case .openai:
            return [
                ("gpt-4.1", L10n.tr("claude.e38e9160", "GPT-4.1（推荐）")),
                ("gpt-4.1-mini", L10n.tr("claude.00a1595d", "GPT-4.1 mini（更快更省）")),
                ("gpt-4o", "GPT-4o"),
                ("gpt-4o-mini", "GPT-4o mini"),
            ]
        case .gemini:
            return [
                ("gemini-2.5-pro", L10n.tr("claude.91bcbb59", "Gemini 2.5 Pro（最准确）")),
                ("gemini-2.5-flash", L10n.tr("claude.0359918d", "Gemini 2.5 Flash（推荐）")),
                ("gemini-2.5-flash-lite", L10n.tr("claude.35ca90d9", "Gemini 2.5 Flash-Lite（最省）")),
            ]
        case .zhipu:
            return [
                ("glm-4.5", L10n.tr("claude.733b6380", "GLM-4.5（推荐）")),
                ("glm-4.5-air", L10n.tr("claude.da9c5d5f", "GLM-4.5-Air（更快更省）")),
                ("glm-4-plus", "GLM-4-Plus"),
                ("glm-4-flash", L10n.tr("claude.3b493204", "GLM-4-Flash（免费/超快）")),
            ]
        case .deepseek:
            return [
                ("deepseek-chat", L10n.tr("claude.4c80365b", "DeepSeek-V3（推荐）")),
                ("deepseek-reasoner", L10n.tr("claude.7b01a9c4", "DeepSeek-R1（推理）")),
            ]
        case .qwen:
            return [
                ("qwen-max", L10n.tr("claude.bb8bf9ad", "Qwen-Max（最准确）")),
                ("qwen-plus", L10n.tr("claude.e5e7cbc0", "Qwen-Plus（推荐）")),
                ("qwen-turbo", L10n.tr("claude.c914b29f", "Qwen-Turbo（更快更省）")),
            ]
        case .moonshot:
            return [
                ("kimi-k2-0711-preview", L10n.tr("claude.25d56dac", "Kimi K2（推荐）")),
                ("moonshot-v1-8k", "Moonshot v1 8K"),
                ("moonshot-v1-32k", "Moonshot v1 32K"),
            ]
        case .doubao:
            return [
                ("doubao-1-5-pro-32k-250115", L10n.tr("claude.6896fe11", "豆包 1.5 Pro（推荐）")),
                ("doubao-1-5-lite-32k-250115", L10n.tr("claude.a2a337b1", "豆包 1.5 Lite")),
            ]
        case .xai:
            return [
                ("grok-3", L10n.tr("claude.10f00c17", "Grok 3（推荐）")),
                ("grok-3-mini", "Grok 3 mini"),
            ]
        case .custom:
            return []
        }
    }

    var defaultModel: String { models.first?.id ?? "" }

    var portalHint: String {
        switch self {
        case .claude: return "console.anthropic.com"
        case .openai: return "platform.openai.com"
        case .gemini: return "aistudio.google.com"
        case .zhipu: return "open.bigmodel.cn"
        case .deepseek: return "platform.deepseek.com"
        case .qwen: return "bailian.console.aliyun.com"
        case .moonshot: return "platform.moonshot.cn"
        case .doubao: return "console.volcengine.com/ark"
        case .xai: return "console.x.ai"
        case .custom: return L10n.tr("claude.b77eed30", "兼容 OpenAI /v1/chat/completions 的任意接口")
        }
    }
}

/// AI 服务（支持 Claude、OpenAI、Gemini、智谱 GLM、DeepSeek、通义千问、Kimi、豆包、Grok 及自定义 OpenAI 兼容接口）
@MainActor
final class ClaudeService: ObservableObject {
    static let shared = ClaudeService()
    @Published var lastError: String = ""

    var provider: AIProvider { UserStore.shared.currentAIProvider }
    var available: Bool { !UserStore.shared.activeAIKey.isEmpty }
    var model: String {
        let s = UserStore.shared.state.settings
        if !s.aiModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return s.aiModel.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return provider == .claude ? s.claudeModel : provider.defaultModel
    }

    enum AIError: LocalizedError {
        case noKey, badURL, http(Int, String), refusal, badJSON(String)
        var errorDescription: String? {
            switch self {
            case .noKey: return L10n.tr("claude.35a67945", "未设置 API Key（设置 → AI 老师）")
            case .badURL: return L10n.tr("claude.1e1511f2", "API 地址格式无效，请检查设置中的 Base URL")
            case .http(let c, let m): return L10n.tr("claude.c10981ca", "API 错误 {0}：{1}", c, m)
            case .refusal: return L10n.tr("claude.114b8abd", "AI 拒绝了该请求")
            case .badJSON(let s): return L10n.tr("claude.0e62d0c2", "AI 返回格式异常：{0}", s.prefix(120))
            }
        }
    }

    // MARK: 底层调用

    /// 发送请求，返回最终文本。schema 不为空时使用结构化输出。
    func send(system: String, messages: [[String: Any]], schema: [String: Any]? = nil,
              effort: String = "low", maxTokens: Int = 8000) async throws -> String {
        let key = UserStore.shared.activeAIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AIError.noKey }

        if provider == .claude {
            return try await sendAnthropic(key: key, system: system, messages: messages, schema: schema, effort: effort, maxTokens: maxTokens)
        } else {
            return try await sendOpenAICompatible(key: key, system: system, messages: messages, schema: schema, maxTokens: maxTokens)
        }
    }

    private func sendAnthropic(key: String, system: String, messages: [[String: Any]], schema: [String: Any]?,
                               effort: String, maxTokens: Int) async throws -> String {
        let m = model
        var body: [String: Any] = [
            "model": m,
            "max_tokens": maxTokens,
            "system": [["type": "text", "text": system, "cache_control": ["type": "ephemeral"]]],
            "messages": messages,
        ]
        var output: [String: Any] = [:]
        if m.hasPrefix("claude-opus") || m.hasPrefix("claude-sonnet") || m.hasPrefix("claude-fable") {
            output["effort"] = effort
        }
        if let schema { output["format"] = ["type": "json_schema", "schema": schema] }
        if !output.isEmpty { body["output_config"] = output }
        let useFallback = m.hasPrefix("claude-opus-5") || m.hasPrefix("claude-sonnet-5-5") || m.hasPrefix("claude-fable")
        if useFallback { body["fallbacks"] = "default" }

        var req = URLRequest(url: URL(string: provider.defaultBaseURL)!)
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

    private func sendOpenAICompatible(key: String, system: String, messages: [[String: Any]], schema: [String: Any]?,
                                      maxTokens: Int) async throws -> String {
        let rawBase = (provider == .custom ? UserStore.shared.state.settings.aiBaseURL : provider.defaultBaseURL)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let endpoint = rawBase.hasSuffix("/chat/completions") ? rawBase : "\(rawBase)/chat/completions"
        guard !rawBase.isEmpty, let url = URL(string: endpoint) else { throw AIError.badURL }

        var systemPrompt = system
        if let schema,
           let sd = try? JSONSerialization.data(withJSONObject: schema, options: [.sortedKeys]),
           let sStr = String(data: sd, encoding: .utf8) {
            systemPrompt += L10n.tr("claude.741a9a27", "\n\n请严格只输出合法的 JSON 对象，不要包含任何 Markdown 代码块标记或额外说明，字段需完全符合以下 JSON Schema：\n{0}", sStr)
        }

        var allMessages: [[String: Any]] = [["role": "system", "content": systemPrompt]]
        allMessages.append(contentsOf: messages)

        var body: [String: Any] = [
            "model": model,
            "messages": allMessages,
            "max_tokens": min(maxTokens, 8192),
        ]
        if schema != nil {
            body["response_format"] = ["type": "json_object"]
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 180
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard code == 200 else {
            let msg = ((json["error"] as? [String: Any])?["message"] as? String)
                ?? (json["message"] as? String)
                ?? String(decoding: data.prefix(300), as: UTF8.self)
            lastError = msg
            throw AIError.http(code, msg)
        }
        guard let choices = json["choices"] as? [[String: Any]],
              let first = choices.first,
              let message = first["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw AIError.badJSON(String(decoding: data.prefix(200), as: UTF8.self))
        }
        return content
    }

    /// 去掉部分模型在 JSON 外层包裹的 ```json ... ``` 围栏
    private static func extractJSON(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("```") {
            if let nl = s.firstIndex(of: "\n") { s = String(s[s.index(after: nl)...]) }
            if s.hasSuffix("```") { s = String(s.dropLast(3)) }
            s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return s
    }

    func sendJSON<T: Decodable>(_ type: T.Type, system: String, user: String, schema: [String: Any],
                                effort: String = "low", maxTokens: Int = 8000) async throws -> T {
        let text = try await send(system: system, messages: [["role": "user", "content": user]],
                                  schema: schema, effort: effort, maxTokens: maxTokens)
        let cleaned = Self.extractJSON(text)
        guard let d = cleaned.data(using: .utf8), let v = try? JSONDecoder().decode(T.self, from: d) else {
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
        case .translateZhJa: dir = L10n.tr("questions.70f7e399", "汉译日")
        case .translateJaZh: dir = L10n.tr("questions.7351aa6a", "日译汉")
        default: dir = L10n.tr("claude.c5ae6216", "改错（学生需把有语法错误的日语句子改写正确）")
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
            msgs.insert(["role": "user", "content": L10n.tr("claude.7f9668c4", "（对话开始，请你先开口）")], at: 0)
        }
        let schema = Self.obj(["reply": Self.str, "replyZh": Self.str, "correction": Self.str, "goalAchieved": Self.bool])
        let text = try await send(system: system, messages: msgs, schema: schema)
        let cleaned = Self.extractJSON(text)
        guard let d = cleaned.data(using: .utf8), let t = try? JSONDecoder().decode(ChatTurn.self, from: d) else {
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
        try await send(system: Self.tutorSystem, messages: [["role": "user", "content": L10n.tr("claude.60f7eb9b", "把下面的日语句子翻译成中文，并用一行简要说明其中 N2 级别的语法或词汇（若有）。\n{0}", ja)]], effort: "low")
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
        guard !paras.isEmpty else { throw AIError.badJSON(L10n.tr("claude.0102670a", "故事为空")) }
        return TadokuStory(id: "tdk-\(Int(Date().timeIntervalSince1970))", title: g.title, theme: theme, level: level, paragraphs: paras)
    }
}
