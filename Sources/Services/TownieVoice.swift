import AVFoundation
import CryptoKit
import SwiftUI

// MARK: - 场景 NPC 的语音：优先播放 App 内置录音（Speech/、Voices/），未内置时由系统日语语音兜底

@MainActor
final class TownieVoice: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = TownieVoice()

    private static let maleIDs: Set<String> = ["shiraishi", "gonda", "haru", "gen"]

    @AppStorage("townieVoiceOn") var enabled = true
    /// 正在说话的角色（头像据此对口型）
    @Published private(set) var speakingID: String?
    private var player: AVAudioPlayer?

    static let dir: URL = {
        let d = Persistence.dir.appendingPathComponent("Voices", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    static func clean(_ s: String) -> String {
        s.replacingOccurrences(of: "☆", with: "").replacingOccurrences(of: "★", with: "")
            .replacingOccurrences(of: "♪", with: "").replacingOccurrences(of: "「", with: "").replacingOccurrences(of: "」", with: "")
    }

    /// 文件名：角色 + 台词的哈希
    static func key(_ id: String, _ text: String) -> String {
        let h = SHA256.hash(data: Data("\(id)|\(clean(text))".utf8)).map { String(format: "%02x", $0) }.joined()
        return "v_\(id)_\(h.prefix(16))"
    }

    /// 先找 App 自带的录音，再找本地保存的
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

    /// 角色说一句话（优先播内置录音，未内置时用系统日语语音兜底）
    func say(_ t: Townie, _ l: Line) {
        guard UserStore.shared.state.settings.voiceOn, enabled, !UserStore.shared.state.settings.focusMode else { return }
        // 正在放题目录音/朗读时角色不说话，免得盖住听力内容
        guard !SpeechService.shared.isPlaying else { return }
        if let u = localURL(t.id, l.ja) { play(u, id: t.id); return }
        guard UserStore.shared.state.settings.allowSystemVoice else { return }
        let sp = Self.maleIDs.contains(t.id) ? "M" : "F"
        SpeechService.shared.speak(Self.clean(l.ja), speaker: sp, seed: t.id)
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
}
