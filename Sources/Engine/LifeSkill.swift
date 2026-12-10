import SwiftUI

// MARK: - 生活力：用日语在日本生活的能力（取代原来的「N2 就绪度」）
//
// 分数仍来自 Readiness（词汇、语法、阅读、听力等的掌握度），
// 但展示上换成「在每个生活场景里能做到什么」：
//   · 总分 0〜100 对应 6 个居民等级（旅人 → 言の葉っ子）
//   · 8 个场景各有 3 条「能做到」，按该场景的学习进度逐条点亮

struct LifeLevel {
    let lv: Int
    let ja: String      // 日文称号
    let zh: String      // 中文说明
    let floor: Int      // 该级起始分
    let next: Int?      // 下一级起始分
}

struct SceneCanDo: Identifiable {
    let week: Int
    let progress: Double          // 0〜1，该场景已学内容占比
    let steps: [String]           // 3 条能做到的事，由易到难
    var id: Int { week }
    /// 已点亮几条：进度到 15%、50%、85% 各点亮一条
    var reached: Int { progress >= 0.85 ? 3 : progress >= 0.5 ? 2 : progress >= 0.15 ? 1 : 0 }
    var current: String? { reached > 0 ? steps[reached - 1] : nil }
    var nextStep: String? { reached < steps.count ? steps[reached] : nil }
}

@MainActor
enum LifeSkill {
    nonisolated static let levels: [(Int, String, String)] = [
        (0, "旅人", "刚搬来不久，只会几句简单的问候"),
        (10, "新住民", "日常最基本的事情能应付过来"),
        (25, "町の人", "大部分日常小事都能自己办好"),
        (45, "常連さん", "在熟悉的地方能自如地聊天办事"),
        (65, "町の顔", "遇到意外也能应对，还能帮别人的忙"),
        (85, "言の葉っ子", "生活起来和本地人没什么两样"),
    ]

    nonisolated static func level(_ score: Int) -> LifeLevel {
        let i = levels.lastIndex { score >= $0.0 } ?? 0
        let l = levels[i]
        return LifeLevel(lv: i + 1, ja: l.1, zh: l.2, floor: l.0, next: i + 1 < levels.count ? levels[i + 1].0 : nil)
    }

    /// 每个场景由易到难 3 条「能做到」（1 家庭 2 邻居 3 学校 4 便利店 5 定食屋 6 役所 7 公司 8 商场 9 医院）
    static let canDo: [Int: [String]] = [
        1: ["和家人日常寒暄，帮忙做家务", "聊家常，讲讲自己身边的事", "一起过节，向家人表达感谢和祝福"],
        2: ["和邻居打招呼，按规矩扔垃圾", "参加町内会，和邻居互相借东西", "心平气和地和邻居商量噪音等麻烦事"],
        3: ["听懂课堂上的指示", "自己办好选课和请假手续", "在课堂上发表自己的看法"],
        4: ["结账时要袋子、要小票", "在店里寄快递、交水电费", "办退换货，把不满说清楚"],
        5: ["看着菜单点菜、结账", "打电话订位，说清过敏和忌口", "和老板聊家常、聊吃的"],
        6: ["在窗口取号，开住民票和证明", "办理搬家迁入、国民健康保险手续", "咨询税金、在留与津贴相关规定"],
        7: ["用敬语打招呼、接电话", "向上司汇报工作，写简单的工作邮件", "在会上提方案、和同事商量"],
        8: ["问价格，试穿衣服", "办退换货和会员卡", "和店员聊穿搭，帮朋友挑礼物"],
        9: ["挂号并说出主要症状", "听懂医嘱和用药说明", "讲清以前的病史，办好住院手续"],
    ]

    static func score(_ rep: ReadinessReport) -> Int { Int((rep.overall * 100).rounded()) }

    static func scenes() -> [SceneCanDo] {
        (1...Planner.sceneCount).map { w in
            SceneCanDo(week: w, progress: Planner.sceneProgress(w), steps: canDo[w] ?? ["", "", ""])
        }
    }

    /// 首页一句话：已经能做到的最高一条，和最接近点亮的下一条
    static func headline(_ scenes: [SceneCanDo]) -> (can: String?, next: String?) {
        let lib = ContentLibrary.shared
        let best = scenes.filter { $0.reached > 0 }.max { ($0.reached, $0.progress) < ($1.reached, $1.progress) }
        let near = scenes.filter { $0.nextStep != nil }.max { $0.progress < $1.progress }
        func tag(_ s: SceneCanDo) -> String { "\(lib.area(week: s.week)?.emoji ?? "")\(lib.area(week: s.week)?.name ?? "")" }
        return (best.flatMap { b in b.current.map { "\(tag(b)) · \($0)" } },
                near.flatMap { n in n.nextStep.map { "\(tag(n)) · \($0)" } })
    }
}

