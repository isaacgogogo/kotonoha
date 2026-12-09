import Foundation
import AVFoundation
import CryptoKit

/// 语音：优先使用 Azure 神经网络语音（真人感），其次是系统 Premium/Enhanced 日语语音。
@MainActor
final class SpeechService: NSObject, ObservableObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    static let shared = SpeechService()

    @Published var isPlaying = false
    @Published var lastError = ""
    @Published var currentLine: Int = -1

    private var player: AVAudioPlayer?
    private let synth = AVSpeechSynthesizer()
    private var playTask: Task<Void, Never>?
    private var continuation: CheckedContinuation<Void, Never>?
    /// 当前正在等待结束的那句话 / 音频文件，用来过滤上一段被取消后迟到的回调
    private var waitingFor: ObjectIdentifier?
    /// 当前播放属于谁（例如某道题）；旧题消失时只停自己的播放，不误停新题
    private(set) var owner: UUID?

    override init() {
        super.init()
        synth.delegate = self
        // 系统语音列表在 App 启动后可能异步加载，加载完成时刷新界面
        NotificationCenter.default.addObserver(forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.objectWillChange.send() }
        }
    }

    var azureConfigured: Bool { !UserStore.shared.azureKey.isEmpty }

    /// 语音的自然程度：神经网络语音（Siri 同款）> Premium > Enhanced > 普通
    static func naturalness(_ v: AVSpeechSynthesisVoice) -> Int {
        let id = v.identifier.lowercased()
        if id.contains("neural") || id.contains("siri") || id.contains("gryphon") { return 4 }
        switch v.quality {
        case .premium: return 3
        case .enhanced: return 2
        default: return id.contains("eloquence") ? 0 : 1
        }
    }

    static func isMale(_ v: AVSpeechSynthesisVoice) -> Bool {
        v.gender == .male || ["Otoya", "Hattori", "Ichiro"].contains { v.name.contains($0) }
    }

    /// 所有日语语音（最自然的在前；Eddy/Flo 等玩具音不列出）
    var japaneseVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == "ja-JP" && Self.naturalness($0) > 0 }
            .sorted { (Self.naturalness($0), $0.name) > (Self.naturalness($1), $1.name) }
    }

    /// 系统里高品质的日语语音（神经网络 / Premium / Enhanced）
    var bestSystemVoices: [AVSpeechSynthesisVoice] { japaneseVoices.filter { Self.naturalness($0) >= 2 } }

    static func label(_ v: AVSpeechSynthesisVoice) -> String {
        let q: String
        switch naturalness(v) {
        case 4: q = "神经网络 · 最自然"
        case 3: q = "Premium"
        case 2: q = "Enhanced"
        default: q = "普通"
        }
        return "\(v.name)（\(isMale(v) ? "男" : "女") · \(q)）"
    }

    var systemVoiceQualityText: String {
        let vs = bestSystemVoices
        guard !vs.isEmpty else { return "未安装高品质日语语音" }
        return vs.prefix(4).map(Self.label).joined(separator: "、")
    }

    /// 按角色挑声音：用户指定 > 同性别里最自然的 > 任何最自然的
    func systemVoice(for speaker: String) -> AVSpeechSynthesisVoice? {
        let set = UserStore.shared.state.settings
        let chosen = speaker == "M" ? set.voiceMale : speaker == "N" ? set.voiceNarrator : set.voiceFemale
        if !chosen.isEmpty, let v = AVSpeechSynthesisVoice(identifier: chosen) { return v }
        let vs = japaneseVoices
        switch speaker {
        case "M": return vs.first(where: Self.isMale) ?? vs.first
        case "N":
            // 旁白尽量和对话里的女声区分开：用第二自然的女声
            let fem = vs.filter { !Self.isMale($0) }
            return fem.count > 1 ? fem[1] : fem.first ?? vs.first
        default: return vs.first(where: { !Self.isMale($0) }) ?? vs.first
        }
    }

    /// 朗读前清理：去掉题目用的括号、空格标记、注音等，避免读出“かっこ”之类的怪声
    static func cleanForSpeech(_ t: String) -> String {
        var s = t
        for (a, b) in [("【", ""), ("】", ""), ("（　　）", "、"), ("（　）", "、"), ("＿★＿", "、"), ("＿＿＿", "、"), ("★", ""), ("〜", ""), ("～", ""), ("…", "。"), ("「", ""), ("」", ""), ("『", ""), ("』", "")] {
            s = s.replacingOccurrences(of: a, with: b)
        }
        // 去掉中文注释括号（如“（○○）”里不含假名的部分）
        s = s.replacingOccurrences(of: "（[^ぁ-んァ-ン）]*）", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "、+", with: "、", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "、")))
    }

    /// 主界面语音总开关
    var voiceOn: Bool { UserStore.shared.state.settings.voiceOn }

    /// 是否有可用的自然语音来源（不考虑总语音开关）
    var hasVoiceSource: Bool {
        Self.hasBundledSpeech || azureConfigured || (UserStore.shared.state.settings.allowSystemVoice && !bestSystemVoices.isEmpty)
    }

    /// 是否具备“自然”的语音来源且语音开关已开启（听力功能开关）
    var naturalAvailable: Bool {
        voiceOn && hasVoiceSource
    }

    // MARK: 声音分配

    static let femaleVoices = ["ja-JP-NanamiNeural", "ja-JP-ShioriNeural", "ja-JP-MayuNeural"]
    static let maleVoices = ["ja-JP-KeitaNeural", "ja-JP-DaichiNeural", "ja-JP-NaokiNeural"]
    static let narrator = "ja-JP-AoiNeural"

    func azureVoice(for speaker: String, seed: String) -> String {
        let h = seed.unicodeScalars.reduce(0) { ($0 &+ Int($1.value)) % 997 }
        switch speaker {
        case "M": return Self.maleVoices[h % Self.maleVoices.count]
        case "F": return Self.femaleVoices[h % Self.femaleVoices.count]
        default: return Self.narrator
        }
    }

    // MARK: 播放

    func stop() {
        playTask?.cancel()
        player?.stop()
        synth.stopSpeaking(at: .immediate)
        isPlaying = false
        currentLine = -1
        owner = nil
        waitingFor = nil
        continuation?.resume(); continuation = nil
    }

    /// 只在当前播放属于 owner 时才停止
    func stop(owner o: UUID) {
        if owner == o { stop() }
    }

    private func resume(for id: ObjectIdentifier) {
        guard waitingFor == id, let c = continuation else { return }
        continuation = nil; waitingFor = nil
        c.resume()
    }

    func speak(_ text: String, speaker: String = "F", seed: String = "", slow: Bool = false) {
        play([ListeningLine(speaker: speaker, text: text)], seed: seed, slow: slow)
    }

    func play(_ lines: [ListeningLine], seed: String, slow: Bool = false, owner o: UUID? = nil) {
        stop()
        guard voiceOn else { return }
        TownieVoice.shared.stop()   // 放录音时让角色闭嘴
        owner = o
        isPlaying = true
        let task = Task { [weak self] in
            guard let self else { return }
            for (i, l) in lines.enumerated() {
                if Task.isCancelled { break }
                self.currentLine = i
                await self.playLine(l, seed: seed, slow: slow)
                if Task.isCancelled { break }
                // 换人说话时停顿稍长，同一人连续说时短一些
                let nextSame = i + 1 < lines.count && lines[i + 1].speaker == l.speaker
                try? await Task.sleep(nanoseconds: lines.count > 1 ? (nextSame ? 250_000_000 : 550_000_000) : 0)
            }
            // 被新的播放取代时，不要改动新播放的状态
            if Task.isCancelled { return }
            self.isPlaying = false
            self.currentLine = -1
            self.owner = nil
        }
        playTask = task
    }

    // MARK: App 内置语音（Tools/voices/build_voices.py 离线生成，放在 Speech/ 文件夹）

    static let bundledDir: URL? = Bundle.main.resourceURL?.appendingPathComponent("Speech", isDirectory: true)

    static func bundledKey(_ cls: String, _ text: String) -> String {
        let h = SHA256.hash(data: Data("\(cls)|\(cleanForSpeech(text))".utf8)).map { String(format: "%02x", $0) }.joined()
        return "s_\(h.prefix(16))"
    }

    /// 找内置录音：先找同一说话人类型（女/男/旁白），没有就用别的类型的同一句
    static func bundledURL(_ l: ListeningLine) -> URL? {
        guard let dir = bundledDir else { return nil }
        let cls = l.speaker == "M" ? "M" : l.speaker == "N" ? "N" : "F"
        for c in [cls] + ["F", "M", "N"].filter({ $0 != cls }) {
            let u = dir.appendingPathComponent(bundledKey(c, l.text) + ".m4a")
            if FileManager.default.fileExists(atPath: u.path) { return u }
        }
        return nil
    }

    /// App 带了内置语音包
    static let hasBundledSpeech: Bool = {
        guard let d = bundledDir, let n = try? FileManager.default.contentsOfDirectory(atPath: d.path).count else { return false }
        return n > 100
    }()

    private func playLine(_ l: ListeningLine, seed: String, slow: Bool) async {
        // 优先用 App 内置的录音（已用 Azure 神经语音录好，离线可用）；没有内置的才现场合成
        if let u = Self.bundledURL(l) {
            await playFile(u, rate: slow ? 0.78 : 1)
            return
        }
        if azureConfigured {
            do {
                let url = try await azureAudio(text: l.text, voice: azureVoice(for: l.speaker, seed: seed), slow: slow)
                await playFile(url)
                return
            } catch {
                lastError = "神经语音合成失败：\(error.localizedDescription)"
            }
        }
        await speakSystem(l, slow: slow)
    }

    private func playFile(_ url: URL, rate: Float = 1) async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            do {
                let p = try AVAudioPlayer(contentsOf: url)
                p.delegate = self
                if rate != 1 { p.enableRate = true; p.rate = rate }
                self.player = p
                self.continuation = c
                self.waitingFor = ObjectIdentifier(p)
                p.play()
            } catch {
                c.resume()
            }
        }
    }

    private func speakSystem(_ l: ListeningLine, slow: Bool) async {
        // 按句子分段朗读：句与句之间留出自然的停顿，比一口气读完更像真人
        let text = Self.cleanForSpeech(l.text)
        var parts = JapaneseText.splitSentences(text)
        if parts.isEmpty { parts = [text] }
        let voice = systemVoice(for: l.speaker) ?? AVSpeechSynthesisVoice(language: "ja-JP")
        let base = Float(UserStore.shared.state.settings.speechRate)
        for (i, p) in parts.enumerated() {
            if Task.isCancelled { return }
            let u = AVSpeechUtterance(string: p)
            u.voice = voice
            // 男声台词没有男声可用时，略降音高以区分说话人
            if l.speaker == "M", let v = voice, !Self.isMale(v) { u.pitchMultiplier = 0.85 }
            u.rate = slow ? max(0.3, base - 0.1) : base
            u.preUtteranceDelay = 0
            u.postUtteranceDelay = i == parts.count - 1 ? 0.15 : (slow ? 0.45 : 0.3)
            if Task.isCancelled { return }
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                self.continuation = c
                self.waitingFor = ObjectIdentifier(u)
                self.synth.speak(u)
            }
        }
    }

    /// 设置界面试听
    func preview(_ identifier: String, speaker: String) {
        stop()
        guard voiceOn else { return }
        let u = AVSpeechUtterance(string: speaker == "M" ? "すみません、この近くに郵便局はありますか。" : speaker == "N" ? "では、問題を始めます。会話を聞いて、正しい答えを選んでください。" : "はい、ございます。この道をまっすぐ行って、二つ目の角を右に曲がってください。")
        u.voice = identifier.isEmpty ? systemVoice(for: speaker) : AVSpeechSynthesisVoice(identifier: identifier)
        u.rate = Float(UserStore.shared.state.settings.speechRate)
        isPlaying = true
        synth.speak(u)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in self.resume(for: id) }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in
            if self.waitingFor == id { self.resume(for: id) }
            else if self.continuation == nil && (self.playTask == nil || self.playTask?.isCancelled == true) { self.isPlaying = false }  // 设置里的试听
        }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.resume(for: id) }
    }

    // MARK: Azure TTS（带本地缓存）

    func azureAudio(text: String, voice: String, slow: Bool) async throws -> URL {
        let id = SHA256.hash(data: Data("\(voice)|\(slow)|\(text)".utf8)).map { String(format: "%02x", $0) }.joined()
        let file = Persistence.audioCache.appendingPathComponent("\(id).mp3")
        if FileManager.default.fileExists(atPath: file.path) { return file }

        let region = UserStore.shared.state.settings.azureRegion.trimmingCharacters(in: .whitespaces)
        var req = URLRequest(url: URL(string: "https://\(region).tts.speech.microsoft.com/cognitiveservices/v1")!)
        req.httpMethod = "POST"
        req.setValue(UserStore.shared.azureKey, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
        req.setValue("application/ssml+xml", forHTTPHeaderField: "Content-Type")
        req.setValue("audio-24khz-48kbitrate-mono-mp3", forHTTPHeaderField: "X-Microsoft-OutputFormat")
        req.setValue("Kotonoha", forHTTPHeaderField: "User-Agent")
        let esc = text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
        let ssml = "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='ja-JP'><voice name='\(voice)'><prosody rate='\(slow ? "-20%" : "0%")'>\(esc)</prosody></voice></speak>"
        req.httpBody = Data(ssml.utf8)
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200, data.count > 100 else {
            throw NSError(domain: "Azure", code: code, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"])
        }
        try data.write(to: file)
        return file
    }

    func cacheSizeText() -> String {
        let files = (try? FileManager.default.contentsOfDirectory(at: Persistence.audioCache, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        let total = files.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        return ByteCountFormatter.string(fromByteCount: Int64(total), countStyle: .file)
    }

    func clearCache() {
        try? FileManager.default.removeItem(at: Persistence.audioCache)
        try? FileManager.default.createDirectory(at: Persistence.audioCache, withIntermediateDirectories: true)
    }
}
