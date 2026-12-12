import Foundation
import Security

// MARK: - 持久化目录

enum Persistence {
    static let dir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let d = base.appendingPathComponent("Kotonoha", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()
}

enum Keychain {
    static func set(_ value: String, for account: String) {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: "app.kotonoha.n2",
                                   kSecAttrAccount as String: account]
        SecItemDelete(base as CFDictionary)
        guard !value.isEmpty else { return }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(add as CFDictionary, nil)
    }
    static func get(_ account: String) -> String {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: "app.kotonoha.n2",
                                kSecAttrAccount as String: account,
                                kSecReturnData as String: true,
                                kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return "" }
        return String(decoding: d, as: UTF8.self)
    }
}

// MARK: - 用户数据结构

enum Skill: String, Codable, CaseIterable, Identifiable {
    case vocab, kanji, grammar, reading, listening, translation
    var id: String { rawValue }
    var label: String {
        switch self {
        case .vocab: return L10n.tr("userData.f36d707c", "词汇")
        case .kanji: return L10n.tr("wordBank.c06ce2d7", "汉字")
        case .grammar: return L10n.tr("questions.b3e49bde", "语法")
        case .reading: return L10n.tr("userData.aac0ef6c", "阅读")
        case .listening: return L10n.tr("userData.111e5556", "听力")
        case .translation: return L10n.tr("userData.d95aa471", "翻译写作")
        }
    }
}

struct SkillStat: Codable {
    var correct: Int = 0
    var total: Int = 0
    /// 最近 40 次的对错，用于计算近期正确率
    var recent: [Bool] = []
    var recentRate: Double {
        guard !recent.isEmpty else { return 0 }
        return Double(recent.filter { $0 }.count) / Double(recent.count)
    }
    mutating func add(_ ok: Bool) {
        total += 1; if ok { correct += 1 }
        recent.append(ok); if recent.count > 40 { recent.removeFirst(recent.count - 40) }
    }
}

struct Yokai: Codable, Identifiable {
    let key: String
    let name: String
    let emoji: String
    let born: Date
    var hits: Int = 0        // 连续答对次数，达到 3 即封印
    var sealed: Bool = false
    var sealedAt: Date? = nil
    var lastWrong: String = ""
    var id: String { key }
}

/// 错题记录：保存题目快照，可在妖怪图鉴里查看、重做、删除
struct MistakeRecord: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    var kind: String
    var skill: Skill
    var itemKey: String?
    var title: String
    var prompt: String
    var subPrompt: String = ""
    var choices: [String] = []
    var answers: [String] = []
    var chunks: [String] = []
    var reference: String = ""
    var explanation: String = ""
    var audio: [ListeningLine] = []
    var correct: String
    var yourAnswer: String
    var revealed: Bool = false     // 是点了“显示答案”
    var count: Int = 1             // 同一题错了几次
}

struct DayLog: Codable {
    var seconds: Int = 0
    var correct: Int = 0
    var total: Int = 0
    var newItems: Int = 0
    var reviews: Int = 0
    var completedSession: Bool = false
    var readinessAfter: Double? = nil
    var lessons: [LessonRecord]? = nil   // 今天通关的关卡（旧存档没有此字段）
    var xp: Int? = nil                   // 今天获得的经验（联赛、每日任务用）
    var maxCombo: Int? = nil             // 今天最高连击
    var sealedCount: Int? = nil          // 今天封印的妖怪数
    var quests: [QuestSpec]? = nil       // 今天的每日任务（当天第一次生成后固定）
    var questsDone: [String]? = nil      // 已完成（已领奖）的任务 id
    var studiedHours: [Int]? = nil       // 今天学习过的钟点（早起/夜猫子成就）
}

struct ReadingRecord: Codable {
    let date: Date
    let charsPerMinute: Double
    let accuracy: Double
}

/// 多读：每读完一遍记一条
struct TadokuRecord: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    var storyID: String
    var title: String
    var chars: Int
    var seconds: Int
    var pass: Int = 1          // 第几遍
    var lookups: Int = 0       // 查看读音/翻译的句数
    var rating: Int? = nil     // 0 轻松 1 刚好 2 吃力（仅第一遍）
    var level: Double = 2
    var charsPerMinute: Double { seconds > 0 ? Double(chars) / Double(seconds) * 60 : 0 }
}

/// 摘句：从阅读中收藏的句子，作为复习卡片（卡片 key 为 "s:<id>"）
struct MinedSentence: Codable, Identifiable, Hashable {
    var id: String
    var ja: String
    var zh: String
    var source: String
    var date = Date()
    var key: String { "s:\(id)" }
}

