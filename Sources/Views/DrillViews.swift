import SwiftUI

// MARK: - 记单词

struct WordDrillView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var newCount = 20

    private var lib: ContentLibrary { .shared }

    var body: some View {
        let st = store.state
        let vocabKeys = Planner.autoScene ? lib.orderedVocabKeys : lib.orderedVocabKeys.filter { lib.vocabItem($0)?.week == Planner.currentWeek }
        let unlearned = vocabKeys.filter { st.cards[$0] == nil }.count
        let now = Date()
        let due = vocabKeys.filter { (st.cards[$0]?.due ?? .distantFuture) <= now }.count
        let weak = vocabKeys.filter { (st.cards[$0]?.lapses ?? 0) > 0 }.count
        let learned = vocabKeys.count - unlearned

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageTitle(.wordDrill, L10n.tr("drill.c6666c76", "记单词"))
                Text(L10n.tr("drill.739217d3", "全部词汇共 {0} 个（当前主攻 N{1}）：已学 {2} · 未学 {3} · 今天到期 {4}", vocabKeys.count, Planner.learnerLevel, learned, unlearned, due)).foregroundStyle(.secondary).readableShadow()

                // 背新词
                CardBox(padding: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L10n.tr("drill.572b44e3", "📚 背新词")).font(.headline)
                        Text(L10n.tr("drill.41922f5a", "按当前等级（N{0} 为主）取出新词：先看词卡，再用真题题型（漢字読み・表記）检测，每 5 个一组做连连看。", Planner.learnerLevel)).font(.callout).foregroundStyle(.secondary)
                        AdaptiveRow {
                            GameSegmented(label: L10n.tr("drill.b9ae8931", "数量"), selection: $newCount, options: [10, 20, 30, 50].map { (L10n.tr("drill.countUnit", "{0} 个", $0), $0) })
                                .adaptiveWidth(300)
                            Spacer()
                            Button { startNew() } label: { Label(L10n.tr("drill.c8ae0954", "开始背新词"), systemImage: "play.fill").frame(minWidth: 120) }
                                .buttonStyle(.game).tint(Theme.accent)
                                .disabled(unlearned == 0)
                        }
                    }
                }

                // 复习（手机上两列）
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: Device.isPhone ? 2 : 4), spacing: 14) {
                    reviewCard("🌅", L10n.tr("drill.98268c41", "到期复习"), L10n.tr("drill.29d1a9f2", "{0} 个词今天该复习了", due), disabled: due == 0) {
                        let keys = vocabKeys.filter { (store.state.cards[$0]?.due ?? .distantFuture) <= Date() }
                        return Array(keys.shuffled().prefix(40)).compactMap { Planner.question(for: $0) }
                    }
                    reviewCard("🩹", L10n.tr("drill.6de3e3a0", "易错词"), L10n.tr("drill.eccfc4c7", "答错过的 {0} 个词", weak), disabled: weak == 0) {
                        let keys = vocabKeys.filter { (store.state.cards[$0]?.lapses ?? 0) > 0 }
                            .sorted { (store.state.cards[$0]?.lapses ?? 0) > (store.state.cards[$1]?.lapses ?? 0) }
                        return keys.prefix(30).compactMap { Planner.question(for: $0) }
                    }
                    reviewCard("🎲", L10n.tr("drill.9580d106", "随机抽查"), L10n.tr("drill.aab06b0c", "从已学的词里抽 20 个"), disabled: learned == 0) {
                        let keys = vocabKeys.filter { store.state.cards[$0] != nil }.shuffled().prefix(20)
                        return keys.compactMap { Planner.question(for: $0) }
                    }
                    reviewCard("✍️", L10n.tr("drill.e9c1087e", "写假名"), L10n.tr("drill.fee0f32a", "看汉字词，输入读音（20 题）"), disabled: false) {
                        let lib = ContentLibrary.shared
                        let st = UserStore.shared.state
                        let kanjiWords = Planner.vocabOrder.compactMap { lib.vocabItem($0) }.filter { JapaneseText.containsKanji($0.word) }
                        let learnedW = kanjiWords.filter { st.cards[$0.key] != nil }.shuffled()
                        let pool = learnedW.count >= 20 ? learnedW : learnedW + kanjiWords.filter { st.cards[$0.key] == nil }.prefix(20 - learnedW.count)
                        return pool.prefix(20).map { QuestionFactory.writeKana($0) }
                    }
                }

                // 真题题型专练
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.tr("drill.77c8518d", "📝 真题题型专练（文字・語彙）")).font(.title3.bold()).readableShadow()
                    Text(L10n.tr("drill.74089b14", "和正式考试完全相同的题型与指示语，每次 10 题。题目优先使用你已学过的词。")).font(.callout).foregroundStyle(.secondary).readableShadow()
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(230)), spacing: 14)], spacing: 14) {
                        ForEach([JLPTType.kanjiYomi, .hyouki, .goukei, .bunmyaku, .iikae, .youhou]) { t in
                            typeCard(t)
                        }
                    }
                }

                ExtraTypeGrid(title: L10n.tr("drill.2762a241", "🎲 更多题型（词汇）"), types: [.sentenceMeaning, .jaSentenceChoice, .kanaSpell, .trueFalseWord, .okurigana, .exampleReorder, .wordFromDefinition, .listenWord, .listenSentence])
                ExtraTypeGrid(title: L10n.tr("drill.54ef89a3", "🀄 汉字小练习"), types: [.partsToKanji, .onReading, .kanjiBlank])
            }
            .pagePadding()
        }
    }

    func startNew() {
        let n = newCount
        router.start(.practice(L10n.tr("drill.3505022a", "背新词")), L10n.tr("drill.820782b9", "背新词 {0} 个", n)) {
            let vs = Planner.unlearned(Planner.vocabOrder).prefix(n).compactMap { ContentLibrary.shared.vocabItem($0) }
            var rng = SystemRandomNumberGenerator()
            var steps: [SessionStep] = []
            for group in vs.chunked(5) {
                steps += group.map { .card(.vocab($0)) }
                steps += group.map { v -> SessionStep in
                    if JapaneseText.containsKanji(v.word) && v.exJa.contains(v.word) {
                        return .question(Bool.random(using: &rng) ? QuestionFactory.kanjiYomi(v, &rng) : QuestionFactory.hyouki(v, &rng))
                    }
                    return .question(QuestionFactory.vocab(v, mastery: 0, listeningOK: false))
                }
                if group.count >= 4 { steps.append(.question(QuestionFactory.match(group))) }
            }
            return steps
        }
    }

    func reviewCard(_ e: String, _ t: String, _ d: String, disabled: Bool, make: @escaping () -> [Question]) -> some View {
        Button {
            router.start(.practice(t), t) { make().map { .question($0) } }
        } label: {
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(e).font(.system(size: 28))
                    Text(t).font(.headline)
                    Text(d).font(.callout).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .opacity(disabled ? 0.5 : 1)
        }
        .buttonStyle(.gamePlain)
        .disabled(disabled)
    }

    func typeCard(_ t: JLPTType) -> some View {
        Button {
            router.start(.practice(t.title), t.title) { QuestionFactory.drill(t, count: 10).map { .question($0) } }
        } label: {
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(t.emoji).font(.system(size: 28))
                    Text(t.title).font(.custom(Theme.jpFont, size: 16).bold())
                    Text(t.detail).font(.callout).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.gamePlain)
    }
}

