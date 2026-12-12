import SwiftUI

// MARK: - 每日「町内回览板」卡片（放在首页）

struct DailyBulletinCard: View {
    @EnvironmentObject var store: UserStore
    @State private var expanded = false
    @State private var stampAnim = false
    @State private var justGainedXP: Int?

    var body: some View {
        let b = TownLife.todayBulletin()
        let sender = Cast.by(b.senderId) ?? Cast.chiyo
        let read = store.state.bulletinReadDay == UserStore.todayKey
        let tint = Color(platform: Color.hex(HomeView.areaPalette(b.scene)[0]))

        CardBox(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    HStack(alignment: .center, spacing: 10) {
                        Text("📋").font(.title2)
                            .frame(width: 38, height: 38)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(tint.opacity(0.18)))
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(L10n.tr("notebook.47abab0e", "町内回覧板")).font(.custom(Theme.jpFont, size: 15).weight(.heavy))
                                Text(b.tag)
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Capsule().fill(tint))
                            }
                            Text("\(sender.name) · \(b.title)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        SFX.play(.tap)
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                            expanded.toggle()
                        }
                    }

                    if read {
                        HStack(spacing: 8) {
                            SealStamp(text: "済", color: Theme.accent, size: 14)
                                .rotationEffect(.degrees(-10))
                                .scaleEffect(stampAnim ? 1.12 : 1)
                                .allowsHitTesting(false)
                            Button {
                                SFX.play(.tap)
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                                    expanded.toggle()
                                }
                            } label: {
                                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 24, height: 24)
                            }
                            .buttonStyle(.gamePlain)
                            .help(expanded ? L10n.tr("notebook.7a77c360", "收起回览板") : L10n.tr("notebook.06f09a1c", "展开回览板"))
                        }
                    } else {
                        Button {
                            SFX.play(.tap)
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                                expanded.toggle()
                            }
                        } label: {
                            Text(expanded ? L10n.tr("home.5d581564", "收起") : L10n.tr("notebook.40d9c9cd", "看一眼"))
                                .font(.caption.weight(.heavy))
                        }
                        .buttonStyle(.gameSecondary)
                        .controlSize(.small)
                    }
                }

                if expanded {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top, spacing: 10) {
                            TownieAvatar(t: sender, expr: .happy, size: 42, animated: false)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .center, spacing: 6) {
                                    Text(b.ja)
                                        .font(.custom(Theme.jpFont, size: 14).weight(.semibold))
                                        .foregroundStyle(GameColors.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                    if store.state.settings.voiceOn {
                                        Button {
                                            TownieVoice.shared.say(sender, Line(b.ja, b.zh))
                                        } label: {
                                            Image(systemName: "speaker.wave.2.fill")
                                                .font(.system(size: 17, weight: .semibold))
                                        }
                                        .buttonStyle(.gameLink)
                                        .help(L10n.tr("notebook.958dda57", "朗读回览板内容"))
                                    }
                                }
                                Text(b.zh)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        VStack(alignment: .center, spacing: 8) {
                            HStack(alignment: .center, spacing: 8) {
                                Text(L10n.tr("notebook.30a4ba0c", "今日表达"))
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(tint)
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Capsule().fill(tint.opacity(0.14)))
                                Text(b.phrase)
                                    .font(.custom(Theme.jpFont, size: 13).weight(.bold))
                                    .foregroundStyle(GameColors.ink)
                                Text("·")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                Text(b.phraseZh)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tint.opacity(0.07)))

                            if !read {
                                Button {
                                    let got = TownLife.markBulletinRead()
                                    if got > 0 { justGainedXP = got }
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.5)) {
                                        stampAnim = true
                                    }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        withAnimation(.easeOut(duration: 0.25)) { stampAnim = false }
                                    }
                                } label: {
                                    Label(L10n.tr("notebook.b7040388", "回覧済 +{0} XP", TownLife.bulletinRewardXP), systemImage: "checkmark.seal.fill")
                                        .font(.caption.weight(.heavy))
                                }
                                .buttonStyle(.game)
                                .tint(tint)
                                .controlSize(.small)
                            } else if let got = justGainedXP {
                                Text("+\(got) XP ✓")
                                    .font(.caption.weight(.heavy))
                                    .foregroundStyle(Theme.gold)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

// MARK: - 跨场景串门彩蛋卡片（放在结算页）

struct CameoCard: View {
    let event: CameoEvent
    @EnvironmentObject var store: UserStore

    var body: some View {
        let host = Cast.host(scene: event.scene)
        let visitor = Cast.by(event.visitorId) ?? Cast.kotone
        let tint = Color(platform: Color.hex(HomeView.areaPalette(event.scene)[0]))

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(L10n.tr("notebook.e13a60fa", "🚪 串门彩蛋"))
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(tint))
                Text(event.title)
                    .font(.callout.weight(.heavy))
                    .foregroundStyle(GameColors.ink)
                Spacer()
                Text("\(visitor.name) → \(host.name)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(event.lines.enumerated()), id: \.offset) { _, line in
                    let sp = Cast.by(line.speakerId) ?? host
                    HStack(alignment: .top, spacing: 8) {
                        TownieAvatar(t: sp, expr: .happy, size: 36, animated: false)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(sp.name)
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(sp.nameColor)
                                if store.state.settings.voiceOn {
                                    Button {
                                        TownieVoice.shared.say(sp, Line(line.ja, line.zh))
                                    } label: {
                                        Image(systemName: "speaker.wave.2.fill")
                                            .font(.system(size: 16, weight: .semibold))
                                    }
                                    .buttonStyle(.gameLink)
                                }
                            }
                            Text(line.ja)
                                .font(.custom(Theme.jpFont, size: 14).weight(.semibold))
                                .foregroundStyle(GameColors.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(line.zh)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile.opacity(0.9)))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: 520, alignment: .leading)
        .background(GamePanelBackground(radius: 18, fill: tint.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(tint.opacity(0.32), lineWidth: 1.5))
    }
}