struct MockRecord: Codable, Identifiable {
    var id: Date { date }
    let date: Date
    let language: Int   // 言語知識 0-60
    let reading: Int    // 読解 0-60
    let listening: Int  // 聴解 0-60
    var listeningSkipped: Bool? = nil   // 未配置自然语音时跳过听解
    var paper: Int? = nil               // 整套仿真试卷的回数
    var level: Int? = nil               // JLPT 等级 1〜5；nil = N2（旧记录）
    var jlpt: Int { level ?? 2 }
    /// 官方合格线：N1 100 / N2 90 / N3 95 / N4 90 / N5 80（满分都是 180）
    var passLine: Int { [1: 100, 2: 90, 3: 95, 4: 90, 5: 80][jlpt] ?? 90 }
    /// N4、N5 的「言語知識・読解」合在一起算（0〜120，基准 38）
    var combinedLanguage: Bool { jlpt >= 4 }
    /// paperResults 的 key：N2 为 "1"…，N3 为 "n3-1"…
    static func paperKey(_ n: Int, level: Int) -> String { level == 3 ? "n3-\(n)" : String(n) }
    var skipped: Bool { listeningSkipped == true }
    /// 跳过听解时，按另两科折算到 180 分制
    var total: Int { skipped ? Int((Double(language + reading) * 1.5).rounded()) : language + reading + listening }
    var passed: Bool {
        let parts = combinedLanguage ? language + reading >= 38 : language >= 19 && reading >= 19
        return total >= passLine && parts && (skipped || listening >= 19)
    }
}

struct EssayRecord: Codable, Identifiable {
    var id: Date { date }
    let date: Date
    let topic: String
    let text: String
    let score: Int
    let feedback: String
}

struct ChatMessage: Codable, Identifiable, Equatable {
    var id = UUID()
    var role: String
    var text: String
    var zh: String = ""
    var fix: String = ""
}

struct ChatSession: Codable, Equatable {
    var messages: [ChatMessage] = []
    var achieved: Bool = false
    var updatedAt: Date = Date()
}

struct AppSettings: Codable, Equatable {
    var dailyMinutes: Int = 60          // 5–240
    var furigana: Int = 1               // 0 全部 1 仅未掌握 2 不显示
    var reminderHour: Int = 20
    var reminderMinute: Int = 0
    var remindersOn: Bool = true
    var allowSystemVoice: Bool = true   // 使用系统日语语音兜底朗读未内置内容
    var claudeModel: String = "claude-opus-5-5"
    var aiProvider: String = AIProvider.claude.rawValue
    var aiModel: String = ""
    var aiBaseURL: String = ""
    var focusMode: Bool = false         // 已弃用，一律保持关闭
    var soundOn: Bool = true
    var sfxVolume: Double = 0.8
    var glassOpacity: Double = 0.5      // 玻璃效果透明度（0.15–0.95）
    var lowPowerAppearance: Bool = false // 省电外观：用轻量半透明纯色替代实时毛玻璃与重阴影
    var voiceFemale: String = ""       // 系统语音 identifier，空 = 自动选最自然的
    var voiceMale: String = ""
    var voiceNarrator: String = ""
    var speechRate: Double = 0.5        // AVSpeechUtterance.rate，0.5 为正常语速
    var reviewBudgetMinutes: Int = 30   // 每天间隔重复（复习 + 新学）的时间预算；新学多少由它反推
    var targetRetention: Double = 0.85  // 目标记忆率 0.80–0.92
    var scene: Int = 0                  // 当前所在场景 1–9；0 = 自动（最早没学完的场景）
    var contentVersion: Int = 0         // 题库版本：换题库时据此清理旧进度
    var sceneOrderVersion: Int = 0      // 场景顺序版本（1 = 9 场景新顺序）
    var sceneAutoDefault: Bool = true   // 已应用“默认自动轮换”（旧存档读取时会把场景重置为自动一次）
    var startLevel: Int = 0             // 学习起点级别 5–1（N5…N1）；比它简单的级别不再安排新学。0 = 从 N5 开始
    var voiceOn: Bool = true            // 主界面语音总开关：关闭时不发声、不出听力和口语题（仅本机生效，不同步）

    /// 剥离仅限本机生效的外观、音效与音色设置，避免修改时刷新云端 settings 时间戳
    var syncableSettings: AppSettings {
        var copy = self
        copy.soundOn = true
        copy.sfxVolume = 0.8
        copy.glassOpacity = 0.5
        copy.lowPowerAppearance = false
        copy.voiceFemale = ""
        copy.voiceMale = ""
        copy.voiceNarrator = ""
        copy.voiceOn = true
        return copy
    }
}

