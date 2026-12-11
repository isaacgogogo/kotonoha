import SwiftUI

// MARK: - 格助词训练

struct ParticleDrillView: View {
    @EnvironmentObject var router: Router
    @State private var count = 10

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageTitle(.particles, L10n.tr("extra.937cb75d", "格助词"))
                Text(L10n.tr("extra.3269fbb8", "从词汇和语法的例句里挖掉一个格助词，练习「が・を・に・で・へ・と・から・まで・より」的区分。容易两者皆可的组合（に/へ、から/より 等）不会同时出现在选项里。"))
                    .foregroundStyle(.secondary).readableShadow()

                CardBox(padding: 18) {
                    AdaptiveRow {
                        GameSegmented(label: L10n.tr("drill.bafa02bd", "题数"), selection: $count, options: [10, 20, 30].map { (L10n.tr("lessons.f697f1bb", "{0} 题", $0), $0) })
                            .adaptiveWidth(260)
                        Spacer()
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(240)), spacing: 14)], spacing: 14) {
                    mode("🅰️", L10n.tr("particles.5393ec42", "格助词选择"), L10n.tr("extra.7b6031c9", "四选一，选出括号里该填的格助词")) { ParticleDrill.drill(count: $0, input: false) }
                    mode("⌨️", L10n.tr("particles.cdf11579", "格助词填空"), L10n.tr("extra.7323905f", "支持单词库点选或键盘输入格助词（可用罗马字）")) { ParticleDrill.drill(count: $0, input: true) }
                    mode("🔗", L10n.tr("extra.d6bb11f1", "复合格助词"), L10n.tr("extra.cb37a72a", "について・に対して・によって・として 等常用复合助词")) { ParticleDrill.compoundDrill(count: $0) }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.tr("extra.bbc86904", "📋 速查表")).font(.title3.bold())
                    ForEach(ParticleDrill.particles, id: \.self) { p in
                        HStack(alignment: .top, spacing: 12) {
                            Text(p).font(.custom(Theme.jpFont, size: 22).bold()).frame(width: 56)
                            Text(ParticleDrill.notes[p] ?? "").font(.callout).textSelection(.enabled)
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(GameColors.tile.opacity(0.9)))
                    }
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(GameColors.panel.opacity(0.92))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(GameColors.rim, lineWidth: 1))
                        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                )
            }
            .pagePadding()
        }
    }

    func mode(_ e: String, _ t: String, _ d: String, make: @escaping (Int) -> [Question]) -> some View {
        Button {
            let n = count
            router.start(.practice(t), t) { make(n).map { .question($0) } }
        } label: {
            CardBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(e).font(.system(size: 28))
                    Text(t).font(.headline)
                    Text(d).font(.callout).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxHeight: .infinity)
        }
        .buttonStyle(.gamePlain)
    }
}

extension Sequence {
    func uniqued<T: Hashable>(by key: (Element) -> T) -> [Element] {
        var seen = Set<T>()
        return filter { seen.insert(key($0)).inserted }
    }
}