extension ReadinessReport {
    /// 生活力的文字说明（取代「距离 N2 还差 x%」）
    var lifeText: String {
        let s = Int((overall * 100).rounded())
        let l = LifeSkill.level(s)
        if let n = l.next { return "生活力 \(s)% · \(l.ja)，再提高 \(n - s) 分就能成为「\(LifeSkill.level(n).ja)」" }
        return "生活力 \(s)% · \(l.ja)：生活起来已经和本地人没什么两样了 🎉"
    }
}

/// 动画数字视图：每次出现时从 0 涨到目标值，并带一个小一点的 %
struct AnimatedPercentText: View, Animatable {
    var value: Double
    var size: CGFloat = 52
    var percentSize: CGFloat = 22
    var color: Color = GameColors.ink

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text("\(Int(value.rounded()))")
                .font(.system(size: size, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(color)
            Text("%")
                .font(.system(size: percentSize, weight: .heavy, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }
}

/// 生活力卡片：大号分数 + 居民等级 + 已能做到 / 下一步 + 9 个场景的点亮情况（3×3 网格）
struct LifeSkillCard: View {
    let rep: ReadinessReport
    var showScenes = true
    @Environment(\.isCompact) private var compact
    @State private var shownScore: Double = 0
    @State private var shownBar: Double = 0

    var body: some View {
        let s = LifeSkill.score(rep)
        let lv = LifeSkill.level(s)
        let scenes = LifeSkill.scenes()
        let head = LifeSkill.headline(scenes)
        let barTarget = lv.next.map { Double(s - lv.floor) / Double(max(1, $0 - lv.floor)) } ?? 1
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                RibbonTitle(text: "🌱 生活力", color: Theme.matcha)
                Spacer()
                Text("日本語で暮らす力").font(.custom(Theme.jpFont, size: 11).weight(.bold)).foregroundStyle(.secondary)
            }
            HStack(alignment: .center, spacing: 14) {
                AnimatedPercentText(value: shownScore, size: 52, percentSize: 22, color: GameColors.ink)
                VStack(alignment: .leading, spacing: 6) {
                    Text(lv.ja).font(.custom(Theme.jpFont, size: 18).weight(.heavy))
                    Text(lv.zh).font(.caption).foregroundStyle(.secondary)
                    if let n = lv.next {
                        GameBar(value: shownBar, height: 8).tint(Theme.matcha)
                        Text("再提高 \(n - s) 分就能成为「\(LifeSkill.level(n).ja)」").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                canRow(icon: "checkmark.circle.fill", color: Theme.matcha, title: "已经能",
                       text: head.can ?? "还在慢慢适应，先从打招呼学起吧")
                if let n = head.next {
                    canRow(icon: "arrow.right.circle.fill", color: Theme.sky, title: "下一步", text: n)
                }
            }
            if showScenes {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(scenes) { sc in sceneChip(sc) }
                }
            }
        }
        .onAppear {
            shownScore = 0
            shownBar = 0
            withAnimation(.spring(response: 0.9, dampingFraction: 0.82).delay(0.08)) {
                shownScore = Double(s)
                shownBar = barTarget
            }
        }
        .onChange(of: s) { _, newVal in
            withAnimation(.spring(response: 0.7, dampingFraction: 0.82)) {
                shownScore = Double(newVal)
                shownBar = barTarget
            }
        }
    }

    func canRow(icon: String, color: Color, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).foregroundStyle(color).font(.callout)
            Text(title).font(.caption.weight(.heavy)).foregroundStyle(color).frame(width: 40, alignment: .leading)
            Text(text).font(.callout.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.1)))
    }

    func sceneChip(_ sc: SceneCanDo) -> some View {
        let a = ContentLibrary.shared.area(week: sc.week)
        let c = Color(platform: Color.hex(HomeView.areaPalette(sc.week)[1]))
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Text(a?.emoji ?? "").font(.system(size: 16))
                Text(a?.name ?? "").font(.caption.weight(.heavy)).lineLimit(1)
            }
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule().fill(i < sc.reached ? c : GameColors.track).frame(height: 5)
                }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GameColors.tile))
        .help(sc.steps.enumerated().map { "\($0.offset < sc.reached ? "✓" : "・") \($0.element)" }.joined(separator: "\n"))
    }
}