// MARK: - 排列句子

struct SentenceDrillView: View {
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @State private var count = 10
    @State private var onlyLearned = true

    var body: some View {
        let learnedG = ContentLibrary.shared.grammar.filter { Planner.sceneOK($0.week) && store.state.cards[$0.key] != nil }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageTitle(.sentenceDrill, L10n.tr("drill.c802b5d0", "排列句子"))
                Text(L10n.tr("drill.1738b43b", "「文の組み立て」专项：按当前等级（N{0} 为主）出题。已学语法 {1} 个。", Planner.learnerLevel, learnedG)).foregroundStyle(.secondary).readableShadow()

                CardBox(padding: 18) {
                    AdaptiveRow(spacing: 20) {
                        GameSegmented(label: L10n.tr("drill.bafa02bd", "题数"), selection: $count, options: [5, 10, 20].map { (L10n.tr("lessons.f697f1bb", "{0} 题", $0), $0) })
                            .adaptiveWidth(240)
                        Toggle(L10n.tr("drill.22894d77", "只用已学过的语法"), isOn: $onlyLearned).disabled(learnedG < 5)
                        Spacer()
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(260)), spacing: 14)], spacing: 14) {
                    modeCard(.star, note: L10n.tr("drill.0230d72d", "和正式考试一样：句中四个空，排好后只回答 ★ 处是哪一块。"))
                    modeCard(.kumitate, note: L10n.tr("drill.6536b8d9", "把所有词块按顺序点选，组成完整句子，最适合初学。"))
                    modeCard(.bunpou, note: L10n.tr("drill.d81dc4c2", "問題7：选出填入空格的语法形式，排序前先练这个。"))
                }
                Text(L10n.tr("drill.c7bfd417", "提示：★ 题的做法 —— 先找出语法点前后的接续，把四块排成通顺的句子，再看 ★ 在第几个位置。"))
                    .font(.callout).foregroundStyle(.secondary).readableShadow()

                ExtraTypeGrid(title: L10n.tr("drill.8a6a1686", "🎲 更多语法题型"), types: [.grammarSentenceMeaning, .trueFalseGrammar, .listenGrammar, .keigoChoice])
            }
            .pagePadding()
        }
    }

    func modeCard(_ t: JLPTType, note: String) -> some View {
        Button {
            let n = count, learnedOnly = onlyLearned
            router.start(.practice(t.title), t.title) {
                var rng = SystemRandomNumberGenerator()
                let lib = ContentLibrary.shared
                let st = UserStore.shared.state
                let inScene = lib.grammar.filter { !$0.examples.isEmpty && Planner.sceneOK($0.week) }
                let fit = inScene.filter { Planner.levelOK($0.jlpt) }
                var pool = fit.isEmpty ? inScene : fit
                if learnedOnly {
                    let l = pool.filter { st.cards[$0.key] != nil }
                    if l.count >= 5 { pool = l }
                }
                let ordered = Planner.interleaveByLevel(pool.shuffled(), jlpt: \.jlpt)
                return ordered.prefix(n).map { g -> SessionStep in
                    switch t {
                    case .star: return .question(QuestionFactory.star(g, &rng))
                    case .bunpou: return .question(QuestionFactory.bunpou(g, &rng))
                    default: return .question(QuestionFactory.kumitate(g, &rng))
                    }
                }
            }
        } label: {
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(t.emoji).font(.system(size: 28))
                    Text(t.title).font(.custom(Theme.jpFont, size: 16).bold())
                    Text(t.detail).font(.callout)
                    Text(note).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.gamePlain)
    }
}

