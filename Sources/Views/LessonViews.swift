import SwiftUI

// MARK: - 首页：今日委托时间轴（精致委托板卡片）

struct LessonPathView: View {
    let done: [LessonRecord]
    let upcoming: [Lesson]
    let ready: Bool
    let start: (Lesson) -> Void

    @ObservedObject private var store = UserStore.shared
    @State private var hoverCurrent = false

    private struct TimelineEntry: Identifiable {
        enum State {
            case done(LessonRecord)
            case current(Lesson)
            case locked(Lesson)
        }
        let id: String
        let stepNumber: Int
        let state: State
    }

    private var entries: [TimelineEntry] {
        let shownDone = Array(done.suffix(2))
        let hiddenDone = done.count - shownDone.count
        let shownUp = Array(upcoming.prefix(5))
        var list: [TimelineEntry] = []
        for (i, r) in shownDone.enumerated() {
            list.append(TimelineEntry(id: "done-\(hiddenDone + i)", stepNumber: hiddenDone + i + 1, state: .done(r)))
        }
        for (i, l) in shownUp.enumerated() {
            let num = done.count + i + 1
            list.append(TimelineEntry(id: l.id.uuidString, stepNumber: num, state: i == 0 ? .current(l) : .locked(l)))
        }
        return list
    }

