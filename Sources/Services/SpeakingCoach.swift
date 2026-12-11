import AVFoundation
import Speech
import SwiftUI

// MARK: - 口语题：录下用户的声音 → 使用系统语音识别比对打分

/// 口语题开关与"现在不方便说话"（多邻国式：跳过后一小时内不再出口语题）
enum Speaking {
    static var on: Bool {
        get { UserDefaults.standard.object(forKey: "speakQuestionsOn") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "speakQuestionsOn") }
    }
    static var snoozedUntil: Date {
        get { Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "speakSnoozeUntil")) }
        set { UserDefaults.standard.set(newValue.timeIntervalSince1970, forKey: "speakSnoozeUntil") }
    }
    /// 现在可以出口语题吗（语音关闭时不出语音/口语题）
    static var enabled: Bool { UserStore.sharedVoiceOn && on && snoozedUntil < Date() }
    static func snooze(hours: Double = 1) { snoozedUntil = Date().addingTimeInterval(hours * 3600) }
}

struct Assessment {
    var recognized: String
    var pron: Double          // 综合
    var accuracy: Double      // 准确度
    var fluency: Double       // 流利度
    var completeness: Double  // 完整度
    var passed: Bool { pron >= 70 && completeness >= 60 }
}

@MainActor
final class SpeakingCoach: NSObject, ObservableObject {
    enum Phase: Equatable { case idle, recording, scoring, failed(String) }
    @Published var phase: Phase = .idle
    @Published var level: Double = 0          // 0~1 实时音量
    @Published var levels: [Double] = Array(repeating: 0, count: 24)

    private var recorder: AVAudioRecorder?
    private var meterTimer: Timer?
    private var heardVoice = false
    private var silentSince: Date?
    private var startedAt = Date()
    private var player: AVAudioPlayer?
    private(set) var lastFile: URL?

    var hasRecording: Bool { lastFile != nil }

    #if DEBUG
    /// 调试：用现成的录音文件跑一遍评分（启动参数 -speakTest 文件 参考文本 输出文件）
    static func selfTestIfRequested() {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "-speakTest"), a.count > i + 3 else { return }
        let c = SpeakingCoach()
        c.lastFile = URL(fileURLWithPath: a[i + 1])
        Task {
            let r = await c.assess(reference: a[i + 2])
            let out = r.map { "pron=\($0.pron) acc=\($0.accuracy) flu=\($0.fluency) comp=\($0.completeness) passed=\($0.passed)\nrecognized=\($0.recognized)" } ?? "nil phase=\(c.phase)"
            try? out.write(toFile: a[i + 3], atomically: true, encoding: .utf8)
        }
    }
    #endif

    // MARK: 录音

    func start(onAutoStop: @escaping () -> Void) {
        AVCaptureDevice.requestAccess(for: .audio) { ok in
            Task { @MainActor in
                guard ok else { self.phase = .failed(L10n.tr("speakingCoach.714bc588", "没有麦克风权限：请到 系统设置 → 隐私与安全性 → 麦克风 里允许「言の葉町」")); return }
                self.beginRecording(onAutoStop: onAutoStop)
            }
        }
    }

    private func beginRecording(onAutoStop: @escaping () -> Void) {
        TownieVoice.shared.stop()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("speak-\(UUID().uuidString).wav")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
        ]
        do {
            let r = try AVAudioRecorder(url: url, settings: settings)
            r.isMeteringEnabled = true
            guard r.record() else { phase = .failed(L10n.tr("speakingCoach.c1edeff2", "麦克风启动失败")); return }
            recorder = r
            lastFile = url
            heardVoice = false; silentSince = nil; startedAt = Date()
            phase = .recording
            SFX.play(.tap)
            meterTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.tickMeter(onAutoStop: onAutoStop) }
            }
        } catch {
            phase = .failed(L10n.tr("speakingCoach.393353ae", "录音失败：{0}", error.localizedDescription))
        }
    }

    private func tickMeter(onAutoStop: () -> Void) {
        guard let r = recorder, phase == .recording else { return }
        r.updateMeters()
        let db = Double(r.averagePower(forChannel: 0))          // -160 ~ 0
        let lv = max(0, min(1, (db + 50) / 45))
        level = lv
        levels.removeFirst(); levels.append(lv)
        // 说完停顿 1.3 秒自动结束；最长 15 秒
        if lv > 0.35 { heardVoice = true; silentSince = nil }
        else if heardVoice { if silentSince == nil { silentSince = Date() } }
        let elapsed = Date().timeIntervalSince(startedAt)
        if (heardVoice && (silentSince.map { Date().timeIntervalSince($0) > 1.3 } ?? false)) || elapsed > 15 {
            onAutoStop()
        }
    }

    /// 停止录音（返回录音文件）
    func stop() -> URL? {
        meterTimer?.invalidate(); meterTimer = nil
        recorder?.stop(); recorder = nil
        level = 0
        return lastFile
    }

    func cancel() {
        _ = stop()
        phase = .idle
    }

    func playBack() {
        guard UserStore.shared.state.settings.voiceOn, let f = lastFile else { return }
        player = try? AVAudioPlayer(contentsOf: f)
        player?.play()
    }

    // MARK: 评分

    func assess(reference: String) async -> Assessment? {
        guard let file = lastFile else { return nil }
        phase = .scoring
        if let a = await apple(file: file, reference: reference) { phase = .idle; return a }
        phase = .failed(L10n.tr("speakingCoach.dbd958db", "没听清你说的话，靠近麦克风再说一次吧"))
        return nil
    }

    /// 系统语音识别：转成文字后按读音相似度打分
    private func apple(file: URL, reference: String) async -> Assessment? {
        let auth: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) }
        }
        guard auth == .authorized, let rec = SFSpeechRecognizer(locale: Locale(identifier: "ja-JP")), rec.isAvailable else { return nil }
        let req = SFSpeechURLRecognitionRequest(url: file)
        req.shouldReportPartialResults = false
        let text: String? = await withCheckedContinuation { c in
            var done = false
            rec.recognitionTask(with: req) { result, error in
                guard !done else { return }
                if let r = result, r.isFinal { done = true; c.resume(returning: r.bestTranscription.formattedString) }
                else if error != nil { done = true; c.resume(returning: nil) }
            }
        }
        guard let t = text, !t.isEmpty else { return nil }
        let sim = max(JapaneseText.similarity(t, reference),
                      JapaneseText.similarity(JapaneseText.reading(of: t), JapaneseText.reading(of: reference)))
        let score = (sim * 100).rounded()
        return Assessment(recognized: t, pron: score, accuracy: score, fluency: score, completeness: score)
    }
}
