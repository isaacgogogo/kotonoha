import SwiftUI

// MARK: - 每日「町内回览板」卡片（放在首页）

struct DailyBulletinCard: View {
    @EnvironmentObject var store: UserStore
    @State private var expanded = false
    @State private var stampAnim = false
    @State private var justGainedXP: Int?

    var body: some View {
        let b = TownLife.todayBulletin()
        let sender = Cast.by(b.senderId) ?? Cast.chiyo
        let read = store.state.bulletinReadDay == UserStore.todayKey
        let tint = Color(platform: Color.hex(HomeView.areaPalette(b.scene)[0]))

        CardBox(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    HStack(alignment: .center, spacing: 10) {
                        Text("📋").font(.title2)
                            .frame(width: 38, height: 38)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(tint.opacity(0.18)))
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(L10n.tr("notebook.47abab0e", "町内回覧板")).font(.custom(Theme.jpFont, size: 15).weight(.heavy))
                                Text(b.tag)
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Capsule().fill(tint))
                            }
                            Text("\(sender.name) · \(b.title)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        SFX.play(.tap)
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                            expanded.toggle()
                        }
                    }

                    if read {
                        HStack(spacing: 8) {
                            SealStamp(text: "済", color: Theme.accent, size: 14)
                                .rotationEffect(.degrees(-10))
                                .scaleEffect(stampAnim ? 1.12 : 1)
                                .allowsHitTesting(false)
                            Button {
                                SFX.play(.tap)
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                                    expanded.toggle()
                                }
                            } label: {
                                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 24, height: 24)
                            }
                            .buttonStyle(.gamePlain)
                            .help(expanded ? L10n.tr("notebook.7a77c360", "收起回览板") : L10n.tr("notebook.06f09a1c", "展开回览板"))
                        }
                    } else {
                        Button {
                            SFX.play(.tap)
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                                expanded.toggle()
                            }
                        } label: {
                            Text(expanded ? L10n.tr("home.5d581564", "收起") : L10n.tr("notebook.40d9c9cd", "看一眼"))
                                .font(.caption.weight(.heavy))
                        }
                        .buttonStyle(.gameSecondary)
                        .controlSize(.small)
                    }
                }

                if expanded {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top, spacing: 10) {
                            TownieAvatar(t: sender, expr: .happy, size: 42, animated: false)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .center, spacing: 6) {
                                    Text(b.ja)
                                        .font(.custom(Theme.jpFont, size: 14).weight(.semibold))
                                        .foregroundStyle(GameColors.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                    if store.state.settings.voiceOn {
                                        Button {
                                            TownieVoice.shared.say(sender, Line(b.ja, b.zh))
                                        } label: {
                                            Image(systemName: "speaker.wave.2.fill")
                                                .font(.system(size: 17, weight: .semibold))
                                        }
                                        .buttonStyle(.gameLink)
                                        .help(L10n.tr("notebook.958dda57", "朗读回览板内容"))
                                    }
                                    let mined = Tadoku.isMined(b.ja)
                                    Button {
                                        if mined, let m = store.state.mined.first(where: { $0.ja == b.ja }) {
                                            Tadoku.unmine(m)
                                        } else {
                                            Tadoku.mine(TadokuSentence(ja: b.ja, zh: b.zh), source: "回览板 · \(b.title)")
                                        }
                                    } label: {
                                        Image(systemName: mined ? "star.fill" : "star")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(mined ? Theme.gold : .secondary)
                                    }
                                    .buttonStyle(.gameLink)
                                    .help(mined ? "取消收藏这句" : "收藏这句到收藏本")
                                }
                                Text(b.zh)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        VStack(alignment: .center, spacing: 8) {
                            HStack(alignment: .center, spacing: 8) {
                                Text(L10n.tr("notebook.30a4ba0c", "今日表达"))
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(tint)
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Capsule().fill(tint.opacity(0.14)))
                                Text(b.phrase)
                                    .font(.custom(Theme.jpFont, size: 13).weight(.bold))
                                    .foregroundStyle(GameColors.ink)
                                Text("·")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                Text(b.phraseZh)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tint.opacity(0.07)))

                            if !read {
                                Button {
                                    let got = TownLife.markBulletinRead()
                                    if got > 0 { justGainedXP = got }
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.5)) {
                                        stampAnim = true
                                    }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        withAnimation(.easeOut(duration: 0.25)) { stampAnim = false }
                                    }
                                } label: {
                                    Label(L10n.tr("notebook.b7040388", "回覧済 +{0} XP", TownLife.bulletinRewardXP), systemImage: "checkmark.seal.fill")
                                        .font(.caption.weight(.heavy))
                                }
                                .buttonStyle(.game)
                                .tint(tint)
                                .controlSize(.small)
                            } else if let got = justGainedXP {
                                Text("+\(got) XP ✓")
                                    .font(.caption.weight(.heavy))
                                    .foregroundStyle(Theme.gold)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

// MARK: - 跨场景串门彩蛋卡片（放在结算页）

struct CameoCard: View {
    let event: CameoEvent
    @EnvironmentObject var store: UserStore

    var body: some View {
        let host = Cast.host(scene: event.scene)
        let visitor = Cast.by(event.visitorId) ?? Cast.kotone
        let tint = Color(platform: Color.hex(HomeView.areaPalette(event.scene)[0]))

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(L10n.tr("notebook.e13a60fa", "🚪 串门彩蛋"))
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(tint))
                Text(event.title)
                    .font(.callout.weight(.heavy))
                    .foregroundStyle(GameColors.ink)
                Spacer()
                Text("\(visitor.name) → \(host.name)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(event.lines.enumerated()), id: \.offset) { _, line in
                    let sp = Cast.by(line.speakerId) ?? host
                    HStack(alignment: .top, spacing: 8) {
                        TownieAvatar(t: sp, expr: .happy, size: 36, animated: false)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(sp.name)
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(sp.nameColor)
                                if store.state.settings.voiceOn {
                                    Button {
                                        TownieVoice.shared.say(sp, Line(line.ja, line.zh))
                                    } label: {
                                        Image(systemName: "speaker.wave.2.fill")
                                            .font(.system(size: 16, weight: .semibold))
                                    }
                                    .buttonStyle(.gameLink)
                                }
                            }
                            Text(line.ja)
                                .font(.custom(Theme.jpFont, size: 14).weight(.semibold))
                                .foregroundStyle(GameColors.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(line.zh)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile.opacity(0.9)))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: 520, alignment: .leading)
        .background(GamePanelBackground(radius: 18, fill: tint.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(tint.opacity(0.32), lineWidth: 1.5))
    }
}

