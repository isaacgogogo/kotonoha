import SwiftUI

enum WidgetExpr {
    case neutral, happy, excited, surprised, sad
}

/// 轻量级静态矢量胸像（专为 WidgetKit 内存预算设计，支持全部 9 位小镇伙伴与 5 种表情）
struct WidgetTownieAvatar: View {
    let hostID: String
    let expr: WidgetExpr
    var size: CGFloat = 64

    private var spriteExprPatch: String? {
        switch expr {
        case .neutral: return nil
        case .happy: return "happy"
        case .excited: return "excited"
        case .surprised: return "surprised"
        case .sad: return "sad"
        }
    }

    var body: some View {
        Group {
            if TownieSpriteStore.shared.hasSprite(for: hostID) {
                TownieSpriteCompositeView(id: hostID, exprPatch: spriteExprPatch)
            } else {
                Canvas { ctx, sz in
                    let k = min(sz.width, sz.height) / 100
                    ctx.translateBy(x: (sz.width - 100 * k) / 2, y: (sz.height - 100 * k) / 2)
                    ctx.scaleBy(x: k, y: k)
                    draw(&ctx)
                }
            }
        }
        .frame(width: size, height: size)
    }

    private struct Style {
        let skin: Color
        let hair: Color
        let outfit: Color
        let accent: Color
        let glasses: Int // 0 none, 1 round, 2 halfRim, 3 square
        let hairKind: String
        let isGirl: Bool
    }

