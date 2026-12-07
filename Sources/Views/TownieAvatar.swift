import SwiftUI

// MARK: - 角色头像：矢量绘制，会眨眼，表情随答题变化

enum Expr: Equatable { case neutral, happy, excited, sad, surprised, smug }

struct TownieAvatar: View {
    let t: Townie
    var expr: Expr = .neutral
    var size: CGFloat = 64

    @State private var blink = false
    @State private var hop: CGFloat = 0
    @State private var tilt: Double = 0
    @State private var breathe = false

    var body: some View {
        Canvas { ctx, sz in
            ctx.scaleBy(x: sz.width / 100, y: sz.height / 100)
            AvatarPainter(t: t, expr: expr, blink: blink).draw(&ctx)
        }
        .frame(width: size, height: size)
        .scaleEffect(x: 1, y: breathe ? 1.015 : 1, anchor: .bottom)
        .offset(y: hop)
        .rotationEffect(.degrees(tilt), anchor: .bottom)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { breathe = true }
            react(expr)
        }
        .onChange(of: expr) { _, e in react(e) }
        .task {
            // 每 2.5〜5 秒眨一次眼
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64.random(in: 2_500_000_000...5_000_000_000))
                blink = true
                try? await Task.sleep(nanoseconds: 120_000_000)
                blink = false
            }
        }
    }

    func react(_ e: Expr) {
        switch e {
        case .happy, .excited:
            withAnimation(.spring(response: 0.25, dampingFraction: 0.35)) { hop = -size * 0.14 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { hop = 0 }
            }
        case .sad:
            withAnimation(.easeInOut(duration: 0.1).repeatCount(4, autoreverses: true)) { tilt = 5 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { withAnimation { tilt = 0 } }
        case .surprised:
            withAnimation(.spring(response: 0.2, dampingFraction: 0.4)) { hop = -size * 0.08 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { withAnimation(.spring()) { hop = 0 } }
        default: break
        }
    }
}

/// 在 100×100 的坐标里画角色
struct AvatarPainter {
    let t: Townie
    let expr: Expr
    let blink: Bool
    var L: Look { t.look }
    var isCat: Bool { L.style == .cat }
    let ink = Color(red: 0.18, green: 0.13, blue: 0.13)

    func draw(_ c: inout GraphicsContext) {
        body(&c)
        backHair(&c)
        if isCat { catEars(&c) }
        head(&c)
        frontHair(&c)
        eyes(&c)
        if L.glasses != .none { glasses(&c) }
        cheeks(&c)
        mouth(&c)
        extras(&c)
    }

    func fill(_ c: inout GraphicsContext, _ p: Path, _ col: Color) { c.fill(p, with: .color(col)) }
    func stroke(_ c: inout GraphicsContext, _ p: Path, _ col: Color, _ w: CGFloat) {
        c.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    func ellipse(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)) }

    // MARK: 身体

    func body(_ c: inout GraphicsContext) {
        let p = Path(roundedRect: CGRect(x: 16, y: 80, width: 68, height: 40), cornerRadius: 22)
        fill(&c, p, L.outfit)
        if t.id == "gonda" {   // 衬衫领口 + 领带
            var v = Path(); v.move(to: CGPoint(x: 42, y: 80)); v.addLine(to: CGPoint(x: 50, y: 92)); v.addLine(to: CGPoint(x: 58, y: 80)); v.closeSubpath()
            fill(&c, v, .white)
            var tie = Path(); tie.move(to: CGPoint(x: 48, y: 84)); tie.addLine(to: CGPoint(x: 52, y: 84)); tie.addLine(to: CGPoint(x: 53, y: 100)); tie.addLine(to: CGPoint(x: 47, y: 100)); tie.closeSubpath()
            fill(&c, tie, L.accent)
        }
        if t.id == "kotone" {   // 水手服：白色水手领 + 红领巾
            var collar = Path(); collar.move(to: CGPoint(x: 28, y: 82)); collar.addLine(to: CGPoint(x: 50, y: 104)); collar.addLine(to: CGPoint(x: 72, y: 82)); collar.closeSubpath()
            fill(&c, collar, .white)
            var inner = Path(); inner.move(to: CGPoint(x: 36, y: 80)); inner.addLine(to: CGPoint(x: 50, y: 96)); inner.addLine(to: CGPoint(x: 64, y: 80)); inner.closeSubpath()
            fill(&c, inner, L.skin)
            stroke(&c, Path { $0.move(to: CGPoint(x: 31, y: 85)); $0.addLine(to: CGPoint(x: 49, y: 103)) }, L.outfit, 1.2)
            stroke(&c, Path { $0.move(to: CGPoint(x: 69, y: 85)); $0.addLine(to: CGPoint(x: 51, y: 103)) }, L.outfit, 1.2)
            var scarf = Path(); scarf.move(to: CGPoint(x: 42, y: 94)); scarf.addLine(to: CGPoint(x: 58, y: 94)); scarf.addLine(to: CGPoint(x: 50, y: 110)); scarf.closeSubpath()
            fill(&c, scarf, L.accent)
            fill(&c, ellipse(46, 91, 8, 6), L.accent)
        }
        if isCat {   // 红项圈 + 铃铛
            fill(&c, Path(roundedRect: CGRect(x: 30, y: 76, width: 40, height: 6), cornerRadius: 3), L.outfit)
            fill(&c, ellipse(45, 79, 10, 10), L.accent)
            stroke(&c, Path { $0.move(to: CGPoint(x: 46, y: 84)); $0.addLine(to: CGPoint(x: 54, y: 84)) }, ink.opacity(0.5), 1)
        }
    }

    // MARK: 头发（后层）

    func backHair(_ c: inout GraphicsContext) {
        switch L.style {
        case .long:
            fill(&c, Path(roundedRect: CGRect(x: 19, y: 20, width: 62, height: 70), cornerRadius: 26), L.hair)
        case .twintails:
            fill(&c, ellipse(4, 34, 22, 44), L.hair)
            fill(&c, ellipse(74, 34, 22, 44), L.hair)
            fill(&c, ellipse(18, 30, 8, 8), L.accent)
            fill(&c, ellipse(74, 30, 8, 8), L.accent)
        case .ponytail:
            // 头顶的蓬松感 + 甩向右后方的高马尾
            fill(&c, ellipse(20, 13, 60, 52), L.hair)
            var tail = Path()
            tail.move(to: CGPoint(x: 68, y: 20))
            tail.addQuadCurve(to: CGPoint(x: 92, y: 74), control: CGPoint(x: 100, y: 30))
            tail.addQuadCurve(to: CGPoint(x: 80, y: 56), control: CGPoint(x: 84, y: 66))
            tail.addQuadCurve(to: CGPoint(x: 64, y: 28), control: CGPoint(x: 82, y: 36))
            tail.closeSubpath()
            fill(&c, tail, L.hair)
        case .bun:
            fill(&c, ellipse(37, 3, 26, 22), L.hair)
            stroke(&c, Path { $0.move(to: CGPoint(x: 40, y: 12)); $0.addLine(to: CGPoint(x: 62, y: 8)) }, Color(red: 0.5, green: 0.3, blue: 0.2), 2)
        default: break
        }
    }

    func catEars(_ c: inout GraphicsContext) {
        for (a, b, tip) in [(CGPoint(x: 22, y: 36), CGPoint(x: 44, y: 22), CGPoint(x: 24, y: 8)),
                            (CGPoint(x: 78, y: 36), CGPoint(x: 56, y: 22), CGPoint(x: 76, y: 8))] {
            var p = Path(); p.move(to: a); p.addLine(to: tip); p.addLine(to: b); p.closeSubpath()
            fill(&c, p, .white)
            stroke(&c, p, ink.opacity(0.25), 1.2)
            var inner = Path()
            inner.move(to: CGPoint(x: (a.x * 2 + tip.x) / 3 + (b.x - a.x) * 0.12, y: (a.y * 2 + tip.y) / 3))
            inner.addLine(to: CGPoint(x: tip.x + (b.x - tip.x) * 0.15, y: tip.y + 6))
            inner.addLine(to: CGPoint(x: (b.x * 2 + tip.x) / 3, y: (b.y * 2 + tip.y) / 3 + 2))
            inner.closeSubpath()
            fill(&c, inner, Color(red: 1, green: 0.7, blue: 0.75))
        }
    }

    // MARK: 脸

    func head(_ c: inout GraphicsContext) {
        let p = ellipse(23, 18, 54, 60)
        fill(&c, p, L.skin)
        if isCat {
            stroke(&c, p, ink.opacity(0.2), 1.2)
            fill(&c, ellipse(54, 20, 18, 15), L.hair)   // 橘色花斑
        }
    }

    // MARK: 头发（前层）

    func frontHair(_ c: inout GraphicsContext) {
        switch L.style {
        case .spiky:
            var p = Path()
            p.move(to: CGPoint(x: 20, y: 44))
            let tips: [(CGFloat, CGFloat)] = [(18, 22), (30, 26), (30, 6), (42, 20), (50, 2), (58, 20), (70, 6), (70, 26), (82, 22)]
            var x: CGFloat = 20
            for (i, tp) in tips.enumerated() {
                p.addLine(to: CGPoint(x: tp.0, y: tp.1))
                x = i < tips.count - 1 ? (tp.0 + tips[i + 1].0) / 2 : 80
                p.addLine(to: CGPoint(x: x, y: 26))
            }
            p.addLine(to: CGPoint(x: 80, y: 44))
            p.addQuadCurve(to: CGPoint(x: 20, y: 44), control: CGPoint(x: 50, y: 18))
            fill(&c, p, L.hair)
            fill(&c, Path(roundedRect: CGRect(x: 22, y: 30, width: 56, height: 6), cornerRadius: 3), L.accent)  // 头带
        case .long, .twintails:
            var p = Path()
            p.move(to: CGPoint(x: 22, y: 50))
            p.addQuadCurve(to: CGPoint(x: 78, y: 50), control: CGPoint(x: 50, y: 4))
            p.addLine(to: CGPoint(x: 72, y: 36))
            p.addLine(to: CGPoint(x: 64, y: 40))
            p.addLine(to: CGPoint(x: 57, y: 33))
            p.addLine(to: CGPoint(x: 50, y: 39))
            p.addLine(to: CGPoint(x: 43, y: 33))
            p.addLine(to: CGPoint(x: 36, y: 40))
            p.addLine(to: CGPoint(x: 28, y: 36))
            p.closeSubpath()
            fill(&c, p, L.hair)
            if L.style == .twintails { star(&c, at: CGPoint(x: 70, y: 26), r: 6, col: L.accent) }
        case .combover:
            fill(&c, ellipse(19, 38, 10, 22), L.hair)
            fill(&c, ellipse(71, 38, 10, 22), L.hair)
            for dx in [0, 6, 12] as [CGFloat] {
                stroke(&c, Path { $0.move(to: CGPoint(x: 30 + dx, y: 26 + dx / 3)); $0.addQuadCurve(to: CGPoint(x: 70, y: 24), control: CGPoint(x: 50, y: 14 + dx)) }, L.hair, 2)
            }
        case .bun:
            var p = Path()
            p.move(to: CGPoint(x: 23, y: 46))
            p.addQuadCurve(to: CGPoint(x: 77, y: 46), control: CGPoint(x: 50, y: 6))
            p.addQuadCurve(to: CGPoint(x: 50, y: 30), control: CGPoint(x: 66, y: 28))
            p.addQuadCurve(to: CGPoint(x: 23, y: 46), control: CGPoint(x: 34, y: 28))
            fill(&c, p, L.hair)
        case .ponytail:
            // 斜刘海 + 红色发圈
            var p = Path()
            p.move(to: CGPoint(x: 22, y: 50))
            p.addQuadCurve(to: CGPoint(x: 78, y: 48), control: CGPoint(x: 50, y: 4))
            p.addLine(to: CGPoint(x: 76, y: 38))
            p.addQuadCurve(to: CGPoint(x: 46, y: 42), control: CGPoint(x: 64, y: 30))
            p.addLine(to: CGPoint(x: 40, y: 34))
            p.addQuadCurve(to: CGPoint(x: 26, y: 46), control: CGPoint(x: 30, y: 36))
            p.closeSubpath()
            fill(&c, p, L.hair)
            fill(&c, ellipse(64, 15, 11, 11), L.accent)
            fill(&c, Path(roundedRect: CGRect(x: 27, y: 36, width: 9, height: 3), cornerRadius: 1.5), Theme.gold)   // 发夹
        case .cat: break
        }
    }

    // MARK: 眼睛

    var eyeY: CGFloat { 50 }
    let eyeL: CGFloat = 39, eyeR: CGFloat = 61

    func eyes(_ c: inout GraphicsContext) {
        if blink && expr != .happy && expr != .excited {
            for x in [eyeL, eyeR] { stroke(&c, Path { $0.move(to: CGPoint(x: x - 4, y: eyeY)); $0.addLine(to: CGPoint(x: x + 4, y: eyeY)) }, ink, 2.2) }
            return
        }
        switch expr {
        case .happy, .excited:
            for x in [eyeL, eyeR] {
                stroke(&c, Path { $0.move(to: CGPoint(x: x - 5, y: eyeY + 2)); $0.addQuadCurve(to: CGPoint(x: x + 5, y: eyeY + 2), control: CGPoint(x: x, y: eyeY - 6)) }, ink, 2.6)
            }
            if expr == .excited {
                star(&c, at: CGPoint(x: 18, y: 26), r: 4, col: Theme.gold)
                star(&c, at: CGPoint(x: 84, y: 30), r: 3, col: Theme.gold)
            }
        case .surprised:
            for x in [eyeL, eyeR] {
                fill(&c, ellipse(x - 5, eyeY - 6, 10, 12), .white)
                stroke(&c, ellipse(x - 5, eyeY - 6, 10, 12), ink, 1.5)
                fill(&c, ellipse(x - 2.5, eyeY - 3, 5, 6), ink)
            }
        case .smug:
            for x in [eyeL, eyeR] {
                fill(&c, ellipse(x - 4, eyeY - 2, 8, 6), ink)
                fill(&c, Path(CGRect(x: x - 6, y: eyeY - 5, width: 12, height: 4)), isCat ? .white : L.skin)
                stroke(&c, Path { $0.move(to: CGPoint(x: x - 5, y: eyeY - 1)); $0.addLine(to: CGPoint(x: x + 5, y: eyeY - 2)) }, ink, 1.8)
            }
        default:
            for x in [eyeL, eyeR] {
                fill(&c, ellipse(x - 3.8, eyeY - 4.5, 7.6, 9), ink)
                fill(&c, ellipse(x - 1.2, eyeY - 3.2, 2.6, 2.6), .white)
            }
        }
        // 眉毛
        let browY = eyeY - 10
        switch expr {
        case .sad:
            stroke(&c, Path { $0.move(to: CGPoint(x: eyeL - 5, y: browY + 1)); $0.addLine(to: CGPoint(x: eyeL + 4, y: browY - 3)) }, ink.opacity(0.8), 1.8)
            stroke(&c, Path { $0.move(to: CGPoint(x: eyeR + 5, y: browY + 1)); $0.addLine(to: CGPoint(x: eyeR - 4, y: browY - 3)) }, ink.opacity(0.8), 1.8)
            fill(&c, ellipse(eyeR + 3, eyeY + 4, 4, 7), Color(red: 0.5, green: 0.75, blue: 1))   // 眼泪
        case .surprised:
            for x in [eyeL, eyeR] { stroke(&c, Path { $0.move(to: CGPoint(x: x - 4, y: browY - 3)); $0.addQuadCurve(to: CGPoint(x: x + 4, y: browY - 3), control: CGPoint(x: x, y: browY - 7)) }, ink.opacity(0.8), 1.6) }
        case .smug:
            stroke(&c, Path { $0.move(to: CGPoint(x: eyeR - 4, y: browY - 1)); $0.addLine(to: CGPoint(x: eyeR + 5, y: browY - 4)) }, ink.opacity(0.8), 1.8)
        default: break
        }
    }

    func glasses(_ c: inout GraphicsContext) {
        let col = L.glasses == .round ? Color(red: 0.55, green: 0.35, blue: 0.2) : ink
        for x in [eyeL, eyeR] {
            let r = CGRect(x: x - 8, y: eyeY - 7, width: 16, height: 14)
            stroke(&c, L.glasses == .round ? Path(ellipseIn: r) : Path(roundedRect: r, cornerRadius: 3), col, 1.6)
        }
        stroke(&c, Path { $0.move(to: CGPoint(x: eyeL + 8, y: eyeY - 1)); $0.addLine(to: CGPoint(x: eyeR - 8, y: eyeY - 1)) }, col, 1.6)
    }

    func cheeks(_ c: inout GraphicsContext) {
        let o: Double = (expr == .happy || expr == .excited) ? 0.55 : (t.id == "minami" || t.id == "chiyo" || isCat ? 0.3 : 0)
        guard o > 0 else { return }
        fill(&c, ellipse(26, 56, 10, 6), Color(red: 1, green: 0.5, blue: 0.55).opacity(o))
        fill(&c, ellipse(64, 56, 10, 6), Color(red: 1, green: 0.5, blue: 0.55).opacity(o))
    }

    // MARK: 嘴

    func mouth(_ c: inout GraphicsContext) {
        let y: CGFloat = 63
        if isCat {
            // ω 嘴 + 胡子
            var w = Path()
            w.move(to: CGPoint(x: 44, y: y - 2)); w.addQuadCurve(to: CGPoint(x: 50, y: y - 1), control: CGPoint(x: 47, y: y + 3))
            w.addQuadCurve(to: CGPoint(x: 56, y: y - 2), control: CGPoint(x: 53, y: y + 3))
            stroke(&c, w, ink, 1.8)
            fill(&c, ellipse(48, y - 6, 4, 3), Color(red: 1, green: 0.55, blue: 0.6))
            for (x1, x2, dy) in [(14.0, 34.0, -2.0), (14.0, 34.0, 3.0), (66.0, 86.0, -2.0), (66.0, 86.0, 3.0)] as [(CGFloat, CGFloat, CGFloat)] {
                stroke(&c, Path { $0.move(to: CGPoint(x: x1, y: y - 4 + dy * 1.5)); $0.addLine(to: CGPoint(x: x2, y: y - 4 + dy * 0.5)) }, ink.opacity(0.35), 1)
            }
            if expr == .excited || expr == .surprised {
                fill(&c, ellipse(46, y + 1, 8, 6), Color(red: 0.6, green: 0.15, blue: 0.2))
            }
            if expr == .sad { stroke(&c, Path { $0.move(to: CGPoint(x: 45, y: y + 4)); $0.addQuadCurve(to: CGPoint(x: 55, y: y + 4), control: CGPoint(x: 50, y: y)) }, ink, 1.6) }
            return
        }
        if t.id == "gonda" {   // 小胡子
            var m = Path()
            m.move(to: CGPoint(x: 38, y: y - 3)); m.addQuadCurve(to: CGPoint(x: 50, y: y - 5), control: CGPoint(x: 44, y: y - 9))
            m.addQuadCurve(to: CGPoint(x: 62, y: y - 3), control: CGPoint(x: 56, y: y - 9))
            m.addQuadCurve(to: CGPoint(x: 38, y: y - 3), control: CGPoint(x: 50, y: y + 1))
            fill(&c, m, L.hair)
        }
        switch expr {
        case .happy:
            stroke(&c, Path { $0.move(to: CGPoint(x: 43, y: y)); $0.addQuadCurve(to: CGPoint(x: 57, y: y), control: CGPoint(x: 50, y: y + 7)) }, ink, 2)
        case .excited:
            var p = Path(); p.move(to: CGPoint(x: 42, y: y - 1)); p.addLine(to: CGPoint(x: 58, y: y - 1))
            p.addQuadCurve(to: CGPoint(x: 42, y: y - 1), control: CGPoint(x: 50, y: y + 12)); p.closeSubpath()
            fill(&c, p, Color(red: 0.55, green: 0.12, blue: 0.18))
            fill(&c, ellipse(46, y + 3, 8, 4), Color(red: 1, green: 0.5, blue: 0.55))
        case .sad:
            stroke(&c, Path { $0.move(to: CGPoint(x: 44, y: y + 4)); $0.addQuadCurve(to: CGPoint(x: 56, y: y + 4), control: CGPoint(x: 50, y: y - 1)) }, ink, 2)
        case .surprised:
            fill(&c, ellipse(46.5, y - 1, 7, 8), Color(red: 0.55, green: 0.12, blue: 0.18))
        case .smug:
            stroke(&c, Path { $0.move(to: CGPoint(x: 44, y: y + 2)); $0.addQuadCurve(to: CGPoint(x: 57, y: y - 2), control: CGPoint(x: 52, y: y + 4)) }, ink, 2)
        case .neutral:
            stroke(&c, Path { $0.move(to: CGPoint(x: 45, y: y + 1)); $0.addQuadCurve(to: CGPoint(x: 55, y: y + 1), control: CGPoint(x: 50, y: y + 3)) }, ink, 1.8)
        }
    }

    func extras(_ c: inout GraphicsContext) {
        if t.id == "shizuku" {   // 书
            fill(&c, Path(roundedRect: CGRect(x: 58, y: 84, width: 20, height: 14), cornerRadius: 2), Color(red: 0.75, green: 0.25, blue: 0.25))
            fill(&c, Path(CGRect(x: 60, y: 86, width: 16, height: 2)), .white.opacity(0.7))
        }
        if t.id == "chiyo" {   // 和服衣领
            var v = Path(); v.move(to: CGPoint(x: 38, y: 80)); v.addLine(to: CGPoint(x: 50, y: 96)); v.addLine(to: CGPoint(x: 62, y: 80))
            stroke(&c, v, .white.opacity(0.85), 3)
        }
        if t.id == "haru" {   // 球衣号码
            c.draw(Text("10").font(.system(size: 9, weight: .heavy)).foregroundColor(.white), at: CGPoint(x: 50, y: 92))
        }
    }

    func star(_ c: inout GraphicsContext, at p: CGPoint, r: CGFloat, col: Color) {
        var s = Path()
        for i in 0..<10 {
            let a = Double(i) * .pi / 5 - .pi / 2
            let rr = i % 2 == 0 ? r : r * 0.45
            let pt = CGPoint(x: p.x + rr * cos(a), y: p.y + rr * sin(a))
            i == 0 ? s.move(to: pt) : s.addLine(to: pt)
        }
        s.closeSubpath()
        fill(&c, s, col)
    }
}