struct UserState: Codable {
    var created: Date = Date()
    var placementDone: Bool = false
    var placementScore: Double = 0
    var cards: [String: SRSCard] = [:]
    var yokai: [String: Yokai] = [:]
    var days: [String: DayLog] = [:]
    var skills: [String: SkillStat] = [:]
    var readingRecords: [ReadingRecord] = []
    var mocks: [MockRecord] = []
    var essays: [EssayRecord] = []
    var bossCleared: [Int] = []
    var storyUnlocked: Int = 0
    var storyProgress: [String: Int] = [:]   // 各场景已解锁剧情话数（场景 week 字符串 → 0...10）
    var storyChoices: [String: Int] = [:]    // 剧情里“私”选过的选项（"week-ep-sceneIndex" → 选项序号），回看时锁定
    var storySeenToday: String = ""
    var xp: Int = 0
    var coins: Int = 0
    var omamori: Int = 1
    var streak: Int = 0
    var bestStreak: Int = 0
    var lastStudyDay: String = ""
    var bestCombo: Int = 0
    var bestTowerFloor: Int = 0              // 试炼之塔历史最高登顶层数
    var settings = AppSettings()
    var readingDone: [String] = []
    var listeningDone: [String] = []
    var chatsDone: [Int] = []
    var chatLogs: [String: ChatSession] = [:]   // 场景对话记录（场景 week 字符串 → 对话会话）
    var paperResults: [String: Int] = [:]   // 整套模考：试卷 id → 最高总分
    var minutesAskedDay: String = ""         // 最近一次询问“今天学多久”的日期
    var mistakes: [MistakeRecord] = []       // 错题记录（新在前）
    var gameBest: [String: Int] = [:]        // 小游戏最高分
    var tadokuLog: [TadokuRecord] = []       // 多读记录
    var tadokuLevel: Double = 2              // 多读难度 1–5，按读后感自动调整
    var mined: [MinedSentence] = []          // 摘句（新在前）
    var league = LeagueState()               // 排行联赛
    var boostUntil: Date? = nil              // 双倍经验截止时间
    var achievementLevels: [String: Int] = [:]   // 已解锁的成就等级（用于检测新解锁）
    var questTotal: Int = 0                  // 累计完成的每日任务数
    var monthQuests: [String: Int] = [:]     // 每月完成的任务数（yyyy-MM → 数量）
    var monthBadges: [String] = []           // 获得的月度挑战徽章（yyyy-MM）
    var affinity: [String: Int] = [:]        // 和各角色的羁绊值
    var errorLog: [ErrorEntry] = []          // 错因记录（新在后，最多 800 条）
    var tickets: [String: Date] = [:]        // 场景徽章（原言の葉手账票根）：已收集的票根/印章 id → 解锁时间
    var bookmarks: [String: Date] = [:]      // 收藏本：已收藏的知识点 key（v:/g:/k:）→ 收藏时间
    var cameoDay: String = ""                // 串门彩蛋计数的日期
    var cameoCount: Int = 0                  // 当天已触发的串门彩蛋次数

    var syncedAPIKeys: [String: String] = [:] // 随 iCloud 同步的 API Key（各 AI 服务商）

    // iCloud 同步用的元数据
    var modified: Date? = nil                // 最近一次本机修改
    var resetAt: Date? = nil                 // 最近一次“重置全部进度”
    var stamps: [String: Date] = [:]         // 以“最后修改为准”的字段各自的修改时间（settings、placement…）
    var tombstones: [String: Date] = [:]     // 删除记录：被删的条目 key → 删除时间，防止被其它设备的旧数据带回来

    func unlockedStoryCount(for week: Int) -> Int { storyProgress[String(week)] ?? 0 }
    var totalStoriesUnlocked: Int { storyProgress.values.reduce(0, +) }
}

/// 一次答错的错因标签（助词、活用・接续、用词、汉字读写、语法辨析、听辨……）
struct ErrorEntry: Codable {
    var date = Date()
    var tag: String
    var key: String?
}


/// 容错解码：新增字段时旧存档仍可读取
extension AppSettings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        self.init()
        dailyMinutes = try c.decodeIfPresent(Int.self, forKey: .dailyMinutes) ?? d.dailyMinutes
        furigana = try c.decodeIfPresent(Int.self, forKey: .furigana) ?? d.furigana
        reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour) ?? d.reminderHour
        reminderMinute = try c.decodeIfPresent(Int.self, forKey: .reminderMinute) ?? d.reminderMinute
        remindersOn = try c.decodeIfPresent(Bool.self, forKey: .remindersOn) ?? d.remindersOn
        allowSystemVoice = try c.decodeIfPresent(Bool.self, forKey: .allowSystemVoice) ?? d.allowSystemVoice
        claudeModel = try c.decodeIfPresent(String.self, forKey: .claudeModel) ?? d.claudeModel
        aiProvider = (try? c.decodeIfPresent(String.self, forKey: .aiProvider)) ?? d.aiProvider
        aiModel = (try? c.decodeIfPresent(String.self, forKey: .aiModel)) ?? d.aiModel
        aiBaseURL = (try? c.decodeIfPresent(String.self, forKey: .aiBaseURL)) ?? d.aiBaseURL
        focusMode = false // 已取消专注模式，一律关闭
        soundOn = try c.decodeIfPresent(Bool.self, forKey: .soundOn) ?? d.soundOn
        sfxVolume = try c.decodeIfPresent(Double.self, forKey: .sfxVolume) ?? d.sfxVolume
        glassOpacity = (try? c.decodeIfPresent(Double.self, forKey: .glassOpacity)) ?? d.glassOpacity
        lowPowerAppearance = (try? c.decodeIfPresent(Bool.self, forKey: .lowPowerAppearance)) ?? d.lowPowerAppearance
        voiceFemale = try c.decodeIfPresent(String.self, forKey: .voiceFemale) ?? d.voiceFemale
        voiceMale = try c.decodeIfPresent(String.self, forKey: .voiceMale) ?? d.voiceMale
        voiceNarrator = try c.decodeIfPresent(String.self, forKey: .voiceNarrator) ?? d.voiceNarrator
        speechRate = try c.decodeIfPresent(Double.self, forKey: .speechRate) ?? d.speechRate
        reviewBudgetMinutes = (try? c.decodeIfPresent(Int.self, forKey: .reviewBudgetMinutes)) ?? d.reviewBudgetMinutes
        targetRetention = (try? c.decodeIfPresent(Double.self, forKey: .targetRetention)) ?? d.targetRetention
        scene = (try? c.decodeIfPresent(Int.self, forKey: .scene)) ?? d.scene
        startLevel = (try? c.decodeIfPresent(Int.self, forKey: .startLevel)) ?? d.startLevel
        voiceOn = (try? c.decodeIfPresent(Bool.self, forKey: .voiceOn)) ?? d.voiceOn
        contentVersion = (try? c.decodeIfPresent(Int.self, forKey: .contentVersion)) ?? d.contentVersion
        sceneOrderVersion = (try? c.decodeIfPresent(Int.self, forKey: .sceneOrderVersion)) ?? d.sceneOrderVersion
        // 默认自动轮换：老存档第一次读到时重置为自动
        if (try? c.decodeIfPresent(Bool.self, forKey: .sceneAutoDefault)) == nil { scene = 0 }
        sceneAutoDefault = true
    }
}