    var body: some View {
        let hiddenDone = max(0, done.count - 2)
        let hiddenUp = max(0, upcoming.count - 5)
        let items = entries

        VStack(alignment: .leading, spacing: 0) {
            if hiddenDone > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.caption2)
                        .foregroundStyle(Theme.matcha)
                    Text(L10n.tr("lesson.6984d045", "✓ 已通关 {0} 关", done.count))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(GameColors.tile.opacity(0.75)))
                .padding(.leading, 34)
                .padding(.bottom, 8)
            }

            if !ready {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(L10n.tr("root.8c82abef", "正在准备「{0}」…", "今日の委託"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 18)
            }

            ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                let isFirst = idx == 0 && hiddenDone == 0
                let isLast = idx == items.count - 1 && hiddenUp == 0
                timelineRow(item: item, isFirst: isFirst, isLast: isLast)
            }

            if hiddenUp > 0 {
                HStack(spacing: 10) {
                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(GameColors.rim.opacity(0.7))
                            .frame(width: 2, height: 10)
                        Circle()
                            .fill(GameColors.rim)
                            .frame(width: 6, height: 6)
                        Rectangle()
                            .fill(GameColors.rim.opacity(0.4))
                            .frame(width: 2, height: 10)
                    }
                    .frame(width: 26)
                    Text(L10n.tr("lesson.ca2eeaf7", "… 还有 {0} 关", hiddenUp))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.vertical, 2)
            }

            // 终局宝箱与试炼之塔
            footerSection
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 时间轴单行

    @ViewBuilder
    private func timelineRow(item: TimelineEntry, isFirst: Bool, isLast: Bool) -> some View {
        let isDone: Bool = {
            if case .done = item.state { return true }
            return false
        }()
        let isCurrent: Bool = {
            if case .current = item.state { return true }
            return false
        }()
        let lineColorTop: Color = isDone || isCurrent ? Theme.accent.opacity(0.65) : GameColors.rim.opacity(0.65)
        let lineColorBottom: Color = isDone ? Theme.accent.opacity(0.65) : GameColors.rim.opacity(0.55)

        HStack(alignment: .center, spacing: 10) {
            // 左侧连线 + 节点徽章
            VStack(spacing: 0) {
                Rectangle()
                    .fill(isFirst ? Color.clear : lineColorTop)
                    .frame(width: 2)
                    .frame(maxHeight: .infinity)
                nodeMarker(item: item)
                Rectangle()
                    .fill(isLast ? Color.clear : lineColorBottom)
                    .frame(width: 2)
                    .frame(maxHeight: .infinity)
            }
            .frame(width: 26)

            // 右侧委托卡片
            Group {
                switch item.state {
                case .done(let r):
                    doneCard(r)
                case .current(let l):
                    currentCard(l, step: item.stepNumber)
                case .locked(let l):
                    lockedCard(l)
                }
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private func nodeMarker(item: TimelineEntry) -> some View {
        switch item.state {
        case .done(let r):
            let k = LessonKind(rawValue: r.kind) ?? .review
            ZStack {
                Circle()
                    .fill(k.color)
                    .frame(width: 22, height: 22)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .black))
                    .foregroundStyle(.white)
            }
        case .current(let l):
            ZStack {
                Circle()
                    .fill(l.kind.color.opacity(0.22))
                    .frame(width: 28, height: 28)
                    .overlay(Circle().strokeBorder(l.kind.color.opacity(0.45), lineWidth: 1.4))
                    .scaleEffect(hoverCurrent ? 1.08 : 1.0)
                Circle()
                    .fill(l.kind.color)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1.5))
                Image(systemName: "play.fill")
                    .font(.system(size: 8.5, weight: .black))
                    .foregroundStyle(.white)
                    .offset(x: 0.5)
            }
        case .locked:
            ZStack {
                Circle()
                    .fill(GameColors.tile)
                    .frame(width: 20, height: 20)
                    .overlay(Circle().strokeBorder(GameColors.rim, lineWidth: 1.5))
                Text("\(item.stepNumber)")
                    .font(.system(size: 10, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 委托卡片

    private func doneCard(_ r: LessonRecord) -> some View {
        let k = LessonKind(rawValue: r.kind) ?? .review
        return HStack(spacing: 10) {
            Text(k.emoji)
                .font(.system(size: 16))
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(k.color.opacity(0.16)))

            VStack(alignment: .leading, spacing: 2) {
                Text(r.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(GameColors.ink.opacity(0.75))
                    .lineLimit(1)
                StarRow(stars: r.stars, size: 10)
            }
            Spacer(minLength: 4)
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.matcha.opacity(0.85))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(GameColors.tile.opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(GameColors.rim.opacity(0.65), lineWidth: 1)
        )
    }

    private func currentCard(_ l: Lesson, step: Int) -> some View {
        let host = Cast.host(for: l)
        let accent = l.kind.color
        return Button { start(l) } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    ZStack(alignment: .bottomTrailing) {
                        Text(l.kind.emoji)
                            .font(.system(size: 22))
                            .frame(width: 42, height: 42)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(accent.opacity(0.20))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(accent.opacity(0.45), lineWidth: 1.2)
                            )
                        TownieAvatar(t: host, expr: .happy, size: 22, animated: false)
                            .background(Circle().fill(GameColors.panel).padding(-1))
                            .offset(x: 5, y: 5)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text("STAGE \(step)")
                                .font(.system(size: 9.5, weight: .black, design: .rounded))
                                .tracking(0.6)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(accent))
                            Text(host.name)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(accent)
                                .lineLimit(1)
                        }
                        Text(l.title)
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(GameColors.ink)
                            .lineLimit(1)
                        if !l.subtitle.isEmpty {
                            Text(l.subtitle)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)
                }

                HStack(spacing: 6) {
                    Label(L10n.tr("lesson.70112e86", "约 {0} 分钟", l.minutes), systemImage: "clock")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    HStack(spacing: 4) {
                        Text("START")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                        Image(systemName: "play.fill")
                            .font(.system(size: 9, weight: .black))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(accent))
                    .shadow(color: accent.opacity(0.35), radius: 4, y: 2)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.14), GameColors.tile.opacity(0.92)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(accent.opacity(hoverCurrent ? 0.95 : 0.65), lineWidth: 1.8)
            )
            .shadow(color: accent.opacity(hoverCurrent ? 0.25 : 0.12), radius: hoverCurrent ? 8 : 4, y: 2)
            .scaleEffect(hoverCurrent ? 1.015 : 1.0)
        }
        .buttonStyle(.gamePlain)
        .onHover { h in withAnimation(.easeOut(duration: 0.14)) { hoverCurrent = h } }
        .help(L10n.tr("lesson.bc1e8d62", "开始这一关"))
    }

    private func lockedCard(_ l: Lesson) -> some View {
        HStack(spacing: 10) {
            Text(l.kind.emoji)
                .font(.system(size: 16))
                .grayscale(0.8)
                .opacity(0.65)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(GameColors.track.opacity(0.55)))

            VStack(alignment: .leading, spacing: 2) {
                Text(l.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(GameColors.ink.opacity(0.62))
                    .lineLimit(1)
                if !l.subtitle.isEmpty {
                    Text(l.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            Text(L10n.tr("lesson.70112e86", "约 {0} 分钟", l.minutes))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(GameColors.tile.opacity(0.48))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(GameColors.rim.opacity(0.5), lineWidth: 1)
        )
    }

    // MARK: - 终局奖励与试炼之塔

    private var footerSection: some View {
        let allDone = upcoming.isEmpty && ready
        let floors = done.filter { $0.kind == LessonKind.tower.rawValue }.count
        let bestFloor = max(store.state.bestTowerFloor, floors)

        return VStack(spacing: 8) {
            // 全部通关宝箱卡
            HStack(spacing: 10) {
                TreasureChest(open: allDone, size: 38).id(allDone)
                VStack(alignment: .leading, spacing: 2) {
                    Text(allDone ? L10n.tr("lesson.9c9c1aca", "今日全部通关！") : L10n.tr("lesson.bf34f0ac", "全部通关：+50 XP"))
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(allDone ? Theme.gold : GameColors.ink.opacity(0.78))
                        .lineLimit(1)
                    Text(allDone ? "✨ +50 XP" : L10n.tr("lesson.292ca084", "今日关卡全部通关后开放"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if allDone {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.gold)
                } else {
                    Text("+50 XP")
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                        .foregroundStyle(Theme.gold)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.gold.opacity(0.14)))
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(allDone ? Theme.gold.opacity(0.12) : GameColors.tile.opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(allDone ? Theme.gold.opacity(0.55) : GameColors.rim.opacity(0.6), lineWidth: 1.2)
            )

            // 试炼之塔卡
            Button {
                if let l = Planner.towerLesson() { start(l) }
            } label: {
                HStack(spacing: 10) {
                    Text("🗼")
                        .font(.system(size: 20))
                        .grayscale(allDone ? 0 : 1)
                        .opacity(allDone ? 1 : 0.55)
                        .frame(width: 36, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(allDone ? LessonKind.tower.color.opacity(0.18) : GameColors.track.opacity(0.55))
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(allDone ? "試練の塔 \(floors + 1)F" : "🔒 試練の塔")
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundStyle(allDone ? LessonKind.tower.color : .secondary)
                                .lineLimit(1)
                            if bestFloor > 0 {
                                HStack(spacing: 2) {
                                    Text("👑").font(.system(size: 9.5))
                                    Text(L10n.tr("lesson.towerBest", "最高 {0}F", bestFloor))
                                        .font(.system(size: 10, weight: .black, design: .rounded).monospacedDigit())
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule().fill(
                                        LinearGradient(
                                            colors: [LessonKind.tower.color, Color(platform: Color.hex(0x9775FA))],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                )
                                .fixedSize()
                            }
                        }
                        Text(allDone
                             ? (floors == 0 ? L10n.tr("lesson.5818d195", "用已学内容继续闯，越往上题越多") : L10n.tr("lesson.59937575", "今天已爬到 {0}F，继续向上！", floors))
                             : L10n.tr("lesson.292ca084", "今日关卡全部通关后开放"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if allDone {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(LessonKind.tower.color)
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(allDone ? LessonKind.tower.color.opacity(0.10) : GameColors.tile.opacity(0.45))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(allDone ? LessonKind.tower.color.opacity(0.48) : GameColors.rim.opacity(0.5), lineWidth: 1.2)
                )
            }
            .buttonStyle(.gamePlain)
            .disabled(!allDone)
            .help(allDone ? L10n.tr("lesson.229c06c4", "开始挑战试炼之塔") : L10n.tr("lesson.8148cdd7", "先完成今天的全部关卡"))
        }
    }
}

struct StarRow: View {
    let stars: Int
    var size: CGFloat = 14
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < stars ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundStyle(i < stars ? Theme.gold : Color.secondary.opacity(0.4))
            }
        }
    }
}


// MARK: - 关内：波次横幅

struct WaveBannerInfo: Equatable {
    var id = UUID()
    var title: String
    var sub: String = ""
    var next: String = ""
    var color: Color? = nil
}

/// 波次切换时从中间弹出的大横幅（不挡操作，自动消失）
struct WaveBanner: View {
    let info: WaveBannerInfo
    @Environment(\.sceneAccent) private var envAccent
    @State private var shown = false
    var body: some View {
        VStack(spacing: 8) {
            RibbonTitle(text: info.title, color: info.color ?? envAccent ?? Theme.accent)
                .scaleEffect(1.6)
                .padding(.vertical, 10)
            if !info.sub.isEmpty {
                Text(info.sub).font(.title3.weight(.heavy))
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(GamePanelBackground(radius: 14))
            }
            if !info.next.isEmpty {
                Text(info.next).font(.custom(Theme.jpFont, size: 20).weight(.heavy))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 0, y: 2)
                    .shadow(color: .black.opacity(0.4), radius: 6)
            }
        }
        .padding(30)
        .background(Capsule().fill(.black.opacity(0.28)).blur(radius: 30))
        .scaleEffect(shown ? 1 : 0.4)
        .opacity(shown ? 1 : 0)
        .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { shown = true } }
        .allowsHitTesting(false)
    }
}

// MARK: - 关内：守关妖怪

struct GuardianBar: View {
    let name: String, emoji: String
    let hp: Int, maxHP: Int
    let hearts: Int
    let fled: Bool
    @State private var shake = 0.0
    @State private var flash = false

    var body: some View {
        HStack(spacing: 12) {
            Text(emoji).font(.system(size: 40))
                .scaleEffect(hp == 0 ? 0.6 : 1)
                .opacity(hp == 0 || fled ? 0.35 : 1)
                .rotationEffect(.degrees(hp == 0 ? 90 : 0))
                .offset(x: fled ? 40 : shake)
                .colorMultiply(flash ? .red : .white)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(L10n.tr("lesson.c3518106", "难点检验")).font(.caption2.weight(.heavy))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(Color.red.opacity(0.85))).foregroundStyle(.white)
                    Text(name).font(.custom(Theme.jpFont, size: 15).weight(.heavy))
                    Spacer()
                    Text(fled ? L10n.tr("lesson.037204df", "下次再战…") : hp == 0 ? L10n.tr("lesson.86cf7095", "攻克！") : L10n.tr("lesson.ce50e1d6", "剩余 {0}/{1}", hp, maxHP))
                        .font(.caption.weight(.heavy).monospacedDigit())
                        .foregroundStyle(hp == 0 ? Theme.matcha : .secondary)
                }
                GameBar(value: Double(hp) / Double(max(1, maxHP)), height: 10).tint(.red)
                    .animation(.spring(response: 0.4), value: hp)
            }
            HStack(spacing: 2) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: i < hearts ? "heart.fill" : "heart")
                        .foregroundStyle(i < hearts ? Color.red : Color.secondary.opacity(0.5))
                        .scaleEffect(i < hearts ? 1 : 0.85)
                }
            }
            .font(.title3)
            .help(L10n.tr("lesson.adb01d24", "答错会扣除红心，红心用完本次难点检验结束"))
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(GamePanelBackground(radius: 16, fill: Color.red.opacity(0.08)))
        .onChange(of: hp) { _, _ in
            withAnimation(.linear(duration: 0.05).repeatCount(5, autoreverses: true)) { shake = 8 }
            flash = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { shake = 0; flash = false }
        }
        .animation(.spring(response: 0.5), value: fled)
        .animation(.spring(response: 0.5), value: hearts)
    }
}

