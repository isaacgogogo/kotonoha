import SwiftUI

// MARK: - 手机底部标签栏

extension NavItem {
    /// 手机底部标签栏直接放的几页，其余收进“更多”
    static let tabs: [NavItem] = [.home, .map, .yokai, .grammar]
    var shortLabel: String {
        switch self {
        case .home: return L10n.tr("root.homeTab", "今日")
        case .map: return L10n.tr("mobileNav.46e1efeb", "地图")
        case .yokai: return L10n.tr("mobileNav.e1502c70", "错题")
        case .grammar: return L10n.tr("questions.b3e49bde", "语法")
        case .mock: return L10n.tr("mobileNav.c3e40617", "模考")
        case .notebook: return L10n.tr("mobileNav.favorites", "收藏")
        default: return label
        }
    }
}

/// 游戏里那种带厚底的方块按钮底座
struct GameTile: View {
    var color: Color
    var radius: CGFloat = 14
    var lip: CGFloat = 4
    /// 浅色底座：用浅灰描边和浅灰厚底
    var light = false
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(light ? GameColors.edge : Color.black.opacity(0.22)).offset(y: lip)
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(color)
            RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(light ? GameColors.rim : .white.opacity(0.18), lineWidth: 1.5)
        }
    }
}

/// 手机底部导航：一体式玻璃底栏，无文字标签，选中图标灵动跳动
struct GameTabBar: View {
    let badge: (NavItem) -> Int
    @ObservedObject private var router = Router.shared
    @ObservedObject private var store = UserStore.shared
    @State private var showMore = false
    @State private var bounceKick = false
    @Namespace private var ns
    static let dock = GameColors.panel
    static let slot = GameColors.tile

