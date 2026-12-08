import SwiftUI

/// 阅读任务：计时阅读 → 理解题 → 原文证据定位 →（可选）一句话摘要
struct ReadingStepView: View {
    let passage: ReadingPassage
    var withSummary = false
    var examMode = false
    /// 模考：每道小题交上去时回报（题目、选了哪个），交卷后看解析用
    var onExamAnswer: ((ReadingQuestion, Int?) -> Void)? = nil
    let done: (Int, Int, Double) -> Void

    @EnvironmentObject var ai: ClaudeService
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
    @State private var lookupText = ""
    @State private var summary = ""
    @State private var summaryFeedback = ""
    @State private var grading = false
    /// 每道题选项的显示顺序（打乱，避免答案总在同一个位置）
    @State private var order: [[Int]] = []
    /// 模考时当前选中的选项（可以改，不显示对错）
    @State private var examPick: Int?

    var sentences: [String] { passage.sentences }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Pill(text: passage.kind, color: Theme.matcha)
                LevelPill(level: passage.jlpt)
                Text(passage.title).font(.title2.bold())
                Spacer()
                if phase == 0 {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text("⏱ \(Int(Date().timeIntervalSince(startRead)))s").monospacedDigit().foregroundStyle(.secondary)
                    }
                } else {
                    Text(String(format: "阅读速度 %.0f 字/分", cpm)).foregroundStyle(cpm >= 400 ? .green : .secondary)
                }
            }
            passageView
            if phase == 0 {
                HStack {
                    Text("点击句子可查看读音和翻译。读完后点击右侧按钮开始答题。").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("读完了 ⏎") {
                        let secs = max(5, Date().timeIntervalSince(startRead))
                        cpm = Double(JapaneseText.charCount(passage.text)) / secs * 60
                        lookup = nil
                        phase = passage.questions.isEmpty ? (withSummary ? 2 : 3) : 1
                        if phase == 3 { finish() }
                    }
                    .buttonStyle(ChunkyButtonStyle(color: Theme.matcha)).keyboardShortcut(.defaultAction)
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
                        Button { tapSentence(i) } label: {
                            Text(s)
                                .font(.custom(Theme.jpFont, size: 19))
                                .foregroundStyle(.primary)
                                .lineSpacing(8)
                                .padding(.vertical, 3).padding(.horizontal, 1)
                                .background(RoundedRectangle(cornerRadius: 4).fill(bg(i)))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                if let l = lookup, phase == 0 || awaitingEvidence == false {
                    Divider().padding(.vertical, 6)
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(JapaneseText.reading(of: sentences[l])).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                            if !lookupText.isEmpty { Text(lookupText).font(.callout).textSelection(.enabled) }
                        }
                        Spacer()
                        SpeakButton(text: sentences[l])
                        if ai.available && lookupText.isEmpty {
                            Button("AI 翻译") {
                                Task { lookupText = (try? await ai.translateSentence(sentences[l])) ?? "（失败）" }
                            }
                        }
                    }
                }
            }
        }
    }

    func bg(_ i: Int) -> Color {
        if awaitingEvidence, evidencePick == i { return Theme.gold.opacity(0.35) }
        if picked != nil && !awaitingEvidence, let ev = passage.questions[safe: qi]?.evidence, ev == i, phase == 1 { return Color.green.opacity(0.25) }
        if lookup == i && phase == 0 { return Theme.matcha.opacity(0.18) }
        return .clear
    }

    func tapSentence(_ i: Int) {
        if awaitingEvidence {
            evidencePick = i
        } else if phase == 0 {
            lookup = i; lookupText = ""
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
                    Text("模考中不显示对错，交卷后统一出成绩").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(qi + 1 < passage.questions.count ? "下一题 ⏎" : "完成 ⏎") { advance() }
                        .buttonStyle(ChunkyButtonStyle(color: examPick == nil ? .gray : Theme.matcha))
                        .disabled(examPick == nil)
                        .keyboardShortcut(.defaultAction)
                }
            } else if picked == nil {
                HStack {
                    Spacer()
                    Button { reveal() } label: { Label("显示答案", systemImage: "eye") }
                        .buttonStyle(.borderless).foregroundStyle(.secondary).help("直接看答案，本题记为答错")
                }
            }
            if !examMode, awaitingEvidence {
                HStack {
                    Text("🔍 答对了！再在原文中点出作为依据的句子").foregroundStyle(Theme.gold)
                    Spacer()
                    Button("确认依据") {
                        if evidencePick == passage.questions[qi].evidence { evidenceCorrect += 1; SFX.correct() }
                        awaitingEvidence = false
                    }.disabled(evidencePick == nil).buttonStyle(ChunkyButtonStyle(color: evidencePick == nil ? .gray : Theme.gold))
                }
            } else if !examMode, let p = picked {
                CardBox {
                    VStack(alignment: .leading, spacing: 6) {
                        // 对错、角色台词都由同一个 pickedRight 决定，不会互相矛盾
                        let right = p == q.answer
                        Label(right ? "正解！答对了" : p == -1 ? "已显示答案（记为答错）" : "不正解…正确答案是：\(q.choices[safe: q.answer] ?? "")",
                              systemImage: right ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.headline).foregroundStyle(right ? .green : .red)
                        if let l = hostLine {
                            TownieSays(t: envHost ?? Cast.shizuku, expr: right ? .happy : .sad, line: l, size: 48)
                        }
                        if let e = q.evidence, evidencePick != nil {
                            Text(evidencePick == e ? "✅ 依据找对了！" : "依据句是绿色高亮的那句").font(.callout.bold())
                        }
                        Text(q.explain).font(.callout).foregroundStyle(.secondary)
                        HStack {
                            Spacer()
                            Button(qi + 1 < passage.questions.count ? "下一题 ⏎" : "完成 ⏎") { advance() }
                                .buttonStyle(ChunkyButtonStyle(color: Theme.matcha)).keyboardShortcut(.defaultAction)
                        }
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
        let fill: Color = show ? (isAns ? .green.opacity(0.22) : selected ? .red.opacity(0.2) : Color(nsColor: .controlBackgroundColor).opacity(0.5))
            : selected ? Color.blue.opacity(0.18) : Color(nsColor: .controlBackgroundColor)
        let edge: Color = show ? (isAns ? .green.opacity(0.7) : selected ? .red.opacity(0.7) : Color.primary.opacity(0.08))
            : selected ? .blue.opacity(0.7) : Color.primary.opacity(0.18)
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
        logMistake(passage.questions[qi], "（查看了答案）", revealed: true)
    }

    func logMistake(_ rq: ReadingQuestion, _ ans: String, revealed: Bool = false) {
        guard !examMode, rq.choices.indices.contains(rq.answer) else { return }
        let q = Question(kind: .choice, skill: .reading, title: "阅读：\(passage.title)", prompt: rq.q, subPrompt: passage.text,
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
            Text("✏️ 用一句话（30 字以内）概括文章主旨（中文或日语）").font(.headline)
            TextField("这篇文章主要说……", text: $summary, axis: .vertical).lineLimit(2...3).textFieldStyle(.roundedBorder)
            if !summaryFeedback.isEmpty { Text(summaryFeedback).font(.callout) }
            HStack {
                if grading { ProgressView().controlSize(.small) }
                Spacer()
                if summaryFeedback.isEmpty {
                    Button("提交") { gradeSummary() }.buttonStyle(.borderedProminent).disabled(summary.isEmpty || grading)
                } else {
                    Button("完成 ⏎") { finish() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    func gradeSummary() {
        guard ai.available else {
            summaryFeedback = "参考主旨：\(passage.summaryHint)"
            return
        }
        grading = true
        Task {
            let r = try? await ai.send(system: ClaudeService.tutorSystem, messages: [["role": "user", "content": "文章：\n\(passage.text)\n\n参考主旨：\(passage.summaryHint)\n学生的一句话摘要：\(summary)\n\n请用中文在 60 字内评价学生是否抓住了主旨，并给出 0–10 分。"]])
            summaryFeedback = r ?? "参考主旨：\(passage.summaryHint)"
            grading = false
        }
    }

    func finish() {
        phase = 3
        done(correct, passage.questions.count, cpm)
    }
}
