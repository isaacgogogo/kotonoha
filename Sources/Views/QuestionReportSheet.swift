import SwiftUI

/// 轻量级单题纠错弹窗：自动带入题目上下文，点选分类即可提交
struct QuestionReportSheet: View {
    let itemKey: String?
    let kind: String
    let title: String
    let skill: String
    let levelTag: String?
    let prompt: String
    let subPrompt: String
    let correctAnswer: String
    let userAnswer: String
    let choices: [String]
    let explanation: String
    let host: Townie
    let onClose: () -> Void

    @Environment(\.sceneAccent) private var envAccent
    @State private var category: QuestionIssueCategory = .translation
    @State private var note = ""
    @State private var submitting = false
    @State private var outcome: QuestionReporter.SubmitOutcome?

    private var accent: Color { envAccent ?? Theme.accent }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(L10n.tr("questionReportSheet.fac2047b", "反馈题目问题"), systemImage: "flag.fill")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(accent)
                Spacer()
                Button { onClose() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(GameColors.tile))
                }
                .buttonStyle(.gamePlain)
                .keyboardShortcut(.escape, modifiers: [])
            }

            if let outcome {
                submittedView(outcome)
            } else {
                formView
            }
        }
        .padding(20)
        .frame(maxWidth: 460)
        .background(GamePanelBackground(radius: 22))
        .fontDesign(.rounded)
        .tint(accent)
    }

    private var formView: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 自动附带的题目摘要，无需用户手动抄题
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(title).font(.caption.weight(.heavy)).foregroundStyle(accent)
                    if let levelTag, !levelTag.isEmpty { LevelPill(text: levelTag) }
                    Spacer()
                    Text(L10n.tr("questionReportSheet.02442811", "已自动附带题干与答案")).font(.caption2).foregroundStyle(.secondary)
                }
                Text(prompt)
                    .font(.custom(Theme.jpFont, size: 15).weight(.semibold))
                    .foregroundStyle(GameColors.ink)
                    .lineLimit(2)
                if !correctAnswer.isEmpty {
                    Text(L10n.tr("questionReportSheet.f055b14c", "参考答案：{0}", correctAnswer))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile))

            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("questionReportSheet.b7c588c4", "问题类型")).font(.callout.weight(.bold))
                WrapLayout(spacing: 8) {
                    ForEach(QuestionIssueCategory.allCases) { item in
                        let selected = category == item
                        Button {
                            SFX.play(.tap)
                            category = item
                        } label: {
                            Label(item.label, systemImage: item.icon)
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(selected ? Color.white : GameColors.ink.opacity(0.85))
                                .padding(.horizontal, 11).padding(.vertical, 7)
                                .background(Capsule().fill(selected ? accent : GameColors.tile))
                                .overlay(Capsule().strokeBorder(selected ? accent : GameColors.rim, lineWidth: 1.2))
                        }
                        .buttonStyle(.gamePlain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.tr("questionReportSheet.e887ad4d", "补充说明（可选）")).font(.callout.weight(.bold))
                TextField(L10n.tr("questionReportSheet.9c547283", "比如：这里也可以翻译成… / 读音应该是…"), text: $note, axis: .vertical)
                    .lineLimit(2...4)
                    .textFieldStyle(GameTextFieldStyle())
                    .font(.callout)
            }

            HStack {
                Button(L10n.tr("drill.4d0b4688", "取消")) { onClose() }
                    .buttonStyle(.gameSecondary)
                Spacer()
                Button {
                    submit()
                } label: {
                    if submitting {
                        ProgressView().controlSize(.small).frame(minWidth: 86)
                    } else {
                        Label(L10n.tr("questionReportSheet.587d5249", "提交反馈"), systemImage: "paperplane.fill").frame(minWidth: 100)
                    }
                }
                .buttonStyle(.game)
                .tint(accent)
                .disabled(submitting)
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func submittedView(_ outcome: QuestionReporter.SubmitOutcome) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                TownieAvatar(t: host, expr: .happy, size: 68)
                VStack(alignment: .leading, spacing: 4) {
                    Text("教えてくれてありがとう！")
                        .font(.custom(Theme.jpFont, size: 17).weight(.heavy))
                        .foregroundStyle(host.nameColor)
                    Text(outcome == .uploaded
                         ? L10n.tr("questionReportSheet.3801f011", "已收到你的纠错反馈，我们会尽快核对并修正这道题。")
                         : L10n.tr("questionReportSheet.53cd3436", "已为你暂存这条反馈，网络与 iCloud 就绪后会自动上传。"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GameColors.tile))

            Button(L10n.tr("library.33246f6a", "完成")) { onClose() }
                .buttonStyle(.game)
                .tint(accent)
                .frame(maxWidth: .infinity)
                .keyboardShortcut(.defaultAction)
        }
    }

    private func submit() {
        guard !submitting else { return }
        submitting = true
        let payload = QuestionReportPayload.make(
            itemKey: itemKey,
            kind: kind,
            title: title,
            skill: skill,
            levelTag: levelTag,
            prompt: prompt,
            subPrompt: subPrompt,
            correctAnswer: correctAnswer,
            userAnswer: userAnswer,
            choices: choices,
            explanation: explanation,
            category: category,
            note: note
        )
        Task { @MainActor in
            let res = await QuestionReporter.shared.submit(payload)
            SFX.play(.coin)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                submitting = false
                outcome = res
            }
        }
    }
}