/// 容错解码：新增字段时旧存档仍可读取
extension UserState {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = UserState()
        self.init()
        created = try c.decodeIfPresent(Date.self, forKey: .created) ?? d.created
        placementDone = try c.decodeIfPresent(Bool.self, forKey: .placementDone) ?? d.placementDone
        placementScore = try c.decodeIfPresent(Double.self, forKey: .placementScore) ?? d.placementScore
        cards = try c.decodeIfPresent([String: SRSCard].self, forKey: .cards) ?? d.cards
        yokai = try c.decodeIfPresent([String: Yokai].self, forKey: .yokai) ?? d.yokai
        mistakes = (try? c.decodeIfPresent([MistakeRecord].self, forKey: .mistakes)) ?? d.mistakes
        gameBest = (try? c.decodeIfPresent([String: Int].self, forKey: .gameBest)) ?? d.gameBest
        tadokuLog = (try? c.decodeIfPresent([TadokuRecord].self, forKey: .tadokuLog)) ?? d.tadokuLog
        tadokuLevel = (try? c.decodeIfPresent(Double.self, forKey: .tadokuLevel)) ?? d.tadokuLevel
        mined = (try? c.decodeIfPresent([MinedSentence].self, forKey: .mined)) ?? d.mined
        league = (try? c.decodeIfPresent(LeagueState.self, forKey: .league)) ?? d.league
        boostUntil = (try? c.decodeIfPresent(Date.self, forKey: .boostUntil)) ?? d.boostUntil
        achievementLevels = (try? c.decodeIfPresent([String: Int].self, forKey: .achievementLevels)) ?? d.achievementLevels
        questTotal = (try? c.decodeIfPresent(Int.self, forKey: .questTotal)) ?? d.questTotal
        monthQuests = (try? c.decodeIfPresent([String: Int].self, forKey: .monthQuests)) ?? d.monthQuests
        monthBadges = (try? c.decodeIfPresent([String].self, forKey: .monthBadges)) ?? d.monthBadges
        affinity = (try? c.decodeIfPresent([String: Int].self, forKey: .affinity)) ?? d.affinity
        errorLog = (try? c.decodeIfPresent([ErrorEntry].self, forKey: .errorLog)) ?? d.errorLog
        tickets = (try? c.decodeIfPresent([String: Date].self, forKey: .tickets)) ?? d.tickets
        bookmarks = (try? c.decodeIfPresent([String: Date].self, forKey: .bookmarks)) ?? d.bookmarks
        cameoDay = (try? c.decodeIfPresent(String.self, forKey: .cameoDay)) ?? d.cameoDay
        cameoCount = (try? c.decodeIfPresent(Int.self, forKey: .cameoCount)) ?? d.cameoCount
        syncedAPIKeys = (try? c.decodeIfPresent([String: String].self, forKey: .syncedAPIKeys)) ?? d.syncedAPIKeys
        modified = (try? c.decodeIfPresent(Date.self, forKey: .modified)) ?? d.modified
        resetAt = (try? c.decodeIfPresent(Date.self, forKey: .resetAt)) ?? d.resetAt
        stamps = (try? c.decodeIfPresent([String: Date].self, forKey: .stamps)) ?? d.stamps
        tombstones = (try? c.decodeIfPresent([String: Date].self, forKey: .tombstones)) ?? d.tombstones
        days = try c.decodeIfPresent([String: DayLog].self, forKey: .days) ?? d.days
        skills = try c.decodeIfPresent([String: SkillStat].self, forKey: .skills) ?? d.skills
        readingRecords = try c.decodeIfPresent([ReadingRecord].self, forKey: .readingRecords) ?? d.readingRecords
        mocks = try c.decodeIfPresent([MockRecord].self, forKey: .mocks) ?? d.mocks
        essays = try c.decodeIfPresent([EssayRecord].self, forKey: .essays) ?? d.essays
        bossCleared = try c.decodeIfPresent([Int].self, forKey: .bossCleared) ?? d.bossCleared
        storyUnlocked = try c.decodeIfPresent(Int.self, forKey: .storyUnlocked) ?? d.storyUnlocked
        storyProgress = (try? c.decodeIfPresent([String: Int].self, forKey: .storyProgress)) ?? d.storyProgress
        storyChoices = (try? c.decodeIfPresent([String: Int].self, forKey: .storyChoices)) ?? d.storyChoices
        storySeenToday = try c.decodeIfPresent(String.self, forKey: .storySeenToday) ?? d.storySeenToday
        xp = try c.decodeIfPresent(Int.self, forKey: .xp) ?? d.xp
        coins = try c.decodeIfPresent(Int.self, forKey: .coins) ?? d.coins
        omamori = try c.decodeIfPresent(Int.self, forKey: .omamori) ?? d.omamori
        streak = try c.decodeIfPresent(Int.self, forKey: .streak) ?? d.streak
        bestStreak = try c.decodeIfPresent(Int.self, forKey: .bestStreak) ?? d.bestStreak
        lastStudyDay = try c.decodeIfPresent(String.self, forKey: .lastStudyDay) ?? d.lastStudyDay
        bestCombo = try c.decodeIfPresent(Int.self, forKey: .bestCombo) ?? d.bestCombo
        bestTowerFloor = (try? c.decodeIfPresent(Int.self, forKey: .bestTowerFloor)) ?? d.bestTowerFloor
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? d.settings
        readingDone = try c.decodeIfPresent([String].self, forKey: .readingDone) ?? d.readingDone
        listeningDone = try c.decodeIfPresent([String].self, forKey: .listeningDone) ?? d.listeningDone
        chatsDone = try c.decodeIfPresent([Int].self, forKey: .chatsDone) ?? d.chatsDone
        chatLogs = (try? c.decodeIfPresent([String: ChatSession].self, forKey: .chatLogs)) ?? d.chatLogs
        paperResults = try c.decodeIfPresent([String: Int].self, forKey: .paperResults) ?? d.paperResults
        minutesAskedDay = try c.decodeIfPresent(String.self, forKey: .minutesAskedDay) ?? d.minutesAskedDay
    }
}