// MARK: - 收藏本（词汇 / 语法 / 汉字 / 句子）

struct NotebookView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @Environment(\.isCompact) private var compact
    @State private var tab = 0          // 0 全部, 1 词汇, 2 语法, 3 汉字, 4 句子
    @State private var query = ""

    private enum EntryKind: Int {
        case vocab = 1, grammar = 2, kanji = 3, sentence = 4

        var label: String {
            switch self {
            case .vocab: return "词汇"
            case .grammar: return "语法"
            case .kanji: return "汉字"
            case .sentence: return "句子"
            }
        }

        var color: Color {
            switch self {
            case .vocab: return Theme.accent
            case .grammar: return Theme.indigo
            case .kanji: return .orange
            case .sentence: return Theme.gold
            }
        }
    }

    private struct SavedEntry: Identifiable {
        let id: String
        let kind: EntryKind
        let date: Date
        let title: String
        let reading: String
        let meaning: String
        let jlpt: Int?
        let sceneWeek: Int?
        let speakText: String?
        let mined: MinedSentence?
    }

    private var allEntries: [SavedEntry] {
        let lib = ContentLibrary.shared
        var list: [SavedEntry] = []

        for (key, date) in store.state.bookmarks {
            if key.hasPrefix("v:"), let v = lib.vocabItem(key) {
                list.append(SavedEntry(
                    id: key, kind: .vocab, date: date,
                    title: v.word, reading: v.reading, meaning: v.meaning,
                    jlpt: v.jlpt, sceneWeek: v.week, speakText: v.word, mined: nil
                ))
            } else if key.hasPrefix("g:"), let g = lib.grammar.first(where: { $0.key == key }) {
                list.append(SavedEntry(
                    id: key, kind: .grammar, date: date,
                    title: g.pattern, reading: g.connection, meaning: g.meaning,
                    jlpt: g.jlpt, sceneWeek: g.week, speakText: g.examples.first?.ja, mined: nil
                ))
            } else if key.hasPrefix("k:"), let k = lib.kanjiItem(key) {
                let rd = [k.on, k.kun].filter { !$0.isEmpty }.joined(separator: " / ")
                list.append(SavedEntry(
                    id: key, kind: .kanji, date: date,
                    title: k.char, reading: rd, meaning: k.meaning,
                    jlpt: k.jlpt, sceneWeek: k.week, speakText: k.words.first?.word, mined: nil
                ))
            }
        }

        for m in store.state.mined {
            list.append(SavedEntry(
                id: m.key, kind: .sentence, date: m.date,
                title: m.ja, reading: m.source.isEmpty ? "摘句" : "出处：\(m.source)", meaning: m.zh,
                jlpt: nil, sceneWeek: nil, speakText: m.ja, mined: m
            ))
        }

        return list.sorted { $0.date > $1.date }
    }

    private var filteredEntries: [SavedEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return allEntries.filter { e in
            if tab != 0 && e.kind.rawValue != tab { return false }
            if q.isEmpty { return true }
            return e.title.lowercased().contains(q)
                || e.reading.lowercased().contains(q)
                || e.meaning.lowercased().contains(q)
        }
    }

    var body: some View {
        let all = allEntries
        let shown = filteredEntries
        let vCount = all.filter { $0.kind == .vocab }.count
        let gCount = all.filter { $0.kind == .grammar }.count
        let kCount = all.filter { $0.kind == .kanji }.count
        let sCount = all.filter { $0.kind == .sentence }.count

        VStack(alignment: .leading, spacing: 14) {
            AdaptiveRow {
                PageTitle(.notebook, "收藏本")
                Spacer()
                HStack(spacing: 8) {
                    HUDChip {
                        Text("⭐")
                        Text("共 \(all.count) 项")
                            .foregroundStyle(Theme.accent)
                    }
                    Button {
                        startReview(shown)
                    } label: {
                        Label("专项复习", systemImage: "play.fill")
                    }
                    .buttonStyle(.game)
                    .tint(Theme.accent)
                    .disabled(shown.isEmpty)
                }
            }

            // 分类筛选条
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    categoryChip(0, title: "全部 \(all.count)")
                    categoryChip(1, title: "词汇 \(vCount)")
                    categoryChip(2, title: "语法 \(gCount)")
                    categoryChip(3, title: "汉字 \(kCount)")
                    categoryChip(4, title: "句子 \(sCount)")
                }
                .padding(.vertical, 2)
            }

            // 搜索栏
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜索日语、读音、释义或出处…", text: $query)
                    .textFieldStyle(.plain)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GameColors.rim, lineWidth: 1.2))

            // 列表区
            if all.isEmpty {
                emptyGuideCard
                Spacer(minLength: 0)
            } else if shown.isEmpty {
                CardBox {
                    Text("没有找到匹配的收藏项。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 18)
                }
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { entry in
                            entryCard(entry)
                        }
                    }
                    .padding(.bottom, 12)
                }
            }
        }
        .pagePadding()
    }

    private func categoryChip(_ value: Int, title: String) -> some View {
        let on = tab == value
        return Button {
            SFX.play(.tap)
            withAnimation(.easeOut(duration: 0.16)) { tab = value }
        } label: {
            Text(title)
                .font(.caption.weight(.heavy))
                .foregroundStyle(on ? Color.white : GameColors.ink.opacity(0.82))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(on ? Theme.accent : GameColors.tile))
                .overlay(Capsule().strokeBorder(on ? Theme.accent : GameColors.rim, lineWidth: 1.2))
        }
        .buttonStyle(.gamePlain)
    }

    private func entryCard(_ e: SavedEntry) -> some View {
        let npc = e.sceneWeek.map { Cast.host(scene: $0) }
        return CardBox(padding: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Pill(text: e.kind.label, color: e.kind.color)
                        if let lv = e.jlpt {
                            LevelPill(level: lv)
                        }
                        if let w = e.sceneWeek {
                            Text(ContentLibrary.shared.sceneLabel(w))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Text(e.date.formatted(date: .numeric, time: .omitted))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(e.title)
                            .font(.custom(Theme.jpFont, size: e.kind == .sentence ? 16 : (e.kind == .kanji ? 28 : 20)).weight(.bold))
                            .foregroundStyle(GameColors.ink)
                            .textSelection(.enabled)
                        if e.kind != .sentence && !e.reading.isEmpty {
                            Text(e.reading)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    if !e.meaning.isEmpty {
                        Text(e.meaning)
                            .font(.callout)
                            .foregroundStyle(GameColors.ink.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if e.kind == .sentence && !e.reading.isEmpty {
                        Text(e.reading)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .trailing, spacing: 8) {
                    HStack(spacing: 8) {
                        if let text = e.speakText, !text.isEmpty {
                            if let npc {
                                SpeakButton(text: text, speaker: npc.voiceSpeaker, voice: npc.id)
                            } else {
                                SpeakButton(text: text)
                            }
                        }
                        if let m = e.mined {
                            Button {
                                SFX.play(.tap)
                                Tadoku.unmine(m)
                            } label: {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Theme.gold)
                            }
                            .buttonStyle(.gameLink)
                            .help("取消收藏")
                        } else {
                            BookmarkButton(itemKey: e.id)
                        }
                    }

                    Button {
                        practiceOne(e)
                    } label: {
                        Label("练一下", systemImage: "bolt.fill")
                            .font(.caption.weight(.heavy))
                    }
                    .buttonStyle(.gameSecondary)
                    .controlSize(.small)
                }
            }
        }
    }

    private var emptyGuideCard: some View {
        CardBox(padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text("⭐ 还没有收藏任何内容")
                    .font(.headline.weight(.heavy))
                Text("在学习过程中，随时点一下右上角的 ☆ 就能把生词、语法、汉字或好句收进这里，集中复习：")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 6) {
                    Text("· 词汇本 / 学习卡 / 答题页：点击 ☆ 收藏词汇、语法、汉字")
                    Text("· 多读阅读器 / 首页回览板：点击 ☆ 收藏喜欢的例句")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func startReview(_ entries: [SavedEntry]) {
        let keys = Array(entries.map(\.id).shuffled().prefix(20))
        guard !keys.isEmpty else { return }
        router.start(.practice("bookmarks"), "收藏本复习") {
            keys.compactMap { Planner.question(for: $0) }.map { .question($0) }
        }
    }

    private func practiceOne(_ entry: SavedEntry) {
        let key = entry.id
        let title = String(entry.title.prefix(12))
        router.start(.practice("bookmarks"), "复习「\(title)」") {
            guard let q = Planner.question(for: key) else { return [] }
            return [.question(q)]
        }
    }
}
