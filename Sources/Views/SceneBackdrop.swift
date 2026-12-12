import SwiftUI

// MARK: - 答题背景：按题目所属场景显示对应的插画（没有插画时用代码画）（1 家庭 2 邻居 3 学校 4 便利店 5 餐厅 6 役所 7 公司 8 商场 9 医院）

struct SceneBackdrop: View {
    let scene: Int
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // 优先用内置的场景插画（Assets 里的 scene1〜scene9），没有时退回代码绘制
        GeometryReader { geo in
            let portrait = geo.size.height > geo.size.width * 1.1
            ZStack {
                if Self.hasArt(scene) {
                    Image(Self.artName(scene, portrait: portrait))
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .overlay(Color.black.opacity(scheme == .dark ? 0.45 : 0))
                } else {
                    Canvas { ctx, size in
                        Self.paint(&ctx, size, scene: scene, dark: scheme == .dark)
                    }
                }
            }
            .id(scene)
            .transition(.opacity)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .animation(.easeInOut(duration: 0.4), value: scene)
    }

    /// 新场景序号（1 家庭 2 邻居 3 学校 4 便利店 5 餐厅 6 役所 7 公司 8 商场 9 医院）映射到 Assets 插画编号
    private static let assetIndex = [7, 6, 1, 4, 5, 9, 3, 8, 2]
    static func artIndex(_ scene: Int) -> Int {
        let i = max(1, min(assetIndex.count, scene)) - 1
        return assetIndex[i]
    }

    static func hasArt(_ scene: Int) -> Bool { exists("scene\(artIndex(scene))") }

    /// 竖屏有竖版插画（sceneNv）就用竖版，否则用横版裁切
    static func artName(_ scene: Int, portrait: Bool) -> String {
        let n = artIndex(scene)
        return portrait && exists("scene\(n)v") ? "scene\(n)v" : "scene\(n)"
    }

    static func exists(_ name: String) -> Bool {
        #if os(macOS)
        NSImage(named: name) != nil
        #else
        UIImage(named: name) != nil
        #endif
    }

    static func c(_ v: UInt32, _ a: Double = 1) -> Color { Color(platform: Color.hex(v)).opacity(a) }
    static func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path { Path(CGRect(x: x, y: y, width: w, height: h)) }
    static func round(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
    }

    static func paint(_ ctx: inout GraphicsContext, _ size: CGSize, scene: Int, dark: Bool) {
        let w = size.width, h = size.height
        switch scene {
        case 1: home(&ctx, w, h)
        case 2: street(&ctx, w, h)
        case 3: school(&ctx, w, h)
        case 4: konbini(&ctx, w, h)
        case 5: restaurant(&ctx, w, h)
        case 6: yakusho(&ctx, w, h)
        case 7: office(&ctx, w, h)
        case 8: mall(&ctx, w, h)
        default: hospital(&ctx, w, h)
        }
        // 暗色模式压暗一点，保证题目面板可读
        if dark { ctx.fill(rect(0, 0, w, h), with: .color(.black.opacity(0.45))) }
    }