    var body: some View {
        let _ = store.state.settings.scene
        let inMore = ![NavItem.home, .map, .yokai, .grammar].contains(router.nav)
        HStack(alignment: .center, spacing: 2) {
            tab(.map)
            tab(.yokai)
            homeButton
            tab(.grammar)
            side(glyph: inMore ? .nav(router.nav) : .bag, label: inMore ? router.nav.shortLabel : L10n.tr("load.9b0c6c78", "更多"),
                 color: inMore ? router.nav.color : Theme.gold, selected: inMore, badge: 0) { showMore = true }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background {
            GlassShape(shape: Capsule(), tint: 0.45)
        }
        .padding(.horizontal, 14).padding(.bottom, 6)
        .background(GameColors.bg.opacity(0.001))
        .sheet(isPresented: $showMore) {
            MoreMenu(badge: badge) { item in showMore = false; go(item) }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(.clear)
        }
    }

    private func triggerBounce() {
        withAnimation(.spring(response: 0.22, dampingFraction: 0.45)) { bounceKick = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.6)) { bounceKick = false }
        }
    }

    func go(_ item: NavItem) {
        if router.nav == item {
            if item == .home {
                SFX.play(.tap)
                router.homeScrollTop = UUID()
            }
            triggerBounce()
            return
        }
        SFX.play(.flip)
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
        withAnimation(.spring(response: 0.35, dampingFraction: 0.62)) { router.nav = item }
        triggerBounce()
    }

    func tab(_ item: NavItem) -> some View {
        side(glyph: .nav(item), label: item.shortLabel, color: item.color, selected: router.nav == item, badge: badge(item)) { go(item) }
    }

    /// 中央「今日」突出按钮：直径 60pt，约三分之一（20pt）高出底部胶囊导航栏
    var homeButton: some View {
        let selected = router.nav == .home
        let count = badge(.home)
        let color = NavItem.home.color
        let diameter: CGFloat = 60
        return Button { go(.home) } label: {
            ZStack {
                // 厚底阴影，突出悬浮立体感
                Circle()
                    .fill(selected ? color.mix(.black, 0.28) : Color.black.opacity(0.22))
                    .frame(width: diameter, height: diameter)
                    .offset(y: 3)
                // 主体圆盘
                Circle()
                    .fill(
                        selected
                        ? AnyShapeStyle(LinearGradient(
                            colors: [color.mix(.white, 0.18), color],
                            startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(LinearGradient(
                            colors: [GameColors.tile, GameColors.panel],
                            startPoint: .top, endPoint: .bottom))
                    )
                    .frame(width: diameter, height: diameter)
                    .overlay(
                        Circle().strokeBorder(
                            selected ? .white.opacity(0.75) : color.opacity(0.55),
                            lineWidth: selected ? 2.5 : 2
                        )
                    )
                    .shadow(color: (selected ? color : Color.black).opacity(selected ? 0.45 : 0.18), radius: selected ? 10 : 6, y: 4)
                NavIcon(glyph: .nav(.home), size: 32)
                    .scaleEffect(selected ? (bounceKick ? 1.18 : 1.06) : 0.98)
                    .offset(y: selected ? (bounceKick ? -3 : -1) : 0)
                    .rotationEffect(.degrees(selected && bounceKick ? 6 : 0))
            }
            .frame(width: diameter, height: diameter)
            .contentShape(Circle())
            .overlay(alignment: .topTrailing) {
                if count > 0 {
                    Text("\(min(count, 99))")
                        .font(.system(size: 10, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(Theme.gold))
                        .overlay(Capsule().strokeBorder(.white, lineWidth: 1.5))
                        .offset(x: 4, y: -2)
                }
            }
            .offset(y: -18)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
        }
        .buttonStyle(.gamePlain)
        .accessibilityLabel(NavItem.home.shortLabel)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// 一体化图标按钮：去掉底部文字，切换时轻快弹跳一次 + 柔和色底胶囊
    func side(glyph: NavGlyph, label: String, color: Color, selected: Bool, badge: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                if selected {
                    Capsule()
                        .fill(color.opacity(0.22))
                        .overlay(Capsule().strokeBorder(color.opacity(0.45), lineWidth: 1.2))
                        .frame(width: 48, height: 40)
                        .matchedGeometryEffect(id: "tabSel", in: ns)
                }
                NavIcon(glyph: glyph, size: 26)
                    .scaleEffect(selected ? (bounceKick ? 1.22 : 1.10) : 0.96)
                    .saturation(selected ? 1.05 : 0.82)
                    .offset(y: selected ? (bounceKick ? -4 : -1.5) : 0)
                    .rotationEffect(.degrees(selected && bounceKick ? 7 : 0))
                    .shadow(color: selected ? color.opacity(0.42) : .clear, radius: selected ? 5 : 0, y: 2)
                    .overlay(alignment: .topTrailing) {
                        if badge > 0 {
                            Text("\(min(badge, 99))")
                                .font(.system(size: 10, weight: .heavy, design: .rounded)).monospacedDigit()
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Capsule().fill(Theme.accent))
                                .overlay(Capsule().strokeBorder(.white, lineWidth: 1.5))
                                .offset(x: 11, y: -5)
                        }
                    }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.gamePlain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// “更多”：玻璃质感底部弹出框，全部页面按分组排成网格
struct MoreMenu: View {
    let badge: (NavItem) -> Int
    let pick: (NavItem) -> Void
    @ObservedObject private var router = Router.shared
    @ObservedObject private var store = UserStore.shared

    var body: some View {
        let _ = store.state.settings.scene
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(NavItem.sections, id: \.0) { sec in
                    HStack(spacing: 6) {
                        Text("✦").foregroundStyle(Theme.gold)
                        Text(sec.0).foregroundStyle(GameColors.ink.opacity(0.65)).readableShadow()
                        Rectangle().fill(GameColors.rim.opacity(0.6)).frame(height: 1)
                    }
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .padding(.top, 10)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 10) {
                        ForEach(sec.1) { item in
                            Button { pick(item) } label: {
                                VStack(spacing: 5) {
                                    NavIcon(item, size: 30)
                                        .frame(width: 54, height: 50)
                                        .background {
                                            if router.nav == item {
                                                GameTile(color: item.color, radius: 13, lip: 4, light: false)
                                            } else {
                                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                    .fill(GameColors.tile.opacity(0.82))
                                                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(GameColors.rim.opacity(0.75), lineWidth: 0.9))
                                            }
                                        }
                                        .overlay(alignment: .topTrailing) {
                                            if badge(item) > 0 {
                                                Text("\(min(badge(item), 99))")
                                                    .font(.system(size: 10, weight: .heavy, design: .rounded)).monospacedDigit()
                                                    .foregroundStyle(.white)
                                                    .padding(.horizontal, 5).padding(.vertical, 1)
                                                    .background(Capsule().fill(Color.red))
                                                    .offset(x: 6, y: -6)
                                            }
                                        }
                                    Text(item.label)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundStyle(GameColors.ink.opacity(0.92))
                                        .readableShadow()
                                        .lineLimit(1).minimumScaleFactor(0.8)
                                }
                                .frame(maxWidth: .infinity)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.gamePlain)
                        }
                    }
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 16)
        }
        .background(GlassShape(shape: RoundedRectangle(cornerRadius: 28, style: .continuous)).ignoresSafeArea())
        .fontDesign(.rounded)
    }
}

// MARK: - 原创导航图标
//
// 全部用代码画在 24×24 的网格上，风格统一：
// 奶油色 + 一种主色的扁平贴纸，描边用主色压暗（深浅模式都看得清），圆角接头，左上一点高光。

enum NavGlyph: Equatable {
    case nav(NavItem)
    case bag

    var main: Color {
        let v: UInt32
        switch self {
        case .bag: v = 0xD99A3D
        case .nav(let n):
            switch n {
            case .home: v = 0xF29A38
            case .map: v = 0x37B3A4
            case .yokai: v = 0x8E6FD8
            case .mock: v = 0xF2B634
            case .vocab: v = 0x4A8FE0
            case .grammar: v = 0xDE6E4B
            case .readingLib: v = 0x3AA5C9
            case .tadoku: v = 0xE8554E
            case .wordDrill: v = 0xEC6A8C
            case .sentenceDrill: v = 0x6C7BE0
            case .particles: v = 0xF29A38
            case .listening: v = 0x5C7CFA
            case .translate: v = 0xE8554E
            case .notebook: v = 0xD98236
            case .stats: v = 0x4A8FE0
            case .settings: v = 0x8A8FA8
            }
        }
        return Color(platform: Color.hex(v))
    }
}

struct NavIcon: View {
    let glyph: NavGlyph
    var size: CGFloat = 24
    /// 换主色（例如红色圆按钮上的房子改成黄色屋顶）
    var tint: Color?

    init(_ item: NavItem, size: CGFloat = 24) { glyph = .nav(item); self.size = size }
    init(glyph: NavGlyph, size: CGFloat = 24, tint: Color? = nil) { self.glyph = glyph; self.size = size; self.tint = tint }

    var body: some View {
        Canvas { ctx, sz in
            let k = sz.width / 24
            // 外层只投一次柔和的影子，里层把整个图标画成一张
            ctx.drawLayer { outer in
                outer.addFilter(.shadow(color: .black.opacity(0.28), radius: 0.9 * k, x: 0, y: 0.8 * k))
                outer.drawLayer { inner in
                    var c = inner
                    c.scaleBy(x: k, y: k)
                    NavIconPainter(c: c, main: tint ?? glyph.main).draw(glyph)
                }
            }
        }
        .frame(width: size, height: size)
        .drawingGroup()
        .accessibilityHidden(true)
    }
}

/// 拟物风格的画笔：渐变着色、顶部高光、内侧暗边、细描边，外加金属、纸张、木头几种材质
private struct NavIconPainter {
    var c: GraphicsContext
    let main: Color

    static func hex(_ v: UInt32) -> Color { Color(platform: Color.hex(v)) }
    let skin = hex(0xFFD5B0)
    let hair = hex(0x4A3428)
    let wood = hex(0x9A5B34)
    let red = hex(0xE5484D)

    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    func poly(_ pts: [(CGFloat, CGFloat)]) -> Path {
        Path { q in q.addLines(pts.map { p($0.0, $0.1) }); q.closeSubpath() }
    }
    func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .continuous)
    }
    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
    func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)) }

    // MARK: 着色

    func vgrad(_ r: CGRect, _ stops: [(Color, CGFloat)]) -> GraphicsContext.Shading {
        .linearGradient(Gradient(stops: stops.map { .init(color: $0.0, location: $0.1) }),
                        startPoint: p(r.midX, r.minY), endPoint: p(r.midX, r.maxY))
    }
    func hgrad(_ r: CGRect, _ stops: [(Color, CGFloat)]) -> GraphicsContext.Shading {
        .linearGradient(Gradient(stops: stops.map { .init(color: $0.0, location: $0.1) }),
                        startPoint: p(r.minX, r.midY), endPoint: p(r.maxX, r.midY))
    }
    /// 形状内侧上沿的一圈亮边
    func innerLight(_ path: Path, _ a: Double = 0.6) {
        var g = c; g.clip(to: path); g.translateBy(x: 0, y: 0.55)
        g.stroke(path, with: .color(.white.opacity(a)), lineWidth: 0.9)
    }
    /// 形状内侧下沿的暗边
    func innerShade(_ path: Path, _ a: Double = 0.22) {
        var g = c; g.clip(to: path); g.translateBy(x: 0, y: -0.7)
        g.stroke(path, with: .color(.black.opacity(a)), lineWidth: 1.3)
    }
    /// 上半部分的镜面反光
    func gloss(_ path: Path, _ a: Double) {
        guard a > 0 else { return }
        var g = c; g.clip(to: path)
        let r = path.boundingRect
        let cap = oval(r.minX - r.width * 0.25, r.minY - r.height * 0.62, r.width * 1.5, r.height * 1.1)
        g.fill(cap, with: vgrad(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * 0.48),
                                [(.white.opacity(a), 0), (.white.opacity(a * 0.15), 1)]))
    }
    func rim(_ path: Path, _ col: Color, _ w: CGFloat = 0.55) { c.stroke(path, with: .color(col), lineWidth: w) }

    /// 光亮的漆面 / 塑料
    func glossy(_ path: Path, _ base: Color, gloss g: Double = 0.38) {
        let r = path.boundingRect
        c.fill(path, with: vgrad(r, [(base.mix(.white, 0.28), 0), (base, 0.55), (base.mix(.black, 0.2), 1)]))
        innerShade(path); innerLight(path); gloss(path, g)
        rim(path, base.mix(.black, 0.48))
    }
    /// 哑光（布料、木头）
    func matte(_ path: Path, _ base: Color) { glossy(path, base, gloss: 0) }
    /// 纸
    func paper(_ path: Path, warm: Double = 0) {
        let r = path.boundingRect
        let top = Color(red: 1, green: 0.995 - warm * 0.03, blue: 0.98 - warm * 0.08)
        let bot = Color(red: 0.93, green: 0.9 - warm * 0.02, blue: 0.84 - warm * 0.05)
        c.fill(path, with: vgrad(r, [(top, 0), (bot, 1)]))
        innerShade(path, 0.1); innerLight(path, 0.8)
        rim(path, Color(red: 0.66, green: 0.6, blue: 0.52))
    }
    enum Metal { case gold, silver }
    func metalShading(_ r: CGRect, _ m: Metal) -> GraphicsContext.Shading {
        switch m {
        case .gold: return vgrad(r, [(Self.hex(0xFFF4B8), 0), (Self.hex(0xF6C843), 0.3), (Self.hex(0xC88912), 0.55), (Self.hex(0xF3C24B), 0.78), (Self.hex(0x9A6508), 1)])
        case .silver: return vgrad(r, [(Self.hex(0xFFFFFF), 0), (Self.hex(0xD4D8E2), 0.32), (Self.hex(0x8C93A6), 0.56), (Self.hex(0xC9CED9), 0.8), (Self.hex(0x6A7186), 1)])
        }
    }
    func metal(_ path: Path, _ m: Metal) {
        c.fill(path, with: metalShading(path.boundingRect, m))
        innerLight(path, 0.75)
        rim(path, m == .gold ? Self.hex(0x7A4E05) : Self.hex(0x4D5366))
    }
    func metalStroke(_ path: Path, _ m: Metal, _ w: CGFloat) {
        let r = path.boundingRect.insetBy(dx: -w, dy: -w)
        let edge = m == .gold ? Self.hex(0x7A4E05) : Self.hex(0x4D5366)
        c.stroke(path, with: .color(edge), style: StrokeStyle(lineWidth: w + 0.9, lineCap: .round, lineJoin: .round))
        c.stroke(path, with: metalShading(r, m), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    func line(_ path: Path, _ col: Color, _ w: CGFloat = 0.6) {
        c.stroke(path, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    func seg(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat)) -> Path {
        Path { q in q.move(to: p(a.0, a.1)); q.addLine(to: p(b.0, b.1)) }
    }
    func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ col: Color) { c.fill(circle(x, y, r), with: .color(col)) }
    /// 亮晶晶的眼睛
    func eye(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        dot(x, y, r, Self.hex(0x2A2238))
        dot(x + r * 0.35, y - r * 0.38, r * 0.38, .white)
    }
    /// 压印 / 凸起的文字
    func glyph(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ col: Color, emboss: Color = .black.opacity(0.3)) {
        let t = { (col: Color) in Text(s).font(.system(size: size, weight: .heavy, design: .rounded)).foregroundColor(col) }
        c.draw(t(emboss), at: p(x, y + 0.45))
        c.draw(t(col), at: p(x, y))
    }
    /// 键帽：底座 + 内凹的顶面 + 字
    func keycap(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ base: Color, _ text: String, _ textCol: Color) {
        let outer = rr(x, y, s, s, s * 0.24)
        c.fill(outer, with: vgrad(outer.boundingRect, [(base.mix(.black, 0.05), 0), (base.mix(.black, 0.32), 1)]))
        rim(outer, base.mix(.black, 0.55))
        let top = rr(x + s * 0.1, y + s * 0.06, s * 0.8, s * 0.76, s * 0.18)
        c.fill(top, with: vgrad(top.boundingRect, [(base.mix(.white, 0.38), 0), (base.mix(.white, 0.08), 1)]))
        innerLight(top, 0.7)
        gloss(top, 0.3)
        glyph(text, x + s / 2, y + s * 0.44, s * 0.52, textCol, emboss: base.mix(.black, 0.45).opacity(0.6))
    }
    /// 带尾巴的气泡（一条完整路径，描边不会穿帮）
    func bubble(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, tail: (CGFloat, CGFloat, CGFloat, CGFloat)) -> Path {
        Path { q in
            q.move(to: p(x + r, y))
            q.addArc(tangent1End: p(x + w, y), tangent2End: p(x + w, y + h), radius: r)
            q.addArc(tangent1End: p(x + w, y + h), tangent2End: p(x, y + h), radius: r)
            q.addLine(to: p(tail.1, y + h)); q.addLine(to: p(tail.2, tail.3)); q.addLine(to: p(tail.0, y + h))
            q.addArc(tangent1End: p(x, y + h), tangent2End: p(x, y), radius: r)
            q.addArc(tangent1End: p(x, y), tangent2End: p(x + w, y), radius: r)
            q.closeSubpath()
        }
    }

    func draw(_ g: NavGlyph) {
        switch g {
        case .bag: bag()
        case .nav(let n):
            switch n {
            case .home: home()
            case .map: map()
            case .yokai: mistakeBook()
            case .mock: trophy()
            case .vocab: book()
            case .grammar: scroll()
            case .readingLib: openBook()
            case .tadoku: stack()
            case .wordDrill: cards()
            case .sentenceDrill: blocks()
            case .particles: keycap(3, 3, 18, main, "は", .white)
            case .listening: headphones()
            case .translate: translate()
            case .notebook: notebook()
            case .stats: chart()
            case .settings: gear()
            }
        }
    }

    // MARK: 各个图标

    // 今日：小房子
    func home() {
        matte(rr(15.2, 4.6, 2.8, 5.5, 0.5), Self.hex(0xB5523B))
        let wall = rr(5.4, 10.2, 13.2, 11, 1.2)
        paper(wall, warm: 1)
        // 屋檐投在墙上的影子
        var g = c; g.clip(to: wall)
        g.fill(rr(4, 9, 16, 3.6, 0), with: vgrad(CGRect(x: 4, y: 10, width: 16, height: 2.6), [(.black.opacity(0.18), 0), (.clear, 1)]))
        let roof = poly([(2, 13), (12, 3.4), (22, 13), (20.8, 13.9), (3.2, 13.9)])
        glossy(roof, main, gloss: 0.45)
        // 瓦片的横纹
        var t = c; t.clip(to: roof)
        for y in [7.6, 10.2, 12.8] as [CGFloat] {
            t.stroke(seg((2, y), (22, y)), with: .color(main.mix(.black, 0.35).opacity(0.45)), lineWidth: 0.5)
            t.stroke(seg((2, y + 0.5), (22, y + 0.5)), with: .color(.white.opacity(0.25)), lineWidth: 0.4)
        }
        rim(roof, main.mix(.black, 0.48))
        let door = rr(10, 14.2, 4, 7, 1.4)
        glossy(door, wood, gloss: 0.15)
        line(seg((12, 15), (12, 20.6)), wood.mix(.black, 0.35).opacity(0.6), 0.45)
        dot(13.2, 17.9, 0.42, Self.hex(0xF6C843))
        for x in [6.6, 15.4] as [CGFloat] {
            let w = rr(x, 13.4, 2.9, 2.9, 0.5)
            c.fill(w, with: vgrad(w.boundingRect, [(Self.hex(0xE6F6FF), 0), (Self.hex(0x7CC2EE), 0.6), (Self.hex(0x4D9ED6), 1)]))
            line(seg((x + 1.45, 13.5), (x + 1.45, 16.2)), .white, 0.45); line(seg((x + 0.1, 14.85), (x + 2.8, 14.85)), .white, 0.45)
            rim(w, wood.mix(.black, 0.2), 0.6)
        }
    }

    // 场景地图：三折地图 + 定位针
    func map() {
        let panels = [poly([(2.6, 5.8), (8.8, 3.8), (8.8, 18.6), (2.6, 20.6)]),
                      poly([(8.8, 3.8), (15.2, 5.8), (15.2, 20.6), (8.8, 18.6)]),
                      poly([(15.2, 5.8), (21.4, 3.8), (21.4, 18.6), (15.2, 20.6)])]
        var all = Path(); panels.forEach { all.addPath($0) }
        for (i, pn) in panels.enumerated() {
            let r = pn.boundingRect
            let shade: Double = i == 1 ? 0 : 0.08
            c.fill(pn, with: hgrad(r, [(Color(white: 0.99 - shade), 0), (Color(red: 0.92 - shade, green: 0.9 - shade, blue: 0.83 - shade), 1)]))
        }
        var g = c; g.clip(to: all)
        g.fill(oval(1, 10.5, 10, 9), with: .color(Self.hex(0x9ED98A).opacity(0.85)))
        g.fill(oval(15.5, 3, 8, 6), with: .color(Self.hex(0x9ED98A).opacity(0.85)))
        g.stroke(Path { q in q.move(to: p(17, 3)); q.addQuadCurve(to: p(13.5, 21), control: p(11, 12)) }, with: .color(Self.hex(0x6FB9EA)), lineWidth: 1.6)
        g.stroke(Path { q in q.move(to: p(4.5, 17.5)); q.addQuadCurve(to: p(13, 12.5), control: p(7, 11)) },
                 with: .color(red), style: StrokeStyle(lineWidth: 0.7, lineCap: .round, dash: [1, 1]))
        for pn in panels { rim(pn, Color(red: 0.6, green: 0.55, blue: 0.47)) }
        dot(13.4, 15.2, 1.3, .black.opacity(0.15))
        let pin = Path { q in
            q.addArc(center: p(13.4, 8.6), radius: 3.6, startAngle: .degrees(145), endAngle: .degrees(35), clockwise: false)
            q.addLine(to: p(13.4, 15)); q.closeSubpath()
        }
        glossy(pin, red, gloss: 0.5)
        let hole = circle(13.4, 8.5, 1.35)
        c.fill(hole, with: vgrad(hole.boundingRect, [(Color(white: 0.85), 0), (.white, 1)]))
    }

    /// 一个小人：肩膀 + 头 + 头发
    func person(_ x: CGFloat, _ headY: CGFloat, _ hr: CGFloat, _ shoulderY: CGFloat, _ sr: CGFloat, _ shirt: Color, eyes: Bool) {
        let body = Path { q in q.addArc(center: p(x, shoulderY), radius: sr, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false); q.closeSubpath() }
        glossy(body, shirt, gloss: 0.3)
        line(Path { q in q.move(to: p(x - 1.4, shoulderY - sr + 0.4)); q.addQuadCurve(to: p(x + 1.4, shoulderY - sr + 0.4), control: p(x, shoulderY - sr + 2)) }, shirt.mix(.black, 0.4), 0.5)
        let head = circle(x, headY, hr)
        glossy(head, skin, gloss: 0.25)
        var g = c; g.clip(to: head)
        let hairP = Path { q in
            q.move(to: p(x - hr - 1, headY + hr * 0.1))
            q.addQuadCurve(to: p(x + hr * 0.2, headY - hr * 0.35), control: p(x - hr * 0.4, headY - hr * 0.2))
            q.addQuadCurve(to: p(x + hr + 1, headY + hr * 0.2), control: p(x + hr * 0.8, headY - hr * 0.5))
            q.addLine(to: p(x + hr + 1, headY - hr - 1)); q.addLine(to: p(x - hr - 1, headY - hr - 1)); q.closeSubpath()
        }
        g.fill(hairP, with: vgrad(hairP.boundingRect, [(hair.mix(.white, 0.25), 0), (hair, 1)]))
        rim(head, skin.mix(.black, 0.45))
        if eyes {
            eye(x - hr * 0.38, headY + hr * 0.2, hr * 0.17); eye(x + hr * 0.38, headY + hr * 0.2, hr * 0.17)
            dot(x - hr * 0.62, headY + hr * 0.5, hr * 0.17, Color.pink.opacity(0.45)); dot(x + hr * 0.62, headY + hr * 0.5, hr * 0.17, Color.pink.opacity(0.45))
        }
    }

    // 町の人々：两个人
    func people() {
        person(16.2, 8.4, 3, 20.2, 5.2, main, eyes: false)
        person(9.2, 10.2, 3.7, 22, 6.4, Self.hex(0x4A8FE0), eyes: true)
    }

    // 错题本：温润便签夹 + 红色重点标记
    func mistakeBook() {
        let board = rr(4.2, 4.0, 15.6, 17.6, 2.0)
        glossy(board, main, gloss: 0.25)
        let sheet = rr(6.0, 6.2, 12.0, 13.6, 1.0)
        paper(sheet, warm: 1)
        metal(rr(8.8, 2.4, 6.4, 3.0, 1.0), .silver)
        for y in [9.4, 12.2, 15.0] as [CGFloat] {
            line(seg((8.0, y), (15.6, y)), Self.hex(0x7A748A).opacity(0.65), 0.65)
        }
        // 右下角朱红圆章
        glossy(circle(15.6, 16.4, 2.5), red, gloss: 0.35)
        line(Path { q in q.move(to: p(14.5, 16.5)); q.addLine(to: p(15.3, 17.3)); q.addLine(to: p(16.9, 15.4)) }, .white, 0.9)
    }

    // 言の葉手账：奶油色和风印章手账本 + 红色书签带
    func notebook() {
        let cover = rr(4.6, 3.0, 14.8, 17.8, 2.0)
        glossy(cover, main, gloss: 0.28)
        let spine = rr(4.6, 3.0, 2.8, 17.8, 1.4)
        glossy(spine, main.mix(.black, 0.24), gloss: 0.18)
        let label = rr(9.2, 5.8, 7.6, 5.2, 0.9)
        paper(label, warm: 2)
        line(seg((10.6, 7.6), (15.4, 7.6)), wood.opacity(0.65), 0.55)
        line(seg((11.0, 9.2), (15.0, 9.2)), wood.opacity(0.55), 0.55)
        // 印章小圆章
        glossy(circle(14.8, 15.4, 2.2), red, gloss: 0.2)
        // 红色书签带
        glossy(poly([(13.8, 20.2), (15.8, 20.2), (15.8, 23.2), (14.8, 22.3), (13.8, 23.2)]), red, gloss: 0.25)
    }

    // 模考：奖杯
    func trophy() {
        metalStroke(Path { q in q.move(to: p(7, 6.2)); q.addCurve(to: p(8.2, 12.6), control1: p(2.4, 5.8), control2: p(3.2, 11.8)) }, .gold, 1.3)
        metalStroke(Path { q in q.move(to: p(17, 6.2)); q.addCurve(to: p(15.8, 12.6), control1: p(21.6, 5.8), control2: p(20.8, 11.8)) }, .gold, 1.3)
        metal(rr(10.8, 13.8, 2.4, 3.2, 0.4), .gold)
        metal(oval(9.4, 15.8, 5.2, 1.8), .gold)
        let cup = Path { q in
            q.move(to: p(6.3, 4)); q.addLine(to: p(17.7, 4))
            q.addCurve(to: p(12, 15), control1: p(17.7, 11), control2: p(15.5, 15))
            q.addCurve(to: p(6.3, 4), control1: p(8.5, 15), control2: p(6.3, 11))
            q.closeSubpath()
        }
        c.fill(cup, with: hgrad(cup.boundingRect, [(Self.hex(0xB07A0C), 0), (Self.hex(0xFFF2B0), 0.3), (Self.hex(0xF4C443), 0.55), (Self.hex(0xC98B12), 0.85), (Self.hex(0x8A5806), 1)]))
        innerLight(cup, 0.6)
        rim(cup, Self.hex(0x7A4E05))
        let lip = oval(6.3, 3.2, 11.4, 1.8)
        c.fill(lip, with: vgrad(lip.boundingRect, [(Self.hex(0x8A5806), 0), (Self.hex(0xD9A42A), 1)]))
        rim(lip, Self.hex(0x7A4E05), 0.5)
        glyph("★", 12, 8.7, 6, Self.hex(0xFFF6C8), emboss: Self.hex(0x8A5806).opacity(0.7))
        let base = rr(7, 17.6, 10, 3.8, 0.9)
        glossy(base, Self.hex(0x5B3A29), gloss: 0.25)
        metal(rr(9.6, 18.7, 4.8, 1.5, 0.3), .gold)
    }

    // N3 补强：花盆里的嫩芽
    func sprout() {
        let terra = Self.hex(0xD9774A)
        line(Path { q in q.move(to: p(12, 14.4)); q.addQuadCurve(to: p(12, 9.2), control: p(12.8, 11.5)) }, Self.hex(0x3E8E3A), 1.3)
        let left = Path { q in q.move(to: p(12, 11.2)); q.addQuadCurve(to: p(3.6, 7.6), control: p(5.4, 12.8)); q.addQuadCurve(to: p(12, 11.2), control: p(8.4, 5.2)); q.closeSubpath() }
        let right = Path { q in q.move(to: p(12, 9.6)); q.addQuadCurve(to: p(20.4, 4.2), control: p(19.6, 11.2)); q.addQuadCurve(to: p(12, 9.6), control: p(13.2, 3.2)); q.closeSubpath() }
        glossy(left, main.mix(.white, 0.12), gloss: 0.45)
        glossy(right, main, gloss: 0.45)
        line(Path { q in q.move(to: p(11.4, 11)); q.addQuadCurve(to: p(5, 8), control: p(8, 8.6)) }, .white.opacity(0.55), 0.45)
        line(Path { q in q.move(to: p(12.6, 9.4)); q.addQuadCurve(to: p(19, 5), control: p(16, 6)) }, .white.opacity(0.55), 0.45)
        glossy(poly([(6.6, 15.4), (17.4, 15.4), (16.2, 21.6), (7.8, 21.6)]), terra, gloss: 0.15)
        glossy(rr(5.6, 13.6, 12.8, 2.6, 0.8), terra.mix(.white, 0.1), gloss: 0.35)
        c.fill(oval(7.2, 13.9, 9.6, 1.4), with: .color(Self.hex(0x4A3020)))
    }

    // 词汇本：精装书 + 书签
    func book() {
        let pages = rr(7.4, 4.4, 12.4, 17.4, 1)
        paper(pages, warm: 1)
        for i in 0..<4 { line(seg((8.2, 20.2 + CGFloat(i) * 0.4), (19.2, 20.2 + CGFloat(i) * 0.4)), Color(white: 0.6).opacity(0.5), 0.25) }
        let cover = rr(4.8, 3, 13.4, 17.6, 1.6)
        glossy(cover, main, gloss: 0.32)
        glossy(rr(4.8, 3, 3.2, 17.6, 1.4), main.mix(.black, 0.25), gloss: 0.2)
        for y in [5.2, 18.2] as [CGFloat] { metal(rr(4.9, y, 3, 0.7, 0.2), .gold) }
        metal(rr(10, 6.6, 6.4, 4, 0.6), .gold)
        line(seg((11.2, 8.1), (15.2, 8.1)), Self.hex(0x8A5806).opacity(0.7), 0.45)
        line(seg((11.8, 9.3), (14.6, 9.3)), Self.hex(0x8A5806).opacity(0.7), 0.45)
        glossy(poly([(14.4, 19.6), (16.2, 19.6), (16.2, 23.2), (15.3, 22.3), (14.4, 23.2)]), red, gloss: 0.3)
    }

    // 语法辞典：卷轴
    func scroll() {
        let sheet = rr(6, 5, 12, 14, 0.3)
        paper(sheet, warm: 2)
        for (y, w) in [(8.6, 7.0), (10.6, 8.0), (12.6, 6.0), (14.6, 7.5)] as [(CGFloat, CGFloat)] {
            line(seg((8, y), (8 + w, y)), Self.hex(0x6B5B4B).opacity(0.65), 0.6)
        }
        glossy(rr(14.4, 15.6, 2, 2, 0.3), red, gloss: 0.1)
        for y in [3.0, 17.4] as [CGFloat] {
            glossy(rr(4.4, y, 15.2, 3.2, 1.6), wood, gloss: 0.4)
            metal(rr(3, y + 0.2, 1.8, 2.8, 0.7), .gold)
            metal(rr(19.2, y + 0.2, 1.8, 2.8, 0.7), .gold)
        }
    }

    // 阅读训练：摊开的书
    func openBook() {
        glossy(Path { q in q.addLines([p(12, 8.6), p(1.8, 6.6), p(1.8, 19.8), p(12, 21.8), p(22.2, 19.8), p(22.2, 6.6)]); q.closeSubpath() }, main, gloss: 0.2)
        for (sign, x0) in [(-1.0, 12.0), (1.0, 12.0)] as [(CGFloat, CGFloat)] {
            for k in stride(from: 1.2, through: 0.4, by: -0.4) as StrideThrough<CGFloat> {
                let pg = poly([(x0, 7 + k), (x0 + sign * 8.4, 4.6 + k), (x0 + sign * 8.4, 17.8 + k), (x0, 20 + k)])
                c.fill(pg, with: .color(Color(white: 0.93 - Double(k) * 0.05))); rim(pg, Color(white: 0.6), 0.3)
            }
            let pg = poly([(x0, 7), (x0 + sign * 8.4, 4.6), (x0 + sign * 8.4, 17.8), (x0, 20)])
            let r = pg.boundingRect
            let stops: [(Color, CGFloat)] = [(.white, 0), (Color(red: 0.97, green: 0.95, blue: 0.9), 0.75), (Color(red: 0.84, green: 0.8, blue: 0.72), 1)]
            c.fill(pg, with: sign < 0 ? hgrad(r, stops) : hgrad(r, stops.reversed().map { ($0.0, 1 - $0.1) }))
            rim(pg, Color(red: 0.6, green: 0.55, blue: 0.47), 0.45)
            for y in [8.6, 10.8, 13.0, 15.2] as [CGFloat] {
                let xa = x0 + sign * 1.8, xb = x0 + sign * 6.8
                line(seg((xa, y - (sign < 0 ? 0 : 0) + abs(xa - x0) * -0.28 + 0.4), (xb, y + abs(xb - x0) * -0.28 + 0.4)), Self.hex(0x8A8F9E).opacity(0.7), 0.45)
            }
        }
    }

    /// 横放的一本书（书脊朝外）
    func spineBook(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ col: Color) {
        let pages = rr(x + w - 3.4, y + 0.7, 3, h - 1.4, 0.4)
        glossy(rr(x, y, w, h, 1.1), col, gloss: 0.35)
        paper(pages, warm: 1)
        for i in 1..<4 { line(seg((x + w - 3.2, y + 0.7 + (h - 1.4) * CGFloat(i) / 4), (x + w - 0.6, y + 0.7 + (h - 1.4) * CGFloat(i) / 4)), Color(white: 0.6).opacity(0.6), 0.25) }
        metal(rr(x + 1.6, y + 0.4, 0.7, h - 0.8, 0.2), .gold)
        metal(rr(x + 3, y + 0.4, 0.7, h - 0.8, 0.2), .gold)
    }

    // 多读：一摞书
    func stack() {
        spineBook(3, 15.6, 18, 5.4, main)
        spineBook(4.6, 10.4, 15.6, 5.2, Self.hex(0x4A8FE0))
        spineBook(3.8, 5.2, 14.2, 5.2, Self.hex(0x4CB782))
    }

    // 记单词：两张卡片
    func cards() {
        var back = self
        back.c.translateBy(x: 12, y: 12); back.c.rotate(by: .degrees(-14)); back.c.translateBy(x: -12, y: -12)
        let bp = rr(4.4, 3.6, 12, 16, 1.8)
        back.glossy(bp, main, gloss: 0.3)
        back.rim(rr(5.6, 4.8, 9.6, 13.6, 1.2), .white.opacity(0.55), 0.6)
        var front = self
        front.c.translateBy(x: 12, y: 12); front.c.rotate(by: .degrees(8)); front.c.translateBy(x: -12, y: -12)
        front.c.fill(rr(8.5, 5.8, 12, 16, 2), with: .color(.black.opacity(0.18)))
        let fp = rr(8, 5, 12, 16, 2)
        front.paper(fp)
        front.glyph("あ", 14, 12.4, 8.6, main, emboss: main.mix(.black, 0.5).opacity(0.35))
        front.line(seg((10.5, 17.6), (17.5, 17.6)), Color(white: 0.7), 0.5)
    }

    /// 斜视角的方块
    func cube(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ col: Color, _ t: String) {
        let d = s * 0.34
        let top = poly([(x, y), (x + d, y - d), (x + s + d, y - d), (x + s, y)])
        let side = poly([(x + s, y), (x + s + d, y - d), (x + s + d, y + s - d), (x + s, y + s)])
        let front = rr(x, y, s, s, 0.6)
        c.fill(top, with: .color(col.mix(.white, 0.35))); rim(top, col.mix(.black, 0.5), 0.45)
        c.fill(side, with: .color(col.mix(.black, 0.25))); rim(side, col.mix(.black, 0.5), 0.45)
        glossy(front, col, gloss: 0.22)
        glyph(t, x + s / 2, y + s / 2 - 0.2, s * 0.62, .white, emboss: col.mix(.black, 0.5).opacity(0.6))
    }

    // 排列句子：积木
    func blocks() {
        cube(2.4, 13.2, 7.4, main, "文")
        cube(11, 13.2, 7.4, Self.hex(0xF2A93B), "の")
        cube(6.7, 5.8, 7.4, Self.hex(0x2FA89A), "は")
    }

    // 听力：耳机
    func headphones() {
        let band = Path { q in
            q.addArc(center: p(12, 13.2), radius: 8.8, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            q.addLine(to: p(19.4, 13.2))
            q.addArc(center: p(12, 13.2), radius: 7.4, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
            q.closeSubpath()
        }
        metal(band, .silver)
        let pad = Path { q in
            q.addArc(center: p(12, 13.2), radius: 7.4, startAngle: .degrees(215), endAngle: .degrees(325), clockwise: false)
            q.addArc(center: p(12, 13.2), radius: 6.2, startAngle: .degrees(325), endAngle: .degrees(215), clockwise: true)
            q.closeSubpath()
        }
        glossy(pad, Self.hex(0x34384A), gloss: 0.3)
        for x in [3.0, 19.0] as [CGFloat] { metal(rr(x, 11.4, 2, 2.6, 0.5), .silver) }
        for (x, inner) in [(2.2, 5.6), (16.6, 16.4)] as [(CGFloat, CGFloat)] {
            glossy(rr(x, 12.4, 5.2, 9, 2.4), main, gloss: 0.45)
            glossy(rr(inner, 13.4, 2, 7, 1), Self.hex(0x2C2F3E), gloss: 0.2)
        }
    }

    // 翻译工坊：「中」→「あ」两个键帽
    func translate() {
        keycap(2, 2, 13, main, "中", .white)
        keycap(9, 9, 13, Color(white: 0.96), "あ", main)
    }

    // 场景对话：两个气泡
    func bubbles() {
        let back = bubble(8.6, 9.4, 13, 8.8, 3, tail: (15.6, 18.6, 19.4, 21.4))
        paper(back)
        for x in [12.6, 15.1, 17.6] as [CGFloat] { dot(x, 13.8, 0.75, Color(white: 0.55)) }
        let front = bubble(2.2, 3, 13.6, 9.8, 3.2, tail: (5.2, 9.2, 4.6, 16.4))
        glossy(front, main, gloss: 0.45)
        for x in [5.9, 9, 12.1] as [CGFloat] { dot(x, 8.2, 1.05, .white) }
    }

    // 学习统计：卡片上的柱状图 + 上扬的箭头
    func chart() {
        paper(rr(2.4, 3, 19.2, 18.6, 3))
        line(seg((4.6, 19), (19.4, 19)), Color(white: 0.55), 0.6)
        for (x, top, col) in [(5.4, 13.6, Self.hex(0x8EC5F2)), (10.3, 9.6, main), (15.2, 11.6, Self.hex(0x4CB782))] as [(CGFloat, CGFloat, Color)] {
            glossy(rr(x, top, 3.6, 19 - top, 0.8), col, gloss: 0.35)
        }
        let trend = Path { q in q.move(to: p(4.8, 11)); q.addLine(to: p(9.6, 7.4)); q.addLine(to: p(13.6, 9)); q.addLine(to: p(18.4, 5.2)) }
        line(trend, .white, 2); line(trend, red, 1.1)
        glossy(poly([(19.6, 4.2), (16.4, 4.6), (18.8, 7.2)]), red, gloss: 0.2)
    }

    // 设置：金属齿轮
    func gear() {
        var g = Path()
        for k in 0..<8 {
            let a = Double(k) * 45
            for (i, (deg, r)) in [(a - 17, 7.4), (a - 9, 9.8), (a + 9, 9.8), (a + 17, 7.4)].enumerated() {
                let rad = deg * .pi / 180
                let pt = p(12 + CGFloat(r) * CGFloat(cos(rad)), 12 + CGFloat(r) * CGFloat(sin(rad)))
                if k == 0 && i == 0 { g.move(to: pt) } else { g.addLine(to: pt) }
            }
        }
        g.closeSubpath()
        metal(g, .silver)
        rim(circle(12, 12, 5.6), Self.hex(0x6A7186).opacity(0.7), 0.6)
        let hub = circle(12, 12, 3)
        c.fill(hub, with: vgrad(hub.boundingRect, [(Self.hex(0x2A2E3C), 0), (Self.hex(0x5A6075), 1)]))
        rim(hub, Self.hex(0x2A2E3C), 0.5)
    }

    // 背包
    func bag() {
        line(Path { q in q.move(to: p(9.2, 7.2)); q.addQuadCurve(to: p(14.8, 7.2), control: p(12, 2)) }, main.mix(.black, 0.55), 1.8)
        line(Path { q in q.move(to: p(9.2, 7.2)); q.addQuadCurve(to: p(14.8, 7.2), control: p(12, 2)) }, main.mix(.black, 0.25), 1)
        let body = rr(4.2, 6.4, 15.6, 15.2, 4.6)
        glossy(body, main, gloss: 0.2)
        let flap = Path { q in
            q.move(to: p(4.6, 11)); q.addLine(to: p(4.6, 10.5))
            q.addQuadCurve(to: p(9, 6.4), control: p(4.6, 6.4)); q.addLine(to: p(15, 6.4))
            q.addQuadCurve(to: p(19.4, 10.5), control: p(19.4, 6.4)); q.addLine(to: p(19.4, 11))
            q.addQuadCurve(to: p(4.6, 11), control: p(12, 14.6)); q.closeSubpath()
        }
        glossy(flap, main.mix(.black, 0.18), gloss: 0.3)
        line(Path { q in q.move(to: p(6, 11)); q.addQuadCurve(to: p(18, 11), control: p(12, 13.4)) }, .white.opacity(0.45), 0.4)
        let pocket = rr(7.6, 14.6, 8.8, 5.4, 1.8)
        glossy(pocket, main.mix(.white, 0.12), gloss: 0.25)
        c.stroke(rr(8.4, 15.3, 7.2, 4, 1.3), with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 0.35, dash: [0.6, 0.5]))
        metal(rr(10.7, 11, 2.6, 3, 0.6), .gold)
        c.fill(rr(11.4, 11.8, 1.2, 1.4, 0.3), with: .color(main.mix(.black, 0.4)))
    }
}

/// 页面大标题：原创图标 + 标题文字
struct PageTitle: View {
    let item: NavItem
    let text: String
    init(_ item: NavItem, _ text: String) { self.item = item; self.text = text }
    var body: some View {
        HStack(spacing: 10) {
            NavIcon(item, size: 40)
            Text(text).font(.largeTitle.weight(.heavy)).readableShadow()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

#if os(macOS)
/// 调试：-renderIcons <路径> 把全部导航图标画成一张大图（大尺寸 + 实际尺寸，浅色和深色底）后退出
enum IconSheet {
    @MainActor static func renderIfRequested() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "-renderIcons"), i + 1 < args.count else { return }
        let glyphs: [NavGlyph] = NavItem.allCases.map { .nav($0) } + [.bag]
        let sheet = VStack(alignment: .leading, spacing: 18) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(120)), count: 7), spacing: 14) {
                ForEach(Array(glyphs.enumerated()), id: \.offset) { _, g in
                    NavIcon(glyph: g, size: 96).frame(width: 110, height: 110)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color.white))
                }
            }
            ForEach([Color.white, Color(red: 0.95, green: 0.96, blue: 0.98), Color(red: 0.11, green: 0.13, blue: 0.19)], id: \.self) { bg in
                HStack(spacing: 14) {
                    ForEach(Array(glyphs.enumerated()), id: \.offset) { _, g in NavIcon(glyph: g, size: 26) }
                }
                .padding(10).background(bg)
            }
            HStack(spacing: 10) {
                ForEach(Array(glyphs.enumerated()), id: \.offset) { _, g in NavIcon(glyph: g, size: 40) }
            }
            .padding(10).background(Color.white)
        }
        .padding(20)
        .background(Color(red: 0.93, green: 0.94, blue: 0.97))
        let r = ImageRenderer(content: sheet)
        r.scale = 2
        if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: args[i + 1]))
        }
        exit(0)
    }
}
#endif
