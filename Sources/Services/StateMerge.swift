import Foundation

/// 把两台设备的学习数据合并成一份。
///
/// 规则（保证结果与合并顺序无关，多台设备反复互相合并最终一致）：
/// - 复习卡片、妖怪：每个知识点取最近一次学习的那份
/// - 每日记录：按天逐项取较大值
/// - 各种记录列表（错题、多读、模考、作文…）：取并集；删除过的按“删除记录”剔除
/// - 经验、金币、最佳纪录等只增不减的数：取较大值
/// - 连胜：取最近一次学习那台设备的
/// - 设置、入学诊断、多读难度：取最后修改的那份（设备相关的语音选择保留本机）
/// - 重置全部进度：重置之前的旧数据一律丢弃
enum StateMerge {

    static func merge(_ local: UserState, _ remote: UserState) -> UserState {
        // 重置：哪边重置得更晚，另一边在那之前的数据作废
        let reset = [local.resetAt, remote.resetAt].compactMap { $0 }.max()
        if let r = reset {
            let localStale = (local.modified ?? .distantPast) < r && local.resetAt != r
            let remoteStale = (remote.modified ?? .distantPast) < r && remote.resetAt != r
            if remoteStale && !localStale { return local }
            if localStale && !remoteStale { return keepDeviceSettings(remote, from: local) }
        }

        var m = local
        m.created = min(local.created, remote.created)
        m.modified = maxDate(local.modified, remote.modified)
        m.resetAt = reset
        m.stamps = local.stamps.merging(remote.stamps) { max($0, $1) }
        m.tombstones = local.tombstones.merging(remote.tombstones) { max($0, $1) }

        // 以最后修改为准的字段（外观、音效与语音选择仅保留本机状态，不跨设备同步）
        if newer("settings", remote, than: local) {
            m.settings = remote.settings
            m.settings.focusMode = false
            m = keepDeviceSettings(m, from: local)
        }
        // API Key 同步：以较新的为准，但保留另一侧不为空且本侧为空的 Key
        if newer("apiKeys", remote, than: local) {
            var mergedKeys = local.syncedAPIKeys
            for (k, v) in remote.syncedAPIKeys where !v.isEmpty || (mergedKeys[k] ?? "").isEmpty {
                mergedKeys[k] = v
            }
            m.syncedAPIKeys = mergedKeys
        } else {
            var mergedKeys = remote.syncedAPIKeys
            for (k, v) in local.syncedAPIKeys where !v.isEmpty || (mergedKeys[k] ?? "").isEmpty {
                mergedKeys[k] = v
            }
            m.syncedAPIKeys = mergedKeys
        }
        if local.stamps["placement"] == nil && remote.stamps["placement"] == nil {
            m.placementDone = local.placementDone || remote.placementDone
            m.placementScore = max(local.placementScore, remote.placementScore)
        } else if newer("placement", remote, than: local) {
            m.placementDone = remote.placementDone
            m.placementScore = remote.placementScore
        }
        if newer("tadoku", remote, than: local) { m.tadokuLevel = remote.tadokuLevel }

        // 复习卡片：取最近学过的那份
        for (k, rc) in remote.cards {
            if let lc = local.cards[k] { m.cards[k] = pickCard(lc, rc) } else { m.cards[k] = rc }
        }
        // 妖怪：取最近有动静的那份
        for (k, ry) in remote.yokai {
            if let ly = local.yokai[k] { m.yokai[k] = pickYokai(ly, ry) } else { m.yokai[k] = ry }
        }
        // 每日记录
        for (k, rd) in remote.days {
            if let ld = local.days[k] { m.days[k] = mergeDay(ld, rd) } else { m.days[k] = rd }
        }
        // 技能统计：答题更多的那份更新
        for (k, rs) in remote.skills {
            if let ls = local.skills[k] { m.skills[k] = rs.total > ls.total ? rs : ls } else { m.skills[k] = rs }
        }

        // 记录列表：并集
        m.readingRecords = union(local.readingRecords, remote.readingRecords, key: { $0.date }).sorted { $0.date < $1.date }
        m.mocks = union(local.mocks, remote.mocks, key: { $0.date }).sorted { $0.date < $1.date }
        m.essays = union(local.essays, remote.essays, key: { $0.date }).sorted { $0.date < $1.date }
        m.tadokuLog = union(local.tadokuLog, remote.tadokuLog, key: { $0.id }).sorted { $0.date < $1.date }
        m.mined = union(local.mined, remote.mined, key: { $0.id }).sorted { $0.date > $1.date }
        m.errorLog = Array(union(local.errorLog, remote.errorLog, key: { "\($0.date.timeIntervalSince1970)|\($0.tag)|\($0.key ?? "")" })
            .sorted { $0.date < $1.date }.suffix(800))
        m.mistakes = mergeMistakes(local.mistakes, remote.mistakes)

        m.bossCleared = Array(Set(local.bossCleared).union(remote.bossCleared)).sorted()
        m.readingDone = orderedUnion(local.readingDone, remote.readingDone)
        m.listeningDone = orderedUnion(local.listeningDone, remote.listeningDone)
        m.chatsDone = orderedUnion(local.chatsDone, remote.chatsDone)
        for (k, rc) in remote.chatLogs {
            if let lc = local.chatLogs[k] {
                m.chatLogs[k] = rc.updatedAt > lc.updatedAt ? rc : lc
            } else {
                m.chatLogs[k] = rc
            }
        }
        m.monthBadges = Array(Set(local.monthBadges).union(remote.monthBadges)).sorted()

        // 只增不减的计数：取较大值
        m.paperResults = maxMerge(local.paperResults, remote.paperResults)
        m.gameBest = maxMerge(local.gameBest, remote.gameBest)
        m.achievementLevels = maxMerge(local.achievementLevels, remote.achievementLevels)
        m.monthQuests = maxMerge(local.monthQuests, remote.monthQuests)
        m.affinity = maxMerge(local.affinity, remote.affinity)
        m.xp = max(local.xp, remote.xp)
        m.coins = max(local.coins, remote.coins)
        m.questTotal = max(local.questTotal, remote.questTotal)
        m.bestStreak = max(local.bestStreak, remote.bestStreak)
        m.bestCombo = max(local.bestCombo, remote.bestCombo)
        m.storyProgress = maxMerge(local.storyProgress, remote.storyProgress)
        m.storyChoices = local.storyChoices.merging(remote.storyChoices) { a, _ in a }
        m.storyUnlocked = max(local.storyUnlocked, remote.storyUnlocked, m.totalStoriesUnlocked)
        m.storySeenToday = max(local.storySeenToday, remote.storySeenToday)
        m.minutesAskedDay = max(local.minutesAskedDay, remote.minutesAskedDay)
        m.boostUntil = maxDate(local.boostUntil, remote.boostUntil)
        m.tickets = local.tickets.merging(remote.tickets) { min($0, $1) }
        m.bookmarks = local.bookmarks.merging(remote.bookmarks) { max($0, $1) }
        m.bulletinReadDay = max(local.bulletinReadDay, remote.bulletinReadDay)
        if remote.cameoDay > local.cameoDay {
            m.cameoDay = remote.cameoDay
            m.cameoCount = remote.cameoCount
        } else if remote.cameoDay == local.cameoDay {
            m.cameoCount = max(local.cameoCount, remote.cameoCount)
        }

        // 连胜：取最近一次学习的那台设备；同一天取连胜更长的
        let useRemoteStreak = remote.lastStudyDay > local.lastStudyDay
            || (remote.lastStudyDay == local.lastStudyDay && (remote.streak, -remote.omamori) > (local.streak, -local.omamori))
        if useRemoteStreak {
            m.streak = remote.streak
            m.omamori = remote.omamori
            m.lastStudyDay = remote.lastStudyDay
        }

        m.league = mergeLeague(local.league, remote.league)

        // 删除记录：删除时间晚于条目本身的，剔除
        let tomb = m.tombstones
        if !tomb.isEmpty {
            m.mistakes.removeAll { t in tomb["m:\(t.id.uuidString)"].map { $0 >= t.date } ?? false }
            m.mined.removeAll { t in tomb[t.key].map { $0 >= t.date } ?? false }
            for (k, d) in tomb where k.hasPrefix("b:") {
                let itemKey = String(k.dropFirst(2))
                if let added = m.bookmarks[itemKey], d >= added { m.bookmarks[itemKey] = nil }
            }
            for (k, d) in tomb where k.hasPrefix("s:") {
                if let c = m.cards[k], d >= c.learnedAt { m.cards[k] = nil }
                if let y = m.yokai[k], d >= y.born { m.yokai[k] = nil }
            }
        }
        return m
    }

