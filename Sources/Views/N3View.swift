import SwiftUI

/// N3 补强：单独一条学习线（新内容、题型专项、整套模考）
struct N3View: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var speech: SpeechService
    @State private var running: MockRunner.Exam?
    @State private var showVoiceAlert = false
    @State private var pendingDrill: N3Type?

    var body: some View {
        let pack = ContentLibrary.shared.n3
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack { PageTitle(.n3, "N3 模考・補強"); LevelPill(level: 3) }
                    Text("把 N3 的词汇、汉字、语法补扎实。这里学过的内容也会进入每日复习；每日课程的新内容仍按 N2 进度安排。")
                        .foregroundStyle(.secondary)
                }
                if pack.vocab.isEmpty && pack.grammar.isEmpty {
                    CardBox { Text("没有找到 N3 内容文件。").foregroundStyle(.secondary) }
                } else {
                    progressRow
                    lessonCard
                    ForEach([N3Type.Section.moji, .bunpou, .dokkai, .choukai], id: \.rawValue) { sec in
                        drillSection(sec)
                    }
                    mockCard
                    Text("在「词汇本」「语法辞典」「汉字卡牌」「阅读训练」「听力训练」里选 N3，可以浏览全部 N3 内容。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .pagePadding()
            .frame(maxWidth: 980, alignment: .leading)
        }
        .sessionCover(item: $running) { e in
            MockRunner(exam: e) { rec in
                if let rec {
                    store.update {
                        $0.mocks.append(rec)
                        if let p = rec.paper { let k = MockRecord.paperKey(p, level: 3); $0.paperResults[k] = max($0.paperResults[k] ?? 0, rec.total) }
                    }
                }
                running = nil
            }.sheetMinFrame(minWidth: 860, minHeight: 680)
        }
        .alert("语音已关闭", isPresented: $showVoiceAlert) {
            Button("开启语音并开始") {
                store.update { $0.settings.voiceOn = true }
                SpeechService.shared.objectWillChange.send()
                LessonPlan.shared.invalidate()
                LessonPlan.shared.rebuildNow()
                if let t = pendingDrill {
                    pendingDrill = nil
                    router.start(.practice("n3-\(t.rawValue)"), "N3 · \(t.title)") { N3.drill(t, count: N3.defaultCount(t)) }
                }
            }
            Button("取消", role: .cancel) { pendingDrill = nil }
        } message: {
            Text("当前处于静音模式，进行听力训练需要先开启语音开关。")
        }
    }

    // MARK: 进度

    var progressRow: some View {
        let p = N3.progress
        return HStack(spacing: 12) {
            bar("词汇", p.vocab, Theme.accent)
            bar("汉字", p.kanji, .orange)
            bar("语法", p.grammar, Theme.indigo)
        }
    }

    func bar(_ t: String, _ v: (Int, Int), _ c: Color) -> some View {
        CardBox {
            VStack(alignment: .leading, spacing: 6) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text(t).font(.headline)
                        Spacer()
                        Text("\(v.0)/\(v.1)").monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t).font(.headline)
                        Text("\(v.0)/\(v.1)").font(.caption).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                ProgressView(value: Double(v.0), total: Double(max(1, v.1))).tint(c)
            }
        }
    }

    // MARK: 今日 N3 课

    var lessonCard: some View {
        let p = N3.progress
        let left = (p.vocab.1 - p.vocab.0) + (p.kanji.1 - p.kanji.0) + (p.grammar.1 - p.grammar.0)
        return CardBox {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("📗 学一课 N3 新内容").font(.headline)
                    Text(left == 0 ? "N3 新内容都学完了，用下面的题型专项和模考巩固吧。"
                                   : "新词 15 个 · 汉字 4 个 · 语法 3 条，学完马上练。还剩 \(left) 个知识点。")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("开始") {
                    router.start(.practice("n3"), "N3 新内容") { N3.lesson() }
                }.buttonStyle(.game).tint(.teal).controlSize(.large).disabled(left == 0)
            }
        }
    }

    // MARK: 题型专项

    func drillSection(_ sec: N3Type.Section) -> some View {
        let types = N3Type.allCases.filter { $0.section == sec }
        let voiceOn = store.state.settings.voiceOn
        return VStack(alignment: .leading, spacing: 8) {
            Text(sec == .moji ? "言語知識（文字・語彙）" : sec == .bunpou ? "言語知識（文法）" : sec.rawValue).font(.title3.bold())
            if sec == .choukai && !voiceOn {
                Text("当前已关闭语音，开启主界面顶部的语音开关后可进行听力训练。").font(.caption).foregroundStyle(.orange)
            } else if sec == .choukai && !speech.hasVoiceSource {
                Text("听力需要自然人声，请先在设置 → 语音里配置。").font(.caption).foregroundStyle(.orange)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(200)), spacing: 10)], spacing: 10) {
                ForEach(types) { t in
                    let n = N3.available(t)
                    let muted = t.needsVoice && speech.hasVoiceSource && !voiceOn
                    Button {
                        if muted {
                            pendingDrill = t
                            showVoiceAlert = true
                        } else {
                            router.start(.practice("n3-\(t.rawValue)"), "N3 · \(t.title)") { N3.drill(t, count: N3.defaultCount(t)) }
                        }
                    } label: {
                        CardBox(padding: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(t.title).font(.headline)
                                Text(t.detail).font(.caption).foregroundStyle(.secondary)
                                Text(n == 0 ? "暂无题目" : "题库 \(n)").font(.caption2).foregroundStyle(.tertiary)
                            }
                        }
                        .opacity(muted ? 0.6 : 1)
                    }
                    .buttonStyle(.gamePlain)
                    .disabled(n == 0 || (t.needsVoice && !speech.hasVoiceSource))
                }
            }
        }
    }

    // MARK: 模考

    var mockCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("📝 N3 整套仿真试卷").font(.title3.bold())
                Text("按 N3 官方题型编排，每回题目固定、互不重复。合格线：总分 ≥ 95 且每科 ≥ 19。").font(.callout).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                ForEach(1...N3Mock.count, id: \.self) { n in
                    let best = store.state.paperResults[MockRecord.paperKey(n, level: 3)]
                    Button { router.load("正在生成 N3 第\(n)回试卷…", build: { N3Mock.build(n) }) { running = $0 } } label: {
                        VStack(spacing: 4) {
                            Text("第\(n)回").font(.headline)
                            if let best {
                                Text("最佳 \(best)/180").font(.caption).monospacedDigit().foregroundStyle(best >= 95 ? .green : .orange)
                            } else {
                                Text("未作答").font(.caption).foregroundStyle(.secondary)
                            }
                        }.frame(maxWidth: .infinity).padding(.vertical, 8)
                    }.buttonStyle(.gameSecondary)
                }
            }
            Text("※ 均为原创题：文字・語彙（漢字読み・表記・文脈規定・言い換え類義・用法）/ 文法（文法形式・文の組み立て・文章の文法）/ 読解（短文・中文・長文・情報検索）/ 聴解（課題理解・ポイント理解・概要理解・発話表現・即時応答）。未配置自然语音时跳过聴解，总分按另两科折算。")
                .font(.caption).foregroundStyle(.secondary)
            let recs = store.state.mocks.filter { $0.jlpt == 3 }.suffix(5).reversed()
            ForEach(Array(recs.enumerated()), id: \.offset) { _, m in
                HStack {
                    Text(m.date.formatted(date: .abbreviated, time: .shortened)).font(.callout)
                    if let p = m.paper { Pill(text: "第\(p)回", color: .teal) }
                    Spacer()
                    Text("言語 \(m.language) · 読解 \(m.reading) · 聴解 \(m.skipped ? "跳过" : String(m.listening))").monospacedDigit().font(.callout)
                    Text("\(m.total)/180").bold().monospacedDigit()
                    Pill(text: m.passed ? "合格" : "不合格", color: m.passed ? .green : .red)
                }
            }
        }
    }
}
