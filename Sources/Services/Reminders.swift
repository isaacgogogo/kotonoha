import Foundation
import UserNotifications
#if os(macOS)
import AppKit
typealias SFXPlayer = NSSound
#else
import AVFoundation
typealias SFXPlayer = AVAudioPlayer
#endif

enum Reminders {
    static func schedule(hour: Int, minute: Int, on: Bool) {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["daily"])
        guard on else { return }
        c.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "コトネ：今日の委託が届いたにゃ！"
            content.body = [L10n.tr("reminders.1ade5e22", "今天的场景单词和错题在等你～ 30 分钟也好，一起学吧！"),
                            L10n.tr("reminders.c4e11c7a", "连续打卡不要断哦！今天的剧情更新了。"),
                            L10n.tr("reminders.52fffc5c", "今天也来说几句日语吧，打开言の葉町看看。")].randomElement()!
            content.sound = .default
            var dc = DateComponents(); dc.hour = hour; dc.minute = minute
            let req = UNNotificationRequest(identifier: "daily", content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true))
            c.add(req)
        }
    }
}

/// 音效：Resources/Sounds 下的筝音合成音效（程序生成，无版权问题）
enum SFX {
    enum Sound: String, CaseIterable {
        case correct, wrong, combo, flip, tap, match, coin, seal, bosshit, victory, levelup, start
    }
    private static var cache: [Sound: SFXPlayer] = [:]

    static func play(_ s: Sound) {
        guard UserStore.sharedSoundOn, UserStore.sharedVoiceOn else { return }
        let snd: SFXPlayer
        if let c = cache[s] {
            snd = c
        } else {
            guard let url = Bundle.main.url(forResource: s.rawValue, withExtension: "wav", subdirectory: "Sounds")
                    ?? Bundle.main.url(forResource: s.rawValue, withExtension: "wav"),
                  let n = makePlayer(url) else { return }
            cache[s] = n; snd = n
        }
        snd.stop()
        #if os(iOS)
        snd.currentTime = 0
        #endif
        snd.volume = Float(UserStore.sharedSFXVolume)
        snd.play()
    }

    private static func makePlayer(_ url: URL) -> SFXPlayer? {
        #if os(macOS)
        return NSSound(contentsOf: url, byReference: true)
        #else
        let p = try? AVAudioPlayer(contentsOf: url)
        p?.prepareToPlay()
        return p
        #endif
    }
    static func correct() { play(.correct) }
    static func wrong() { play(.wrong) }
    static func fanfare() { play(.victory) }
}

extension UserStore {
    nonisolated static var sharedSoundOn: Bool {
        MainActor.assumeIsolated { UserStore.shared.state.settings.soundOn }
    }
    nonisolated static var sharedVoiceOn: Bool {
        MainActor.assumeIsolated { UserStore.shared.state.settings.voiceOn }
    }
    nonisolated static var sharedSFXVolume: Double {
        MainActor.assumeIsolated { UserStore.shared.state.settings.sfxVolume }
    }
}
