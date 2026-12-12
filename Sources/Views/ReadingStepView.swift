import SwiftUI

/// 阅读任务：计时阅读 → 理解题 → 原文证据定位 →（可选）一句话摘要
struct ReadingStepView: View {
    let passage: ReadingPassage
    var withSummary = false
    var examMode = false
    /// 模考：每道小题交上去时回报（题目、选了哪个），交卷后看解析用
    var onExamAnswer: ((ReadingQuestion, Int?) -> Void)? = nil
    let done: (Int, Int, Double) -> Void

    @EnvironmentObject var speech: SpeechService
    @Environment(\.host) private var envHost
    @State private var hostLine: Line?
    @State private var phase = 0             // 0 阅读 1 答题 2 摘要 3 完成
    @State private var startRead = Date()
    @State private var cpm: Double = 0
    @State private var qi = 0
    @State private var picked: Int?
    @State private var evidencePick: Int?
    @State private var awaitingEvidence = false
    @State private var correct = 0
    @State private var evidenceCorrect = 0
    @State private var lookup: Int?
    @State private var summary = ""
    @State private var summaryFeedback = ""
    /// 每道题选项的显示顺序（打乱，避免答案总在同一个位置）
    @State private var order: [[Int]] = []
    /// 模考时当前选中的选项（可以改，不显示对错）
    @State private var examPick: Int?

