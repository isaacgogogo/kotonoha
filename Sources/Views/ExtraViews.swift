import SwiftUI

// MARK: - 格助词训练

struct ParticleDrillView: View {
    @EnvironmentObject var router: Router
    @State private var count = 10

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("🔣 格助词").font(.largeTitle.weight(.heavy))
                Text("从词汇和语法的例句里挖掉一个格助词，练习「が・を・に・で・へ・と・から・まで・より」的区分。容易两者皆可的组合（に/へ、から/より 等）不会同时出现在选项里。")
                    .foregroundStyle(.secondary)

                CardBox(padding: 18) {
                    AdaptiveRow {
                        GameSegmented(label: "题数", selection: $count, options: [10, 20, 30].map { ("\($0) 题", $0) })
                            .adaptiveWidth(260)
                        Spacer()
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(240)), spacing: 14)], spacing: 14) {
                    mode("🅰️", "格助词选择", "四选一，选出括号里该填的格助词") { ParticleDrill.drill(count: $0, input: false) }
                    mode("⌨️", "格助词填空", "不给选项，自己输入格助词（可用罗马字）") { ParticleDrill.drill(count: $0, input: true) }
                    mode("🔗", "复合格助词", "について・に対して・によって・として 等 N2 必考复合助词") { ParticleDrill.compoundDrill(count: $0) }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("📋 速查表").font(.title3.bold())
                    ForEach(ParticleDrill.particles, id: \.self) { p in
                        HStack(alignment: .top, spacing: 12) {
                            Text(p).font(.custom(Theme.jpFont, size: 22).bold()).frame(width: 56)
                            Text(ParticleDrill.notes[p] ?? "").font(.callout).textSelection(.enabled)
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.06)))
                    }
                }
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
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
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