    // 6 役所：市民课窗口、木质柜台、叫号屏、绿植
    static func yakusho(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        room(&ctx, w, h, wall: (0xF7F2E8, 0xEAE1D2), floor: (0xD6B892, 0xBA986E), floorY: 0.68)
        window(&ctx, w * 0.66, h * 0.08, w * 0.30, h * 0.44, sky: 0xAED9F8, frame: 0xC8A57B)
        ctx.fill(rect(0, h * 0.14, w * 0.62, h * 0.09), with: .color(c(0xB6895B)))
        for i in 0..<3 {
            let sx = w * (0.06 + Double(i) * 0.19)
            ctx.fill(round(sx, h * 0.155, w * 0.14, h * 0.06, 6), with: .color(c(0x2B3A42)))
            ctx.draw(Text(L10n.tr("sceneBackdrop.7904cb30", "{0}番窓口", i + 1)).font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundColor(c(0xFFE082)),
                     at: CGPoint(x: sx + w * 0.07, y: h * 0.185))
        }
        ctx.fill(round(w * 0.08, h * 0.30, w * 0.20, h * 0.16, 6), with: .color(c(0xC99E67)))
        ctx.fill(rect(w * 0.09, h * 0.315, w * 0.18, h * 0.13), with: .color(c(0xE8D3B0)))
        for i in 0..<3 {
            ctx.fill(rect(w * (0.105 + Double(i) * 0.055), h * 0.33, w * 0.042, h * 0.06), with: .color(.white.opacity(0.9)))
        }
        ctx.fill(rect(0, h * 0.56, w * 0.66, h * 0.14), with: .color(c(0xC99A63)))
        ctx.fill(rect(0, h * 0.55, w * 0.66, h * 0.02), with: .color(c(0xE6C394)))
        for i in 0..<2 {
            let px = w * (0.22 + Double(i) * 0.22)
            ctx.fill(round(px, h * 0.44, 8, h * 0.12, 4), with: .color(c(0xA67846)))
        }
        ctx.fill(round(w * 0.86, h * 0.50, w * 0.09, h * 0.22, 8), with: .color(c(0xC69A68)))
        ctx.fill(round(w * 0.875, h * 0.525, w * 0.06, h * 0.07, 4), with: .color(c(0xE3F2FD)))
        ctx.fill(round(w * 0.42, h * 0.72, w * 0.34, h * 0.12, 10), with: .color(c(0xD8B482)))
        ctx.fill(round(w * 0.04, h * 0.62, 34, 42, 6), with: .color(c(0xB97A57)))
        ctx.fill(Path(ellipseIn: CGRect(x: w * 0.04 - 16, y: h * 0.50, width: 66, height: 60)), with: .color(c(0x5A9E62)))
    }