// MARK: - Store

@MainActor
final class UserStore: ObservableObject {
    static let shared = UserStore()
    @Published var state: UserState {
        didSet {
            revision &+= 1; FSRS.desiredRetention = state.settings.targetRetention
            // 记下“以最后修改为准”的字段何时改过（同步时按这个时间取舍）
            if !applyingRemote {
                let now = Date()
                if oldValue.settings.syncableSettings != state.settings.syncableSettings { state.stamps["settings"] = now }
                if oldValue.placementDone != state.placementDone || oldValue.placementScore != state.placementScore { state.stamps["placement"] = now }
                if oldValue.tadokuLevel != state.tadokuLevel { state.stamps["tadoku"] = now }
            }
        }
    }
    /// 正在套用 iCloud 上合并来的数据（不打时间戳）
    private var applyingRemote = false
    /// 每次学习数据变化时递增，用于缓存派生数据（如 N2 进度）
    private(set) var revision = 0
    private var saveTask: Task<Void, Never>?
    private let file = Persistence.dir.appendingPathComponent("state.json")

    @Published var claudeKey: String { didSet { Keychain.set(claudeKey, for: "claude"); syncAPIKey("claude", claudeKey) } }
    @Published var aiKeys: [String: String] = [:]

    var currentAIProvider: AIProvider { AIProvider(rawValue: state.settings.aiProvider) ?? .claude }

    func apiKey(for provider: AIProvider) -> String {
        provider == .claude ? claudeKey : (aiKeys[provider.rawValue] ?? "")
    }

    func setAPIKey(_ value: String, for provider: AIProvider) {
        if provider == .claude {
            claudeKey = value
        } else {
            aiKeys[provider.rawValue] = value
            Keychain.set(value, for: provider.keychainAccount)
            syncAPIKey(provider.rawValue, value)
        }
    }

    private func syncAPIKey(_ name: String, _ value: String) {
        guard !applyingRemote else { return }
        if state.syncedAPIKeys[name] != value {
            state.syncedAPIKeys[name] = value
            state.stamps["apiKeys"] = Date()
            save()
        }
    }

    private func hydrateKeysFromState() {
        let synced = state.syncedAPIKeys
        if let cl = synced["claude"], !cl.isEmpty, cl != claudeKey { claudeKey = cl }
        for p in AIProvider.allCases where p != .claude {
            if let v = synced[p.rawValue], !v.isEmpty, v != aiKeys[p.rawValue] {
                aiKeys[p.rawValue] = v
                Keychain.set(v, for: p.keychainAccount)
            }
        }
    }

    var activeAIKey: String {
        get { apiKey(for: currentAIProvider) }
        set { setAPIKey(newValue, for: currentAIProvider) }
    }

    private init() {
        if let d = try? Data(contentsOf: file), let s = try? JSONDecoder.iso.decode(UserState.self, from: d) {
            state = s
        } else {
            state = UserState()
        }
        applyingRemote = true
        claudeKey = Keychain.get("claude")
        var loadedKeys: [String: String] = [:]
        for p in AIProvider.allCases where p != .claude {
            loadedKeys[p.rawValue] = Keychain.get(p.keychainAccount)
        }
        aiKeys = loadedKeys
        // 把本机已填好的 Key 镜像进 syncedAPIKeys（方便同步到其它设备），或从 syncedAPIKeys 回填本机空项
        var keysChanged = false
        if !claudeKey.isEmpty && (state.syncedAPIKeys["claude"] ?? "").isEmpty { state.syncedAPIKeys["claude"] = claudeKey; keysChanged = true }
        for p in AIProvider.allCases where p != .claude {
            let v = loadedKeys[p.rawValue] ?? ""
            if !v.isEmpty && (state.syncedAPIKeys[p.rawValue] ?? "").isEmpty { state.syncedAPIKeys[p.rawValue] = v; keysChanged = true }
        }
        hydrateKeysFromState()
        applyingRemote = false
        if keysChanged { state.stamps["apiKeys"] = Date() }
        // 旧存档没有每日 XP：按当天答对题数和新学数量估算补上（联赛、成就要用）
        for (k, d) in state.days where d.xp == nil && (d.correct > 0 || d.newItems > 0) {
            var nd = d; nd.xp = d.correct * 10 + d.newItems * 2; state.days[k] = nd
        }
        // 回填历史试炼之塔最高层数
        let histTowerMax = state.days.values.map { $0.lessonList.filter { $0.kind == LessonKind.tower.rawValue }.count }.max() ?? 0
        if histTowerMax > state.bestTowerFloor { state.bestTowerFloor = histTowerMax }
        FSRS.desiredRetention = state.settings.targetRetention
        migrateContent()
        migrateSceneOrder()
        refreshStreak()
    }