    /// 两份数据内容是否一样（不看修改时间）
    static func same(_ a: UserState, _ b: UserState) -> Bool {
        var a = a, b = b
        a.modified = nil; b.modified = nil
        return (try? encoder.encode(a)) == (try? encoder.encode(b))
    }

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = .sortedKeys
        return e
    }()

    // MARK: - 细则

    private static func keepDeviceSettings(_ s: UserState, from local: UserState) -> UserState {
        var s = s
        s.settings.soundOn = local.settings.soundOn
        s.settings.sfxVolume = local.settings.sfxVolume
        s.settings.glassOpacity = local.settings.glassOpacity
        s.settings.lowPowerAppearance = local.settings.lowPowerAppearance
        s.settings.voiceFemale = local.settings.voiceFemale
        s.settings.voiceMale = local.settings.voiceMale
        s.settings.voiceNarrator = local.settings.voiceNarrator
        s.settings.voiceOn = local.settings.voiceOn
        return s
    }

    private static func newer(_ key: String, _ remote: UserState, than local: UserState) -> Bool {
        (remote.stamps[key] ?? .distantPast) > (local.stamps[key] ?? .distantPast)
    }

    private static func maxDate(_ a: Date?, _ b: Date?) -> Date? {
        switch (a, b) {
        case let (x?, y?): return max(x, y)
        default: return a ?? b
        }
    }

    private static func pickCard(_ a: SRSCard, _ b: SRSCard) -> SRSCard {
        let ta = a.lastReview ?? a.learnedAt, tb = b.lastReview ?? b.learnedAt
        if ta != tb { return tb > ta ? b : a }
        if a.reps != b.reps { return b.reps > a.reps ? b : a }
        return b.stability > a.stability ? b : a
    }

    private static func pickYokai(_ a: Yokai, _ b: Yokai) -> Yokai {
        let ta = a.sealedAt ?? a.born, tb = b.sealedAt ?? b.born
        if ta != tb { return tb > ta ? b : a }
        if a.sealed != b.sealed { return b.sealed ? b : a }
        return b.hits > a.hits ? b : a
    }

    private static func mergeDay(_ a: DayLog, _ b: DayLog) -> DayLog {
        var d = a
        d.seconds = max(a.seconds, b.seconds)
        d.correct = max(a.correct, b.correct)
        d.total = max(a.total, b.total)
        d.newItems = max(a.newItems, b.newItems)
        d.reviews = max(a.reviews, b.reviews)
        d.completedSession = a.completedSession || b.completedSession
        d.readinessAfter = optMax(a.readinessAfter, b.readinessAfter)
        if (b.lessons?.count ?? 0) > (a.lessons?.count ?? 0) { d.lessons = b.lessons }
        d.xp = optMax(a.xp, b.xp)
        d.maxCombo = optMax(a.maxCombo, b.maxCombo)
        d.sealedCount = optMax(a.sealedCount, b.sealedCount)
        d.quests = a.quests ?? b.quests
        if a.questsDone != nil || b.questsDone != nil { d.questsDone = orderedUnion(a.questsDone ?? [], b.questsDone ?? []) }
        if a.studiedHours != nil || b.studiedHours != nil { d.studiedHours = Array(Set(a.studiedHours ?? []).union(b.studiedHours ?? [])).sorted() }
        return d
    }

    private static func optMax<T: Comparable>(_ a: T?, _ b: T?) -> T? {
        switch (a, b) {
        case let (x?, y?): return max(x, y)
        default: return a ?? b
        }
    }

    private static func mergeMistakes(_ a: [MistakeRecord], _ b: [MistakeRecord]) -> [MistakeRecord] {
        // 同一条（同 id）取更新的；两台设备各自记下的同一道题也合成一条
        var byID: [UUID: MistakeRecord] = [:]
        for m in a + b {
            if let o = byID[m.id], o.date >= m.date { continue }
            byID[m.id] = m
        }
        var byQuestion: [String: MistakeRecord] = [:]
        for m in byID.values {
            let k = "\(m.title)|\(m.prompt)|\(m.correct)"
            if let o = byQuestion[k], (o.date, o.id.uuidString) >= (m.date, m.id.uuidString) { continue }
            byQuestion[k] = m
        }
        return Array(byQuestion.values.sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) }.prefix(1000))
    }

    private static func mergeLeague(_ a: LeagueState, _ b: LeagueState) -> LeagueState {
        var m = a.week >= b.week ? a : b
        if a.week == b.week {
            // 同一个赛季：段位取高的那份
            m = (b.tier, b.maxTier) > (a.tier, a.maxTier) ? b : a
            if m.pending == nil { m.pending = (m.week == a.week ? b : a).pending }
        }
        m.maxTier = max(a.maxTier, b.maxTier)
        m.history = union(a.history, b.history, key: { $0.week }).sorted { $0.week < $1.week }
        // 另一台设备已经看过结算了，这边就别再弹
        if let p = m.pending, [a, b].contains(where: { s in s.pending == nil && s.history.contains { $0.week == p.week } }) {
            m.pending = nil
        }
        return m
    }

    private static func union<T, K: Hashable>(_ a: [T], _ b: [T], key: (T) -> K) -> [T] {
        var seen = Set<K>()
        var out: [T] = []
        for x in a + b where seen.insert(key(x)).inserted { out.append(x) }
        return out
    }

    private static func orderedUnion<T: Hashable>(_ a: [T], _ b: [T]) -> [T] {
        var seen = Set(a)
        var out = a
        for x in b where seen.insert(x).inserted { out.append(x) }
        return out
    }

    private static func maxMerge(_ a: [String: Int], _ b: [String: Int]) -> [String: Int] {
        a.merging(b) { max($0, $1) }
    }
}