// MARK: - 关末：闪电挑战（限时抢答，答错扣时间）

struct LightningRound: View {
    let pool: [VocabItem]
    let done: (_ correct: Int, _ total: Int, _ best: Int) -> Void

    struct Item { let prompt: String; let ask: String; let choices: [String]; let answer: String; let note: String }

    @State private var started = false
    @State private var over = false
    @State private var left = Double(Planner.lightningSeconds)
    @State private var items: [Item] = []
    @State private var i = 0
    @State private var picked: String?
    @State private var correct = 0
    @State private var total = 0
    @State private var streak = 0
    @State private var best = 0
    @State private var penalty: Int?
    @State private var timerTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 18) {
            if !started { intro }
            else if over { summary }
            else if items.indices.contains(i) { play(items[i]) }
        }
        .frame(maxWidth: .infinity)
        .onAppear { items = pool.map(Self.make) }
        .onChange(of: started) { _, active in
            timerTask?.cancel()
            guard active else { timerTask = nil; return }
            timerTask = Task { @MainActor in
                while !Task.isCancelled && started && !over {
                    try? await Task.sleep(nanoseconds: 100_000_000)
                    guard !Task.isCancelled, started, !over else { break }
                    left -= 0.1
                    if left <= 0 {
                        left = 0
                        over = true
                        SFX.play(.victory)
                        break
                    }
                }
                timerTask = nil
            }
        }
        .onDisappear {
            timerTask?.cancel()
            timerTask = nil
        }
    }

    static func make(_ v: VocabItem) -> Item {
        if JapaneseText.containsKanji(v.word) && Bool.random() {
            let q = QuestionFactory.readingChoice(v)
            return Item(prompt: v.word, ask: L10n.tr("lesson.93703fe8", "读音是？"), choices: q.choices, answer: v.reading, note: v.meaning)
        }
        var ms = [v.meaning]
        for o in QuestionFactory.distractVocab(v, n: 6) where ms.count < 4 && !ms.contains(o.meaning) { ms.append(o.meaning) }
        return Item(prompt: v.word, ask: L10n.tr("lesson.95a39668", "意思是？"), choices: ms.shuffled(), answer: v.meaning, note: v.reading)
    }

    var intro: some View {
        VStack(spacing: 16) {
            Text("⚡️").font(.system(size: 70))
            Text(L10n.tr("lesson.a1e10e62", "闪电挑战")).font(.custom(Theme.jpFont, size: 34).weight(.heavy))
            Text(L10n.tr("lesson.0e6471b4", "{0} 秒内用已学的单词抢答：答对 +4 XP，连对 5 题加 2 秒，答错扣 3 秒", Planner.lightningSeconds))
                .font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
            HStack(spacing: 12) {
                Button { done(0, 0, 0) } label: { Text(L10n.tr("lesson.31a98593", "跳过")).frame(width: 90) }.controlSize(.large)
                Button { SFX.play(.start); withAnimation { started = true } } label: { Text(L10n.tr("lesson.b9a24b2e", "开始 ⏎")).frame(width: 140) }
                    .buttonStyle(.game).tint(.orange).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.vertical, 30)
    }

    func play(_ it: Item) -> some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                Text("⚡️").font(.title2)
                GameBar(value: left / Double(Planner.lightningSeconds), height: 14)
                    .tint(left < 10 ? .red : .orange)
                    .animation(.linear(duration: 0.1), value: left)
                Text(String(format: "%.0f", ceil(left))).font(.title2.weight(.heavy).monospacedDigit())
                    .foregroundStyle(left < 10 ? .red : .primary)
                    .frame(width: 40)
                    .overlay(alignment: .top) {
                        if let p = penalty {
                            Text(p > 0 ? "+\(p)s" : "\(p)s").font(.headline.weight(.heavy))
                                .foregroundStyle(p > 0 ? Theme.matcha : .red).offset(y: -22)
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
            }
            HStack {
                Text("✓ \(correct)").foregroundStyle(Theme.matcha)
                if streak >= 3 { Text(L10n.tr("lesson.66fc78f2", "{0} 連続", streak)).foregroundStyle(.orange) }
                Spacer()
                Text(it.ask).foregroundStyle(.secondary)
            }
            .font(.headline.monospacedDigit())
            JPText(text: it.prompt, size: 54, furigana: false)
                .padding(.vertical, 6)
                .id(i)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(Array(it.choices.enumerated()), id: \.offset) { n, c in
                    Button { pick(c, it) } label: {
                        HStack {
                            Text("\(n + 1)").font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                            Text(c).font(.custom(Theme.jpFont, size: 17).weight(.bold)).lineLimit(2).minimumScaleFactor(0.7)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(TileButtonStyle(fill: tileColor(c, it)))
                    .keyboardShortcut(KeyEquivalent(Character("\(n + 1)")), modifiers: [])
                    .disabled(picked != nil)
                }
            }
        }
    }

    func tileColor(_ c: String, _ it: Item) -> Color {
        guard let p = picked else { return GameColors.tile }
        if c == it.answer { return Theme.matcha.opacity(0.35) }
        if c == p { return Color.red.opacity(0.3) }
        return GameColors.tile
    }

    func pick(_ c: String, _ it: Item) {
        guard picked == nil, !over else { return }
        picked = c
        total += 1
        var bonus = 0
        if c == it.answer {
            correct += 1; streak += 1; best = max(best, streak)
            SFX.play(streak % 5 == 0 ? .combo : .correct)
            if streak % 5 == 0 { bonus = 2 }
        } else {
            streak = 0; bonus = -3
            SFX.play(.wrong)
        }
        if bonus != 0 {
            left = max(0, left + Double(bonus))
            withAnimation(.spring(response: 0.3)) { penalty = bonus }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { withAnimation { penalty = nil } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (c == it.answer ? 0.3 : 0.8)) {
            guard !over else { return }
            withAnimation(.easeOut(duration: 0.15)) {
                picked = nil
                i += 1
                if i >= items.count { items = pool.shuffled().map(Self.make); i = 0 }
            }
        }
    }

    var summary: some View {
        VStack(spacing: 14) {
            Text("⏱ TIME UP!").font(.custom(Theme.jpFont, size: 34).weight(.heavy))
            HStack(spacing: 14) {
                stat(L10n.tr("lesson.1e63aea4", "答对"), "\(correct)/\(total)")
                stat(L10n.tr("lesson.92ec5cb4", "最高连对"), "\(best)")
                stat(L10n.tr("lesson.8a19ae00", "奖励"), "+\(correct * 4 + (best >= 10 ? 20 : 0)) XP")
            }
            if best >= 10 { Text(L10n.tr("lesson.e918bf91", "🔥 连对 10 题以上，额外 +20 XP")).foregroundStyle(.orange).font(.headline) }
            Button { done(correct, total, best) } label: { Text(L10n.tr("lesson.feef4d61", "收下奖励 ⏎")).frame(width: 160) }
                .buttonStyle(.game).tint(Theme.gold).controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
        .padding(.vertical, 24)
    }

    func stat(_ t: String, _ v: String) -> some View {
        VStack(spacing: 4) {
            Text(v).font(.title2.weight(.heavy).monospacedDigit())
            Text(t).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(12)
        .background(GamePanelBackground(radius: 14, fill: GameColors.tile))
    }
}