    /// 题库换成场景版（v2）：删掉已不存在的知识点卡片和相关记录，保留仍然存在的语法、汉字进度
    static let contentVersion = 2
    private func migrateContent() {
        guard state.settings.contentVersion < Self.contentVersion else { return }
        let keys = ContentLibrary.shared.allContentKeys
        func orphan(_ k: String) -> Bool { (k.hasPrefix("v:") || k.hasPrefix("k:") || k.hasPrefix("g:")) && !keys.contains(k) }
        state.cards = state.cards.filter { !orphan($0.key) }
        state.yokai = state.yokai.filter { !orphan($0.key) }
        state.bossCleared = []
        state.readingDone = []
        state.listeningDone = []
        state.storyUnlocked = 0
        state.storyProgress = [:]
        state.storyChoices = [:]
        state.settings.contentVersion = Self.contentVersion
        save()
    }

    /// 场景重排（v1）：旧 8 场景（1学校 2医院 3公司 4便利店 5餐厅 6邻居 7家庭 8商场）→ 新 9 场景（1家庭 2邻居 3学校 4便利店 5餐厅 6役所 7公司 8商场 9医院）
    static let sceneOrderVersion = 1
    private func migrateSceneOrder() {
        guard state.settings.sceneOrderVersion < Self.sceneOrderVersion else { return }
        let map = [7: 1, 6: 2, 1: 3, 4: 4, 5: 5, 3: 7, 8: 8, 2: 9]
        if let nw = map[state.settings.scene] { state.settings.scene = nw }
        state.bossCleared = Array(Set(state.bossCleared.compactMap { map[$0] })).sorted()
        state.chatsDone = Array(Set(state.chatsDone.compactMap { map[$0] })).sorted()
        var newLogs: [String: ChatSession] = [:]
        for (k, v) in state.chatLogs {
            if let old = Int(k), let nw = map[old] { newLogs[String(nw)] = v } else { newLogs[k] = v }
        }
        state.chatLogs = newLogs
        state.settings.sceneOrderVersion = Self.sceneOrderVersion
        save()
    }

    func save() { save(stamp: true) }

