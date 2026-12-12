import SwiftUI

/// 单道题目：作答 → 判分 → 反馈
struct QuestionView: View {
    let q: Question
    var examMode = false   // 模考：不显示对错与解析，作答即进入下一题
    var onFinish: (Verdict, String) -> Void
    /// 答错或看答案时回调（用于错题记录）；默认写入错题本
    var logsMistakes = true
    /// 由外部顶栏（如 SessionView.header）承载题型/收藏/提示/答案条时设为 true
    var externalHeaderBar = false
    /// 外部顶栏触发「提示」与「看答案」的递增信号
    var hintTrigger = 0
    var revealTrigger = 0
    /// 判分状态变化回调（true 表示已作答/已看答案）
    var onAnsweredChange: ((Bool) -> Void)? = nil

    @EnvironmentObject var speech: SpeechService
    @State private var input = ""
    @State private var picked: [Int] = []        // 排序题：已选块下标
    @State private var verdict: Verdict?
    @State private var showHint = false
    @State private var played = 0
    @State private var revealed = false
    @State private var shake: CGFloat = 0
    @State private var praise = ""
    @State private var hostLine: Line?
    @State private var skippedAudio = false
    @State private var showReport = false
    @ObservedObject private var reporter = QuestionReporter.shared
    @ObservedObject private var store = UserStore.shared
    @Environment(\.host) private var envHost

    /// 所有答题题型统一启用逆转裁判剧场风（模考和专注模式保留经典排版）
    static func supportsTheater(_ q: Question) -> Bool {
        true
    }

    static func bookmarkableKey(for q: Question, examMode: Bool = false) -> String? {
        guard !examMode, let k = q.itemKey,
              k.hasPrefix("v:") || k.hasPrefix("g:") || k.hasPrefix("k:") else { return nil }
        return k
    }

