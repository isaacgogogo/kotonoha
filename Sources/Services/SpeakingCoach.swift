import AVFoundation
import Speech
import SwiftUI

// MARK: - 口语题：录下用户的声音 → Azure 发音评测（逐词打分）；没配置 Azure 时用系统语音识别比对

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

struct SpokenWord: Identifiable {
    let id = UUID()
    let word: String
    let accuracy: Double
    let error: String        // None / Mispronunciation / Omission / Insertion
}

struct Assessment {
    var recognized: String
    var pron: Double          // 综合
    var accuracy: Double      // 准确度
    var fluency: Double       // 流利度
    var completeness: Double  // 完整度
    var words: [SpokenWord]
    var byAzure: Bool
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
            let out = r.map { "pron=\($0.pron) acc=\($0.accuracy) flu=\($0.fluency) comp=\($0.completeness) azure=\($0.byAzure) passed=\($0.passed)\nrecognized=\($0.recognized)\nwords=" + $0.words.map { "\($0.word):\(Int($0.accuracy)):\($0.error)" }.joined(separator: " ") } ?? "nil phase=\(c.phase)"
            try? out.write(toFile: a[i + 3], atomically: true, encoding: .utf8)
        }
    }
    #endif

    // MARK: 录音

    func start(onAutoStop: @escaping () -> Void) {
        AVCaptureDevice.requestAccess(for: .audio) { ok in
            Task { @MainActor in
                guard ok else { self.phase = .failed("没有麦克风权限：请到 系统设置 → 隐私与安全性 → 麦克风 里允许「言の場」"); return }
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
            guard r.record() else { phase = .failed("麦克风启动失败"); return }
            recorder = r
            lastFile = url
            heardVoice = false; silentSince = nil; startedAt = Date()
            phase = .recording
            SFX.play(.tap)
            meterTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.tickMeter(onAutoStop: onAutoStop) }
            }
        } catch {
            phase = .failed("录音失败：\(error.localizedDescription)")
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
        if !UserStore.shared.azureKey.isEmpty {
            do {
                let a = try await azure(file: file, reference: reference)
                phase = .idle
                return a
            } catch let e as NSError where e.domain == "NoMatch" {
                phase = .failed("没听清你说的话，靠近麦克风再说一次吧")
                return nil
            } catch {
                // 网络或服务出错：退回系统识别
            }
        }
        if let a = await apple(file: file, reference: reference) { phase = .idle; return a }
        phase = .failed("没听清你说的话，靠近麦克风再说一次吧")
        return nil
    }

    /// Azure 发音评测（ja-JP，逐词准确度 + 流利度 + 完整度）
    private func azure(file: URL, reference: String) async throws -> Assessment {
        let region = UserStore.shared.state.settings.azureRegion.trimmingCharacters(in: .whitespaces)
        var comps = URLComponents(string: "https://\(region).stt.speech.microsoft.com/speech/recognition/conversation/cognitiveservices/v1")!
        comps.queryItems = [.init(name: "language", value: "ja-JP"), .init(name: "format", value: "detailed")]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue(UserStore.shared.azureKey, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
        req.setValue("audio/wav; codecs=audio/pcm; samplerate=16000", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let cfg: [String: Any] = ["ReferenceText": reference, "GradingSystem": "HundredMark",
                                  "Granularity": "Word", "Dimension": "Comprehensive", "EnableMiscue": true]
        let cfgData = try JSONSerialization.data(withJSONObject: cfg)
        req.setValue(cfgData.base64EncodedString(), forHTTPHeaderField: "Pronunciation-Assessment")
        let body = try Data(contentsOf: file)
        let (data, resp) = try await URLSession.shared.upload(for: req, from: body)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200, let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NSError(domain: "Azure", code: code)
        }
        guard (json["RecognitionStatus"] as? String) == "Success",
              let best = (json["NBest"] as? [[String: Any]])?.first else {
            throw NSError(domain: "NoMatch", code: 0)
        }
        // 新旧两种返回格式：分数直接在 NBest 里，或放在 PronunciationAssessment 子对象里
        func scores(_ o: [String: Any]) -> [String: Any] { (o["PronunciationAssessment"] as? [String: Any]) ?? o }
        let s = scores(best)
        func num(_ o: [String: Any], _ k: String) -> Double { (o[k] as? NSNumber)?.doubleValue ?? 0 }
        let words: [SpokenWord] = ((best["Words"] as? [[String: Any]]) ?? []).map { w in
            let ws = scores(w)
            return SpokenWord(word: w["Word"] as? String ?? "", accuracy: num(ws, "AccuracyScore"),
                              error: ws["ErrorType"] as? String ?? "None")
        }
        return Assessment(recognized: (json["DisplayText"] as? String) ?? (best["Display"] as? String) ?? "",
                          pron: num(s, "PronScore"), accuracy: num(s, "AccuracyScore"),
                          fluency: num(s, "FluencyScore"), completeness: num(s, "CompletenessScore"),
                          words: words, byAzure: true)
    }

    /// 系统语音识别：转成文字后按读音相似度打分（没有逐词发音分）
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
        return Assessment(recognized: t, pron: score, accuracy: score, fluency: score, completeness: score, words: [], byAzure: false)
    }
}
