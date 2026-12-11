import SwiftUI

// MARK: - 首页：今日闯关路线（多邻国式蜿蜒路径）

struct LessonPathView: View {
    let done: [LessonRecord]
    let upcoming: [Lesson]
    let ready: Bool
    let start: (Lesson) -> Void

    /// 节点左右摆动的偏移，形成蜿蜒小路
    static let wiggle: [CGFloat] = [0, 46, 70, 46, 0, -46, -70, -46]
    @State private var pulse = false
    @Environment(\.isCompact) private var compact
    /// 手机上收窄摆动、不再把圆点挪到中线，避免超出屏幕
    private func wig(_ i: Int) -> CGFloat { Self.wiggle[i % Self.wiggle.count] * (compact ? 0.3 : 1) }
    private var shift: CGFloat { compact ? 0 : 81 }

    var body: some View {
        let shownDone = Array(done.suffix(2))
        let hiddenDone = done.count - shownDone.count
        let shownUp = Array(upcoming.prefix(5))
        let hiddenUp = upcoming.count - shownUp.count
        VStack(spacing: 6) {
            if hiddenDone > 0 {
                Text(L10n.tr("lesson.6984d045", "✓ 已通关 {0} 关", done.count)).font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Array(shownDone.enumerated()), id: \.offset) { i, r in
                doneNode(r).offset(x: wig((hiddenDone + i)))
            }
            if !ready {
                ProgressView().controlSize(.small).padding()
            }
            ForEach(Array(shownUp.enumerated()), id: \.element.id) { i, l in
                let pos = done.count + i
                if i == 0 { currentNode(l).offset(x: wig(pos)) }
                else { lockedNode(l).offset(x: wig(pos)) }
            }
            if hiddenUp > 0 {
                Text(L10n.tr("lesson.ca2eeaf7", "… 还有 {0} 关", hiddenUp)).font(.caption).foregroundStyle(.secondary)
            }
            trophy.offset(x: wig((done.count + upcoming.count)))
        }
        .frame(maxWidth: .infinity)
        .onAppear { pulse = true }
    }

    func doneNode(_ r: LessonRecord) -> some View {
        let k = LessonKind(rawValue: r.kind) ?? .review
        return HStack(spacing: 12) {
            ZStack {
                Circle().fill(k.color).frame(width: 52, height: 52)
                Image(systemName: "checkmark").font(.title2.bold()).foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(r.title).font(.callout).foregroundStyle(.secondary)
                StarRow(stars: r.stars, size: 12)
            }
            .frame(width: 150, alignment: .leading)
        }
        .offset(x: shift)   // 让圆点本身落在中线上
    }

    func currentNode(_ l: Lesson) -> some View {
        Button { start(l) } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().stroke(l.kind.color.opacity(0.35), lineWidth: 6).frame(width: 84, height: 84)
                        .scaleEffect(pulse ? 1.10 : 0.98)
                        .animation(.easeInOut(duration: 0.7).repeatCount(3, autoreverses: true), value: pulse)
                    Circle().fill(l.kind.color).frame(width: 70, height: 70)
                        .shadow(color: l.kind.color.opacity(0.5), radius: 6, y: 3)
                    Text(l.kind.emoji).font(.system(size: 32))
                    TownieAvatar(t: Cast.host(for: l.kind), expr: .happy, size: 38, animated: false)
                        .background(Circle().fill(GameColors.panel).padding(2))
                        .offset(x: 34, y: 30)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.tr("lesson.79371d3a", "START ▶ · {0}带你学", Cast.host(for: l.kind).name)).font(.caption2.bold()).foregroundStyle(l.kind.color)
                    Text(l.title).font(.headline)
                    Text(l.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Text(L10n.tr("lesson.70112e86", "约 {0} 分钟", l.minutes)).font(.caption2).foregroundStyle(.secondary)
                }
                .frame(width: 150, alignment: .leading)
            }
        }
        .buttonStyle(.gamePlain)
        .offset(x: shift)
        .help(L10n.tr("lesson.bc1e8d62", "开始这一关"))
    }

    func lockedNode(_ l: Lesson) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.secondary.opacity(0.15)).frame(width: 52, height: 52)
                Text(l.kind.emoji).font(.system(size: 22)).grayscale(1).opacity(0.6)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(l.title).font(.callout).foregroundStyle(.secondary)
                Text(l.subtitle).font(.caption2).foregroundStyle(.tertiary).lineLimit(1)
            }
            .frame(width: 150, alignment: .leading)
        }
        .offset(x: shift)
    }

    var trophy: some View {
        let allDone = upcoming.isEmpty && ready
        return VStack(spacing: 14) {
            HStack(spacing: 12) {
                TreasureChest(open: allDone, size: 64).id(allDone)
                Text(allDone ? L10n.tr("lesson.9c9c1aca", "今日全部通关！") : L10n.tr("lesson.bf34f0ac", "全部通关：+50 XP"))
                    .font(.callout).foregroundStyle(allDone ? .primary : .secondary)
                    .frame(width: 150, alignment: .leading)
            }
            .offset(x: shift)
            tower(open: allDone)
        }
    }

    /// 试炼之塔：通关后开放，一层层往上爬
    func tower(open: Bool) -> some View {
        let floors = done.filter { $0.kind == LessonKind.tower.rawValue }.count
        return Button {
            if let l = Planner.towerLesson() { start(l) }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(open ? LessonKind.tower.color : Color.secondary.opacity(0.15)).frame(width: 60, height: 60)
                    Text("🗼").font(.system(size: 30)).grayscale(open ? 0 : 1).opacity(open ? 1 : 0.6)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(open ? "試練の塔 \(floors + 1)F ▶" : "🔒 試練の塔").font(.headline)
                        .foregroundStyle(open ? LessonKind.tower.color : .secondary)
                    Text(open ? (floors == 0 ? L10n.tr("lesson.5818d195", "用已学内容继续闯，越往上题越多") : L10n.tr("lesson.59937575", "今天已爬到 {0}F，继续向上！", floors))
                              : L10n.tr("lesson.292ca084", "今日关卡全部通关后开放"))
                        .font(.caption).foregroundStyle(.secondary)
                }
                .frame(width: 150, alignment: .leading)
            }
        }
        .buttonStyle(.gamePlain)
        .disabled(!open)
        .offset(x: shift)
        .help(open ? L10n.tr("lesson.229c06c4", "开始挑战试炼之塔") : L10n.tr("lesson.8148cdd7", "先完成今天的全部关卡"))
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
