import SwiftUI

/// 阅读任务：计时阅读 → 理解题 → 原文证据定位 →（可选）一句话摘要
struct ReadingStepView: View {
    let passage: ReadingPassage
    var withSummary = false
    var examMode = false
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
        .onAppear { startRead = Date() }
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
            ForEach(Array(q.choices.enumerated()), id: \.offset) { i, c in
                Button {
                    guard picked == nil else { return }
                    picked = i
                    if i == q.answer { correct += 1; SFX.correct() } else { SFX.wrong(); logMistake(q, c) }
                    let h = envHost ?? Cast.shizuku
                    hostLine = (i == q.answer ? h.correct : h.wrong).randomElement()
                    if let l = hostLine { TownieVoice.shared.say(h, l) }
                    if q.evidence != nil && i == q.answer { awaitingEvidence = true }
                } label: {
                    HStack {
                        Text("\(i + 1)").font(.caption.bold())
                        Text(c).font(.custom(Theme.jpFont, size: 17)).multilineTextAlignment(.leading)
                        Spacer()
                        if picked != nil && i == q.answer { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                        if picked == i && i != q.answer { Image(systemName: "xmark.circle.fill").foregroundStyle(.red) }
                    }
                    .padding(12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TileButtonStyle(
                    fill: picked == nil ? Color(nsColor: .controlBackgroundColor) : i == q.answer ? .green.opacity(0.22) : picked == i ? .red.opacity(0.2) : Color(nsColor: .controlBackgroundColor).opacity(0.5),
                    edge: picked == nil ? Color.primary.opacity(0.18) : i == q.answer ? .green.opacity(0.7) : picked == i ? .red.opacity(0.7) : Color.primary.opacity(0.08),
                    stroke: picked == nil ? Color.primary.opacity(0.15) : i == q.answer ? .green.opacity(0.7) : picked == i ? .red.opacity(0.7) : Color.primary.opacity(0.08)))
                .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: [])
            }
            if picked == nil && !examMode {
                HStack {
                    Spacer()
                    Button { picked = -1; logMistake(q, "（查看了答案）", revealed: true) } label: { Label("显示答案", systemImage: "eye") }
                        .buttonStyle(.borderless).foregroundStyle(.secondary).help("直接看答案，本题记为答错")
                }
            }
            if awaitingEvidence {
                HStack {
                    Text("🔍 答对了！再在原文中点出作为依据的句子").foregroundStyle(Theme.gold)
                    Spacer()
                    Button("确认依据") {
                        if evidencePick == q.evidence { evidenceCorrect += 1; SFX.correct() }
                        awaitingEvidence = false
                    }.disabled(evidencePick == nil).buttonStyle(ChunkyButtonStyle(color: evidencePick == nil ? .gray : Theme.gold))
                }
            } else if picked != nil {
                CardBox {
                    VStack(alignment: .leading, spacing: 6) {
                        if let l = hostLine {
                            TownieSays(t: envHost ?? Cast.shizuku, expr: picked == q.answer ? .happy : .sad, line: l, size: 48)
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

    func logMistake(_ rq: ReadingQuestion, _ ans: String, revealed: Bool = false) {
        guard !examMode, rq.choices.indices.contains(rq.answer) else { return }
        let q = Question(kind: .choice, skill: .reading, title: "阅读：\(passage.title)", prompt: rq.q, subPrompt: passage.text,
                         choices: rq.choices, answers: [rq.choices[rq.answer]], explanation: rq.explain)
        UserStore.shared.logMistake(q, answer: ans, revealed: revealed)
    }

    func advance() {
        if qi + 1 < passage.questions.count {
            qi += 1; picked = nil; evidencePick = nil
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