#if DEBUG
extension StateMerge {
    /// 调试：-syncSelfTest 跑一遍合并规则的检查，结果打到控制台后退出
    @MainActor static func selfTestIfRequested() {
        guard CommandLine.arguments.contains("-syncSelfTest") else { return }
        var fails: [String] = []
        func check(_ ok: Bool, _ name: String) { if !ok { fails.append(name) }; print(ok ? "✅" : "❌", name) }
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        func at(_ h: Double) -> Date { t0.addingTimeInterval(h * 3600) }

        // 1. 新设备（空数据）合并已有进度
        var phone = UserState(); phone.created = at(10); phone.modified = at(10)
        var mac = UserState(); mac.created = at(0); mac.modified = at(5)
        mac.placementDone = true; mac.xp = 500; mac.streak = 4; mac.lastStudyDay = "2027-01-15"
        var c = SRSCard(); c.learnedAt = at(1); c.lastReview = at(2); c.reps = 3; c.stability = 5
        mac.cards["v:a"] = c
        mac.settings.dailyMinutes = 30; mac.stamps["settings"] = at(1)
        var m = merge(phone, mac)
        check(m.placementDone && m.xp == 500 && m.cards["v:a"] != nil && m.streak == 4, "新设备拿到已有进度")
        check(m.settings.dailyMinutes == 30, "未改过设置的新设备采用已有设置")
        check(same(merge(m, mac), m) && same(merge(m, phone), m), "重复合并结果不变")

        // 2. 同一张卡两边都复习过：取最近的
        var a = m, b = m
        var ca = c; ca.lastReview = at(20); ca.reps = 4; ca.stability = 9; a.cards["v:a"] = ca
        var cb = c; cb.lastReview = at(15); cb.reps = 4; cb.stability = 2; b.cards["v:a"] = cb
        b.cards["v:b"] = SRSCard()
        m = merge(b, a)
        check(m.cards["v:a"]?.stability == 9 && m.cards["v:b"] != nil, "卡片取最近复习的，新卡保留")
        check(same(merge(a, b), merge(merge(a, b), b)), "合并后再合并不变")

        // 3. 删除错题不会被另一台设备带回来
        let mistake = MistakeRecord(date: at(3), kind: "choice", skill: .vocab, itemKey: nil, title: "t", prompt: "p", correct: "c", yourAnswer: "x")
        a = m; a.mistakes = [mistake]
        b = a
        a.mistakes = []; a.tombstones["m:\(mistake.id.uuidString)"] = at(4)
        check(merge(b, a).mistakes.isEmpty && merge(a, b).mistakes.isEmpty, "删除的错题不会复活")

        // 4. 重置全部进度：另一台设备的旧数据作废
        a = m; a.xp = 900; a.modified = at(30)
        b = UserState(); b.resetAt = at(40); b.modified = at(40); b.created = at(40)
        let r1 = merge(a, b), r2 = merge(b, a)
        check(r1.xp == 0 && r2.xp == 0 && r1.cards.isEmpty, "重置后旧数据不会回来")
        var after = r2; after.xp = 10; after.modified = at(41)
        check(merge(after, a).xp == 10, "重置后的新进度保留")

        // 5. 设置以最后修改为准
        a = m; a.settings.dailyMinutes = 45; a.stamps["settings"] = at(50)
        b = m; b.settings.dailyMinutes = 90; b.stamps["settings"] = at(60)
        b.settings.voiceFemale = "remoteVoice"; b.settings.glassOpacity = 0.9; b.settings.lowPowerAppearance = true; b.settings.soundOn = false; b.settings.sfxVolume = 0.2
        a.settings.voiceFemale = "localVoice"; a.settings.glassOpacity = 0.3; a.settings.lowPowerAppearance = false; a.settings.soundOn = true; a.settings.sfxVolume = 0.7
        let s1 = merge(a, b)
        check(s1.settings.dailyMinutes == 90 && s1.settings.voiceFemale == "localVoice" && s1.settings.glassOpacity == 0.3 && s1.settings.lowPowerAppearance == false && s1.settings.soundOn == true && s1.settings.sfxVolume == 0.7, "设置取最后修改的，本机外观与音效保留本机")
        check(merge(b, a).settings.dailyMinutes == 90, "设置合并与顺序无关")

        // 6. 重新做入学诊断（placementDone 改回 false）能同步过去
        a = m; a.placementDone = false; a.stamps["placement"] = at(70)
        check(!merge(m, a).placementDone, "重新诊断能同步")

        // 7. 连胜取最近学习的设备
        a = m; a.lastStudyDay = "2027-01-20"; a.streak = 9
        b = m; b.lastStudyDay = "2027-01-18"; b.streak = 12
        check(merge(b, a).streak == 9 && merge(a, b).streak == 9, "连胜取最近学习的")

        // 8. 每日记录逐项取大
        a = m; a.days["2027-01-20"] = DayLog(seconds: 600, correct: 10, total: 12)
        b = m; b.days["2027-01-20"] = DayLog(seconds: 300, correct: 15, total: 15)
        let d = merge(a, b).days["2027-01-20"]
        check(d?.seconds == 600 && d?.correct == 15, "每日记录逐项取大")

        print(fails.isEmpty ? "SYNC SELFTEST PASS" : "SYNC SELFTEST FAIL: \(fails)")
        exit(fails.isEmpty ? 0 : 1)
    }
}
#endif
