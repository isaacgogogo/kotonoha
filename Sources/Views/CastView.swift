import SwiftUI

// MARK: - 町の人々：9 个生活场景里遇到的人

struct CastView: View {
    @EnvironmentObject var store: UserStore
    @Environment(\.isCompact) private var compact
    @State private var poke: [String: (Expr, Line)] = [:]
    @State private var hoveredID: String?
    @State private var activeID: String?

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: compact ? 1 : 3)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PageTitle(.map, "町の人々")
                Text(L10n.tr("cast.fc931aaa", "言の葉町里住着这些人。你去学校、医院、餐厅……就会遇到在那里的他们，陪你练当地真正用得上的日语。点一下头像，跟他们打个招呼吧。"))
                    .foregroundStyle(.secondary).readableShadow()
                LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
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
        let sched = TownSchedule.status(for: t)
        let isAnimated = hoveredID == t.id || activeID == t.id
        return CardBox(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text("\(a?.emoji ?? "") \(a?.name ?? "") · \(a?.nameJa ?? "")")
                        .font(.caption.weight(.heavy)).foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(pal[0]))
                    Spacer(minLength: 4)
                    if cur {
                        Pill(text: L10n.tr("cast.1bbbc951", "学习中"))
                    } else {
                        Button(L10n.tr("cast.30fa1c21", "在这里学习")) {
                            store.update { $0.settings.scene = w }
                            Planner.resetVocabOrder(); LessonPlan.shared.invalidate(); LessonPlan.shared.ensure()
                        }.buttonStyle(.gameLink).font(.caption)
                    }
                }

                HStack(alignment: .center, spacing: 12) {
                    Button { tap(t) } label: {
                        TownieAvatar(t: t, expr: p?.0 ?? .neutral, size: 78, animated: isAnimated)
                            .background(Circle().fill(LinearGradient(colors: pal, startPoint: .top, endPoint: .bottom).opacity(0.35)))
                    }
                    .buttonStyle(.gamePlain)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(t.name).font(.custom(Theme.jpFont, size: 20).bold()).lineLimit(1).minimumScaleFactor(0.8)
                            Text(t.zhName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Text(t.role).font(.caption.weight(.semibold)).foregroundStyle(pal[0])
                            .fixedSize(horizontal: false, vertical: true)
                        Text(sched.badge)
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(pal[0])
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(pal[0].opacity(0.14)))
                    }
                }

                Text(t.bio).font(.caption).foregroundStyle(.primary.opacity(0.9))
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)

                if let p {
                    TownieSays(t: t, expr: p.0, line: p.1, showName: false, showAvatar: false, tail: .top, tailAt: 42)
                }

                Spacer(minLength: 0)

                HStack(spacing: 8) {
                    Text(L10n.tr("cast.acf014bf", "进度")).font(.caption.weight(.heavy))
                    GameBar(value: Planner.sceneProgress(w), height: 8).tint(pal[0])
                    Text("\(Int(Planner.sceneProgress(w) * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                if let a {
                    Text(L10n.tr("cast.fcaab71a", "主题：{0}", a.theme)).font(.caption2).foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onHover { inside in
            if inside {
                hoveredID = t.id
            } else if hoveredID == t.id {
                hoveredID = nil
            }
        }
    }

    func tap(_ t: Townie) {
        SFX.play(.tap)
        activeID = t.id
        let sched = TownSchedule.status(for: t)
        let pool: [(Expr, [Line])] = [(.happy, [sched.line]), (.happy, t.greet), (.excited, t.combo), (.happy, t.intro), (.happy, t.correct)].filter { !$0.1.isEmpty }
        guard let pick = pool.randomElement(), let l = pick.1.randomElement() else { return }
        withAnimation { poke[t.id] = (pick.0, l) }
        TownieVoice.shared.say(t, l)
    }
}