    private var s: Style {
        switch hostID {
        case "chiyo":
            return Style(skin: Color(red: 0.97, green: 0.85, blue: 0.75), hair: Color(red: 0.82, green: 0.82, blue: 0.85), outfit: Color(red: 0.55, green: 0.30, blue: 0.50), accent: Color(red: 0.90, green: 0.50, blue: 0.60), glasses: 0, hairKind: "bun", isGirl: true)
        case "shiraishi":
            return Style(skin: Color(red: 0.97, green: 0.85, blue: 0.74), hair: Color(red: 0.20, green: 0.20, blue: 0.24), outfit: Color(red: 0.32, green: 0.46, blue: 0.36), accent: Color(red: 0.55, green: 0.20, blue: 0.22), glasses: 2, hairKind: "combover", isGirl: false)
        case "haru":
            return Style(skin: Color(red: 0.98, green: 0.84, blue: 0.70), hair: Color(red: 0.95, green: 0.50, blue: 0.15), outfit: Color(red: 0.20, green: 0.62, blue: 0.45), accent: Color(red: 0.98, green: 0.60, blue: 0.15), glasses: 0, hairKind: "spiky", isGirl: false)
        case "gen":
            return Style(skin: Color(red: 0.93, green: 0.76, blue: 0.62), hair: Color(red: 0.25, green: 0.22, blue: 0.20), outfit: Color(red: 0.25, green: 0.30, blue: 0.50), accent: Color(red: 0.95, green: 0.95, blue: 0.95), glasses: 0, hairKind: "buzz", isGirl: false)
        case "sakurai":
            return Style(skin: Color(red: 0.99, green: 0.88, blue: 0.80), hair: Color(red: 0.28, green: 0.22, blue: 0.20), outfit: Color(red: 0.26, green: 0.44, blue: 0.62), accent: Color(red: 0.92, green: 0.72, blue: 0.30), glasses: 1, hairKind: "bob", isGirl: true)
        case "gonda":
            return Style(skin: Color(red: 0.96, green: 0.80, blue: 0.66), hair: Color(red: 0.42, green: 0.36, blue: 0.32), outfit: Color(red: 0.28, green: 0.32, blue: 0.45), accent: Color(red: 0.80, green: 0.15, blue: 0.20), glasses: 3, hairKind: "slickback", isGirl: false)
        case "minami":
            return Style(skin: Color(red: 1.0, green: 0.88, blue: 0.82), hair: Color(red: 0.98, green: 0.55, blue: 0.75), outfit: Color(red: 0.55, green: 0.40, blue: 0.85), accent: Color(red: 1.0, green: 0.85, blue: 0.20), glasses: 0, hairKind: "twintails", isGirl: true)
        case "shizuku":
            return Style(skin: Color(red: 0.99, green: 0.89, blue: 0.80), hair: Color(red: 0.30, green: 0.32, blue: 0.55), outfit: Color(red: 0.92, green: 0.95, blue: 0.98), accent: Color(red: 0.95, green: 0.55, blue: 0.65), glasses: 0, hairKind: "long", isGirl: true)
        default: // kotone
            return Style(skin: Color(red: 0.99, green: 0.87, blue: 0.78), hair: Color(red: 0.62, green: 0.34, blue: 0.20), outfit: Color(red: 0.22, green: 0.42, blue: 0.78), accent: Color(red: 0.90, green: 0.22, blue: 0.30), glasses: 0, hairKind: "ponytail", isGirl: true)
        }
    }

    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    private func ellipse(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h))
    }

    private func draw(_ c: inout GraphicsContext) {
        let ink = Color(red: 0.20, green: 0.14, blue: 0.13)

        // 1. 后发
        c.fill(ellipse(22, 8, 56, 52), with: .color(s.hair))
        switch s.hairKind {
        case "long":
            c.fill(Path(roundedRect: CGRect(x: 20, y: 26, width: 60, height: 68), cornerRadius: 16), with: .color(s.hair))
        case "bob":
            c.fill(Path(roundedRect: CGRect(x: 21, y: 26, width: 58, height: 48), cornerRadius: 16), with: .color(s.hair))
        case "twintails":
            c.fill(ellipse(9, 24, 18, 56), with: .color(s.hair))
            c.fill(ellipse(73, 24, 18, 56), with: .color(s.hair))
        case "ponytail":
            c.fill(ellipse(68, 16, 20, 56), with: .color(s.hair))
        case "bun":
            c.fill(ellipse(36, 0, 28, 20), with: .color(s.hair))
        default: break
        }

        // 2. 脖子与肩膀
        c.fill(Path(roundedRect: CGRect(x: 44, y: 58, width: 12, height: 18), cornerRadius: 4), with: .color(s.skin))
        var shoulders = Path()
        shoulders.move(to: pt(24, 98))
        shoulders.addQuadCurve(to: pt(34, 72), control: pt(24, 76))
        shoulders.addLine(to: pt(66, 72))
        shoulders.addQuadCurve(to: pt(76, 98), control: pt(76, 76))
        shoulders.closeSubpath()
        c.fill(shoulders, with: .color(hostID == "kotone" ? Color(white: 0.97) : s.outfit))

        // 衣服特征（水手服领巾 / 领带 / 围裙 / 护士领）
        if hostID == "kotone" {
            var collar = Path()
            collar.move(to: pt(34, 72)); collar.addLine(to: pt(66, 72)); collar.addLine(to: pt(50, 91)); collar.closeSubpath()
            c.fill(collar, with: .color(s.outfit))
            c.fill(ellipse(45, 84, 10, 11), with: .color(s.accent))
        } else if hostID == "gonda" || hostID == "shiraishi" {
            var shirt = Path()
            shirt.move(to: pt(43, 72)); shirt.addLine(to: pt(57, 72)); shirt.addLine(to: pt(54, 98)); shirt.addLine(to: pt(46, 98)); shirt.closeSubpath()
            c.fill(shirt, with: .color(.white))
            c.fill(Path(CGRect(x: 48, y: 74, width: 4, height: 22)), with: .color(s.accent))
        } else if hostID == "gen" {
            c.fill(Path(CGRect(x: 36, y: 80, width: 28, height: 18)), with: .color(.white))
        } else if hostID == "shizuku" {
            var trim = Path(); trim.move(to: pt(41, 72)); trim.addLine(to: pt(50, 82)); trim.addLine(to: pt(59, 72))
            c.stroke(trim, with: .color(s.accent), lineWidth: 2)
        } else if hostID == "chiyo" {
            var inner = Path(); inner.move(to: pt(42, 72)); inner.addLine(to: pt(58, 72)); inner.addLine(to: pt(50, 88)); inner.closeSubpath()
            c.fill(inner, with: .color(.white))
        }

        // 3. 耳朵与脸
        c.fill(ellipse(22.5, 38, 7, 11), with: .color(s.skin))
        c.fill(ellipse(70.5, 38, 7, 11), with: .color(s.skin))
        var face = Path()
        face.move(to: pt(26, 37))
        face.addCurve(to: pt(50, 64), control1: pt(26, 53), control2: pt(38, 64))
        face.addCurve(to: pt(74, 37), control1: pt(62, 64), control2: pt(74, 53))
        face.addCurve(to: pt(50, 14), control1: pt(74, 22), control2: pt(64, 14))
        face.addCurve(to: pt(26, 37), control1: pt(36, 14), control2: pt(26, 22))
        face.closeSubpath()
        c.fill(face, with: .color(s.skin))

        // 4. 前发与头饰
        var fringe = Path()
        fringe.move(to: pt(23, 44))
        fringe.addCurve(to: pt(50, 7), control1: pt(19, 18), control2: pt(32, 7))
        fringe.addCurve(to: pt(77, 44), control1: pt(68, 7), control2: pt(81, 18))
        fringe.addLine(to: pt(73, 32))
        fringe.addQuadCurve(to: pt(50, 26), control: pt(62, 32))
        fringe.addQuadCurve(to: pt(27, 32), control: pt(38, 32))
        fringe.closeSubpath()
        c.fill(fringe, with: .color(s.hair))

        if hostID == "haru" {
            c.fill(Path(roundedRect: CGRect(x: 24, y: 21, width: 52, height: 5), cornerRadius: 2.5), with: .color(s.accent))
        } else if hostID == "gen" {
            let band = Path(roundedRect: CGRect(x: 24, y: 19, width: 52, height: 6), cornerRadius: 3)
            c.fill(band, with: .color(.white))
            c.stroke(band, with: .color(.black.opacity(0.2)), lineWidth: 1)
        } else if hostID == "shizuku" {
            var hat = Path()
            hat.move(to: pt(35, 13)); hat.addLine(to: pt(39, 3)); hat.addLine(to: pt(61, 3)); hat.addLine(to: pt(65, 13)); hat.closeSubpath()
            c.fill(hat, with: .color(.white))
            c.fill(Path(CGRect(x: 48.8, y: 5, width: 2.4, height: 6)), with: .color(Color(red: 0.92, green: 0.24, blue: 0.34)))
            c.fill(Path(CGRect(x: 47, y: 6.8, width: 6, height: 2.4)), with: .color(Color(red: 0.92, green: 0.24, blue: 0.34)))
        } else if hostID == "kotone" {
            c.fill(ellipse(65, 10, 9, 9), with: .color(s.accent))
            c.fill(Path(roundedRect: CGRect(x: 29, y: 28, width: 9, height: 2.6), cornerRadius: 1.3), with: .color(Color(red: 1, green: 0.72, blue: 0)))
        } else if hostID == "minami" {
            c.fill(ellipse(17, 17, 8, 8), with: .color(s.accent))
            c.fill(ellipse(75, 17, 8, 8), with: .color(s.accent))
        } else if hostID == "chiyo" {
            c.fill(ellipse(72, 2, 5.5, 5.5), with: .color(s.accent))
        }

        // 5. 眼睛与眉毛
        let eyeL: CGFloat = 40, eyeR: CGFloat = 60, eyeY: CGFloat = 43
        switch expr {
        case .happy, .excited:
            for x in [eyeL, eyeR] {
                var arc = Path()
                arc.move(to: pt(x - 4.5, eyeY + 1.5))
                arc.addQuadCurve(to: pt(x + 4.5, eyeY + 1.5), control: pt(x, eyeY - 5))
                c.stroke(arc, with: .color(ink), style: StrokeStyle(lineWidth: 2.3, lineCap: .round))
            }
        case .surprised:
            for x in [eyeL, eyeR] {
                c.fill(ellipse(x - 4.5, eyeY - 5.5, 9, 11), with: .color(.white))
                c.stroke(ellipse(x - 4.5, eyeY - 5.5, 9, 11), with: .color(ink), lineWidth: 1.2)
                c.fill(ellipse(x - 2, eyeY - 2.5, 4, 5), with: .color(ink))
            }
        case .sad, .neutral:
            for x in [eyeL, eyeR] {
                c.fill(ellipse(x - 3.8, eyeY - 4.2, 7.6, 8.4), with: .color(.white))
                c.fill(ellipse(x - 2.8, eyeY - 3.5, 5.6, 7), with: .color(ink))
                c.fill(ellipse(x - 0.5, eyeY - 3, 2.2, 2.2), with: .color(.white))
            }
        }

        let by = eyeY - 8
        switch expr {
        case .sad:
            var bL = Path(); bL.move(to: pt(eyeL - 5, by + 2)); bL.addLine(to: pt(eyeL + 4, by - 2))
            var bR = Path(); bR.move(to: pt(eyeR + 5, by + 2)); bR.addLine(to: pt(eyeR - 4, by - 2))
            c.stroke(bL, with: .color(ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            c.stroke(bR, with: .color(ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            // 委屈眼泪
            let tear = Color(red: 0.42, green: 0.74, blue: 1.0)
            c.fill(ellipse(eyeL - 5.5, eyeY + 3, 3.8, 6.2), with: .color(tear))
            c.fill(ellipse(eyeR + 2.2, eyeY + 3, 3.8, 6.2), with: .color(tear))
        case .surprised:
            for x in [eyeL, eyeR] {
                var b = Path(); b.move(to: pt(x - 4, by - 2)); b.addQuadCurve(to: pt(x + 4, by - 2), control: pt(x, by - 6))
                c.stroke(b, with: .color(ink), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
        default:
            for x in [eyeL, eyeR] {
                var b = Path(); b.move(to: pt(x - 4.5, by)); b.addQuadCurve(to: pt(x + 4.5, by), control: pt(x, by - 2.5))
                c.stroke(b, with: .color(ink), style: StrokeStyle(lineWidth: hostID == "gonda" ? 2.4 : 1.5, lineCap: .round))
            }
        }

        // 6. 眼镜
        if s.glasses > 0 {
            let gColor: Color = s.glasses == 1 ? Color(red: 0.55, green: 0.35, blue: 0.2) : s.glasses == 2 ? Color(red: 0.36, green: 0.42, blue: 0.48) : Color(red: 0.14, green: 0.15, blue: 0.19)
            for x in [eyeL, eyeR] {
                let rect = CGRect(x: x - 7.5, y: eyeY - 6, width: 15, height: 12)
                let frame = s.glasses == 1 ? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: 2.5)
                c.stroke(frame, with: .color(gColor), lineWidth: s.glasses == 3 ? 2.0 : 1.4)
            }
            var bridge = Path(); bridge.move(to: pt(eyeL + 7.5, eyeY - 1.5)); bridge.addLine(to: pt(eyeR - 7.5, eyeY - 1.5))
            c.stroke(bridge, with: .color(gColor), lineWidth: 1.4)
        }

        // 7. 腮红 + 嘴
        if expr == .happy || expr == .excited || s.isGirl {
            let op = (expr == .happy || expr == .excited) ? 0.45 : 0.22
            c.fill(ellipse(28, 49, 8.5, 4.5), with: .color(Color(red: 1, green: 0.48, blue: 0.54).opacity(op)))
            c.fill(ellipse(63.5, 49, 8.5, 4.5), with: .color(Color(red: 1, green: 0.48, blue: 0.54).opacity(op)))
        }

        let my: CGFloat = 55.5
        let lip = Color(red: 0.65, green: 0.22, blue: 0.25)
        switch expr {
        case .happy:
            var m = Path(); m.move(to: pt(45, my)); m.addQuadCurve(to: pt(55, my), control: pt(50, my + 5))
            c.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        case .excited:
            var m = Path(); m.move(to: pt(44, my - 1)); m.addLine(to: pt(56, my - 1)); m.addQuadCurve(to: pt(44, my - 1), control: pt(50, my + 8.5)); m.closeSubpath()
            c.fill(m, with: .color(lip))
        case .sad:
            var m = Path(); m.move(to: pt(45.5, my + 3)); m.addQuadCurve(to: pt(54.5, my + 3), control: pt(50, my - 1.5))
            c.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        case .surprised:
            c.fill(ellipse(47.2, my - 1.5, 5.6, 6.4), with: .color(lip))
        case .neutral:
            var m = Path(); m.move(to: pt(46.5, my + 0.5)); m.addQuadCurve(to: pt(53.5, my + 0.5), control: pt(50, my + 2.2))
            c.stroke(m, with: .color(ink), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }
    }
}
