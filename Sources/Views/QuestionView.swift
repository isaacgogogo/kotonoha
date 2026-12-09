import SwiftUI

/// 单道题目：作答 → 判分 → 反馈
struct QuestionView: View {
    let q: Question
    var examMode = false   // 模考：不显示对错与解析，作答即进入下一题
    var onFinish: (Verdict, String) -> Void
    /// 答错或看答案时回调（用于错题记录）；默认写入错题本
    var logsMistakes = true

    @EnvironmentObject var speech: SpeechService
    @EnvironmentObject var ai: ClaudeService
    @State private var input = ""
    @State private var picked: [Int] = []        // 排序题：已选块下标
    @State private var verdict: Verdict?
    @State private var grading = false
    @State private var aiExplain = ""
    @State private var asking = false
    @State private var showHint = false
    @State private var played = 0
    @State private var revealed = false
    @State private var shake: CGFloat = 0
    @State private var praise = ""
    @State private var hostLine: Line?
    @State private var skippedSpeak = false
    @Environment(\.host) private var envHost
    /// 本题的主持角色：会话指定的优先，否则按题型
    var host: Townie { envHost ?? Cast.host(for: q.skill) }
    var hostExpr: Expr {
        guard let v = verdict else { return hostLine == nil ? .neutral : .happy }
        if revealed { return .surprised }
        return v.ok ? (v.score.map { $0 >= 95 } ?? true ? .excited : .happy) : .sad
    }
    @State private var bankTiles: (answer: [String], all: [String])?
    @AppStorage("useWordBank") private var useWordBank = true
    @FocusState private var focused: Bool
    @Environment(\.isCompact) private var compact