    /// stamp：记为本机修改（套用 iCloud 合并结果时不记）
    private func save(stamp: Bool) {
        if stamp { applyingRemote = true; state.modified = Date(); applyingRemote = false }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard let self, !Task.isCancelled else { return }
            if let d = try? JSONEncoder.iso.encode(self.state) { try? d.write(to: self.file, options: .atomic) }
            CloudSync.shared.schedulePush()
            WidgetBridge.sync()
        }
    }

    /// 套用和其它设备合并后的数据
    func applyMerged(_ s: UserState) {
        applyingRemote = true
        var merged = s
        merged.settings.focusMode = false
        state = merged
        hydrateKeysFromState()
        applyingRemote = false
        refreshStreak()
        save(stamp: false)
    }

    /// 重置全部进度（保留外观、语音、AI 等偏好设置，重置当前场景与起点级别，并删除 iCloud 中的云端进度）
    func resetAll() {
        let now = Date()
        var s = state.settings
        s.scene = 0
        s.startLevel = 0
        var stamps = state.stamps
        stamps["settings"] = now
        var fresh = UserState()
        fresh.settings = s
        fresh.stamps = stamps
        fresh.resetAt = now
        fresh.modified = now
        saveTask?.cancel()
        applyingRemote = true
        state = fresh
        applyingRemote = false
        if let d = try? JSONEncoder.iso.encode(fresh) {
            try? d.write(to: file, options: .atomic)
        }
        CloudSync.shared.deleteAllCloudData()
    }

    func update(_ f: (inout UserState) -> Void) { f(&state); save() }

    static var todayKey: String { dayKey(Date()) }
    static func dayKey(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: d)
    }

    var today: DayLog {
        get { state.days[Self.todayKey] ?? DayLog() }
        set { state.days[Self.todayKey] = newValue; save() }
    }

    // MARK: 打卡

    func refreshStreak() {
        guard !state.lastStudyDay.isEmpty else { return }
        let cal = Calendar.current
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        guard let last = f.date(from: state.lastStudyDay) else { return }
        let gap = cal.dateComponents([.day], from: cal.startOfDay(for: last), to: cal.startOfDay(for: Date())).day ?? 0
        if gap >= 2 {
            // 断签：可用御守补一天
            if gap == 2 && state.omamori > 0 {
                state.omamori -= 1
                state.lastStudyDay = Self.dayKey(cal.date(byAdding: .day, value: -1, to: Date())!)
            } else {
                state.streak = 0
            }
            save()
        }
    }

    func markStudied() {
        let t = Self.todayKey
        guard state.lastStudyDay != t else { return }
        state.streak += 1
        state.bestStreak = max(state.bestStreak, state.streak)
        state.lastStudyDay = t
        if state.streak % 14 == 0 { state.omamori += 1 }
        save()
    }

    // MARK: 记录

    func addTime(_ seconds: Int) {
        var d = today; d.seconds += seconds; today = d
    }

    func record(skill: Skill, ok: Bool) {
        var s = state.skills[skill.rawValue] ?? SkillStat()
        s.add(ok)
        state.skills[skill.rawValue] = s
        var d = today; d.total += 1; if ok { d.correct += 1 }; state.days[Self.todayKey] = d
        save()
    }

    func skill(_ s: Skill) -> SkillStat { state.skills[s.rawValue] ?? SkillStat() }

    var boostActive: Bool { (state.boostUntil ?? .distantPast) > Date() }

    /// 获得经验：双倍经验时间内翻倍；同时计入今天（联赛、每日任务）。返回实际获得的经验
    @discardableResult
    func gainXP(_ n: Int) -> Int {
        let before = level
        let got = boostActive ? n * 2 : n
        state.xp += got
        var d = state.days[Self.todayKey] ?? DayLog()
        d.xp = (d.xp ?? 0) + got
        let h = Calendar.current.component(.hour, from: Date())
        if !(d.studiedHours ?? []).contains(h) { d.studiedHours = (d.studiedHours ?? []) + [h] }
        state.days[Self.todayKey] = d
        if level > before { SFX.play(.levelup) }
        save()
        return got
    }

    func noteCombo(_ c: Int) {
        var d = today
        if c > (d.maxCombo ?? 0) { d.maxCombo = c; state.days[Self.todayKey] = d }
    }

    struct LevelTier: Identifiable {
        let minLevel: Int
        let maxLevel: Int?   // nil 表示最高档（无上限）
        let title: String
        let icon: String
        let colorTop: UInt32
        let colorBottom: UInt32
        /// 徽章外框档次：0 圆形 / 1 双环勋章 / 2 六角纹章 / 3 星芒圣徽
        let frameStyle: Int
        var id: Int { minLevel }
        /// 达到该称号所需的最低累计经验
        var requiredXP: Int { (minLevel - 1) * (minLevel - 1) * 50 }
        var levelRangeText: String {
            if let maxLevel { return "Lv \(minLevel)–\(maxLevel)" }
            return "Lv \(minLevel)+"
        }
        func contains(_ level: Int) -> Bool {
            if let maxLevel { return level >= minLevel && level <= maxLevel }
            return level >= minLevel
        }
    }

    static let levelTiers: [LevelTier] = [
        LevelTier(minLevel: 1, maxLevel: 3, title: "見習い", icon: "leaf.fill", colorTop: 0x69DB7C, colorBottom: 0x2F9E44, frameStyle: 0),
        LevelTier(minLevel: 4, maxLevel: 6, title: "町の新顔", icon: "bell.fill", colorTop: 0xFFA94D, colorBottom: 0xE8590C, frameStyle: 0),
        LevelTier(minLevel: 7, maxLevel: 10, title: "町の散歩者", icon: "safari.fill", colorTop: 0x4DABF7, colorBottom: 0x1C7ED6, frameStyle: 0),
        LevelTier(minLevel: 11, maxLevel: 14, title: "町の住人", icon: "house.fill", colorTop: 0xFF8787, colorBottom: 0xD9480F, frameStyle: 0),
        LevelTier(minLevel: 15, maxLevel: 19, title: "常連さん", icon: "cup.and.saucer.fill", colorTop: 0x94D82D, colorBottom: 0x5C940D, frameStyle: 1),
        LevelTier(minLevel: 20, maxLevel: 25, title: "頼れる先輩", icon: "medal.fill", colorTop: 0xFFD43B, colorBottom: 0xE67700, frameStyle: 1),
        LevelTier(minLevel: 26, maxLevel: 32, title: "町の案内人", icon: "map.fill", colorTop: 0x3BC9DB, colorBottom: 0x0B7285, frameStyle: 1),
        LevelTier(minLevel: 33, maxLevel: 40, title: "ベテラン", icon: "rosette", colorTop: 0x748FFC, colorBottom: 0x364FC7, frameStyle: 1),
        LevelTier(minLevel: 41, maxLevel: 49, title: "言葉の匠", icon: "paintbrush.pointed.fill", colorTop: 0x9775FA, colorBottom: 0x5F3DC4, frameStyle: 2),
        LevelTier(minLevel: 50, maxLevel: 59, title: "言の葉の語り部", icon: "book.closed.fill", colorTop: 0xF06595, colorBottom: 0xA61E4D, frameStyle: 2),
        LevelTier(minLevel: 60, maxLevel: 70, title: "町の賢者", icon: "moon.stars.fill", colorTop: 0x5C7CFA, colorBottom: 0x1E2A78, frameStyle: 2),
        LevelTier(minLevel: 71, maxLevel: 83, title: "言の葉の達人", icon: "flame.fill", colorTop: 0xFF6B6B, colorBottom: 0xB81D24, frameStyle: 3),
        LevelTier(minLevel: 84, maxLevel: 99, title: "言の葉マスター", icon: "crown.fill", colorTop: 0xFFE066, colorBottom: 0xC27803, frameStyle: 3),
        LevelTier(minLevel: 100, maxLevel: nil, title: "伝説の言霊使い", icon: "sparkles", colorTop: 0xD0BFFF, colorBottom: 0xAE3EC9, frameStyle: 3),
    ]

    static func tier(for level: Int) -> LevelTier {
        levelTiers.first { $0.contains(level) } ?? levelTiers.last!
    }

    var level: Int { Int(sqrt(Double(state.xp) / 50.0)) + 1 }
    var currentTier: LevelTier { Self.tier(for: level) }
    var levelTitle: String { currentTier.title }
    var xpForNext: (cur: Int, need: Int) {
        let l = Double(level)
        let lo = Int((l - 1) * (l - 1) * 50), hi = Int(l * l * 50)
        return (state.xp - lo, hi - lo)
    }

    // MARK: 妖怪（错题）

    func spawnYokai(for key: String, wrongAnswer: String) {
        if var y = state.yokai[key] {
            y.hits = 0; y.lastWrong = wrongAnswer
            if y.sealed { y.sealed = false; y.sealedAt = nil }
            state.yokai[key] = y
        } else {
            let (name, emoji) = YokaiNamer.make(for: key)
            state.yokai[key] = Yokai(key: key, name: name, emoji: emoji, born: Date(), lastWrong: wrongAnswer)
        }
        save()
    }

    /// 返回 true 表示本次封印
    @discardableResult
    func hitYokai(_ key: String) -> Bool {
        guard var y = state.yokai[key], !y.sealed else { return false }
        y.hits += 1
        var sealed = false
        if y.hits >= 3 {
            y.sealed = true; y.sealedAt = Date(); sealed = true
            var d = state.days[Self.todayKey] ?? DayLog(); d.sealedCount = (d.sealedCount ?? 0) + 1; state.days[Self.todayKey] = d
        }
        state.yokai[key] = y
        save()
        return sealed
    }

    var activeYokai: [Yokai] { state.yokai.values.filter { !$0.sealed }.sorted { $0.born < $1.born } }

    // MARK: 错题记录

    func logMistake(_ q: Question, answer: String, revealed: Bool) {
        if q.kind == .match && !revealed { return }   // 连连看配错一两次不算错题
        let correct = q.answerText
        if let i = state.mistakes.firstIndex(where: { $0.prompt == q.prompt && $0.title == q.title && $0.correct == correct }) {
            var m = state.mistakes.remove(at: i)
            m.count += 1; m.date = Date(); m.yourAnswer = answer; m.revealed = revealed
            state.mistakes.insert(m, at: 0)
        } else {
            let m = MistakeRecord(kind: q.kind.rawValue, skill: q.skill, itemKey: q.itemKey, title: q.title, prompt: q.prompt,
                                  subPrompt: q.subPrompt, choices: q.choices, answers: q.answers, chunks: q.chunks,
                                  reference: q.reference, explanation: q.explanation, audio: q.audio,
                                  correct: correct, yourAnswer: answer, revealed: revealed)
            state.mistakes.insert(m, at: 0)
            if state.mistakes.count > 1000 { state.mistakes.removeLast(state.mistakes.count - 1000) }
        }
        save()
    }

    /// 自评“其实答对了”：撤销刚记下的错题
    func forgiveMistake(_ q: Question) {
        guard let i = state.mistakes.firstIndex(where: { $0.prompt == q.prompt && $0.title == q.title }) else { return }
        if state.mistakes[i].count > 1 { state.mistakes[i].count -= 1 } else {
            let m = state.mistakes.remove(at: i)
            state.tombstones["m:\(m.id.uuidString)"] = Date()
        }
        save()
    }

    func deleteMistakes(_ ids: Set<UUID>) {
        state.mistakes.removeAll { ids.contains($0.id) }
        let now = Date()
        for id in ids { state.tombstones["m:\(id.uuidString)"] = now }
        save()
    }

    // MARK: 收藏本

    func isBookmarked(_ key: String) -> Bool {
        state.bookmarks[key] != nil
    }

    func toggleBookmark(_ key: String) {
        let now = Date()
        if state.bookmarks[key] != nil {
            state.bookmarks.removeValue(forKey: key)
            state.tombstones["b:\(key)"] = now
        } else {
            state.bookmarks[key] = now
        }
        SFX.play(.tap)
        save()
    }

    var totalBookmarksCount: Int {
        state.bookmarks.count + state.mined.count
    }
}

extension JSONDecoder {
    static let iso: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }()
}
extension JSONEncoder {
    static let iso: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; return e }()
}

// MARK: - 错题显示名

enum YokaiNamer {
    static func make(for key: String) -> (String, String) {
        let lib = ContentLibrary.shared
        var core = String(key.split(separator: ":").last ?? "")
        var icon = "📝"
        if let g = lib.grammarItem(key) {
            core = g.pattern.replacingOccurrences(of: "～", with: "").replacingOccurrences(of: "〜", with: "")
            core = String(core.prefix(8))
            icon = "📌"
        } else if let v = lib.vocabItem(key) {
            core = v.word
            icon = "📝"
        } else if let k = lib.kanjiItem(key) {
            core = k.char
            icon = "✍️"
        } else if key.hasPrefix("s:") {
            core = L10n.tr("userData.010862b2", "摘句")
            icon = "🔖"
        }
        return (core.isEmpty ? L10n.tr("userData.9b1cb163", "重点错题") : core, icon)
    }
}