    private var usesTheaterMode: Bool {
        !examMode && !store.state.settings.focusMode && Self.supportsTheater(q)
    }
    private var bookmarkableKey: String? {
        Self.bookmarkableKey(for: q, examMode: examMode)
    }
    @Environment(\.sceneAccent) private var envAccent
    @Environment(\.sceneErrorAccent) private var envErrorAccent
    private var accent: Color { envAccent ?? Theme.accent }
    private var errorAccent: Color { envErrorAccent ?? Theme.sceneErrorColor(for: q.sceneWeek ?? Planner.currentWeek) }
    @State private var lockedHost: Townie?
    /// 本题的主持角色：锁定在本题出现时的主持角色，切题动画期间不跳变
    var host: Townie { lockedHost ?? envHost ?? Cast.host(for: q) }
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
        Group {
            if usesTheaterMode {
                theaterBody
            } else {
                classicBody
            }
        }
        .onChange(of: hintTrigger) { _, _ in
            guard verdict == nil, !q.hint.isEmpty else { return }
            withAnimation(.easeInOut(duration: 0.2)) { showHint = true }
        }
        .onChange(of: revealTrigger) { _, _ in
            guard verdict == nil else { return }
            reveal()
        }
        .onChange(of: verdict != nil) { _, answered in
            onAnsweredChange?(answered)
        }
        .sheet(isPresented: $showReport) {
            QuestionReportSheet(
                itemKey: q.itemKey,
                kind: q.kind.rawValue,
                title: q.title,
                skill: q.skill.rawValue,
                levelTag: q.levelTag,
                prompt: q.prompt,
                subPrompt: q.subPrompt,
                correctAnswer: q.answerText,
                userAnswer: input,
                choices: q.choices,
                explanation: q.explanation,
                host: host
            ) { showReport = false }
            .environment(\.sceneAccent, accent)
        }
        .onAppear {
            if lockedHost == nil { lockedHost = envHost ?? Cast.host(for: q) }
            shuffledRight = q.pairs.map(\.right).shuffled()
            if bankTiles == nil { bankTiles = WordBank.tiles(for: q) }
            // 不是每题都说话，免得啰嗦：大约一半的题目有开场白
            if hostLine == nil, !host.intro.isEmpty, q.id.hashValue & 1 == 0 {
                hostLine = host.intro.randomElement()
                // 听力 / 听写题要放题目录音，开场白就不出声了
                if !examMode, q.kind != .listen, q.kind != .dictation, q.kind != .speak, let l = hostLine { TownieVoice.shared.say(host, l, owner: q.id) }
            }
            if q.kind == .listen || q.kind == .dictation { playAudio() }
            if q.kind == .speak && !examMode { speech.speak(q.prompt, speaker: host.voiceSpeaker, voice: host.id, seed: q.prompt) }   // 先听一遍标准发音
            focusInput()
        }
        .onDisappear { speech.stop(owner: q.id); TownieVoice.shared.stop(owner: q.id) }
    }

    private var classicBody: some View {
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
        }
    }

    // MARK: - 逆转裁判剧场风答题舞台（单选 / 听力 / 排序 / 口语）

    private var theaterBody: some View {
        let borderTint: Color = {
            guard let v = verdict else { return accent }
            if skippedAudio { return .secondary }
            if v.ok { return .green }
            return revealed ? .orange : errorAccent
        }()
        return VStack(spacing: compact ? 10 : 12) {
            // 1. 顶部精简信息条：题型 + 等级（左） / 提示 + 看答案（右）；嵌入 SessionView 时由外层顶栏承载
            if !externalHeaderBar {
                HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text(q.title)
                        .font(.system(size: compact ? 12 : 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let t = q.levelTag {
                        LevelPill(text: t)
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color(platform: Color.hex(0x10162A)).opacity(0.80)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))

                Spacer(minLength: 4)

                if let bk = bookmarkableKey {
                    BookmarkButton(itemKey: bk, lightOnDark: true)
                }

                if verdict == nil {
                    if !q.hint.isEmpty {
                        Button {
                            SFX.play(.tap)
                            withAnimation(.easeInOut(duration: 0.2)) { showHint = true }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "lightbulb.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(.yellow)
                                Text(L10n.tr("question.32eacc54", "提示"))
                                    .font(.system(size: 11.5, weight: .heavy))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color(platform: Color.hex(0x10162A)).opacity(0.80)))
                            .overlay(Capsule().strokeBorder(.white.opacity(0.24), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut("/", modifiers: .command)
                    }
                    Button {
                        reveal()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "eye")
                                .font(.system(size: 10.5, weight: .bold))
                            Text(L10n.tr("question.8784e21f", "答案"))
                                .font(.system(size: 11.5, weight: .heavy))
                        }
                        .foregroundStyle(.white.opacity(0.86))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color(platform: Color.hex(0x10162A)).opacity(0.80)))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help(L10n.tr("question.d9958f70", "直接看答案，本题记为答错"))
                    .keyboardShortcut("e", modifiers: .command)
                }
                }
            }

            // 2. 舞台中央：NPC 半身立绘 + 逆转裁判对话框（半身下沿紧贴对话框上边框，零悬空）
            VStack(spacing: 0) {
                let avatarSize: CGFloat = compact ? 176 : 214
                TownieAvatar(t: host, expr: hostExpr, size: avatarSize, fullBody: false)
                    .clipped()
                    .background {
                        RadialGradient(
                            colors: [borderTint.opacity(0.32), Color.clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: avatarSize * 0.72
                        )
                        .frame(width: avatarSize * 1.45, height: avatarSize * 1.15)
                    }
                    .id("\(host.id)-\(hostExpr)")
                    .scaleEffect(verdict?.ok == true ? 1.04 : 1.0, anchor: .bottom)
                    .animation(.spring(response: 0.3, dampingFraction: 0.72), value: hostExpr)
                    .allowsHitTesting(false)
                    .padding(.bottom, compact ? -28 : -31)
                    .zIndex(0)

                // 3. 逆转裁判对话框：题干（直出零延迟） / 判分后切换为 NPC 反应与继续按钮
                theaterDialogueBox(borderTint: borderTint)
                    .zIndex(1)
            }

            // 4. 作答区（选项条 / 排序 / 口语）
            theaterAnswerTray
                .modifier(Shake(animatableData: shake))

            // 5. 判分后的详细解析与纠错卡
            if let v = verdict {
                theaterExplanationCard(v, borderTint: borderTint)
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private func theaterDialogueBox(borderTint: Color) -> some View {
        let nameColor: Color = verdict == nil ? host.nameColor : borderTint
        return VStack(alignment: .leading, spacing: -1) {
            // 左上角紧贴对话框的名牌
            HStack(spacing: 6) {
                Text(host.name)
                    .font(.custom(Theme.jpFont, size: compact ? 13 : 14.5).weight(.heavy))
                    .foregroundStyle(.white)
                if !compact {
                    Text(host.role)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.white.opacity(0.82))
                }
                if let s = verdict?.score {
                    Text(L10n.tr("common.scorePoints", "{0} 分", s))
                        .font(.system(size: 10.5, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(.black.opacity(0.26)))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 10, bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0, topTrailingRadius: 10,
                    style: .continuous
                )
                .fill(LinearGradient(colors: [nameColor, nameColor.opacity(0.82)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 10, bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0, topTrailingRadius: 10,
                    style: .continuous
                )
                .strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
            )
            .shadow(color: nameColor.opacity(0.45), radius: 6, y: -1)
            .zIndex(2)

            // 深蓝主对话框
            VStack(alignment: .leading, spacing: 10) {
                if let v = verdict {
                    let line = revealed
                        ? Line("答えはこちら", L10n.tr("question.cb263723", "答案在这里，记住它"))
                        : (hostLine ?? Line(praise, ""))
                    let showAnswer = !v.ok && !revealed && !q.answerText.isEmpty && !v.feedback.contains(q.answerText)
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: v.ok ? "checkmark.circle.fill" : (revealed ? "eye.circle.fill" : "xmark.circle.fill"))
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(borderTint)
                            .padding(.top, 2)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(line.ja)
                                .font(.custom(Theme.jpFont, size: compact ? 19 : 21).weight(.heavy))
                                .foregroundStyle(.white)
                                .fixedSize(horizontal: false, vertical: true)
                            if !line.zh.isEmpty {
                                Text(line.zh)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                            }
                            if showAnswer {
                                HStack(spacing: 4) {
                                    Text(L10n.tr("question.b7674753", "正确答案："))
                                        .font(.callout)
                                        .foregroundStyle(.white.opacity(0.72))
                                    Text(q.answerText)
                                        .font(.custom(Theme.jpFont, size: 17).bold())
                                        .foregroundStyle(.white)
                                        .textSelection(.enabled)
                                }
                                .padding(.top, 2)
                            }
                        }
                        Spacer(minLength: 4)
                    }

                    HStack {
                        Text(L10n.tr("question.theaterTapNext", "点对话框或按回车继续"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.55))
                        Spacer()
                        Button { onFinish(v, input) } label: {
                            HStack(spacing: 5) {
                                Text(v.ok ? L10n.tr("question.1fc1afc5", "继续") : L10n.tr("question.cb63c62e", "知道了"))
                                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                                Image(systemName: "arrowtriangle.right.fill")
                                    .font(.system(size: 10, weight: .black))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(borderTint))
                            .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.defaultAction)
                    }
                } else {
                    if let l = hostLine {
                        Text("「\(l.ja)」")
                            .font(.custom(Theme.jpFont, size: 12.5).weight(.semibold))
                            .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                    }
                    promptArea
                    if showHint && !q.hint.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "lightbulb.fill")
                                .font(.caption)
                                .foregroundStyle(.yellow)
                            Text(q.hint)
                                .font(.callout)
                                .foregroundStyle(.yellow.opacity(0.95))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.yellow.opacity(0.14)))
                        .transition(.opacity)
                    }
                }
            }
            .padding(.horizontal, compact ? 14 : 18)
            .padding(.vertical, compact ? 13 : 15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0, bottomLeadingRadius: 14,
                    bottomTrailingRadius: 14, topTrailingRadius: 14,
                    style: .continuous
                )
                .fill(
                    LinearGradient(
                        colors: [
                            Color(platform: Color.hex(0x161E38)).opacity(0.94),
                            Color(platform: Color.hex(0x0D1224)).opacity(0.96)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0, bottomLeadingRadius: 14,
                    bottomTrailingRadius: 14, topTrailingRadius: 14,
                    style: .continuous
                )
                .strokeBorder(borderTint.opacity(0.82), lineWidth: 2)
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0, bottomLeadingRadius: 12,
                    bottomTrailingRadius: 12, topTrailingRadius: 12,
                    style: .continuous
                )
                .strokeBorder(.white.opacity(0.16), lineWidth: 1)
                .padding(2)
            )
            .shadow(color: .black.opacity(0.45), radius: 12, y: 5)
            .contentShape(Rectangle())
            .onTapGesture {
                if let v = verdict {
                    onFinish(v, input)
                }
            }
        }
    }

    @ViewBuilder private var theaterAnswerTray: some View {
        switch q.kind {
        case .choice, .listen:
            VStack(spacing: 9) {
                ForEach(Array(q.choices.enumerated()), id: \.offset) { i, c in
                    let state: TheaterChoiceBar.ChoiceState = {
                        guard let v = verdict else { return .normal }
                        if q.answers.contains(c) { return .correct }
                        if input == c && !v.ok { return .wrong }
                        return .dimmed
                    }()
                    TheaterChoiceBar(index: i + 1, text: c, accent: accent, state: state) {
                        submit(c)
                    }
                    .disabled(verdict != nil)
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: [])
                }
            }
        default:
            VStack(alignment: .leading, spacing: 10) {
                answerArea
            }
            .padding(compact ? 14 : 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(platform: Color.hex(0x0E152B)).opacity(0.90))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(0.16), lineWidth: 1.2)
            )
        }
    }

    private func theaterExplanationCard(_ v: Verdict, borderTint: Color) -> some View {
        let reported = reporter.isReported(itemKey: q.itemKey, title: q.title, prompt: q.prompt)
        return VStack(alignment: .leading, spacing: 8) {
            if !v.feedback.isEmpty {
                Text(v.feedback)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.92))
                    .textSelection(.enabled)
            }
            if !v.corrected.isEmpty && v.corrected != input {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("question.02583750", "建议："))
                        .font(.caption.bold())
                        .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                    HStack(alignment: .bottom, spacing: 6) {
                        JPText(text: v.corrected, size: 17).layoutPriority(1)
                        SpeakButton(text: v.corrected, speaker: host.voiceSpeaker, voice: host.id)
                            .font(.title3)
                            .padding(.bottom, 1)
                    }
                }
            }
            if !q.explanation.isEmpty {
                if !v.feedback.isEmpty || (!v.corrected.isEmpty && v.corrected != input) {
                    Divider().overlay(.white.opacity(0.14))
                }
                Text(q.explanation)
                    .font(.callout)
                    .foregroundStyle(Color(platform: Color.hex(0xB8C7E8)))
                    .textSelection(.enabled)
            }
            HStack(spacing: 12) {
                if !v.ok && !revealed && !(useWordBank && !examMode && bankTiles != nil) && (q.kind == .translateZhJa || q.kind == .translateJaZh || q.kind == .errorFix || q.kind == .input) {
                    Button {
                        if logsMistakes { UserStore.shared.forgiveMistake(q) }
                        var nv = v; nv.ok = true; nv.assisted = true; onFinish(nv, input)
                    } label: {
                        Text(L10n.tr("question.6f882978", "我的答案其实也对"))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(.white.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                    .help(L10n.tr("question.ed0936ae", "自评为正确（用于说法不同或输入法差异）"))
                }
                Button {
                    SFX.play(.tap)
                    showReport = true
                } label: {
                    Label(reported ? L10n.tr("practice.c4565472", "已反馈 ✓") : L10n.tr("practice.ba020904", "题目有误？"), systemImage: reported ? "checkmark.circle" : "flag")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.68))
                }
                .buttonStyle(.plain)
                .disabled(reported)
                .help(L10n.tr("question.6781aecb", "发现题目、读音、翻译或答案有误？点这里反馈"))
                Spacer()
            }
            .padding(.top, 2)
        }
        .padding(compact ? 13 : 15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(platform: Color.hex(0x0D1326)).opacity(0.90))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(borderTint.opacity(0.36), lineWidth: 1.2)
        )
        .transition(.move(edge: .bottom).combined(with: .opacity))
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
    /// 题干能不能朗读：挖了空的汉字（□）、填空括号（（　）/( )）、下划线、语法条目名（～）、单个字都不读
    static func speakable(_ t: String) -> Bool {
        guard (JapaneseText.containsKanji(t) || JapaneseText.isKana(t)),
              !t.contains("□"),
              !t.contains("＿"),
              !t.contains("__"),
              !t.hasPrefix("～"),
              !t.hasPrefix("〜"),
              t.count > 1 else { return false }
        if t.range(of: #"[（(\[［【〔]\s*[）)\]］】〕]"#, options: .regularExpression) != nil {
            return false
        }
        return true
    }

    var promptIsChinese: Bool {
        if [.match, .translateZhJa].contains(q.kind) { return true }
        if q.kind == .reorder && q.title != L10n.tr("moreQuestions.31b10efc", "假名拼词") { return true }
        if [L10n.tr("questions.b62a88ac", "说日语"), L10n.tr("questions.910ad1af", "选出对应的日语"), L10n.tr("moreQuestions.ae1e64a3", "选出日语句子"), L10n.tr("moreQuestions.06d2e548", "例句重组"), L10n.tr("moreQuestions.f56febe0", "部件拼字")].contains(q.title) { return true }
        return JapaneseText.looksChinese(q.prompt)
    }

    @ViewBuilder var promptArea: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch q.kind {
            case .listen, .dictation:
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        Button { playAudio() } label: {
                            Label(speech.isPlaying ? L10n.tr("question.bc79f19c", "播放中…") : (played == 0 ? L10n.tr("question.21925350", "播放") : L10n.tr("question.75b5f4d9", "再听一遍")), systemImage: "play.circle.fill")
                                .font(.title3)
                        }.buttonStyle(.game).tint(accent).keyboardShortcut("p", modifiers: .command)
                        Button { playAudio(slow: true) } label: { Label(L10n.tr("question.a4187e69", "慢速"), systemImage: "tortoise.fill") }
                        if speech.isPlaying { Button(L10n.tr("question.a17f70a8", "停止")) { speech.stop() } }
                    }
                    HStack(spacing: 12) {
                        Text(L10n.tr("question.e1f6399b", "已播放 {0} 次", played)).font(.caption).foregroundStyle(.secondary)
                        if !examMode && verdict == nil {
                            Spacer()
                            Button(L10n.tr("question.f42232d4", "现在不方便听语音")) { skipListening() }
                                .buttonStyle(.gameLink)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if q.kind == .listen {
                    if q.prompt.trimmingCharacters(in: .whitespacesAndNewlines) == L10n.tr("question.a3d5f307", "最も適切な返事を選んでください。") {
                        Text(q.prompt)
                            .font(.custom(Theme.jpFont, size: 14))
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    } else {
                        JPText(text: q.prompt, size: 20, furigana: !promptIsChinese).padding(.top, 6)
                    }
                }
                else { Text(q.prompt).font(.title3) }
            case .translateZhJa:
                Text(q.prompt).font(.title2).textSelection(.enabled)
            default:
                HStack(alignment: .bottom, spacing: 6) {
                    // 考读音的题、模考：不标注音假名、不提供朗读，避免泄露答案
                    let revealsAnswer = examMode || q.title.hasPrefix("問題1") || [L10n.tr("moreQuestions.31b10efc", "假名拼词"),L10n.tr("questions.03a1876b", "读音输入"), L10n.tr("questions.8ceb2290", "汉字词读音"), L10n.tr("questions.38dddcde", "读音判断"), L10n.tr("questions.910ad1af", "选出对应的日语"), L10n.tr("questions.cc0229e2", "汉字书写"), L10n.tr("questions.c838d10b", "形近字找茬")].contains(q.title)
                    if promptIsChinese {
                        Text(q.prompt).font(.system(size: q.prompt.count <= 8 ? 34 : 22, weight: .medium)).textSelection(.enabled)
                    } else {
                        let isShortPrompt = q.prompt.count <= 8
                        JPText(text: q.prompt, size: isShortPrompt ? 40 : (compact ? 22 : 24), furigana: !revealsAnswer)
                            .layoutPriority(1)
                        if !revealsAnswer, q.kind != .errorFix, Self.speakable(q.prompt) {
                            SpeakButton(text: q.prompt, speaker: host.voiceSpeaker, voice: host.id)
                                .font(.title3)
                                .padding(.bottom, isShortPrompt ? 9 : 2)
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
                skippedAudio = true
                finishVerdict(Verdict(ok: true, feedback: L10n.tr("question.de7977bf", "已跳过。1 小时内不会再出口语题")))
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
                Button(useWordBank ? L10n.tr("question.fe4cea26", "⌨️ 改用键盘输入") : L10n.tr("question.7b4f3d90", "🧩 改用单词库")) {
                    useWordBank.toggle(); picked = []; input = ""
                    if !useWordBank { focusInput() }
                }
                .buttonStyle(.gameLink).font(.callout).foregroundStyle(.secondary)
            }
        case .translateZhJa, .translateJaZh, .errorFix:
            if useWordBank && !examMode, let b = bankTiles {
                wordBankArea(b)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    TextField(q.placeholder, text: $input, axis: .vertical)
                        .lineLimit(2...5)
                        .textFieldStyle(GameTextFieldStyle()).font(.custom(Theme.jpFont, size: 18))
                        .focused($focused)
                        .onSubmit { if verdict == nil { submit(input) } }
                        .disabled(verdict != nil)
                    HStack {
                        Text(L10n.tr("question.6dfb6842", "与参考答案对比评分"))
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        if verdict == nil {
                            Button(L10n.tr("question.09cbc97a", "提交")) { submit(input) }.buttonStyle(.game).tint(accent)
                                .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }
            }
            if !examMode && bankTiles != nil && verdict == nil {
                Button(useWordBank ? L10n.tr("question.fe4cea26", "⌨️ 改用键盘输入") : L10n.tr("question.7b4f3d90", "🧩 改用单词库")) {
                    useWordBank.toggle(); picked = []; input = ""
                    if !useWordBank { focusInput() }
                }
                .buttonStyle(.gameLink).font(.callout).foregroundStyle(.secondary)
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
                    Button(L10n.tr("question.09cbc97a", "提交")) { submit(input) }.buttonStyle(.game).tint(accent)
                        .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
    }

    // MARK: 单词库

    func wordBankArea(_ b: (answer: [String], all: [String])) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // 答案行：像多邻国一样在横线上拼出答案
            VStack(alignment: .leading, spacing: 0) {
                FlowRow(items: picked.map { ($0, b.all[$0]) }, color: verdict == nil ? accent : verdict!.ok ? .green : .red) { idx in
                    if verdict == nil, let i = picked.firstIndex(of: idx) {
                        withAnimation(.spring(response: 0.25)) { _ = picked.remove(at: i) }
                        SFX.play(.tap)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .bottomLeading)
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
                    Button(L10n.tr("home.84fcd70d", "清空")) { withAnimation { picked = [] } }.disabled(picked.isEmpty)
                    Button(L10n.tr("question.1d9911c0", "退格")) { if !picked.isEmpty { withAnimation { _ = picked.removeLast() } } }
                        .keyboardShortcut(.delete, modifiers: [])
                        .disabled(picked.isEmpty)
                    Spacer()
                    Button { submit(picked.map { b.all[$0] }.joined(), fromWordBank: true) } label: { Text(L10n.tr("question.279fc47b", "检查 ⏎")).frame(minWidth: 90) }
                        .buttonStyle(ChunkyButtonStyle(color: picked.isEmpty ? .gray : accent))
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
            FlowRow(items: picked.map { ($0, q.chunks[$0]) }, color: accent) { idx in
                if verdict == nil, let i = picked.firstIndex(of: idx) { picked.remove(at: i) }
            }
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 10).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5])).foregroundStyle(.secondary))
            // 词块池
            FlowRow(items: bank.filter { !picked.contains($0) }.map { ($0, q.chunks[$0]) }, color: .secondary) { idx in
                if verdict == nil { picked.append(idx); SFX.play(.tap) }
            }
            HStack {
                Button(L10n.tr("home.84fcd70d", "清空")) { picked = [] }.disabled(verdict != nil)
                Spacer()
                if verdict == nil {
                    Button(L10n.tr("question.09cbc97a", "提交")) { submit(picked.map { q.chunks[$0] }.joined()) }
                        .buttonStyle(.game).tint(accent)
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
                        speech.speak(p.left, speaker: host.voiceSpeaker, voice: host.id, seed: p.left)   // 点日语就读出来
                    } label: {
                        Text(p.left).font(.custom(Theme.jpFont, size: 18))
                            .lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, minHeight: Self.matchTileHeight, maxHeight: Self.matchTileHeight)
                            .contentShape(Rectangle())
                    }.buttonStyle(TileButtonStyle(
                        fill: matched.contains(p.left) ? Color.green.opacity(0.2) : selLeft == p.left ? accent.opacity(0.2) : GameColors.tile,
                        edge: matched.contains(p.left) ? .green.opacity(0.6) : selLeft == p.left ? accent.opacity(0.7) : GameColors.edge,
                        stroke: matched.contains(p.left) ? .green.opacity(0.6) : selLeft == p.left ? accent.opacity(0.7) : GameColors.rim))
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
                let v = Verdict(ok: matchMistakes <= 1, feedback: matchMistakes == 0 ? L10n.tr("question.36061c6c", "全部正确！") : L10n.tr("question.4bb18883", "配错 {0} 次", matchMistakes))
                finishVerdict(v)
            }
        } else {
            matchMistakes += 1; wrongFlash = r; SFX.play(.wrong)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { wrongFlash = nil }
        }
    }

    // MARK: 判分

    func submit(_ answer: String, fromWordBank: Bool = false) {
        guard verdict == nil else { return }
        input = answer
        switch q.kind {
        case .translateZhJa, .translateJaZh, .errorFix:
            let normIn = JapaneseText.normalize(answer)
            let ref = q.reference.isEmpty ? (q.answers.first ?? "") : q.reference
            let exactRef = !ref.isEmpty && normIn == JapaneseText.normalize(ref)
            let exactBank = fromWordBank && (bankTiles.map { normIn == JapaneseText.normalize($0.answer.joined()) } ?? false)
            if exactRef || exactBank {
                finishVerdict(Verdict(ok: true, score: 100, feedback: L10n.tr("question.b9c29cae", "完全正确！")))
                return
            }
            if fromWordBank {
                let fb = ref.isEmpty
                    ? L10n.tr("question.wordBankWrong", "词块拼写不完全正确，请对照正确答案。")
                    : L10n.tr("questions.4d66f1cf", "正确答案：{0}", ref)
                finishVerdict(Verdict(ok: false, score: 0, feedback: fb, corrected: ref))
                return
            }
            finishVerdict(Checker.offlineTranslation(q, input: answer))
        default:
            finishVerdict(Checker.check(q, input: answer))
        }
    }

    func finishVerdict(_ v: Verdict) {
        if examMode { onFinish(v, input); return }
        var v = v
        if v.ok && showHint && !q.hint.isEmpty { v.assisted = true }   // 看了提示才答对：按“困难”记
        praise = (v.ok ? Praise.correct : Praise.wrong).randomElement()!
        hostLine = skippedAudio ? Line("了解！また今度な", L10n.tr("question.70e293c7", "了解！下次再练")) : (v.ok ? host.correct : host.wrong).randomElement()
        // 听力 / 听写题全程不让角色出声（只显示文字），免得和录音混在一起
        if let l = hostLine, q.kind != .listen, q.kind != .dictation {
            TownieVoice.shared.sayAfter(0.35, host, l, owner: q.id)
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
        input = L10n.tr("question.8b381916", "（查看了答案）")
        if q.kind == .reorder { picked = Array(q.chunks.indices) }
        if useWordBank, let b = bankTiles,
           [.input, .dictation, .translateZhJa, .translateJaZh, .errorFix].contains(q.kind) {
            var used: [Int] = []
            for part in b.answer { if let i = b.all.indices.first(where: { b.all[$0] == part && !used.contains($0) }) { used.append(i) } }
            picked = used
        }
        if q.kind == .match { matched = Set(q.pairs.map(\.left)) }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { verdict = Verdict(ok: false, feedback: L10n.tr("questions.4d66f1cf", "正确答案：{0}", q.answerText)) }
        if logsMistakes { UserStore.shared.logMistake(q, answer: L10n.tr("question.8b381916", "（查看了答案）"), revealed: true) }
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
                    Text(host.name).font(.caption.bold()).foregroundStyle(host.nameColor)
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
        if let bk = bookmarkableKey {
            BookmarkButton(itemKey: bk)
        }
        if !examMode && verdict == nil {
            Button { reveal() } label: { Label(compact ? L10n.tr("question.8784e21f", "答案") : L10n.tr("question.44060bb0", "显示答案"), systemImage: "eye") }
                .buttonStyle(.gameLink).foregroundStyle(.secondary)
                .help(L10n.tr("question.d9958f70", "直接看答案，本题记为答错"))
                .keyboardShortcut("e", modifiers: .command)
        }
        if !q.hint.isEmpty && verdict == nil {
            Button(showHint ? q.hint : L10n.tr("question.32eacc54", "💡 提示")) { showHint = true }.buttonStyle(.gameLink)
                .keyboardShortcut("/", modifiers: .command)
        }
    }

    // MARK: 反馈

    func feedback(_ v: Verdict) -> some View {
        let panelTint: Color = skippedAudio ? .secondary : v.ok ? accent : (revealed ? .orange : errorAccent)
        let textAccent: Color = skippedAudio ? .secondary : v.ok ? host.nameColor : (revealed ? .orange : errorAccent)
        let showAnswer = !v.ok && !revealed && !q.answerText.isEmpty && !v.feedback.contains(q.answerText)
        return VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    ZStack(alignment: .bottomTrailing) {
                        TownieAvatar(t: host, expr: hostExpr, size: 64)
                        ZStack {
                            Circle().fill(panelTint).frame(width: 24, height: 24)
                            Image(systemName: v.ok ? "checkmark" : revealed ? "eye.fill" : "xmark")
                                .font(.caption.weight(.heavy)).foregroundStyle(.white)
                        }
                        .overlay(Circle().stroke(GameColors.panel, lineWidth: 2))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        let line = revealed ? Line("答えはこちら", L10n.tr("question.cb263723", "答案在这里，记住它")) : (hostLine ?? Line(praise, ""))
                        Text(line.ja).font(.custom(Theme.jpFont, size: 22).bold()).foregroundStyle(textAccent)
                            .fixedSize(horizontal: false, vertical: true)
                        if !line.zh.isEmpty { Text("\(host.name)：\(line.zh)").font(.caption).foregroundStyle(.secondary) }
                        if showAnswer {
                            HStack(spacing: 4) {
                                Text(L10n.tr("question.b7674753", "正确答案：")).foregroundStyle(.secondary)
                                Text(q.answerText).font(.custom(Theme.jpFont, size: 18).bold()).textSelection(.enabled)
                            }
                        }
                    }
                    if let s = v.score { Pill(text: L10n.tr("common.scorePoints", "{0} 分", s), color: v.ok ? host.nameColor : (revealed ? .orange : errorAccent)) }
                    Spacer()
                }
                // 手机：继续按钮紧跟在结果下面，不用滚到底部
                if compact {
                    Button { onFinish(v, input) } label: { Text(v.ok ? L10n.tr("question.1fc1afc5", "继续") : L10n.tr("question.cb63c62e", "知道了")).frame(maxWidth: .infinity) }
                        .buttonStyle(ChunkyButtonStyle(color: panelTint))
                        .keyboardShortcut(.defaultAction)
                        .controlSize(.large)
                }
                if !v.feedback.isEmpty { Text(v.feedback).textSelection(.enabled) }
                if !v.corrected.isEmpty && v.corrected != input {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.tr("question.02583750", "建议：")).font(.callout).foregroundStyle(.secondary)
                        HStack(alignment: .bottom, spacing: 6) {
                            JPText(text: v.corrected, size: 17).layoutPriority(1)
                            SpeakButton(text: v.corrected, speaker: host.voiceSpeaker, voice: host.id)
                                .font(.title3)
                                .padding(.bottom, 1)
                        }
                    }
                }
                if !q.explanation.isEmpty {
                    Divider()
                    Text(q.explanation).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                }
                HStack(spacing: 10) {
                    if !v.ok && !revealed && !(useWordBank && !examMode && bankTiles != nil) && (q.kind == .translateZhJa || q.kind == .translateJaZh || q.kind == .errorFix || q.kind == .input) {
                        Button(L10n.tr("question.6f882978", "我的答案其实也对")) {
                            if logsMistakes { UserStore.shared.forgiveMistake(q) }
                            var nv = v; nv.ok = true; nv.assisted = true; onFinish(nv, input)
                        }.help(L10n.tr("question.ed0936ae", "自评为正确（用于说法不同或输入法差异）"))
                    }
                    let reported = reporter.isReported(itemKey: q.itemKey, title: q.title, prompt: q.prompt)
                    Button {
                        SFX.play(.tap)
                        showReport = true
                    } label: {
                        Label(reported ? L10n.tr("practice.c4565472", "已反馈 ✓") : L10n.tr("practice.ba020904", "题目有误？"), systemImage: reported ? "checkmark.circle" : "flag")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.gameLink)
                    .foregroundStyle(.secondary)
                    .disabled(reported)
                    .help(L10n.tr("question.6781aecb", "发现题目、读音、翻译或答案有误？点这里反馈"))
                    Spacer()
                    if !compact {
                        Button { onFinish(v, input) } label: { Text(v.ok ? L10n.tr("question.30bad715", "继续 ⏎") : L10n.tr("question.8c78df40", "知道了 ⏎")).frame(minWidth: 110) }
                            .buttonStyle(ChunkyButtonStyle(color: panelTint))
                            .keyboardShortcut(.defaultAction)
                    }
                }
                .controlSize(.large)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 16).fill(panelTint.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(panelTint.opacity(0.4), lineWidth: 2))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    func playAudio(slow: Bool = false) {
        played += 1
        speech.play(q.audio, seed: q.audioSeed, slow: slow, owner: q.id)
    }

    func skipListening() {
        speech.stop()
        Listening.snooze()
        SpeechService.shared.objectWillChange.send()
        LessonPlan.shared.invalidate()
        LessonPlan.shared.rebuildNow()
        skippedAudio = true
        finishVerdict(Verdict(ok: true, feedback: L10n.tr("question.f56e5f40", "已跳过。1 小时内不会再出语音题")))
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
        let w = (proposal.width.flatMap { $0.isFinite ? $0 : nil }) ?? 600
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let sz = fit(s, w)
            if x + sz.width > w + 0.5 && x > 0 {
                maxX = max(maxX, x - spacing)
                x = 0; y += rowH + spacing; rowH = 0
            }
            x += sz.width + spacing; rowH = max(rowH, sz.height)
        }
        if x > 0 { maxX = max(maxX, x - spacing) }
        return CGSize(width: min(w, ceil(maxX)), height: ceil(y + rowH))
    }
    func fit(_ s: LayoutSubview, _ w: CGFloat) -> CGSize {
        let sz = s.sizeThatFits(.unspecified)
        return sz.width > w ? s.sizeThatFits(ProposedViewSize(width: w, height: nil)) : sz
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = fit(s, bounds.width)
            if x + sz.width > bounds.maxX + 0.5 && x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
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
    @Environment(\.isCompact) private var compact
    @Environment(\.sceneAccent) private var envAccent
    private var accent: Color { envAccent ?? Theme.accent }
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
                            Text(L10n.tr("question.56819d44", "正在听…说完停一下会自动结束")).font(.callout.bold()).foregroundStyle(.red)
                            Waveform(levels: coach.levels).frame(height: 28)
                        case .scoring:
                            HStack { ProgressView().controlSize(.small); Text(L10n.tr("question.24f6e0bc", "{0}正在听你的发音…", host.name)).font(.callout) }
                        case .failed(let m):
                            Text(m).font(.callout).foregroundStyle(.orange)
                        case .idle:
                            Text(tries == 0 ? L10n.tr("question.80358d4d", "按下麦克风（空格键），大声读出上面的日语") : L10n.tr("question.2ff2d80a", "再试一次，或者点「就这样」提交")).font(.callout)
                            Text(L10n.tr("question.b2848a0e", "系统语音识别判分")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                if compact {
                    VStack(alignment: .leading, spacing: 10) {
                        WrapLayout(spacing: 12) {
                            Button { speech.speak(q.prompt, speaker: host.voiceSpeaker, voice: host.id, seed: q.prompt) } label: { Label(L10n.tr("question.dd037db5", "标准发音"), systemImage: "speaker.wave.2.fill").imageScale(.large) }
                            Button { speech.speak(q.prompt, speaker: host.voiceSpeaker, voice: host.id, seed: q.prompt, slow: true) } label: { Label(L10n.tr("question.a4187e69", "慢速"), systemImage: "tortoise.fill") }
                            if coach.hasRecording && coach.phase == .idle && result != nil {
                                Button { coach.playBack() } label: { Label(L10n.tr("question.3d53ad1e", "听自己的录音"), systemImage: "person.wave.2.fill") }
                            }
                        }
                        HStack(spacing: 16) {
                            if let r = result, !r.passed {
                                Button(L10n.tr("question.7c379e15", "就这样")) { submit(r) }
                            }
                            Spacer()
                            Button(L10n.tr("question.d1790206", "现在不方便说话")) { coach.cancel(); skip() }
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.gameLink)
                } else {
                    HStack(spacing: 14) {
                        Button { speech.speak(q.prompt, speaker: host.voiceSpeaker, voice: host.id, seed: q.prompt) } label: { Label(L10n.tr("question.dd037db5", "标准发音"), systemImage: "speaker.wave.2.fill").imageScale(.large) }
                        Button { speech.speak(q.prompt, speaker: host.voiceSpeaker, voice: host.id, seed: q.prompt, slow: true) } label: { Label(L10n.tr("question.a4187e69", "慢速"), systemImage: "tortoise.fill") }
                        if coach.hasRecording && coach.phase == .idle && result != nil {
                            Button { coach.playBack() } label: { Label(L10n.tr("question.3d53ad1e", "听自己的录音"), systemImage: "person.wave.2.fill") }
                        }
                        Spacer()
                        if let r = result, !r.passed {
                            Button(L10n.tr("question.7c379e15", "就这样")) { submit(r) }
                        }
                        Button(L10n.tr("question.d1790206", "现在不方便说话")) { coach.cancel(); skip() }
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.gameLink)
                }
            }
        }
        .onDisappear { coach.cancel() }
    }

    var micButton: some View {
        let rec = coach.phase == .recording
        return Button { toggle() } label: {
            ZStack {
                Circle().fill(rec ? Color.red : accent).frame(width: 72, height: 72)
                    .shadow(color: (rec ? Color.red : accent).opacity(0.5), radius: rec ? 14 * coach.level + 4 : 4)
                Circle().stroke(Color.red.opacity(0.35), lineWidth: 6).frame(width: 72, height: 72)
                    .scaleEffect(rec ? 1 + coach.level * 0.45 : 1).opacity(rec ? 1 : 0)
                Image(systemName: rec ? "stop.fill" : "mic.fill").font(.system(size: 30, weight: .bold)).foregroundStyle(.white)
            }
            .animation(.easeOut(duration: 0.08), value: coach.level)
        }
        .buttonStyle(.gamePlain)
        .disabled(coach.phase == .scoring)
        .keyboardShortcut(.space, modifiers: [])
        .help(rec ? L10n.tr("question.70d37514", "结束录音") : L10n.tr("question.e24ca9e4", "开始说"))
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
        done(Verdict(ok: r.passed, score: s, feedback: L10n.tr("question.074dfd4d", "你读的：{0}", r.recognized)))
    }

    func resultView(_ r: Assessment) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("question.1465bf33", "识别到：{0}", r.recognized)).font(.custom(Theme.jpFont, size: 18))
            HStack(spacing: 10) {
                scorePill(L10n.tr("question.a1bcc375", "综合"), r.pron)
                if !r.passed && !locked { Text(L10n.tr("question.c5b24713", "70 分及格，再来一次？")).font(.caption.bold()).foregroundStyle(.orange) }
            }
        }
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

