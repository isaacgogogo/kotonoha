import SwiftUI

// MARK: - 町の人々：8 个生活场景里遇到的人

struct CastView: View {
    @EnvironmentObject var store: UserStore
    @State private var poke: [String: (Expr, Line)] = [:]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PageTitle(.cast, "町の人々")
                Text("言の葉町里住着这些人。你去学校、医院、餐厅……就会遇到在那里的他们，陪你练当地真正用得上的日语。点一下头像，跟他们打个招呼吧。")
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: Device.gridMin(420)), spacing: 16, alignment: .top)], alignment: .leading, spacing: 16) {
                    ForEach(Cast.all) { t in card(t) }
                }
            }
            .pagePadding()
        }
    }

    func card(_ t: Townie) -> some View {
        let w = Cast.scene(of: t)
        let a = ContentLibrary.shared.area(week: w)
        let p = poke[t.id]
        let cur = Planner.currentWeek == w
        let pal = HomeView.areaPalette(w).map { Color(platform: Color.hex($0)) }
        return CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    Button { tap(t) } label: {
                        TownieAvatar(t: t, expr: p?.0 ?? .neutral, size: 96)
                            .background(Circle().fill(LinearGradient(colors: pal, startPoint: .top, endPoint: .bottom).opacity(0.35)))
                    }
                    .buttonStyle(.gamePlain)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(a?.emoji ?? "") \(a?.name ?? "") · \(a?.nameJa ?? "")")
                            .font(.caption.weight(.heavy)).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(pal[0]))
                        HStack(alignment: .firstTextBaseline) {
                            Text(t.name).font(.custom(Theme.jpFont, size: 24).bold())
                            Text(t.zhName).foregroundStyle(.secondary)
                        }
                        Text(t.role).font(.callout).foregroundStyle(pal[0])
                        Text(t.bio).font(.callout).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let p {
                    TownieSays(t: t, expr: p.0, line: p.1, showName: false, showAvatar: false, tail: .top, tailAt: 48)
                }
                HStack(spacing: 8) {
                    Text("场景进度").font(.caption.weight(.heavy))
                    GameBar(value: Planner.sceneProgress(w), height: 10).tint(pal[0])
                    Text("\(Int(Planner.sceneProgress(w) * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    if cur {
                        Pill(text: "学习中")
                    } else {
                        Button("在这里学习") {
                            store.update { $0.settings.scene = w }
                            Planner.resetVocabOrder(); LessonPlan.shared.invalidate(); LessonPlan.shared.ensure()
                        }.buttonStyle(.gameLink)
                    }
                }
                if let a { Text("场景主题：\(a.theme)").font(.caption).foregroundStyle(.secondary) }
            }
        }
    }

    func tap(_ t: Townie) {
        SFX.play(.tap)
        let pool: [(Expr, [Line])] = [(.happy, t.greet), (.excited, t.combo), (.happy, t.intro), (.happy, t.correct)].filter { !$0.1.isEmpty }
        guard let pick = pool.randomElement(), let l = pick.1.randomElement() else { return }
        withAnimation { poke[t.id] = (pick.0, l) }
        TownieVoice.shared.say(t, l)
    }
}