    // 连连看
    @State private var shuffledRight: [String] = []
    @State private var selLeft: String?
    @State private var matched: Set<String> = []
    @State private var matchMistakes = 0
    @State private var wrongFlash: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if compact {
                // 手机：NPC 和开场白单独占一行，题型标签和按钮放在下一行
                if !examMode { hostRow }
                HStack(alignment: .center, spacing: 8) { titleTags; Spacer(minLength: 4); headerButtons }
            } else {
                HStack(alignment: .center, spacing: 10) {
                    // 主持角色出题：头像 + 开场白气泡（答完后反应移到下方反馈栏）
                    if !examMode { hostRow.fixedSize(horizontal: false, vertical: true) }
                    titleTags
                    Spacer()
                    headerButtons
                }
            }
            promptArea
            answerArea
                .modifier(Shake(animatableData: shake))
            if let v = verdict { feedback(v) }
            Spacer(minLength: 0)
        }
        .onAppear {
            shuffledRight = q.pairs.map(\.right).shuffled()
            if bankTiles == nil { bankTiles = WordBank.tiles(for: q) }
            // 不是每题都说话，免得啰嗦：大约一半的题目有开场白
            if hostLine == nil, !host.intro.isEmpty, q.id.hashValue & 1 == 0 {
                hostLine = host.intro.randomElement()
                // 听力 / 听写题要放题目录音，开场白就不出声了
                if !examMode, q.kind != .listen, q.kind != .dictation, q.kind != .speak, let l = hostLine { TownieVoice.shared.say(host, l) }
            }
            if q.kind == .listen || q.kind == .dictation { playAudio() }
            if q.kind == .speak && !examMode { speech.speak(q.prompt, seed: q.prompt) }   // 先听一遍标准发音
            focusInput()
        }
        .onDisappear { speech.stop(owner: q.id) }
    }

    /// 进入新题时让输入框拿到焦点。切题有过场动画，窗口还没把新输入框挂上时设焦点会落空，所以分几次补一下。
    func focusInput() {
        focused = true
        for delay in [0.1, 0.35, 0.7] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if verdict == nil && !focused { focused = true }
            }
        }
    }

    // MARK: 题干

    /// 题干是中文（释义、中文例句、操作说明）：不标假名、不给朗读按钮
    /// 题干能不能朗读：挖了空的汉字（□）、语法条目名（～）、单个字都不读
    static func speakable(_ t: String) -> Bool {
        (JapaneseText.containsKanji(t) || JapaneseText.isKana(t)) && !t.contains("□") && !t.hasPrefix("～") && !t.hasPrefix("〜") && t.count > 1
    }

    var promptIsChinese: Bool {
        if [.match, .translateZhJa].contains(q.kind) { return true }
        if q.kind == .reorder && q.title != "假名拼词" { return true }
        if ["说日语", "选出对应的日语", "选出日语句子", "例句重组", "部件拼字"].contains(q.title) { return true }
        return JapaneseText.looksChinese(q.prompt)
    }

    @ViewBuilder var promptArea: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch q.kind {
            case .listen, .dictation:
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        Button { playAudio() } label: {
                            Label(speech.isPlaying ? "播放中…" : (played == 0 ? "播放" : "再听一遍"), systemImage: "play.circle.fill")
                                .font(.title3)
                        }.buttonStyle(.game).tint(.purple).keyboardShortcut("p", modifiers: .command)
                        Button { playAudio(slow: true) } label: { Label("慢速", systemImage: "tortoise.fill") }
                        if speech.isPlaying { Button("停止") { speech.stop() } }
                    }
                    Text("已播放 \(played) 次").font(.caption).foregroundStyle(.secondary)
                }
                if q.kind == .listen { JPText(text: q.prompt, size: 20, furigana: !promptIsChinese).padding(.top, 6) }
                else { Text(q.prompt).font(.title3) }
            case .translateZhJa:
                Text(q.prompt).font(.title2).textSelection(.enabled)
            default:
                HStack(alignment: .firstTextBaseline) {
                    // 考读音的题、模考：不标注音假名、不提供朗读，避免泄露答案
                    let revealsAnswer = examMode || q.title.hasPrefix("問題1") || ["假名拼词","读音输入", "汉字词读音", "读音判断", "选出对应的日语", "汉字书写", "形近字找茬"].contains(q.title)
                    if promptIsChinese {
                        Text(q.prompt).font(.system(size: q.prompt.count <= 8 ? 34 : 22, weight: .medium)).textSelection(.enabled)
                    } else {
                        JPText(text: q.prompt, size: q.prompt.count <= 8 ? 40 : 24, furigana: !revealsAnswer)
                        if !revealsAnswer, Self.speakable(q.prompt) {
                            SpeakButton(text: q.prompt)
                        }
                    }
                }
            }
            if !q.subPrompt.isEmpty {
                Text(q.subPrompt).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
    }

    // MARK: 作答区

    @ViewBuilder var answerArea: some View {
        switch q.kind {
        case .speak:
            SpeakAnswerView(q: q, locked: verdict != nil, host: host) { v in
                input = v.feedback
                finishVerdict(v)
            } skip: {
                Speaking.snooze()
                skippedSpeak = true
                finishVerdict(Verdict(ok: true, feedback: "已跳过。1 小时内不会再出口语题（可在设置里关闭口语题）"))
            }
        case .choice, .listen:
            VStack(spacing: 10) {
                ForEach(Array(q.choices.enumerated()), id: \.offset) { i, c in
                    Button { submit(c) } label: {
                        HStack {
                            Text("\(i + 1)").font(.caption.bold()).frame(width: 22, height: 22)
                                .background(Circle().fill(Color.secondary.opacity(0.15)))
                            Text(c).font(.custom(Theme.jpFont, size: 18)).multilineTextAlignment(.leading)
                            Spacer()
                            if let v = verdict {
                                if q.answers.contains(c) { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                                else if input == c && !v.ok { Image(systemName: "xmark.circle.fill").foregroundStyle(.red) }
                            }
                        }
                        .padding(14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TileButtonStyle(fill: choiceBG(c), edge: choiceEdge(c), stroke: choiceEdge(c)))
                    .disabled(verdict != nil)
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: [])
                }
            }
        case .input, .dictation:
            if useWordBank && !examMode, let b = bankTiles {
                wordBankArea(b)
            } else {
                keyboardArea
            }
            if !examMode && bankTiles != nil && verdict == nil {
                Button(useWordBank ? "⌨️ 改用键盘输入" : "🧩 改用单词库") {
                    useWordBank.toggle(); picked = []; input = ""
                    if !useWordBank { focusInput() }
                }
                .buttonStyle(.gameLink).font(.callout).foregroundStyle(.secondary)
            }
        case .translateZhJa, .translateJaZh, .errorFix:
            VStack(alignment: .leading, spacing: 8) {
                TextField(q.placeholder, text: $input, axis: .vertical)
                    .lineLimit(2...5)
                    .textFieldStyle(GameTextFieldStyle()).font(.custom(Theme.jpFont, size: 18))
                    .focused($focused)
                    .onSubmit { if verdict == nil && !grading { submit(input) } }
                    .disabled(verdict != nil || grading)
                HStack {
                    Text(ai.available ? "AI 老师会批改并给出修改建议" : "离线评估（与参考答案对比）· 设置 API Key 可获得 AI 批改")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    if grading { ProgressView().controlSize(.small); Text("批改中…").font(.caption) }
                    if verdict == nil && !grading {
                        Button("提交") { submit(input) }.buttonStyle(.game).tint(Theme.accent)
                            .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
        case .reorder:
            reorderArea
        case .match:
            matchArea
        }
    }

    var keyboardArea: some View {
            HStack {
                TextField(q.placeholder, text: $input)
                    .textFieldStyle(GameTextFieldStyle()).font(.custom(Theme.jpFont, size: 20))
                    .focused($focused)
                    .onSubmit { if verdict == nil { submit(input) } }
                    .disabled(verdict != nil)
                if verdict == nil {
                    Button("提交") { submit(input) }.buttonStyle(.game).tint(Theme.accent)
                        .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
    }

    // MARK: 单词库

    func wordBankArea(_ b: (answer: [String], all: [String])) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // 答案行：像多邻国一样在横线上拼出答案
            VStack(spacing: 0) {
                FlowRow(items: picked.map { ($0, b.all[$0]) }, color: verdict == nil ? Theme.indigo : verdict!.ok ? .green : .red) { idx in
                    if verdict == nil, let i = picked.firstIndex(of: idx) {
                        withAnimation(.spring(response: 0.25)) { _ = picked.remove(at: i) }
                        SFX.play(.tap)
                    }
                }
                .frame(minHeight: 50, alignment: .bottomLeading)
                .padding(.bottom, 6)
                Rectangle().fill(Color.secondary.opacity(0.35)).frame(height: 2)
            }
            // 字块池：用过的留下灰色占位，位置不跳
            WrapLayout(spacing: 8) {
                ForEach(Array(b.all.enumerated()), id: \.offset) { i, t in
                    let used = picked.contains(i)
                    Button {
                        guard verdict == nil, !used else { return }
                        withAnimation(.spring(response: 0.25)) { picked.append(i) }
                        SFX.play(.tap)
                    } label: {
                        Text(t).font(.custom(Theme.jpFont, size: 20))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .opacity(used ? 0 : 1)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TileButtonStyle(fill: used ? Color.secondary.opacity(0.15) : GameColors.tile,
                                                 edge: used ? .clear : GameColors.edge,
                                                 stroke: used ? .clear : GameColors.rim, radius: 10, depth: used ? 0 : 3))
                    .disabled(used || verdict != nil)
                }
            }
            if verdict == nil {
                HStack {
                    Button("清空") { withAnimation { picked = [] } }.disabled(picked.isEmpty)
                    Button("退格") { if !picked.isEmpty { withAnimation { _ = picked.removeLast() } } }
                        .keyboardShortcut(.delete, modifiers: [])
                        .disabled(picked.isEmpty)
                    Spacer()
                    Button { submit(picked.map { b.all[$0] }.joined()) } label: { Text("检查 ⏎").frame(minWidth: 90) }
                        .buttonStyle(ChunkyButtonStyle(color: picked.isEmpty ? .gray : Theme.matcha))
                        .disabled(picked.isEmpty)
                        .keyboardShortcut(.defaultAction)
                }
                .controlSize(.large)
            }
        }
    }

    func choiceBG(_ c: String) -> Color {
        guard let v = verdict else { return GameColors.tile }
        if q.answers.contains(c) { return .green.opacity(0.22) }
        if input == c && !v.ok { return .red.opacity(0.2) }
        return GameColors.tile.opacity(0.5)
    }
    func choiceEdge(_ c: String) -> Color {
        guard let v = verdict else { return GameColors.edge }
        if q.answers.contains(c) { return .green.opacity(0.7) }
        if input == c && !v.ok { return .red.opacity(0.7) }
        return Color.primary.opacity(0.08)
    }

    // MARK: 排序

    var reorderOrder: [Int] { q.chunks.indices.map { $0 } }
    @State private var bank: [Int] = []

    var reorderArea: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 答案行
            FlowRow(items: picked.map { ($0, q.chunks[$0]) }, color: Theme.indigo) { idx in
                if verdict == nil, let i = picked.firstIndex(of: idx) { picked.remove(at: i) }
            }
            .frame(minHeight: 46)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 10).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5])).foregroundStyle(.secondary))
            // 词块池
            FlowRow(items: bank.filter { !picked.contains($0) }.map { ($0, q.chunks[$0]) }, color: .secondary) { idx in
                if verdict == nil { picked.append(idx); SFX.play(.tap) }
            }
            HStack {
                Button("清空") { picked = [] }.disabled(verdict != nil)
                Spacer()
                if verdict == nil {
                    Button("提交") { submit(picked.map { q.chunks[$0] }.joined()) }
                        .buttonStyle(.game).tint(Theme.accent)
                        .disabled(picked.count != q.chunks.count)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .onAppear {
            var b = Array(q.chunks.indices)
            repeat { b.shuffle() } while b == Array(q.chunks.indices) && q.chunks.count > 1
            bank = b
        }
    }

    // MARK: 连连看

    /// 配对题两边的格子统一高度（长释义自动缩小 / 换两行），左右一一对齐
    static let matchTileHeight: CGFloat = 58

    var matchArea: some View {
        HStack(alignment: .top, spacing: 30) {
            VStack(spacing: 8) {
                ForEach(q.pairs, id: \.left) { p in
                    Button {
                        selLeft = p.left
                        speech.speak(p.left, seed: p.left)   // 点日语就读出来
                    } label: {
                        Text(p.left).font(.custom(Theme.jpFont, size: 18))
                            .lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, minHeight: Self.matchTileHeight, maxHeight: Self.matchTileHeight)
                            .contentShape(Rectangle())
                    }.buttonStyle(TileButtonStyle(
                        fill: matched.contains(p.left) ? Color.green.opacity(0.2) : selLeft == p.left ? Color.blue.opacity(0.2) : GameColors.tile,
                        edge: matched.contains(p.left) ? .green.opacity(0.6) : selLeft == p.left ? .blue.opacity(0.7) : GameColors.edge,
                        stroke: matched.contains(p.left) ? .green.opacity(0.6) : selLeft == p.left ? .blue.opacity(0.7) : GameColors.rim))
                    .opacity(matched.contains(p.left) ? 0.6 : 1).disabled(matched.contains(p.left) || verdict != nil)
                }
            }
            VStack(spacing: 8) {
                ForEach(shuffledRight, id: \.self) { r in
                    let done = q.pairs.contains { $0.right == r && matched.contains($0.left) }
                    Button { tapRight(r) } label: {
                        Text(r).font(.system(size: 16, weight: .medium))
                            .lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, minHeight: Self.matchTileHeight, maxHeight: Self.matchTileHeight)
                            .contentShape(Rectangle())
                    }.buttonStyle(TileButtonStyle(
                        fill: done ? Color.green.opacity(0.2) : wrongFlash == r ? Color.red.opacity(0.25) : GameColors.tile,
                        edge: done ? .green.opacity(0.6) : wrongFlash == r ? .red.opacity(0.7) : GameColors.edge,
                        stroke: done ? .green.opacity(0.6) : wrongFlash == r ? .red.opacity(0.7) : GameColors.rim))
                    .opacity(done ? 0.6 : 1)
                    .modifier(Shake(travel: 6, animatableData: wrongFlash == r ? 1 : 0))
                    .animation(.linear(duration: 0.3), value: wrongFlash).disabled(done || verdict != nil)
                }
            }
        }
    }

    func tapRight(_ r: String) {
        guard let l = selLeft else { return }
        if q.pairs.contains(where: { $0.left == l && $0.right == r }) {
            matched.insert(l); selLeft = nil
            if matched.count < q.pairs.count { SFX.play(.match) }
            if matched.count == q.pairs.count {
                let v = Verdict(ok: matchMistakes <= 1, feedback: matchMistakes == 0 ? "全部正确！" : "配错 \(matchMistakes) 次")
                finishVerdict(v)
            }
        } else {
            matchMistakes += 1; wrongFlash = r; SFX.play(.wrong)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { wrongFlash = nil }
        }
    }

    // MARK: 判分

    func submit(_ answer: String) {
        guard verdict == nil else { return }
        input = answer
        switch q.kind {
        case .translateZhJa, .translateJaZh, .errorFix:
            // 改错题若与标准答案一致直接判对
            if q.kind == .errorFix, JapaneseText.normalize(answer) == JapaneseText.normalize(q.reference) {
                finishVerdict(Verdict(ok: true, score: 100, feedback: "完全正确！")); return
            }
            if ai.available {
                grading = true
                Task {
                    do { finishVerdict(try await ai.gradeTranslation(q, answer: answer)) }
                    catch {
                        var v = Checker.offlineTranslation(q, input: answer)
                        v.feedback = "（AI 批改失败：\(error.localizedDescription)，改为离线评估）\n" + v.feedback
                        finishVerdict(v)
                    }
                    grading = false
                }
            } else {
                finishVerdict(Checker.offlineTranslation(q, input: answer))
            }
        default:
            finishVerdict(Checker.check(q, input: answer))
        }
    }

    func finishVerdict(_ v: Verdict) {
        if examMode { onFinish(v, input); return }
        var v = v
        if v.ok && showHint && !q.hint.isEmpty { v.assisted = true }   // 看了提示才答对：按“困难”记
        praise = (v.ok ? Praise.correct : Praise.wrong).randomElement()!
        hostLine = skippedSpeak ? Line("了解！また今度な", "了解！下次再练") : (v.ok ? host.correct : host.wrong).randomElement()
        // 听力 / 听写题全程不让角色出声（只显示文字），免得和录音混在一起
        if let l = hostLine, q.kind != .listen, q.kind != .dictation {
            let h = host; DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { TownieVoice.shared.say(h, l) }
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { verdict = v }
        if !v.ok { withAnimation(.linear(duration: 0.45)) { shake += 1 } }
        v.ok ? SFX.correct() : SFX.wrong()
        if !v.ok && logsMistakes { UserStore.shared.logMistake(q, answer: input, revealed: false) }
    }

    /// 显示答案：直接给出正确答案，本题判为错
    func reveal() {
        guard verdict == nil else { return }
        revealed = true
        speech.stop()
        input = "（查看了答案）"
        if q.kind == .reorder { picked = Array(q.chunks.indices) }
        if useWordBank, let b = bankTiles, q.kind == .input || q.kind == .dictation {
            var used: [Int] = []
            for part in b.answer { if let i = b.all.indices.first(where: { b.all[$0] == part && !used.contains($0) }) { used.append(i) } }
            picked = used
        }
        if q.kind == .match { matched = Set(q.pairs.map(\.left)) }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { verdict = Verdict(ok: false, feedback: "正确答案：\(q.answerText)") }
        if logsMistakes { UserStore.shared.logMistake(q, answer: "（查看了答案）", revealed: true) }
    }

    // MARK: 题头

    var hostRow: some View {
        HStack(alignment: .center, spacing: 10) {
            TownieAvatar(t: host, expr: hostExpr, size: compact ? 52 : 58)
                .help("\(host.name)（\(host.zhName)）· \(host.role)")
            if verdict == nil, let l = hostLine {
                TownieSays(t: host, line: l, showName: true, showAvatar: false)
                    .frame(maxWidth: compact ? .infinity : 300, alignment: .leading)
            } else if compact {
                VStack(alignment: .leading, spacing: 1) {
                    Text(host.name).font(.caption.bold()).foregroundStyle(host.look.outfit)
                    Text(host.role).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder var titleTags: some View {
        Text(q.title)
            .font(compact ? .subheadline.weight(.heavy) : .headline)
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Capsule().fill(Theme.skillColor(q.skill).opacity(0.14)))
            .foregroundStyle(Theme.skillColor(q.skill))
        if let t = q.levelTag { LevelPill(text: t) }
    }

    @ViewBuilder var headerButtons: some View {
        if compact, let v = verdict {
            Button { onFinish(v, input) } label: { Label("继续", systemImage: "arrow.right") }
                .buttonStyle(.gameLink)
        }
        if !examMode && verdict == nil && !grading {
            Button { reveal() } label: { Label(compact ? "答案" : "显示答案", systemImage: "eye") }
                .buttonStyle(.gameLink).foregroundStyle(.secondary)
                .help("直接看答案，本题记为答错")
                .keyboardShortcut("e", modifiers: .command)
        }
        if !q.hint.isEmpty && verdict == nil {
            Button(showHint ? q.hint : "💡 提示") { showHint = true }.buttonStyle(.gameLink)
                .keyboardShortcut("/", modifiers: .command)
        }
    }

    // MARK: 反馈

    func feedback(_ v: Verdict) -> some View {
        let tint: Color = skippedSpeak ? .secondary : v.ok ? .green : (revealed ? .orange : .red)
        let showAnswer = !v.ok && !revealed && !q.answerText.isEmpty && !v.feedback.contains(q.answerText)
        return VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    ZStack(alignment: .bottomTrailing) {
                        TownieAvatar(t: host, expr: hostExpr, size: 64)
                        ZStack {
                            Circle().fill(tint).frame(width: 24, height: 24)
                            Image(systemName: v.ok ? "checkmark" : revealed ? "eye.fill" : "xmark")
                                .font(.caption.weight(.heavy)).foregroundStyle(.white)
                        }
                        .overlay(Circle().stroke(GameColors.panel, lineWidth: 2))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        let line = revealed ? Line("答えはこちら", "答案在这里，记住它") : (hostLine ?? Line(praise, ""))
                        Text(line.ja).font(.custom(Theme.jpFont, size: 22).bold()).foregroundStyle(tint)
                            .fixedSize(horizontal: false, vertical: true)
                        if !line.zh.isEmpty { Text("\(host.name)：\(line.zh)").font(.caption).foregroundStyle(.secondary) }
                        if showAnswer {
                            HStack(spacing: 4) {
                                Text("正确答案：").foregroundStyle(.secondary)
                                Text(q.answerText).font(.custom(Theme.jpFont, size: 18).bold()).textSelection(.enabled)
                            }
                        }
                    }
                    if let s = v.score { Pill(text: "\(s) 分", color: s >= 75 ? .green : .orange) }
                    Spacer()
                }
                // 手机：继续按钮紧跟在结果下面，不用滚到底部
                if compact {
                    Button { onFinish(v, input) } label: { Text(v.ok ? "继续" : "知道了").frame(maxWidth: .infinity) }
                        .buttonStyle(ChunkyButtonStyle(color: tint))
                        .keyboardShortcut(.defaultAction)
                        .controlSize(.large)
                }
                if !v.feedback.isEmpty { Text(v.feedback).textSelection(.enabled) }
                if !v.corrected.isEmpty && v.corrected != input {
                    HStack(alignment: .top) {
                        Text("建议：").foregroundStyle(.secondary)
                        JPText(text: v.corrected, size: 17)
                        SpeakButton(text: v.corrected)
                    }
                }
                if !q.explanation.isEmpty {
                    Divider()
                    Text(q.explanation).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                }
                if !aiExplain.isEmpty {
                    Divider()
                    Text("🤖 " + aiExplain).font(.callout).textSelection(.enabled)
                }
                HStack {
                    if !v.ok && ai.available && aiExplain.isEmpty {
                        Button { askAI() } label: { asking ? AnyView(ProgressView().controlSize(.small)) : AnyView(Text("🙋 我不服，问 AI 为什么")) }
                            .disabled(asking)
                    }
                    if !v.ok && !revealed && (q.kind == .translateZhJa || q.kind == .translateJaZh || q.kind == .errorFix || q.kind == .input) {
                        Button("我的答案其实也对") {
                            if logsMistakes { UserStore.shared.forgiveMistake(q) }
                            var nv = v; nv.ok = true; nv.assisted = true; onFinish(nv, input)
                        }.help("自评为正确（用于离线评估或输入法差异）")
                    }
                    Spacer()
                    if !compact {
                        Button { onFinish(v, input) } label: { Text(v.ok ? "继续 ⏎" : "知道了 ⏎").frame(minWidth: 110) }
                            .buttonStyle(ChunkyButtonStyle(color: tint))
                            .keyboardShortcut(.defaultAction)
                    }
                }
                .controlSize(.large)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 16).fill(tint.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(tint.opacity(0.4), lineWidth: 2))
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    func askAI() {
        asking = true
        Task {
            aiExplain = (try? await ai.explain(question: q, userAnswer: input)) ?? "（AI 暂时无法回答）"
            asking = false
        }
    }

    func playAudio(slow: Bool = false) {
        played += 1
        speech.play(q.audio, seed: q.audioSeed, slow: slow, owner: q.id)
    }
}

/// 自动换行的词块
struct FlowRow: View {
    let items: [(Int, String)]
    let color: Color
    let tap: (Int) -> Void
    var body: some View {
        WrapLayout(spacing: 8) {
            ForEach(items, id: \.0) { it in
                Button { tap(it.0) } label: {
                    Text(it.1).font(.custom(Theme.jpFont, size: 18))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .contentShape(Rectangle())
                }.buttonStyle(TileButtonStyle(fill: color.opacity(0.12), edge: color.opacity(0.45), stroke: color.opacity(0.35), radius: 10, depth: 3))
                .transition(.scale.combined(with: .opacity))
            }
        }
    }
}

struct WrapLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 600
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for s in subviews {
            let sz = fit(s, w)
            if x + sz.width > w && x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            x += sz.width + spacing; rowH = max(rowH, sz.height)
        }
        return CGSize(width: w, height: y + rowH)
    }
    func fit(_ s: LayoutSubview, _ w: CGFloat) -> CGSize {
        let sz = s.sizeThatFits(.unspecified)
        return sz.width > w ? s.sizeThatFits(ProposedViewSize(width: w, height: nil)) : sz
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = fit(s, bounds.width)
            if x + sz.width > bounds.maxX && x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing; rowH = max(rowH, sz.height)
        }
    }
}