/// 剧场模式下的逆转裁判风选项条
private struct TheaterChoiceBar: View {
    enum ChoiceState { case normal, correct, wrong, dimmed }
    let index: Int
    let text: String
    let accent: Color
    let state: ChoiceState
    let action: () -> Void
    @State private var hover = false

    private var badgeColor: Color {
        switch state {
        case .normal: return accent
        case .correct: return .green
        case .wrong: return .red
        case .dimmed: return .white.opacity(0.20)
        }
    }

    private var strokeColor: Color {
        switch state {
        case .normal: return hover ? .white : accent.opacity(0.78)
        case .correct: return .green
        case .wrong: return .red
        case .dimmed: return .white.opacity(0.14)
        }
    }

    private var fillColors: [Color] {
        switch state {
        case .normal:
            return hover
                ? [accent.opacity(0.88), Color(platform: Color.hex(0x1B2545)).opacity(0.95)]
                : [Color(platform: Color.hex(0x16203D)).opacity(0.94), Color(platform: Color.hex(0x0E152B)).opacity(0.96)]
        case .correct:
            return [Color.green.opacity(0.36), Color(platform: Color.hex(0x0E241C)).opacity(0.95)]
        case .wrong:
            return [Color.red.opacity(0.34), Color(platform: Color.hex(0x281016)).opacity(0.95)]
        case .dimmed:
            return [Color(platform: Color.hex(0x121930)).opacity(0.55), Color(platform: Color.hex(0x0B1020)).opacity(0.60)]
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                Text("\(index)")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(badgeColor))
                    .overlay(Circle().strokeBorder(.white.opacity(state == .dimmed ? 0.25 : 0.65), lineWidth: 1.2))

                Text(text)
                    .font(.custom(Theme.jpFont, size: 17).weight(.bold))
                    .foregroundStyle(.white.opacity(state == .dimmed ? 0.45 : 1))
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 4)

                switch state {
                case .normal:
                    Image(systemName: "play.fill")
                        .font(.system(size: 10.5, weight: .black))
                        .foregroundStyle(hover ? .white : accent)
                case .correct:
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.green)
                case .wrong:
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.red)
                case .dimmed:
                    EmptyView()
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: fillColors, startPoint: .leading, endPoint: .trailing))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(strokeColor, lineWidth: state == .normal && !hover ? 1.6 : 2.1)
            )
            .shadow(color: (hover && state == .normal ? accent : Color.black).opacity(hover && state == .normal ? 0.5 : 0.36), radius: hover && state == .normal ? 10 : 6, y: 3)
            .scaleEffect(hover && state == .normal ? 1.015 : 1.0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) { hover = inside }
        }
    }
}