    /// 墙 + 地板的基础透视
    static func room(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double, wall: (UInt32, UInt32), floor: (UInt32, UInt32), floorY: Double = 0.72) {
        let fy = h * floorY
        ctx.fill(rect(0, 0, w, fy), with: .linearGradient(Gradient(colors: [c(wall.0), c(wall.1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: fy)))
        ctx.fill(rect(0, fy, w, h - fy), with: .linearGradient(Gradient(colors: [c(floor.0), c(floor.1)]), startPoint: CGPoint(x: 0, y: fy), endPoint: CGPoint(x: 0, y: h)))
        ctx.fill(rect(0, fy - 6, w, 6), with: .color(.black.opacity(0.10)))
    }

    static func window(_ ctx: inout GraphicsContext, _ x: Double, _ y: Double, _ ww: Double, _ wh: Double, sky: UInt32 = 0xBFE3FF, frame: UInt32 = 0xFFFFFF) {
        ctx.fill(round(x - 6, y - 6, ww + 12, wh + 12, 4), with: .color(c(frame)))
        ctx.fill(rect(x, y, ww, wh), with: .linearGradient(Gradient(colors: [c(sky), c(0xF2FAFF)]), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x, y: y + wh)))
        ctx.fill(rect(x + ww / 2 - 3, y, 6, wh), with: .color(c(frame)))
        ctx.fill(rect(x, y + wh / 2 - 3, ww, 6), with: .color(c(frame)))
        // 远处的云
        ctx.fill(Path(ellipseIn: CGRect(x: x + ww * 0.12, y: y + wh * 0.18, width: ww * 0.28, height: wh * 0.12)), with: .color(.white.opacity(0.9)))
    }

    // 1 学校：黑板、讲台、课桌
    static func school(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        room(&ctx, w, h, wall: (0xF6EBD3, 0xEBDDBE), floor: (0xC99A63, 0xA9784A))
        // 地板木纹
        for i in 0..<14 { ctx.fill(rect(0, h * 0.72 + Double(i) * h * 0.02, w, 1), with: .color(.black.opacity(0.06))) }
        // 黑板
        let bx = w * 0.18, by = h * 0.12, bw = w * 0.64, bh = h * 0.34
        ctx.fill(round(bx - 10, by - 10, bw + 20, bh + 20, 6), with: .color(c(0x8A5A2E)))
        ctx.fill(rect(bx, by, bw, bh), with: .color(c(0x2F5D46)))
        ctx.draw(Text("きょうの もくひょう").font(.system(size: 22, weight: .bold, design: .rounded)).foregroundColor(.white.opacity(0.85)),
                 at: CGPoint(x: bx + bw * 0.26, y: by + bh * 0.22))
        ctx.draw(Text("日本語で 話そう！").font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundColor(c(0xFFF3A6, 0.9)),
                 at: CGPoint(x: bx + bw * 0.5, y: by + bh * 0.55))
        ctx.fill(rect(bx, by + bh + 4, bw, 6), with: .color(c(0x6E4522)))
        // 时钟
        ctx.fill(Path(ellipseIn: CGRect(x: w * 0.88, y: h * 0.1, width: 54, height: 54)), with: .color(.white))
        ctx.stroke(Path(ellipseIn: CGRect(x: w * 0.88, y: h * 0.1, width: 54, height: 54)), with: .color(c(0x555555)), lineWidth: 3)
        var hand = Path(); hand.move(to: CGPoint(x: w * 0.88 + 27, y: h * 0.1 + 27)); hand.addLine(to: CGPoint(x: w * 0.88 + 27, y: h * 0.1 + 10))
        hand.move(to: CGPoint(x: w * 0.88 + 27, y: h * 0.1 + 27)); hand.addLine(to: CGPoint(x: w * 0.88 + 40, y: h * 0.1 + 30))
        ctx.stroke(hand, with: .color(c(0x333333)), lineWidth: 3)
        // 窗
        window(&ctx, w * 0.02, h * 0.12, w * 0.12, h * 0.36)
        // 课桌
        for i in 0..<5 {
            let x = w * (0.06 + Double(i) * 0.19), y = h * 0.8
            ctx.fill(round(x, y, w * 0.13, h * 0.035, 3), with: .color(c(0xD9A86C)))
            ctx.fill(rect(x + 6, y + h * 0.035, 5, h * 0.12), with: .color(c(0x7A7A7A)))
            ctx.fill(rect(x + w * 0.13 - 11, y + h * 0.035, 5, h * 0.12), with: .color(c(0x7A7A7A)))
        }
    }

    // 2 医院：白墙、十字标志、候诊椅、病床帘
    static func hospital(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        room(&ctx, w, h, wall: (0xF4FAFB, 0xE3F1F3), floor: (0xCFE3E6, 0xB4CFD3))
        ctx.fill(rect(0, h * 0.5, w, h * 0.04), with: .color(c(0x8FCFCB, 0.6)))   // 墙腰线
        // 受付 看板
        let sx = w * 0.4, sy = h * 0.1
        ctx.fill(round(sx, sy, w * 0.2, h * 0.09, 8), with: .color(c(0x3FA7A0)))
        ctx.draw(Text(L10n.tr("sceneBackdrop.99a7b24a", "受付 · 診察室")).font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundColor(.white),
                 at: CGPoint(x: sx + w * 0.1, y: sy + h * 0.045))
        // 红十字
        let cx = w * 0.12, cy = h * 0.18
        ctx.fill(Path(ellipseIn: CGRect(x: cx - 40, y: cy - 40, width: 80, height: 80)), with: .color(.white))
        ctx.fill(rect(cx - 10, cy - 28, 20, 56), with: .color(c(0xE0533C)))
        ctx.fill(rect(cx - 28, cy - 10, 56, 20), with: .color(c(0xE0533C)))
        // 帘子
        for i in 0..<7 {
            let x = w * 0.72 + Double(i) * w * 0.035
            ctx.fill(rect(x, h * 0.08, w * 0.033, h * 0.6), with: .color(c(i % 2 == 0 ? 0xBFE6E2 : 0xA9DCD6)))
        }
        ctx.fill(rect(w * 0.7, h * 0.07, w * 0.28, 5), with: .color(c(0x9AA9AB)))
        // 候诊椅
        for i in 0..<4 {
            let x = w * (0.05 + Double(i) * 0.15), y = h * 0.66
            ctx.fill(round(x, y, w * 0.12, h * 0.07, 10), with: .color(c(0x5BB3D9)))
            ctx.fill(round(x, y + h * 0.05, w * 0.12, h * 0.04, 6), with: .color(c(0x3D93BA)))
            ctx.fill(rect(x + 8, y + h * 0.09, 5, h * 0.06), with: .color(c(0x888888)))
        }
        // 盆栽
        ctx.fill(round(w * 0.64, h * 0.62, 40, 50, 6), with: .color(c(0xC9875C)))
        ctx.fill(Path(ellipseIn: CGRect(x: w * 0.64 - 20, y: h * 0.5, width: 80, height: 70)), with: .color(c(0x5DAE6A)))
    }

    // 3 公司：落地窗外的高楼、办公桌、显示器
    static func office(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        room(&ctx, w, h, wall: (0xE9EEF4, 0xD9E1EA), floor: (0x8E9AAB, 0x6F7B8C))
        // 落地窗 + 城市
        let wx = w * 0.04, wy = h * 0.06, ww = w * 0.92, wh = h * 0.5
        ctx.fill(rect(wx, wy, ww, wh), with: .linearGradient(Gradient(colors: [c(0x9CCBF2), c(0xDDEFFF)]), startPoint: CGPoint(x: 0, y: wy), endPoint: CGPoint(x: 0, y: wy + wh)))
        var x = wx
        var seed: UInt64 = 3
        while x < wx + ww {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let bw = 40 + Double(seed >> 58) * 6, bh = wh * (0.35 + Double((seed >> 40) & 0xFF) / 255 * 0.55)
            ctx.fill(rect(x, wy + wh - bh, bw, bh), with: .color(c(0x7D93AD, 0.75)))
            var yy = wy + wh - bh + 10
            while yy < wy + wh - 10 { ctx.fill(rect(x + 8, yy, bw - 16, 4), with: .color(.white.opacity(0.35))); yy += 14 }
            x += bw + 8
        }
        for i in 0...4 { ctx.fill(rect(wx + ww * Double(i) / 4 - 3, wy, 6, wh), with: .color(c(0x55606E))) }
        ctx.fill(rect(wx, wy + wh, ww, 8), with: .color(c(0x55606E)))
        // 办公桌 + 显示器
        for i in 0..<3 {
            let dx = w * (0.08 + Double(i) * 0.31), dy = h * 0.74
            ctx.fill(rect(dx, dy, w * 0.24, h * 0.03), with: .color(c(0xF4F4F2)))
            ctx.fill(rect(dx + 10, dy + h * 0.03, 6, h * 0.2), with: .color(c(0x444B55)))
            ctx.fill(rect(dx + w * 0.24 - 16, dy + h * 0.03, 6, h * 0.2), with: .color(c(0x444B55)))
            ctx.fill(round(dx + w * 0.06, dy - h * 0.11, w * 0.12, h * 0.1, 4), with: .color(c(0x2A2F36)))
            ctx.fill(rect(dx + w * 0.065, dy - h * 0.1, w * 0.11, h * 0.08), with: .color(c(0x5D8EC9)))
            ctx.fill(rect(dx + w * 0.115, dy - h * 0.01, 8, h * 0.012), with: .color(c(0x2A2F36)))
        }
    }

    // 4 便利店：货架、冷柜、收银台
    static func konbini(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        room(&ctx, w, h, wall: (0xFFFFFF, 0xF1F4F2), floor: (0xE6E8E4, 0xCFD3CD))
        // 招牌条纹
        ctx.fill(rect(0, 0, w, h * 0.05), with: .color(c(0x2E9E5B)))
        ctx.fill(rect(0, h * 0.05, w, h * 0.012), with: .color(c(0xF5A623)))
        ctx.fill(rect(0, h * 0.062, w, h * 0.012), with: .color(c(0xE0533C)))
        // 冷柜（右侧）
        for i in 0..<3 {
            let x = w * (0.62 + Double(i) * 0.12), y = h * 0.12
            ctx.fill(round(x, y, w * 0.11, h * 0.58, 4), with: .color(c(0xBCC6CC)))
            ctx.fill(rect(x + 6, y + 6, w * 0.11 - 12, h * 0.58 - 12), with: .color(c(0xDDF3FA)))
            for r in 0..<4 {
                let yy = y + 20 + Double(r) * h * 0.13
                ctx.fill(rect(x + 8, yy + h * 0.1, w * 0.11 - 16, 3), with: .color(c(0x9AA6AD)))
                for k in 0..<4 {
                    let colors: [UInt32] = [0xE0533C, 0x3FA7A0, 0xF5A623, 0x5B7FD9]
                    ctx.fill(round(x + 12 + Double(k) * (w * 0.11 - 24) / 4, yy + h * 0.04, (w * 0.11 - 24) / 4 - 4, h * 0.06, 3),
                             with: .color(c(colors[(k + r + i) % 4])))
                }
            }
        }
        // 货架（左侧）
        for i in 0..<2 {
            let x = w * (0.04 + Double(i) * 0.24), y = h * 0.2
            ctx.fill(rect(x, y, w * 0.2, h * 0.5), with: .color(c(0xF0E6D6)))
            for r in 0..<4 {
                let yy = y + Double(r) * h * 0.125
                ctx.fill(rect(x, yy + h * 0.11, w * 0.2, 4), with: .color(c(0xB59A74)))
                for k in 0..<6 {
                    let colors: [UInt32] = [0xF7C948, 0xE9804B, 0x8DC26F, 0xD96C9C, 0x6FB3E0]
                    ctx.fill(round(x + 6 + Double(k) * w * 0.032, yy + h * 0.05, w * 0.026, h * 0.06, 3), with: .color(c(colors[(k + r) % 5])))
                }
            }
        }
        // 收银台
        ctx.fill(round(w * 0.3, h * 0.74, w * 0.4, h * 0.12, 6), with: .color(c(0x2E9E5B)))
        ctx.fill(rect(w * 0.3, h * 0.74, w * 0.4, h * 0.02), with: .color(c(0xF5F5F5)))
        ctx.fill(round(w * 0.36, h * 0.66, w * 0.07, h * 0.08, 4), with: .color(c(0x3A3F45)))
    }

    // 5 餐厅：暖帘、木吧台、灯笼
    static func restaurant(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        room(&ctx, w, h, wall: (0xE9D2B0, 0xD9BC94), floor: (0x7A5434, 0x5C3D24))
        // 木格子墙
        for i in 0..<20 { ctx.fill(rect(Double(i) * w / 20, 0, 3, h * 0.72), with: .color(c(0xB8915E, 0.5))) }
        // 暖帘
        let nx = w * 0.3, nw = w * 0.4
        for i in 0..<4 {
            let x = nx + Double(i) * nw / 4
            ctx.fill(rect(x + 2, h * 0.06, nw / 4 - 4, h * 0.22), with: .color(c(0x1F3B6E)))
        }
        ctx.fill(rect(nx - 10, h * 0.05, nw + 20, 8), with: .color(c(0x6E4522)))
        ctx.draw(Text(L10n.tr("sceneBackdrop.15e94c66", "定 食")).font(.system(size: 34, weight: .black, design: .serif)).foregroundColor(.white),
                 at: CGPoint(x: w * 0.5, y: h * 0.17))
        // 菜单木牌
        let menus = ["焼き魚", "唐揚げ", L10n.tr("sceneBackdrop.18d3ed7d", "味噌汁"), L10n.tr("sceneBackdrop.7ca448e7", "天ぷら"), L10n.tr("sceneBackdrop.9ae2d2fd", "親子丼")]
        for (i, m) in menus.enumerated() {
            let x = w * 0.05 + Double(i) * 34
            ctx.fill(rect(x, h * 0.32, 28, h * 0.2), with: .color(c(0xF6EBD3)))
            ctx.draw(Text(m.map(String.init).joined(separator: "\n")).font(.system(size: 13, weight: .bold, design: .serif)).foregroundColor(c(0x3B2A1A)),
                     at: CGPoint(x: x + 14, y: h * 0.42))
        }
        // 灯笼
        for x in [w * 0.82, w * 0.93] {
            ctx.fill(Path(ellipseIn: CGRect(x: x - 26, y: h * 0.1, width: 52, height: 72)), with: .color(c(0xE0533C)))
            ctx.fill(rect(x - 18, h * 0.1, 36, 6), with: .color(c(0x222222)))
            ctx.fill(rect(x - 18, h * 0.1 + 66, 36, 6), with: .color(c(0x222222)))
            ctx.fill(Path(ellipseIn: CGRect(x: x - 44, y: h * 0.07, width: 88, height: 110)), with: .color(c(0xFFC46B, 0.15)))
        }
        // 吧台
        ctx.fill(rect(0, h * 0.62, w, h * 0.05), with: .color(c(0xC99A63)))
        ctx.fill(rect(0, h * 0.67, w, h * 0.06), with: .color(c(0x8A5A2E)))
        for i in 0..<5 {
            let x = w * (0.1 + Double(i) * 0.18)
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: h * 0.58, width: 60, height: 22)), with: .color(.white))
            ctx.fill(Path(ellipseIn: CGRect(x: x + 10, y: h * 0.575, width: 40, height: 14)), with: .color(c(0xE9A15B)))
        }
    }

    // 6 邻居：住宅街、围墙、电线杆
    static func street(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        ctx.fill(rect(0, 0, w, h), with: .linearGradient(Gradient(colors: [c(0x8CCBF0), c(0xE5F4FF)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.6)))
        ctx.fill(Path(ellipseIn: CGRect(x: w * 0.8, y: h * 0.06, width: 70, height: 70)), with: .color(c(0xFFE28A)))
        // 房子
        let roofs: [UInt32] = [0x6E4E9E, 0x3F6FB5, 0xC0503C, 0x4E8F5A]
        for i in 0..<4 {
            let x = w * (0.02 + Double(i) * 0.25), y = h * 0.3, bw = w * 0.21
            ctx.fill(rect(x, y, bw, h * 0.32), with: .color(c(i % 2 == 0 ? 0xF5EBDD : 0xEDE4D2)))
            var roof = Path(); roof.move(to: CGPoint(x: x - 12, y: y)); roof.addLine(to: CGPoint(x: x + bw / 2, y: y - h * 0.12)); roof.addLine(to: CGPoint(x: x + bw + 12, y: y)); roof.closeSubpath()
            ctx.fill(roof, with: .color(c(roofs[i])))
            window(&ctx, x + bw * 0.15, y + h * 0.06, bw * 0.28, h * 0.1, sky: 0xCFE8F7, frame: 0xFFFFFF)
            ctx.fill(rect(x + bw * 0.6, y + h * 0.14, bw * 0.24, h * 0.18), with: .color(c(0x8A5A2E)))
        }
        // 电线杆 + 电线
        ctx.fill(rect(w * 0.47, h * 0.08, 10, h * 0.6), with: .color(c(0x9A9184)))
        var wire = Path(); wire.move(to: CGPoint(x: 0, y: h * 0.12)); wire.addQuadCurve(to: CGPoint(x: w, y: h * 0.1), control: CGPoint(x: w * 0.5, y: h * 0.18))
        ctx.stroke(wire, with: .color(c(0x333333, 0.6)), lineWidth: 1.5)
        // 围墙 + 道路
        ctx.fill(rect(0, h * 0.58, w, h * 0.08), with: .color(c(0xBDB5A6)))
        for i in 0..<Int(w / 40) + 1 { ctx.fill(rect(Double(i) * 40, h * 0.58, 1.5, h * 0.08), with: .color(.black.opacity(0.12))) }
        ctx.fill(rect(0, h * 0.66, w, h * 0.34), with: .color(c(0x8D8A85)))
        for i in 0..<Int(w / 120) + 1 { ctx.fill(rect(Double(i) * 120 + 20, h * 0.82, 60, 6), with: .color(.white.opacity(0.8))) }
        // 自动贩卖机
        ctx.fill(round(w * 0.9, h * 0.42, w * 0.07, h * 0.24, 4), with: .color(c(0xE0533C)))
        ctx.fill(rect(w * 0.905, h * 0.45, w * 0.06, h * 0.1), with: .color(c(0xF2F2F2)))
    }

    // 7 家庭：客厅、榻榻米、矮桌、窗
    static func home(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        room(&ctx, w, h, wall: (0xF3E6CF, 0xE7D4B4), floor: (0xC8C27A, 0xAEA65E), floorY: 0.66)
        // 榻榻米缝
        for i in 0..<6 { ctx.fill(rect(Double(i) * w / 6, h * 0.66, 3, h * 0.34), with: .color(c(0x3E5A2E, 0.5))) }
        ctx.fill(rect(0, h * 0.82, w, 3), with: .color(c(0x3E5A2E, 0.5)))
        // 障子窗
        let sx = w * 0.56, sy = h * 0.1, sw = w * 0.38, sh = h * 0.46
        ctx.fill(rect(sx - 8, sy - 8, sw + 16, sh + 16), with: .color(c(0x8A5A2E)))
        ctx.fill(rect(sx, sy, sw, sh), with: .color(c(0xFFFDF4)))
        for i in 1..<6 { ctx.fill(rect(sx + sw * Double(i) / 6 - 1.5, sy, 3, sh), with: .color(c(0xB08452))) }
        for i in 1..<5 { ctx.fill(rect(sx, sy + sh * Double(i) / 5 - 1.5, sw, 3), with: .color(c(0xB08452))) }
        // 挂画 + 柜子 + 电视
        ctx.fill(rect(w * 0.08, h * 0.12, w * 0.08, h * 0.24), with: .color(c(0xFAF5EA)))
        ctx.stroke(rect(w * 0.08, h * 0.12, w * 0.08, h * 0.24), with: .color(c(0x8A5A2E)), lineWidth: 3)
        ctx.fill(Path(ellipseIn: CGRect(x: w * 0.095, y: h * 0.17, width: w * 0.05, height: w * 0.05)), with: .color(c(0xE0533C, 0.85)))
        ctx.fill(round(w * 0.22, h * 0.42, w * 0.26, h * 0.22, 6), with: .color(c(0x9C6B3E)))
        ctx.fill(round(w * 0.25, h * 0.26, w * 0.2, h * 0.15, 6), with: .color(c(0x2A2F36)))
        ctx.fill(rect(w * 0.26, h * 0.275, w * 0.18, h * 0.12), with: .color(c(0x6FA6D9)))
        // 矮桌（ちゃぶ台）+ 茶
        ctx.fill(Path(ellipseIn: CGRect(x: w * 0.3, y: h * 0.76, width: w * 0.4, height: h * 0.1)), with: .color(c(0x7A4E2A)))
        ctx.fill(Path(ellipseIn: CGRect(x: w * 0.3, y: h * 0.745, width: w * 0.4, height: h * 0.1)), with: .color(c(0xA9713F)))
        ctx.fill(round(w * 0.45, h * 0.74, 22, 26, 6), with: .color(c(0x5D8F6A)))
        ctx.fill(round(w * 0.52, h * 0.745, 20, 22, 6), with: .color(.white))
    }

    // 8 商场：中庭、扶梯、店铺橱窗、吊旗
    static func mall(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double) {
        room(&ctx, w, h, wall: (0xFFF4F7, 0xF5E1EA), floor: (0xEFE7E2, 0xD8CCC4))
        // 天窗
        ctx.fill(rect(w * 0.2, 0, w * 0.6, h * 0.06), with: .color(c(0xBFE3FF)))
        for i in 0...6 { ctx.fill(rect(w * 0.2 + w * 0.1 * Double(i) - 2, 0, 4, h * 0.06), with: .color(.white)) }
        // 二楼栏杆
        ctx.fill(rect(0, h * 0.34, w, h * 0.03), with: .color(c(0xC9B8C2)))
        ctx.fill(rect(0, h * 0.3, w, 4), with: .color(c(0xA0A6AE)))
        for i in 0..<Int(w / 30) + 1 { ctx.fill(rect(Double(i) * 30, h * 0.3, 2, h * 0.04), with: .color(c(0xA0A6AE))) }
        // 一楼橱窗
        let shops: [(UInt32, String)] = [(0xD96C9C, "FASHION"), (0x5B7FD9, "SHOES"), (0xF5A623, "CAFE"), (0x3FA7A0, "BOOKS")]
        for (i, s) in shops.enumerated() {
            let x = w * (0.02 + Double(i) * 0.245), y = h * 0.4, sw = w * 0.22
            ctx.fill(rect(x, y, sw, h * 0.06), with: .color(c(s.0)))
            ctx.draw(Text(s.1).font(.system(size: 16, weight: .heavy, design: .rounded)).foregroundColor(.white), at: CGPoint(x: x + sw / 2, y: y + h * 0.03))
            ctx.fill(rect(x, y + h * 0.06, sw, h * 0.24), with: .color(c(0xEAF6FB)))
            ctx.stroke(rect(x, y + h * 0.06, sw, h * 0.24), with: .color(c(0xB9C3CC)), lineWidth: 3)
            // 模特 / 商品
            ctx.fill(Path(ellipseIn: CGRect(x: x + sw * 0.3, y: y + h * 0.1, width: 18, height: 18)), with: .color(c(0xC9B8A6)))
            ctx.fill(round(x + sw * 0.25, y + h * 0.13, 30, h * 0.12, 6), with: .color(c(s.0, 0.7)))
            ctx.fill(round(x + sw * 0.6, y + h * 0.2, 36, h * 0.08, 4), with: .color(c(s.0, 0.45)))
        }
        // 二楼店铺
        for i in 0..<6 {
            let x = w * (0.01 + Double(i) * 0.165)
            ctx.fill(rect(x, h * 0.1, w * 0.15, h * 0.2), with: .color(c(i % 2 == 0 ? 0xFBE9EF : 0xF1EEFA)))
            ctx.fill(rect(x, h * 0.1, w * 0.15, h * 0.03), with: .color(c([0xD96C9C, 0x8E7CC3, 0x5B7FD9][i % 3], 0.8)))
        }
        // 吊旗
        for i in 0..<7 {
            let x = w * (0.08 + Double(i) * 0.14)
            var flag = Path(); flag.move(to: CGPoint(x: x, y: h * 0.06)); flag.addLine(to: CGPoint(x: x + 30, y: h * 0.06)); flag.addLine(to: CGPoint(x: x + 15, y: h * 0.12)); flag.closeSubpath()
            ctx.fill(flag, with: .color(c([0xE0533C, 0xF5A623, 0x3FA7A0][i % 3])))
        }
        ctx.draw(Text("SALE").font(.system(size: 30, weight: .black, design: .rounded)).foregroundColor(c(0xE0533C, 0.85)), at: CGPoint(x: w * 0.5, y: h * 0.2))
    }
}