// MARK: - 口语题作答区：按下麦克风读出来 → 发音评分

struct SpeakAnswerView: View {
    let q: Question
    let locked: Bool
    let host: Townie
    let done: (Verdict) -> Void
    let skip: () -> Void
    @StateObject private var coach = SpeakingCoach()
    @EnvironmentObject var speech: SpeechService
    @State private var result: Assessment?
    @State private var tries = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let r = result { resultView(r) }
            if !locked {
                HStack(spacing: 16) {
                    micButton
                    VStack(alignment: .leading, spacing: 6) {
                        switch coach.phase {
                        case .recording:
                            Text("正在听…说完停一下会自动结束").font(.callout.bold()).foregroundStyle(.red)
                            Waveform(levels: coach.levels).frame(height: 28)
                        case .scoring:
                            HStack { ProgressView().controlSize(.small); Text("\(host.name)正在听你的发音…").font(.callout) }
                        case .failed(let m):
                            Text(m).font(.callout).foregroundStyle(.orange)
                        case .idle:
                            Text(tries == 0 ? "按下麦克风（空格键），大声读出上面的日语" : "再试一次，或者点「就这样」提交").font(.callout)
                            Text(UserStore.shared.azureKey.isEmpty ? "系统语音识别判分" : "Azure 发音评测：逐词打分").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                HStack(spacing: 14) {
                    Button { speech.speak(q.prompt, seed: q.prompt) } label: { Label("标准发音", systemImage: "speaker.wave.2.fill") }
                    Button { speech.speak(q.prompt, seed: q.prompt, slow: true) } label: { Label("慢速", systemImage: "tortoise.fill") }
                    if coach.hasRecording && coach.phase == .idle && result != nil {
                        Button { coach.playBack() } label: { Label("听自己的录音", systemImage: "person.wave.2.fill") }
                    }
                    Spacer()
                    if let r = result, !r.passed {
                        Button("就这样") { submit(r) }
                    }
                    Button("现在不方便说话") { coach.cancel(); skip() }
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.gameLink)
            }
        }
        .onDisappear { coach.cancel() }
    }

    var micButton: some View {
        let rec = coach.phase == .recording
        return Button { toggle() } label: {
            ZStack {
                Circle().fill(rec ? Color.red : Theme.accent).frame(width: 72, height: 72)
                    .shadow(color: (rec ? Color.red : Theme.accent).opacity(0.5), radius: rec ? 14 * coach.level + 4 : 4)
                Circle().stroke(Color.red.opacity(0.35), lineWidth: 6).frame(width: 72, height: 72)
                    .scaleEffect(rec ? 1 + coach.level * 0.45 : 1).opacity(rec ? 1 : 0)
                Image(systemName: rec ? "stop.fill" : "mic.fill").font(.system(size: 30, weight: .bold)).foregroundStyle(.white)
            }
            .animation(.easeOut(duration: 0.08), value: coach.level)
        }
        .buttonStyle(.gamePlain)
        .disabled(coach.phase == .scoring)
        .keyboardShortcut(.space, modifiers: [])
        .help(rec ? "结束录音" : "开始说")
    }

    func toggle() {
        if coach.phase == .recording { finishRecording() }
        else { speech.stop(); result = nil; coach.start { finishRecording() } }
    }

    func finishRecording() {
        guard coach.phase == .recording, coach.stop() != nil else { return }
        Task {
            tries += 1
            if let r = await coach.assess(reference: q.reference.isEmpty ? q.prompt : q.reference) {
                withAnimation(.spring(response: 0.35)) { result = r }
                // 读得好直接判对；没过的话可以再读（最多 3 次后自动提交）
                if r.passed || tries >= 3 { submit(r) }
                else { SFX.wrong() }
            }
        }
    }

    func submit(_ r: Assessment) {
        let s = Int(r.pron.rounded())
        var fb = "你读的：\(r.recognized)"
        if r.byAzure { fb += "\n发音 \(Int(r.accuracy)) · 流利 \(Int(r.fluency)) · 完整 \(Int(r.completeness))" }
        let weak = r.words.filter { $0.error != "None" || $0.accuracy < 60 }.map(\.word)
        if !weak.isEmpty { fb += "\n要多练的：" + weak.prefix(5).joined(separator: "、") }
        done(Verdict(ok: r.passed, score: s, feedback: fb))
    }

    func resultView(_ r: Assessment) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if r.byAzure && !r.words.isEmpty {
                // 逐词上色：绿=准，橙=有点偏，红=读错，灰删除线=漏读
                WrapLayout(spacing: 4) {
                    ForEach(r.words) { w in
                        Text(w.word)
                            .font(.custom(Theme.jpFont, size: 22).bold())
                            .strikethrough(w.error == "Omission")
                            .foregroundStyle(color(w))
                            .padding(.horizontal, 4).padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 6).fill(color(w).opacity(0.12)))
                            .help(w.error == "Omission" ? "漏读了" : w.error == "Insertion" ? "多读了" : "准确度 \(Int(w.accuracy))")
                    }
                }
            } else {
                Text("识别到：\(r.recognized)").font(.custom(Theme.jpFont, size: 18))
            }
            HStack(spacing: 10) {
                scorePill("综合", r.pron)
                if r.byAzure {
                    scorePill("发音", r.accuracy)
                    scorePill("流利", r.fluency)
                    scorePill("完整", r.completeness)
                }
                if !r.passed && !locked { Text("70 分及格，再来一次？").font(.caption.bold()).foregroundStyle(.orange) }
            }
        }
    }

    func color(_ w: SpokenWord) -> Color {
        if w.error == "Omission" { return .gray }
        if w.error == "Insertion" { return .purple }
        return w.accuracy >= 80 ? .green : w.accuracy >= 60 ? .orange : .red
    }

    func scorePill(_ name: String, _ v: Double) -> some View {
        VStack(spacing: 2) {
            Text("\(Int(v.rounded()))").font(.title3.bold().monospacedDigit())
                .foregroundStyle(v >= 80 ? .green : v >= 60 ? .orange : .red)
            Text(name).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(width: 58).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.1)))
    }
}

/// 录音时的实时波形
struct Waveform: View {
    let levels: [Double]
    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(Array(levels.enumerated()), id: \.offset) { _, l in
                Capsule().fill(Color.red.opacity(0.75)).frame(width: 4, height: max(3, 28 * l))
            }
        }
        .animation(.linear(duration: 0.05), value: levels)
    }
}
