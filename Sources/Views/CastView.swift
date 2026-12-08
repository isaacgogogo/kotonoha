import SwiftUI

// MARK: - 小镇伙伴：角色介绍 + 羁绊等级 + 解锁的身世故事

struct CastView: View {
    @EnvironmentObject var store: UserStore
    @State private var poke: [String: (Expr, Line)] = [:]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("🏮 小镇伙伴").font(.largeTitle.weight(.heavy))
                Text("每类关卡都有一位伙伴陪你学。和谁一起学得越多（获得的 XP 越多），羁绊就越深，能解锁他们的身世故事。点头像可以和他们打招呼。")
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 420), spacing: 16, alignment: .top)], alignment: .leading, spacing: 16) {
                    ForEach(Cast.all) { t in card(t) }
                }
            }
            .padding(24)
        }
    }

    func card(_ t: Townie) -> some View {
        let xp = store.state.affinity[t.id] ?? 0
        let lv = Cast.affinityLevel(xp)
        let p = poke[t.id]
        return CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    Button { tap(t) } label: {
                        TownieAvatar(t: t, expr: p?.0 ?? .neutral, size: 96)
                            .background(Circle().fill(t.look.outfit.opacity(0.12)))
                    }
                    .buttonStyle(.gamePlain)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(t.name).font(.custom(Theme.jpFont, size: 24).bold())
                            Text(t.zhName).foregroundStyle(.secondary)
                        }
                        Text(t.role).font(.callout).foregroundStyle(t.look.outfit)
                        Text(t.bio).font(.callout).fixedSize(horizontal: false, vertical: true)
                        Text("负责：\(t.teaches)").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let p {
                    TownieSays(t: t, expr: p.0, line: p.1, showName: false, showAvatar: false)
                }
                // 羁绊
                HStack(spacing: 8) {
                    Text("💗 羁绊 Lv\(lv)").font(.headline).foregroundStyle(.pink)
                    if let prog = Cast.affinityProgress(xp) {
                        FatProgressBar(value: Double(prog.cur) / Double(prog.need)).frame(height: 10)
                        Text("\(prog.cur)/\(prog.need)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    } else {
                        Text("满级！").font(.caption.bold()).foregroundStyle(.pink)
                        Spacer()
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(t.stories.enumerated()), id: \.offset) { i, s in
                        let need = i + 2
                        if lv >= need {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text("「\(s.ja)」").font(.custom(Theme.jpFont, size: 15))
                                    Button { TownieVoice.shared.say(t, s) } label: { Image(systemName: "speaker.wave.2.fill") }
                                        .buttonStyle(.gameLink).help("听\(t.name)讲")
                                }
                                Text(s.zh).font(.caption).foregroundStyle(.secondary)
                            }
                        } else {
                            Text("🔒 羁绊 Lv\(need) 解锁第 \(i + 1) 段故事").font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
    }

    func tap(_ t: Townie) {
        SFX.play(.tap)
        let pool: [(Expr, [Line])] = [(.happy, t.greet), (.excited, t.combo), (.smug, t.taunt), (.happy, t.correct)]
        let pick = pool.randomElement()!
        let l = pick.1.randomElement()!
        withAnimation { poke[t.id] = (pick.0, l) }
        TownieVoice.shared.say(t, l)
    }
}
