import Foundation
import UserNotifications
import AppKit

enum Reminders {
    static func schedule(hour: Int, minute: Int, on: Bool) {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["daily"])
        guard on else { return }
        c.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "コトネ：今日の委託が届いたにゃ！"
            content.body = ["今天的单词和妖怪在等你～ 30 分钟也好，一起学吧！",
                            "连续打卡不要断哦！今天的剧情更新了。",
                            "N2 又近了一步？打开言の葉町看看吧。"].randomElement()!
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
    private static var cache: [Sound: NSSound] = [:]

    static func play(_ s: Sound) {
        guard UserStore.sharedSoundOn else { return }
        let snd: NSSound
        if let c = cache[s] {
            snd = c
        } else {
            guard let url = Bundle.main.url(forResource: s.rawValue, withExtension: "wav", subdirectory: "Sounds")
                    ?? Bundle.main.url(forResource: s.rawValue, withExtension: "wav"),
                  let n = NSSound(contentsOf: url, byReference: true) else { return }
            cache[s] = n; snd = n
        }
        snd.stop()
        snd.volume = Float(UserStore.sharedSFXVolume)
        snd.play()
    }
    static func correct() { play(.correct) }
    static func wrong() { play(.wrong) }
    static func fanfare() { play(.victory) }
}

extension UserStore {
    nonisolated static var sharedSoundOn: Bool {
        MainActor.assumeIsolated { UserStore.shared.state.settings.soundOn }
    }
    nonisolated static var sharedSFXVolume: Double {
        MainActor.assumeIsolated { UserStore.shared.state.settings.sfxVolume }
    }
}
