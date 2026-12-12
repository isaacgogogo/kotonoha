import Foundation
import CloudKit

/// 单题纠错分类
enum QuestionIssueCategory: String, CaseIterable, Identifiable, Codable {
    case translation
    case reading
    case answer
    case audio
    case other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .translation: return L10n.tr("questionReporter.a4fd1003", "释义 / 翻译有误")
        case .reading: return L10n.tr("questionReporter.1423dc15", "读音 / 振假名有误")
        case .answer: return L10n.tr("questionReporter.efa96573", "答案不唯一 / 歧义")
        case .audio: return L10n.tr("questionReporter.4ac51aa5", "音频缺失或异常")
        case .other: return L10n.tr("questionReporter.b33acac3", "其他问题")
        }
    }

    var icon: String {
        switch self {
        case .translation: return "character.book.closed"
        case .reading: return "textformat.abc"
        case .answer: return "questionmark.circle"
        case .audio: return "speaker.slash"
        case .other: return "exclamationmark.bubble"
        }
    }
}

/// 单题纠错上报数据（自动携带题目上下文，无需用户手打题干）
struct QuestionReportPayload: Codable, Identifiable {
    var id: String = UUID().uuidString
    var createdAt: Date = Date()
    var itemKey: String
    var questionKind: String
    var questionTitle: String
    var skill: String
    var levelTag: String
    var prompt: String
    var subPrompt: String
    var correctAnswer: String
    var userAnswer: String
    var choices: String
    var explanation: String
    var category: String
    var note: String
    var appVersion: String
    var platform: String
    var locale: String

    static func make(
        itemKey: String?,
        kind: String,
        title: String,
        skill: String,
        levelTag: String?,
        prompt: String,
        subPrompt: String,
        correctAnswer: String,
        userAnswer: String,
        choices: [String],
        explanation: String,
        category: QuestionIssueCategory,
        note: String
    ) -> QuestionReportPayload {
        let info = Bundle.main.infoDictionary
        let ver = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        #if os(iOS)
        let plat = "iOS"
        #else
        let plat = "macOS"
        #endif
        return QuestionReportPayload(
            itemKey: itemKey ?? "",
            questionKind: kind,
            questionTitle: title,
            skill: skill,
            levelTag: levelTag ?? "",
            prompt: prompt,
            subPrompt: subPrompt,
            correctAnswer: correctAnswer,
            userAnswer: userAnswer,
            choices: choices.joined(separator: " | "),
            explanation: explanation,
            category: category.rawValue,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            appVersion: "\(ver) (\(build))",
            platform: plat,
            locale: Locale.current.identifier
        )
    }
}

/// 通过 CloudKit Public Database 收集单题纠错（离线或未开通签名时自动本地暂存，下次启动重试）
@MainActor
final class QuestionReporter: ObservableObject {
    static let shared = QuestionReporter()
    static let containerID = CloudSync.containerID
    static let recordType = "QuestionReport"

    /// 本次会话已提交过的题目标识，防止重复连点
    @Published private(set) var reportedIDs: Set<String> = []
    private let pendingFile = Persistence.dir.appendingPathComponent("pending_question_reports.json")

    enum SubmitOutcome {
        case uploaded
        case queuedLocally
    }

    private init() {}

    func fingerprint(itemKey: String?, title: String, prompt: String) -> String {
        "\(itemKey ?? "")|\(title)|\(prompt)"
    }

    func isReported(itemKey: String?, title: String, prompt: String) -> Bool {
        reportedIDs.contains(fingerprint(itemKey: itemKey, title: title, prompt: prompt))
    }

    func submit(_ payload: QuestionReportPayload) async -> SubmitOutcome {
        let fp = fingerprint(itemKey: payload.itemKey.isEmpty ? nil : payload.itemKey,
                             title: payload.questionTitle,
                             prompt: payload.prompt)
        reportedIDs.insert(fp)
        do {
            try await saveToCloudKit(payload)
            return .uploaded
        } catch {
            enqueuePending(payload)
            return .queuedLocally
        }
    }

    /// App 启动或回到前台时静默重试本地暂存的纠错记录
    func flushPendingIfNeeded() {
        let list = loadPending()
        guard !list.isEmpty else { return }
        Task {
            var remaining: [QuestionReportPayload] = []
            for item in list {
                do {
                    try await saveToCloudKit(item)
                } catch {
                    remaining.append(item)
                }
            }
            savePending(remaining)
        }
    }

    private func saveToCloudKit(_ payload: QuestionReportPayload) async throws {
        // 未配置 iCloud/CloudKit 容器签名时，提前返回错误并走本地暂存，避免 CKContainer 崩溃
        guard FileManager.default.ubiquityIdentityToken != nil else {
            throw NSError(domain: "QuestionReporter", code: 1, userInfo: [NSLocalizedDescriptionKey: L10n.tr("questionReporter.e69ad1e0", "iCloud 暂不可用")])
        }
        let db = CKContainer(identifier: Self.containerID).publicCloudDatabase
        let record = CKRecord(recordType: Self.recordType)
        record["reportID"] = payload.id as CKRecordValue
        record["createdAt"] = payload.createdAt as CKRecordValue
        record["itemKey"] = payload.itemKey as CKRecordValue
        record["questionKind"] = payload.questionKind as CKRecordValue
        record["questionTitle"] = payload.questionTitle as CKRecordValue
        record["skill"] = payload.skill as CKRecordValue
        record["levelTag"] = payload.levelTag as CKRecordValue
        record["prompt"] = payload.prompt as CKRecordValue
        record["subPrompt"] = payload.subPrompt as CKRecordValue
        record["correctAnswer"] = payload.correctAnswer as CKRecordValue
        record["userAnswer"] = payload.userAnswer as CKRecordValue
        record["choices"] = payload.choices as CKRecordValue
        record["explanation"] = payload.explanation as CKRecordValue
        record["category"] = payload.category as CKRecordValue
        record["note"] = payload.note as CKRecordValue
        record["appVersion"] = payload.appVersion as CKRecordValue
        record["platform"] = payload.platform as CKRecordValue
        record["locale"] = payload.locale as CKRecordValue
        _ = try await db.save(record)
    }

    private func loadPending() -> [QuestionReportPayload] {
        guard let data = try? Data(contentsOf: pendingFile),
              let list = try? JSONDecoder.iso.decode([QuestionReportPayload].self, from: data) else {
            return []
        }
        return list
    }

    private func savePending(_ list: [QuestionReportPayload]) {
        if list.isEmpty {
            try? FileManager.default.removeItem(at: pendingFile)
            return
        }
        if let data = try? JSONEncoder.iso.encode(list) {
            try? data.write(to: pendingFile, options: .atomic)
        }
    }

    private func enqueuePending(_ payload: QuestionReportPayload) {
        var list = loadPending()
        if !list.contains(where: { $0.id == payload.id }) {
            list.append(payload)
            if list.count > 100 { list.removeFirst(list.count - 100) }
            savePending(list)
        }
    }
}