// MARK: - 言の葉手账（票根与印章收藏页面）

struct NotebookView: View {
    @EnvironmentObject var store: UserStore
    @Environment(\.isCompact) private var compact
    @State private var filterScene: Int = 0   // 0 全部，1–9 对应场景
    @State private var sharePayload: ShareCardPayload?

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: compact ? 155 : 230), spacing: 12)]
    }

    var body: some View {
        let total = TownLife.tickets.count
        let unlocked = TownLife.unlockedCount()
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AdaptiveRow {
                    PageTitle(.notebook, L10n.tr("notebook.a3280539", "言の葉手账"))
                    Spacer()
                    HStack(spacing: 8) {
                        HUDChip {
                            Text("🎫")
                            Text(L10n.tr("notebook.b04a0cf8", "已收集 {0}/{1}", unlocked, total))
                                .foregroundStyle(Theme.accent)
                        }
                        Button {
                            SFX.play(.tap)
                            let latest = TownLife.tickets
                                .filter { store.state.tickets[$0.id] != nil }
                                .max { (store.state.tickets[$0.id] ?? .distantPast) < (store.state.tickets[$1.id] ?? .distantPast) }
                            let scene = latest?.scene ?? Planner.currentWeek
                            sharePayload = .notebook(
                                unlocked: unlocked,
                                total: total,
                                latestTicket: latest,
                                host: Cast.host(scene: scene),
                                scene: scene
                            )
                        } label: {
                            Label("分享手账", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.gameSecondary)
                        .controlSize(.small)
                    }
                }

                // 收集进度总览卡
                CardBox(padding: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(L10n.tr("notebook.30cb140b", "小镇生活足迹"))
                                .font(.headline.weight(.heavy))
                            Spacer()
                            Text("\(Int(Double(unlocked) / Double(max(1, total)) * 100))%")
                                .font(.callout.weight(.heavy).monospacedDigit())
                                .foregroundStyle(Theme.accent)
                        }
                        GameBar(value: Double(unlocked) / Double(max(1, total)), height: 10)
                        Text(L10n.tr("notebook.a370a384", "在各个生活场景学习到 10%、50% 或通过结业考时，会自动收下当地的票根与纪念印章。"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                // 场景筛选条
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterChip(0, title: L10n.tr("notebook.cc64a2f3", "全部 ({0}/{1})", unlocked, total))
                        ForEach(1...Planner.sceneCount, id: \.self) { w in
                            let a = ContentLibrary.shared.area(week: w)
                            let got = TownLife.tickets.filter { $0.scene == w && store.state.tickets[$0.id] != nil }.count
                            filterChip(w, title: "\(a?.emoji ?? "") \(a?.name ?? "") \(got)/3")
                        }
                    }
                    .padding(.vertical, 2)
                }

                // 票根列表（按场景分组）
                let scenes = filterScene == 0 ? Array(1...Planner.sceneCount) : [filterScene]
                ForEach(scenes, id: \.self) { w in
                    let a = ContentLibrary.shared.area(week: w)
                    let host = Cast.host(scene: w)
                    let tint = Color(platform: Color.hex(HomeView.areaPalette(w)[0]))
                    let list = TownLife.tickets.filter { $0.scene == w }
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            RibbonTitle(text: "\(a?.emoji ?? "") \(a?.name ?? "") · \(a?.nameJa ?? "")", color: tint)
                            Spacer()
                            Text(host.name)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(list) { t in
                                ticketCard(t, tint: tint, unlockedAt: store.state.tickets[t.id])
                            }
                        }
                    }
                }
            }
            .pagePadding()
        }
        .onAppear {
            TownLife.syncTickets()
        }
        .sheet(item: $sharePayload) {
            SharePosterSheet(payload: $0) { sharePayload = nil }
        }
    }

    func filterChip(_ scene: Int, title: String) -> some View {
        let on = filterScene == scene
        return Button {
            SFX.play(.tap)
            withAnimation(.easeOut(duration: 0.18)) { filterScene = scene }
        } label: {
            Text(title)
                .font(.caption.weight(.heavy))
                .foregroundStyle(on ? Color.white : GameColors.ink.opacity(0.8))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().fill(on ? Theme.accent : GameColors.tile))
                .overlay(Capsule().strokeBorder(on ? Theme.accent : GameColors.rim, lineWidth: 1.2))
        }
        .buttonStyle(.gamePlain)
    }

    func ticketCard(_ t: TownTicket, tint: Color, unlockedAt: Date?) -> some View {
        let got = unlockedAt != nil
        return VStack(alignment: .leading, spacing: 8) {
            // 票头：编号 + 档位
            HStack {
                Text("NO.\(t.serial)")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .foregroundStyle(got ? tint : .secondary)
                Spacer()
                Text(t.tier.label)
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(got ? .white : .secondary)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(got ? tint : GameColors.track))
            }

            // 中间内容：图标 + 票名
            HStack(alignment: .center, spacing: 10) {
                Text(got ? t.emoji : "🔒")
                    .font(.system(size: 30))
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(got ? tint.opacity(0.16) : GameColors.track.opacity(0.6)))
                    .grayscale(got ? 0 : 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(got ? t.titleJa : "？？？")
                        .font(.custom(Theme.jpFont, size: 14).weight(.heavy))
                        .foregroundStyle(got ? GameColors.ink : .secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(got ? t.titleZh : t.tier.hint)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // 虚线撕票口
            Rectangle()
                .fill(.clear)
                .frame(height: 1)
                .overlay(
                    Rectangle()
                        .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(got ? tint.opacity(0.35) : GameColors.rim)
                )

            // 底部寄语 + 印章 / 解锁日期
            HStack(alignment: .bottom, spacing: 6) {
                Text(got ? t.memo : L10n.tr("notebook.40f22f2d", "解锁后收录进手账"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if let d = unlockedAt {
                    VStack(alignment: .trailing, spacing: 2) {
                        SealStamp(text: t.tier.stamp, color: tint, size: 10)
                            .rotationEffect(.degrees(-8))
                        Text(d.formatted(date: .numeric, time: .omitted))
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(got ? GameColors.panel : GameColors.tile.opacity(0.7))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(got ? tint.opacity(0.55) : GameColors.rim, style: StrokeStyle(lineWidth: got ? 2 : 1.2, dash: got ? [] : [5, 4]))
        }
        .opacity(got ? 1 : 0.72)
    }
}
