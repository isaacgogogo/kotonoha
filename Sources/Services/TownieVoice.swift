import AVFoundation
import CryptoKit
import SwiftUI

// MARK: - 场景 NPC 的语音：台词都提前录好放在 App 里（Speech/、Voices/），配置了 Azure 时可补录

@MainActor
final class TownieVoice: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = TownieVoice()

    /// 每个角色的声音设定（Azure 神经语音 + 语气 + 音高/语速微调）
    struct Spec { let voice: String; var style: String? = nil; var pitch = "0%"; var rate = "0%" }
    static let specs: [String: Spec] = [
        "shiraishi": Spec(voice: "ja-JP-KeitaNeural", pitch: "-4%", rate: "-6%"),                    // 学校的老师
        "shizuku": Spec(voice: "ja-JP-ShioriNeural", pitch: "-4%", rate: "-6%"),                     // 冷静的护士
        "gonda":   Spec(voice: "ja-JP-NaokiNeural", pitch: "-8%", rate: "-4%"),                      // 大叔部长
        "haru":    Spec(voice: "ja-JP-DaichiNeural", pitch: "+6%", rate: "+12%"),                    // 便利店的大学生
        "gen":     Spec(voice: "ja-JP-Masaru:DragonHDLatestNeural", pitch: "-6%", rate: "+2%"),      // 定食屋老板（HD 音色，补足第 4 个男声，8 人不重复）
        "chiyo":   Spec(voice: "ja-JP-MayuNeural", pitch: "-12%", rate: "-16%"),                     // 隔壁的老奶奶
        "kotone":  Spec(voice: "ja-JP-NanamiNeural", style: "cheerful", pitch: "+6%", rate: "+8%"),   // 寄宿家庭的姐姐
        "minami":  Spec(voice: "ja-JP-AoiNeural", pitch: "+8%", rate: "+6%"),                        // 服装店店员
    ]

    @AppStorage("townieVoiceOn") var enabled = true
    @Published private(set) var progress: (done: Int, total: Int)?
    /// 正在说话的角色（头像据此对口型）
    @Published private(set) var speakingID: String?
    private var player: AVAudioPlayer?
    private var prefetching = false

    static let dir: URL = {
        let d = Persistence.dir.appendingPathComponent("Voices", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    static func clean(_ s: String) -> String {
        s.replacingOccurrences(of: "☆", with: "").replacingOccurrences(of: "★", with: "")
            .replacingOccurrences(of: "♪", with: "").replacingOccurrences(of: "「", with: "").replacingOccurrences(of: "」", with: "")
    }

    /// 文件名：角色 + 台词的哈希（台词改了会自动重新录）
    static func key(_ id: String, _ text: String) -> String {
        let h = SHA256.hash(data: Data("\(id)|\(clean(text))".utf8)).map { String(format: "%02x", $0) }.joined()
        return "v_\(id)_\(h.prefix(16))"
    }

    /// 先找 App 自带的录音，再找本地录好的
    func localURL(_ id: String, _ text: String) -> URL? {
        let k = Self.key(id, text)
        if let u = Bundle.main.url(forResource: k, withExtension: "mp3") { return u }
        if let d = SpeechService.bundledDir {
            let u = d.appendingPathComponent(k + ".m4a")
            if FileManager.default.fileExists(atPath: u.path) { return u }
        }
        let f = Self.dir.appendingPathComponent(k + ".mp3")
        return FileManager.default.fileExists(atPath: f.path) ? f : nil
    }

    /// 角色说一句话（找不到录音时，如果配置了 Azure 就当场录一句并保存）
    func say(_ t: Townie, _ l: Line) {
        guard UserStore.shared.state.settings.voiceOn, enabled, !UserStore.shared.state.settings.focusMode else { return }
        // 正在放题目录音/朗读时角色不说话，免得盖住听力内容
        guard !SpeechService.shared.isPlaying else { return }
        if let u = localURL(t.id, l.ja) { play(u, id: t.id); return }
        guard !UserStore.shared.azureKey.isEmpty else { return }
        Task {
            if let u = try? await record(t.id, l.ja), !SpeechService.shared.isPlaying { play(u, id: t.id) }
        }
    }

    func stop() { player?.stop(); speakingID = nil }

    private func play(_ u: URL, id: String) {
        player?.stop()
        player = try? AVAudioPlayer(contentsOf: u)
        player?.delegate = self
        player?.volume = 0.9
        if player?.play() == true { speakingID = id } else { speakingID = nil }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        let ref = ObjectIdentifier(p)
        Task { @MainActor in
            // 只有当前这段播完才算说完（被新台词替换掉的旧播放器不算）
            if let cur = self.player, ObjectIdentifier(cur) == ref { self.speakingID = nil }
        }
    }

    // MARK: 录音

    func record(_ id: String, _ text: String) async throws -> URL {
        let file = Self.dir.appendingPathComponent(Self.key(id, text) + ".mp3")
        if FileManager.default.fileExists(atPath: file.path) { return file }
        guard let s = Self.specs[id] else { throw NSError(domain: "Voice", code: 0) }
        let region = UserStore.shared.state.settings.azureRegion.trimmingCharacters(in: .whitespaces)
        var req = URLRequest(url: URL(string: "https://\(region).tts.speech.microsoft.com/cognitiveservices/v1")!)
        req.httpMethod = "POST"
        req.setValue(UserStore.shared.azureKey, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
        req.setValue("application/ssml+xml", forHTTPHeaderField: "Content-Type")
        req.setValue("audio-24khz-48kbitrate-mono-mp3", forHTTPHeaderField: "X-Microsoft-OutputFormat")
        req.setValue("Kotonoha", forHTTPHeaderField: "User-Agent")
        let esc = Self.clean(text).replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
        var inner = "<prosody pitch='\(s.pitch)' rate='\(s.rate)'>\(esc)</prosody>"
        if let st = s.style { inner = "<mstts:express-as style='\(st)'>\(inner)</mstts:express-as>" }
        let ssml = "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xmlns:mstts='https://www.w3.org/2001/mstts' xml:lang='ja-JP'><voice name='\(s.voice)'>\(inner)</voice></speak>"
        req.httpBody = Data(ssml.utf8)
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200, data.count > 100 else { throw NSError(domain: "Azure", code: code) }
        try data.write(to: file)
        return file
    }

    /// 每个角色的全部台词（含故事里コトネ的对白）
    static func allLines() -> [(String, String)] {
        var out: [(String, String)] = []
        for t in Cast.all {
            let ls = t.intro + t.correct + t.wrong + t.combo + t.perfect + t.okay + t.greet + t.taunt + t.stories
            out += ls.map { (t.id, $0.ja) }
        }
        for ep in ContentLibrary.shared.stories {
            for s in ep.scenes { if let t = Cast.byName(s.speaker) { out.append((t.id, s.text)) } }
        }
        var seen = Set<String>()
        return out.filter { seen.insert(Self.key($0.0, $0.1)).inserted }
    }

    /// 后台把还没录的台词全部录好（只在配置了 Azure 时）
    func prefetchAll() {
        guard !prefetching, !UserStore.shared.azureKey.isEmpty else { return }
        let missing = Self.allLines().filter { localURL($0.0, $0.1) == nil }
        guard !missing.isEmpty else { return }
        prefetching = true
        progress = (0, missing.count)
        Task {
            var done = 0
            for (id, text) in missing {
                _ = try? await record(id, text)
                done += 1
                progress = (done, missing.count)
            }
            progress = nil
            prefetching = false
        }
    }
}
