import SwiftUI
#if os(macOS)
import AppKit
import UniformTypeIdentifiers
#else
import UIKit
#endif

// MARK: - 一键分享战绩图：数据结构

enum ShareCardPayload: Identifiable {
    case streak(days: Int, best: Int, weekStudied: [Bool], host: Townie, scene: Int)
    case lesson(title: String, kindEmoji: String, stars: Int, rank: String, correct: Int, answered: Int, xp: Int, bestCombo: Int, host: Townie, scene: Int, dayDone: Bool)
    case mock(level: Int, total: Int, passLine: Int, passed: Bool, language: Int, reading: Int, listening: Int, skippedListening: Bool, paper: Int?, host: Townie, scene: Int)
    case notebook(unlocked: Int, total: Int, latestTicket: TownTicket?, host: Townie, scene: Int)
    case level(level: Int, tier: UserStore.LevelTier, jlpt: Int, totalXP: Int, bestCombo: Int, bestTowerFloor: Int, streak: Int, host: Townie, scene: Int)

    var id: String {
        switch self {
        case .streak(let d, _, _, _, _): return "streak-\(d)"
        case .lesson(let t, _, let s, _, _, _, let xp, _, _, _, _): return "lesson-\(t)-\(s)-\(xp)"
        case .mock(let lv, let tot, _, _, _, _, _, _, let p, _, _): return "mock-\(lv)-\(tot)-\(p ?? 0)"
        case .notebook(let u, let tot, _, _, _): return "notebook-\(u)-\(tot)"
        case .level(let lv, _, _, let xp, _, let tower, _, _, _): return "level-\(lv)-\(xp)-\(tower)"
        }
    }

    var scene: Int {
        switch self {
        case .streak(_, _, _, _, let s),
             .lesson(_, _, _, _, _, _, _, _, _, let s, _),
             .mock(_, _, _, _, _, _, _, _, _, _, let s),
             .notebook(_, _, _, _, let s),
             .level(_, _, _, _, _, _, _, _, let s):
            return s
        }
    }

    var host: Townie {
        switch self {
        case .streak(_, _, _, let h, _),
             .lesson(_, _, _, _, _, _, _, _, let h, _, _),
             .mock(_, _, _, _, _, _, _, _, _, let h, _),
             .notebook(_, _, _, let h, _),
             .level(_, _, _, _, _, _, _, let h, _):
            return h
        }
    }

    var shareTitle: String {
        switch self {
        case .streak(let d, _, _, _, _): return L10n.tr("shareCard.c4c4a87c", "言の葉町 · 连续学习 {0} 天", d)
        case .lesson(let t, _, _, let r, _, _, _, _, _, _, _): return L10n.tr("shareCard.c6862f11", "言の葉町 · {0} 评级 {1}", t, r)
        case .mock(let lv, let tot, _, let ok, _, _, _, _, _, _, _): return L10n.tr("shareCard.1a8333cb", "言の葉町 · JLPT N{0} 模考 {1}/180{2}", lv, tot, ok ? L10n.tr("shareCard.478262a2", " 合格") : "")
        case .notebook(let u, let tot, _, _, _): return L10n.tr("shareCard.66772824", "言の葉手账 · 已收集 {0}/{1} 张票根", u, tot)
        case .level(let lv, let tier, _, _, _, _, _, _, _): return L10n.tr("shareCard.levelTitle", "言の葉町 · Lv {0} {1}", lv, tier.title)
        }
    }
}

// MARK: - 9:16 精美竖版战绩海报（无动态模糊，100% 适配 ImageRenderer 高清导出）

struct SharePosterView: View {
    let payload: ShareCardPayload