// MARK: - 更多题型网格

struct ExtraTypeGrid: View {
    let title: String
    let types: [ExtraType]
    @EnvironmentObject var store: UserStore
    @EnvironmentObject var router: Router
    @EnvironmentObject var speech: SpeechService
    @State private var showVoiceAlert = false
    @State private var pendingType: ExtraType?

    var body: some View {
        let voiceOn = store.state.settings.voiceOn
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title3.bold()).readableShadow()
            Text(L10n.tr("drill.d5b2cfc2", "每次 10 题。")).font(.callout.weight(.medium)).foregroundStyle(GameColors.ink.opacity(0.76)).readableShadow()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(200)), spacing: 12)], spacing: 12) {
                ForEach(types) { t in
                    let noSource = t.needsAudio && !speech.hasVoiceSource
                    let muted = t.needsAudio && speech.hasVoiceSource && !voiceOn
                    Button {
                        if muted {
                            pendingType = t
                            showVoiceAlert = true
                        } else {
                            router.start(.practice(t.title), t.title) { QuestionFactory.drill(t, count: 10).map { .question($0) } }
                        }
                    } label: {
                        CardBox {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(t.emoji).font(.system(size: 24))
                                Text(t.title).font(.headline)
                                Text(noSource ? L10n.tr("drill.a404e022", "需要先在设置里开启语音") : muted ? L10n.tr("drill.38b0a2ef", "语音已关闭，点击开启后可练习") : t.detail)
                                    .font(.caption).foregroundStyle(muted ? .orange : .secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .opacity(noSource || muted ? 0.6 : 1)
                    }
                    .buttonStyle(.gamePlain)
                    .disabled(noSource)
                }
            }
        }
        .alert(L10n.tr("drill.49045f44", "语音已关闭"), isPresented: $showVoiceAlert) {
            Button(L10n.tr("drill.8b5ac518", "开启语音并开始")) {
                store.update { $0.settings.voiceOn = true }
                SpeechService.shared.objectWillChange.send()
                LessonPlan.shared.invalidate()
                LessonPlan.shared.rebuildNow()
                if let t = pendingType {
                    pendingType = nil
                    router.start(.practice(t.title), t.title) { QuestionFactory.drill(t, count: 10).map { .question($0) } }
                }
            }
            Button(L10n.tr("drill.4d0b4688", "取消"), role: .cancel) { pendingType = nil }
        } message: {
            Text(L10n.tr("drill.9082325e", "当前处于静音模式，进行听力专项练习需要先开启语音开关。"))
        }
    }
}