    var sentences: [String] { passage.sentences }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Pill(text: passage.displayKind)
                LevelPill(level: passage.jlpt)
                Text(passage.title).font(.title2.bold())
                Spacer()
                if phase == 0 {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text("⏱ \(Int(Date().timeIntervalSince(startRead)))s").monospacedDigit().foregroundStyle(.secondary)
                    }
                } else {
                    Text(String(format: L10n.tr("readingStep.ba561925", "阅读速度 %.0f 字/分"), cpm)).foregroundStyle(cpm >= 400 ? .green : .secondary)
                }
            }
            passageView
            if phase == 0 {
                HStack {
                    Text(L10n.tr("readingStep.57f4b0a7", "点击句子可标出假名并朗读。读完后点击右侧按钮开始答题。")).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(L10n.tr("readingStep.974b9601", "读完了 ⏎")) {
                        let secs = max(5, Date().timeIntervalSince(startRead))
                        cpm = Double(JapaneseText.charCount(passage.text)) / secs * 60
                        lookup = nil
                        phase = passage.questions.isEmpty ? (withSummary ? 2 : 3) : 1
                        if phase == 3 { finish() }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: Theme.accent)).keyboardShortcut(.defaultAction)
                }
            } else if phase == 1 {
                questionView
            } else if phase == 2 {
                summaryView
            }
        }
        .onAppear {
            startRead = Date()
            if order.isEmpty { order = passage.questions.map { Array($0.choices.indices).shuffled() } }
        }
    }

    var passageView: some View {
        CardBox(padding: 20) {
            VStack(alignment: .leading, spacing: 4) {
                WrapLayout(spacing: 0) {
                    ForEach(Array(sentences.enumerated()), id: \.offset) { i, s in
                        let showRuby = lookup == i && (phase == 0 || !awaitingEvidence)
                        Button { tapSentence(i) } label: {
                            Group {
                                if showRuby {
                                    JPText(text: s, size: 19, furigana: true, forceAllFurigana: true)
                                } else {
                                    Text(s)
                                        .font(.custom(Theme.jpFont, size: 19))
                                        .lineSpacing(8)
                                }
                            }
                            .foregroundStyle(.primary)
                            .padding(.vertical, 3).padding(.horizontal, 1)
                            .background(RoundedRectangle(cornerRadius: 4).fill(bg(i)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.gamePlain)
                    }
                }
                if let l = lookup, (phase == 0 || !awaitingEvidence), UserStore.shared.state.settings.voiceOn {
                    let npc = envHost ?? Cast.host(scene: passage.week)
                    Divider().padding(.vertical, 6)
                    HStack(alignment: .center) {
                        Spacer()
                        SpeakButton(text: sentences[l], speaker: npc.voiceSpeaker, voice: npc.id)
                    }
                }
            }
        }
    }

    func bg(_ i: Int) -> Color {
        if awaitingEvidence, evidencePick == i { return Theme.gold.opacity(0.35) }
        if picked != nil && !awaitingEvidence, let ev = passage.questions[safe: qi]?.evidence, ev == i, phase == 1 { return Color.green.opacity(0.25) }
        if lookup == i && phase == 0 { return Theme.accent.opacity(0.18) }
        return .clear
    }

    func tapSentence(_ i: Int) {
        if awaitingEvidence {
            evidencePick = i
        } else if phase == 0 {
            lookup = (lookup == i) ? nil : i
        }
    }

    // MARK: 答题

    @ViewBuilder var questionView: some View {
        let q = passage.questions[qi]
        VStack(alignment: .leading, spacing: 10) {
            Text("問\(qi + 1)　\(q.q)").font(.custom(Theme.jpFont, size: 19).bold())
            // id 带上题号：换题时整组按钮重建，不会沿用上一题的点击处理
            ForEach(Array((order[safe: qi] ?? Array(q.choices.indices)).enumerated()), id: \.element) { pos, i in
                choiceButton(q, pos: pos, i: i)
            }
            .id(qi)
            if examMode {
                // 模考：只选不判，选好了进入下一题，可以改选；对错在交卷后统一看
                HStack {
                    Text(L10n.tr("readingStep.30acf6be", "模考中不显示对错，交卷后统一出成绩")).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(qi + 1 < passage.questions.count ? L10n.tr("readingStep.88d756e4", "下一题 ⏎") : L10n.tr("readingStep.31e8e669", "完成 ⏎")) { advance() }
                        .buttonStyle(ChunkyButtonStyle(color: examPick == nil ? .gray : Theme.accent))
                        .disabled(examPick == nil)
                        .keyboardShortcut(.defaultAction)
                }
            } else if picked == nil {
                HStack {
                    Spacer()
                    Button { reveal() } label: { Label(L10n.tr("question.44060bb0", "显示答案"), systemImage: "eye") }
                        .buttonStyle(.gameLink).foregroundStyle(.secondary).help(L10n.tr("question.d9958f70", "直接看答案，本题记为答错"))
                }
            }
            if !examMode, awaitingEvidence {
                HStack {
                    Text(L10n.tr("readingStep.c114cc52", "🔍 答对了！再在原文中点出作为依据的句子")).foregroundStyle(Theme.gold)
                    Spacer()
                    Button(L10n.tr("readingStep.9f59129c", "确认依据")) {
                        if evidencePick == passage.questions[qi].evidence { evidenceCorrect += 1; SFX.correct() }
                        awaitingEvidence = false
                    }.disabled(evidencePick == nil).buttonStyle(ChunkyButtonStyle(color: evidencePick == nil ? .gray : Theme.gold))
                }
            } else if !examMode, let p = picked {
                CardBox {
                    VStack(alignment: .leading, spacing: 6) {
                        // 对错、角色台词都由同一个 pickedRight 决定，不会互相矛盾
                        let right = p == q.answer
                        HStack(alignment: .center, spacing: 8) {
                            Label(right ? L10n.tr("readingStep.a95d9e06", "正解！答对了") : p == -1 ? L10n.tr("readingStep.9a4007ee", "已显示答案（记为答错）") : L10n.tr("readingStep.4f14fe59", "不正解…正确答案是：{0}", q.choices[safe: q.answer] ?? ""),
                                  systemImage: right ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.headline).foregroundStyle(right ? .green : .red)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            Button(qi + 1 < passage.questions.count ? L10n.tr("readingStep.88d756e4", "下一题 ⏎") : L10n.tr("readingStep.31e8e669", "完成 ⏎")) { advance() }
                                .buttonStyle(ChunkyButtonStyle(color: Theme.accent)).keyboardShortcut(.defaultAction)
                                .fixedSize()
                        }
                        if let l = hostLine {
                            TownieSays(t: envHost ?? Cast.shizuku, expr: right ? .happy : .sad, line: l, size: 48)
                        }
                        if let e = q.evidence, evidencePick != nil {
                            Text(evidencePick == e ? L10n.tr("readingStep.d6d86554", "✅ 依据找对了！") : L10n.tr("readingStep.693706c5", "依据句是绿色高亮的那句")).font(.callout.bold())
                        }
                        Text(q.explain).font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    func choiceButton(_ q: ReadingQuestion, pos: Int, i: Int) -> some View {
        let c = q.choices[i]
        let selected = examMode ? examPick == i : picked == i
        let show = !examMode && picked != nil          // 练习模式答完才显示对错
        let isAns = i == q.answer
        let fill: Color = show ? (isAns ? .green.opacity(0.22) : selected ? .red.opacity(0.2) : GameColors.tile.opacity(0.5))
            : selected ? Theme.accent.opacity(0.18) : GameColors.tile
        let edge: Color = show ? (isAns ? .green.opacity(0.7) : selected ? .red.opacity(0.7) : Color.primary.opacity(0.08))
            : selected ? Theme.accent.opacity(0.7) : GameColors.edge
        return Button { pick(i) } label: {
            HStack {
                Text("\(pos + 1)").font(.caption.bold())
                Text(c).font(.custom(Theme.jpFont, size: 17)).multilineTextAlignment(.leading)
                Spacer()
                if show && isAns { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                if show && selected && !isAns { Image(systemName: "xmark.circle.fill").foregroundStyle(.red) }
            }
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(TileButtonStyle(fill: fill, edge: edge, stroke: edge))
        .keyboardShortcut(KeyEquivalent(Character("\(pos + 1)")), modifiers: [])
    }

    /// 选了第 i 个选项：一律按“当前这道题”判，不用按钮创建时记下的旧题
    func pick(_ i: Int) {
        let q = passage.questions[qi]
        if examMode { examPick = i; SFX.play(.tap); return }
        guard picked == nil else { return }
        picked = i
        let right = i == q.answer
        if right { correct += 1; SFX.correct() } else { SFX.wrong(); logMistake(q, q.choices[i]) }
        let h = envHost ?? Cast.shizuku
        hostLine = (right ? h.correct : h.wrong).randomElement()
        if let l = hostLine { TownieVoice.shared.say(h, l) }
        if q.evidence != nil && right { awaitingEvidence = true }
    }

    func reveal() {
        guard picked == nil else { return }
        picked = -1; hostLine = nil
        logMistake(passage.questions[qi], L10n.tr("question.8b381916", "（查看了答案）"), revealed: true)
    }

    func logMistake(_ rq: ReadingQuestion, _ ans: String, revealed: Bool = false) {
        guard !examMode, rq.choices.indices.contains(rq.answer) else { return }
        let q = Question(kind: .choice, skill: .reading, title: L10n.tr("readingStep.8e1ee191", "阅读：{0}", passage.title), prompt: rq.q, subPrompt: passage.text,
                         choices: rq.choices, answers: [rq.choices[rq.answer]], explanation: rq.explain)
        UserStore.shared.logMistake(q, answer: ans, revealed: revealed)
    }

    func advance() {
        if examMode {   // 模考：交卷时才算分
            if examPick == passage.questions[qi].answer { correct += 1 }
            onExamAnswer?(passage.questions[qi], examPick)
            examPick = nil
        }
        if qi + 1 < passage.questions.count {
            qi += 1; picked = nil; evidencePick = nil; hostLine = nil; awaitingEvidence = false
        } else if withSummary {
            phase = 2
        } else { finish() }
    }

    // MARK: 摘要

    var summaryView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("readingStep.1a1286df", "✏️ 用一句话（30 字以内）概括文章主旨（中文或日语）")).font(.headline)
            TextField(L10n.tr("readingStep.2ec9ed10", "这篇文章主要说……"), text: $summary, axis: .vertical).lineLimit(2...3).textFieldStyle(GameTextFieldStyle())
            if !summaryFeedback.isEmpty { Text(summaryFeedback).font(.callout) }
            HStack {
                Spacer()
                if summaryFeedback.isEmpty {
                    Button(L10n.tr("question.09cbc97a", "提交")) { summaryFeedback = L10n.tr("readingStep.94a77b26", "参考主旨：{0}", passage.summaryHint) }.buttonStyle(.game).disabled(summary.isEmpty)
                } else {
                    Button(L10n.tr("readingStep.31e8e669", "完成 ⏎")) { finish() }.buttonStyle(.game).keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    func finish() {
        phase = 3
        done(correct, passage.questions.count, cpm)
    }
}