// MARK: - 角色说话：头像 + 气泡（日文台词 + 中文意思）

struct TownieSays: View {
    let t: Townie
    var expr: Expr = .neutral
    let line: Line
    var size: CGFloat = 56
    var showName = true
    var showAvatar = true

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            if showAvatar { TownieAvatar(t: t, expr: expr, size: size) }
            VStack(alignment: .leading, spacing: 3) {
                if showName { Text(t.name).font(.caption2.bold()).foregroundStyle(t.look.outfit) }
                Text(line.ja).font(.custom(Theme.jpFont, size: size >= 60 ? 18 : 15).bold()).fixedSize(horizontal: false, vertical: true)
                Text(line.zh).font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(BubbleShape().fill(t.look.outfit.opacity(0.13)))
            .overlay(BubbleShape().stroke(t.look.outfit.opacity(0.35), lineWidth: 1.5))
            .id(line)
            .transition(.scale(scale: 0.85, anchor: .leading).combined(with: .opacity))
            .contentShape(Rectangle())
            .onTapGesture { TownieVoice.shared.say(t, line) }
            .help("点一下听\(t.name)说")
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: line)
    }
}

/// 左侧带小尖角的对话气泡
struct BubbleShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect: CGRect(x: r.minX + 7, y: r.minY, width: r.width - 7, height: r.height), cornerRadius: 12)
        p.move(to: CGPoint(x: r.minX + 8, y: r.midY - 6))
        p.addLine(to: CGPoint(x: r.minX, y: r.midY))
        p.addLine(to: CGPoint(x: r.minX + 8, y: r.midY + 6))
        p.closeSubpath()
        return p
    }
}