    private var accent: Color {
        Color(platform: Color.hex(HomeView.areaPalette(payload.scene)[0]))
    }
    private var area: TownArea? { ContentLibrary.shared.area(week: payload.scene) }
    private var todayString: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy.MM.dd"
        return f.string(from: Date())
    }

    var body: some View {
        ZStack {
            // 1. 场景手绘背景 + 质感暗色渐变遮罩
            posterBackground

            VStack(spacing: 18) {
                // 顶部品牌与场景抬头
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("言の葉町")
                            .font(.custom(Theme.jpFont, size: 22).weight(.heavy))
                            .foregroundStyle(.white)
                        Text("KOTONOHA TOWN · \(area?.nameJa ?? "日常の日本語")")
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    Spacer()
                    Text("\(area?.emoji ?? "🏮") \(area?.name ?? "")")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11).padding(.vertical, 5)
                        .background(Capsule().fill(accent.opacity(0.88)))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1))
                }

                // 2. 主战绩卡片（纯半透明底，避免 ImageRenderer 丢失材质）
                mainCard

                // 3. 场景伙伴静态立绘 + 祝贺气泡
                HStack(alignment: .center, spacing: 12) {
                    TownieAvatar(t: payload.host, expr: hostExpr, size: 84, animated: false)
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(payload.host.name) · \(payload.host.role)")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(accent)
                            .lineLimit(1)
                        Text(hostQuote.ja)
                            .font(.custom(Theme.jpFont, size: 15).weight(.heavy))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(hostQuote.zh)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.78))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(platform: Color.hex(0x14192D)).opacity(0.86)))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(accent.opacity(0.65), lineWidth: 1.4))
                }

                Spacer(minLength: 4)

                // 4. 底部克制水印条
                HStack {
                    HStack(spacing: 6) {
                        Text("🏮").font(.system(size: 15))
                        Text(L10n.tr("shareCard.ab43103c", "言の葉町 · 日语生活学习"))
                            .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white.opacity(0.88))
                    }
                    Spacer()
                    Text(todayString)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.68))
                }
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(Capsule().fill(Color.black.opacity(0.45)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
            }
            .padding(24)
        }
        .frame(width: 390, height: 690)
        .clipped()
        .fontDesign(.rounded)
    }

    @ViewBuilder private var posterBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(platform: Color.hex(0x13182E)),
                    accent.mix(.black, 0.55),
                    Color(platform: Color.hex(0x0D1020))
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if SceneBackdrop.hasArt(payload.scene) {
                Image(SceneBackdrop.artName(payload.scene, portrait: true))
                    .resizable()
                    .scaledToFill()
                    .frame(width: 390, height: 690)
                    .clipped()
                    .opacity(0.45)
            }
            LinearGradient(
                colors: [
                    Color.black.opacity(0.55),
                    Color.black.opacity(0.32),
                    Color.black.opacity(0.74)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var hostExpr: Expr {
        switch payload {
        case .mock(_, _, _, let passed, _, _, _, _, _, _, _): return passed ? .excited : .happy
        default: return .excited
        }
    }

    private var hostQuote: Line {
        switch payload {
        case .streak(let d, _, _, _, _):
            if d >= 30 { return Line("すごい継続力や！もう町の達人やね！", L10n.tr("shareCard.a1197292", "太厉害的坚持力了，已经是小镇达人啦！")) }
            if d >= 7 { return Line("毎日コツコツ、ほんまに偉い！", L10n.tr("shareCard.1f78150c", "每天稳扎稳打，真的很了不起！")) }
            return Line("いいスタートや！明日も待ってるで！", L10n.tr("shareCard.6a85f9da", "很棒的开始！明天也等你来哦！"))
        case .lesson(_, _, let stars, _, _, _, _, _, let h, _, let dayDone):
            if dayDone { return h.perfect.first ?? Line("今日の委託、全部クリア！", L10n.tr("shareCard.33a5e0e5", "今天的委托全部通关！")) }
            return (stars >= 3 ? h.perfect.first : h.okay.first) ?? Line("お疲れさま！", L10n.tr("shareCard.21cde7a3", "辛苦啦！"))
        case .mock(let lv, _, _, let passed, _, _, _, _, _, _, _):
            return passed
                ? Line("N\(lv)合格ライン到達！お見事です！", L10n.tr("shareCard.613afce3", "达到 N{0} 合格线了！非常漂亮！", lv))
                : Line("次はきっと合格できますよ！", L10n.tr("shareCard.2c7dd8b3", "下次一定能合格的，继续加油！"))
        case .notebook(let u, let tot, _, _, _):
            return Line("町の思い出、\(u)/\(tot)集まったよ！", L10n.tr("shareCard.511bd661", "小镇回忆已经收集到 {0}/{1} 张啦！", u, tot))
        case .level(let lv, let tier, _, _, _, let tower, _, _, _):
            if lv >= 50 {
                return Line("「\(tier.title)」やなんて…町の伝説やで！", L10n.tr("shareCard.levelQuoteHigh", "Lv {0}「{1}」，已经是小镇传说级人物啦！", lv, tier.title))
            }
            if tower >= 10 {
                return Line("Lv\(lv)に試練の塔\(tower)F！ほんまに頼もしい！", L10n.tr("shareCard.levelQuoteTower", "Lv {0} 再加上试炼之塔 {1}F，太强了！", lv, tower))
            }
            return Line("「\(tier.title)」まで成長したね！これからも一緒やで！", L10n.tr("shareCard.levelQuote", "已经成长为「{0}」啦！继续一起加油吧！", tier.title))
        }
    }

    @ViewBuilder private var mainCard: some View {
        VStack(spacing: 14) {
            switch payload {
            case .streak(let days, let best, let weekStudied, _, _):
                streakContent(days: days, best: best, weekStudied: weekStudied)
            case .lesson(let title, let emoji, let stars, let rank, let correct, let answered, let xp, let bestCombo, _, _, let dayDone):
                lessonContent(title: title, emoji: emoji, stars: stars, rank: rank, correct: correct, answered: answered, xp: xp, bestCombo: bestCombo, dayDone: dayDone)
            case .mock(let level, let total, let passLine, let passed, let lang, let read, let listen, let skipped, let paper, _, _):
                mockContent(level: level, total: total, passLine: passLine, passed: passed, lang: lang, read: read, listen: listen, skipped: skipped, paper: paper)
            case .notebook(let unlocked, let total, let latestTicket, _, _):
                notebookContent(unlocked: unlocked, total: total, latestTicket: latestTicket)
            case .level(let level, let tier, let jlpt, let totalXP, let bestCombo, let bestTowerFloor, let streak, _, _):
                levelContent(level: level, tier: tier, jlpt: jlpt, totalXP: totalXP, bestCombo: bestCombo, bestTowerFloor: bestTowerFloor, streak: streak)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(platform: Color.hex(0x161B30)).opacity(0.88))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [Theme.gold.opacity(0.85), accent.opacity(0.75), .white.opacity(0.28)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 2
                )
        )
        .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
    }

    private func streakContent(days: Int, best: Int, weekStudied: [Bool]) -> some View {
        VStack(spacing: 12) {
            Text("CONTINUOUS STUDY STREAK")
                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(Theme.gold)
            Text("🔥").font(.system(size: 62))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(days)")
                    .font(.system(size: 64, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(LinearGradient(colors: [Theme.gold, .orange, .red], startPoint: .top, endPoint: .bottom))
                Text(L10n.tr("shareCard.c37513c1", "天连胜"))
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(.orange)
            }
            Text(L10n.tr("shareCard.d8c9aacd", "历史最长 {0} 天", max(best, days)))
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.72))

            // 本周 7 天打卡
            HStack(spacing: 8) {
                let labels = ["一", "二", "三", "四", "五", "六", "日"]
                ForEach(0..<7, id: \.self) { i in
                    let on = i < weekStudied.count && weekStudied[i]
                    VStack(spacing: 4) {
                        Text(labels[i]).font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.6))
                        ZStack {
                            Circle().fill(on ? Color.orange : Color.white.opacity(0.12)).frame(width: 26, height: 26)
                            if on {
                                Image(systemName: "checkmark").font(.system(size: 11, weight: .black)).foregroundStyle(.white)
                            }
                        }
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    private func lessonContent(title: String, emoji: String, stars: Int, rank: String, correct: Int, answered: Int, xp: Int, bestCombo: Int, dayDone: Bool) -> some View {
        let acc = answered == 0 ? 100 : (correct * 100 / max(1, answered))
        return VStack(spacing: 12) {
            Text(dayDone ? "TODAY'S QUEST ALL CLEAR" : "STAGE CLEAR")
                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(Theme.gold)
            Text("\(emoji) \(title)")
                .font(.custom(Theme.jpFont, size: 20).weight(.heavy))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            HStack(spacing: 14) {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: "star.fill")
                            .font(.system(size: i == 1 ? 38 : 30))
                            .foregroundStyle(i < stars ? Theme.gold : Color.white.opacity(0.18))
                    }
                }
                SealStamp(text: rank, color: rank == "S" ? Color(platform: Color.hex(0xFF4D6D)) : Theme.gold, size: 28)
                    .rotationEffect(.degrees(-8))
            }

            HStack(spacing: 10) {
                posterStat(L10n.tr("practice.8dc15950", "正确率"), "\(acc)%", .green)
                posterStat(L10n.tr("practice.8a87faab", "最高连击"), "\(bestCombo)", .orange)
                posterStat(L10n.tr("shareCard.5afc618e", "获得经验"), "+\(xp)", Theme.gold)
            }
        }
    }

    private func mockContent(level: Int, total: Int, passLine: Int, passed: Bool, lang: Int, read: Int, listen: Int, skipped: Bool, paper: Int?) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                LevelPill(level: level)
                Text(paper.map { L10n.tr("shareCard.dfcfdaa5", "JLPT 仿真模拟 · 第{0}回", $0) } ?? L10n.tr("shareCard.c61079ba", "JLPT 模拟考试成绩单"))
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
            }

            HStack(alignment: .center, spacing: 18) {
                VStack(spacing: 2) {
                    Text("\(total)")
                        .font(.system(size: 58, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(passed ? Theme.matcha : .orange)
                    Text(L10n.tr("shareCard.55cd4642", "总分 / 180（合格线 {0}）", passLine))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white.opacity(0.7))
                }
                SealStamp(text: passed ? L10n.tr("practice.4fd078e9", "合格") : L10n.tr("shareCard.c56d07e2", "再挑戦"), color: passed ? Theme.matcha : .orange, size: 22)
                    .rotationEffect(.degrees(-10))
            }

            HStack(spacing: 10) {
                posterStat("言語知識", "\(lang)/60", Theme.coral)
                posterStat("読解", "\(read)/60", Theme.sky)
                posterStat("聴解", skipped ? L10n.tr("lesson.31a98593", "跳过") : "\(listen)/60", Color(platform: Color.hex(0xB14DFF)))
            }
        }
    }

    private func notebookContent(unlocked: Int, total: Int, latestTicket: TownTicket?) -> some View {
        let pct = Int((Double(unlocked) / Double(max(1, total)) * 100).rounded())
        return VStack(spacing: 12) {
            Text("KOTONOHA NOTEBOOK")
                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(Theme.gold)
            Text(L10n.tr("shareCard.bf7a23be", "🎫 言の葉手账"))
                .font(.custom(Theme.jpFont, size: 24).weight(.heavy))
                .foregroundStyle(.white)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(unlocked)")
                    .font(.system(size: 52, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(accent)
                Text(L10n.tr("shareCard.2d87f2ac", "/ {0} 张票根 · {1}%", total, pct))
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }

            if let t = latestTicket {
                HStack(spacing: 10) {
                    Text(t.emoji).font(.system(size: 32))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("NO.\(t.serial) · \(t.tier.label)")
                            .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            .foregroundStyle(Theme.gold)
                        Text(t.titleJa)
                            .font(.custom(Theme.jpFont, size: 15).weight(.heavy))
                            .foregroundStyle(.white)
                        Text(t.titleZh)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    Spacer()
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(accent.opacity(0.5), lineWidth: 1))
            }
        }
    }

    private func levelContent(level: Int, tier: UserStore.LevelTier, jlpt: Int, totalXP: Int, bestCombo: Int, bestTowerFloor: Int, streak: Int) -> some View {
        VStack(spacing: 12) {
            Text("KOTONOHA RANK BADGE")
                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(Theme.gold)

            LevelTierBadge(tier: tier, level: level, size: 96)

            HStack(spacing: 8) {
                Text(tier.title)
                    .font(.custom(Theme.jpFont, size: 24).weight(.heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                LevelPill(level: jlpt)
            }

            HStack(spacing: 10) {
                posterStat(L10n.tr("level.totalXP", "累计经验"), "\(totalXP) XP", Theme.gold)
                posterStat(L10n.tr("level.bestCombo", "最高连击"), L10n.tr("level.comboUnit", "{0} 连", bestCombo), .orange)
                if bestTowerFloor > 0 {
                    posterStat(L10n.tr("level.bestTower", "试炼最高"), "\(bestTowerFloor)F", Color(platform: Color.hex(0xB14DFF)))
                } else {
                    posterStat(L10n.tr("shareCard.streakDays", "连续学习"), L10n.tr("streak.daysCount", "{0} 天", streak), Theme.matcha)
                }
            }
        }
    }

    private func posterStat(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 18, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(title)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(.white.opacity(0.72))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(color.opacity(0.35), lineWidth: 1))
    }
}

// MARK: - 战绩图预览与一键分享 / 保存 / 复制弹窗

struct SharePosterSheet: View {
    let payload: ShareCardPayload
    let onClose: () -> Void

    @State private var renderedURL: URL?
    @State private var previewImage: Image?
    @State private var statusMessage: String?

    #if os(macOS)
    @State private var nsImage: NSImage?
    #else
    @State private var uiImage: UIImage?
    #endif

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Label(L10n.tr("result.eb3eb6db", "分享战绩图"), systemImage: "square.and.arrow.up")
                    .font(.headline.weight(.heavy))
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

            if let previewImage {
                previewImage
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 440)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.28), radius: 12, y: 6)
            } else {
                ProgressView(L10n.tr("shareCard.7ae3a495", "正在生成高清战绩图…"))
                    .frame(width: 260, height: 420)
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.matcha)
            }

            HStack(spacing: 10) {
                Button {
                    copyToClipboard()
                } label: {
                    Label(L10n.tr("shareCard.131571bd", "复制图片"), systemImage: "doc.on.doc")
                }
                .buttonStyle(.gameSecondary)
                .disabled(renderedURL == nil)

                #if os(macOS)
                Button {
                    savePNGOnMac()
                } label: {
                    Label(L10n.tr("shareCard.e13aadc7", "保存 PNG"), systemImage: "arrow.down.to.line")
                }
                .buttonStyle(.gameSecondary)
                .disabled(nsImage == nil)
                #endif

                if let renderedURL, let previewImage {
                    ShareLink(item: renderedURL, preview: SharePreview(payload.shareTitle, image: previewImage)) {
                        Label(L10n.tr("shareCard.2c694a22", "一键分享"), systemImage: "square.and.arrow.up")
                            .frame(minWidth: 100)
                    }
                    .buttonStyle(.game)
                    .tint(Theme.accent)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: 420)
        .background(GamePanelBackground(radius: 22))
        .fontDesign(.rounded)
        .onAppear { renderPoster() }
    }

    @MainActor
    private func renderPoster() {
        let renderer = ImageRenderer(content: SharePosterView(payload: payload))
        renderer.scale = 3.0
        let outURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("kotonoha_share_\(payload.id).png")

        #if os(macOS)
        if let img = renderer.nsImage,
           let tiff = img.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: outURL, options: .atomic)
            nsImage = img
            previewImage = Image(nsImage: img)
            renderedURL = outURL
        }
        #else
        if let img = renderer.uiImage,
           let png = img.pngData() {
            try? png.write(to: outURL, options: .atomic)
            uiImage = img
            previewImage = Image(uiImage: img)
            renderedURL = outURL
        }
        #endif
    }

    private func copyToClipboard() {
        #if os(macOS)
        guard let nsImage else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([nsImage])
        #else
        guard let uiImage else { return }
        UIPasteboard.general.image = uiImage
        #endif
        SFX.play(.coin)
        statusMessage = L10n.tr("shareCard.c1028c23", "已复制到剪贴板，可直接粘贴发送 ✓")
    }

    #if os(macOS)
    private func savePNGOnMac() {
        guard let nsImage,
              let tiff = nsImage.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = L10n.tr("shareCard.40036a73", "言の葉町战绩图.png")
        if panel.runModal() == .OK, let url = panel.url {
            try? png.write(to: url, options: .atomic)
            SFX.play(.coin)
            statusMessage = L10n.tr("shareCard.ec98c4b1", "已保存到 {0} ✓", url.lastPathComponent)
        }
    }
    #endif
}

/// 生成本周 7 天是否打卡的布尔数组（供连胜分享图使用）
@MainActor
func currentWeekStudiedFlags(store: UserStore) -> [Bool] {
    let mon = League.monday(of: Date())
    return (0..<7).map { i in
        let d = mon.addingTimeInterval(Double(i) * 86400 + 3600)
        let k = UserStore.dayKey(d)
        let log = store.state.days[k]
        return (log?.xp ?? 0) > 0 || (log?.seconds ?? 0) > 60
    }
}
