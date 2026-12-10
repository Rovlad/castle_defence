import SpriteKit
import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xff) / 255,
                  green: CGFloat((hex >> 8) & 0xff) / 255,
                  blue: CGFloat(hex & 0xff) / 255,
                  alpha: alpha)
    }
}

/// A thin drawing helper so the artwork reads like the prototype's canvas code.
/// UIKit bitmap contexts share the canvas convention: origin top-left, y grows down.
struct Pen {
    let c: CGContext
    let scale: CGFloat

    func fill(_ hex: UInt32, _ alpha: CGFloat = 1) {
        c.setFillColor(UIColor(hex: hex, alpha: alpha).cgColor)
    }

    func stroke(_ hex: UInt32, _ alpha: CGFloat = 1) {
        c.setStrokeColor(UIColor(hex: hex, alpha: alpha).cgColor)
    }

    func width(_ value: CGFloat) {
        c.setLineWidth(value)
    }

    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        c.fill(CGRect(x: x, y: y, width: w, height: h))
    }

    func outline(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        c.stroke(CGRect(x: x, y: y, width: w, height: h))
    }

    func line(_ points: [CGPoint]) {
        guard let first = points.first else { return }
        c.beginPath()
        c.move(to: first)
        for point in points.dropFirst() {
            c.addLine(to: point)
        }
        c.strokePath()
    }

    func draw(_ path: CGPath, fill: Bool = true, stroke: Bool = false) {
        guard fill || stroke else { return }
        let mode: CGPathDrawingMode = (fill && stroke) ? .fillStroke : (fill ? .fill : .stroke)
        c.beginPath()
        c.addPath(path)
        c.drawPath(using: mode)
    }

    func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, fill: Bool = true, stroke: Bool = false) {
        draw(Pen.oval(x, y, r, r), fill: fill, stroke: stroke)
    }

    /// Soft glow / drop shadow. Pass nil to switch it off.
    func glow(_ hex: UInt32?, blur: CGFloat = 0, dy: CGFloat = 0) {
        if let hex = hex {
            c.setShadow(offset: CGSize(width: 0, height: dy * scale), blur: blur * scale,
                        color: UIColor(hex: hex).cgColor)
        } else {
            c.setShadow(offset: .zero, blur: 0, color: nil)
        }
    }

    /// Fills a path with a two-colour radial gradient (inner colour to outer colour).
    func radialFill(_ path: CGPath, inner: UIColor, outer: UIColor,
                    from start: CGPoint, _ startRadius: CGFloat,
                    to end: CGPoint, _ endRadius: CGFloat) {
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: [inner.cgColor, outer.cgColor] as CFArray,
                                        locations: [0, 1]) else { return }
        c.saveGState()
        c.beginPath()
        c.addPath(path)
        c.clip()
        c.drawRadialGradient(gradient, startCenter: start, startRadius: startRadius,
                             endCenter: end, endRadius: endRadius,
                             options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        c.restoreGState()
    }

    static func oval(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        return CGPath(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2), transform: nil)
    }

    static func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
        return CGPath(rect: CGRect(x: x, y: y, width: w, height: h), transform: nil)
    }
}

/// All artwork is drawn in code, as in the prototype. No image files.
enum Art {
    static func texture(width: CGFloat, height: CGFloat, scale: CGFloat = 2,
                        draw: (Pen) -> Void) -> SKTexture {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { context in
            draw(Pen(c: context.cgContext, scale: scale))
        }
        return SKTexture(image: image)
    }

    // MARK: - Small shared textures

    /// White disc; tint it with a sprite colour.
    static let dot: SKTexture = texture(width: 32, height: 32) { pen in
        pen.fill(0xffffff)
        pen.disc(16, 16, 15)
    }

    /// Glowing round of radius 4 in the middle of a 40 x 40 tile.
    static let bulletGlow: SKTexture = texture(width: 40, height: 40) { pen in
        pen.glow(0xf7c576, blur: 12)
        pen.fill(0xfff1bb)
        pen.disc(20, 20, 4)
    }

    // MARK: - Terrain

    /// 800 x 800 night ground with speckles, rubble, mist ribbons and the arena ring.
    static func terrain() -> SKTexture {
        return texture(width: 800, height: 800) { pen in
            let c = pen.c
            let field = Pen.oval(400, 400, 397, 397)
            c.saveGState()
            c.addPath(field)
            c.clip()
            pen.radialFill(Pen.box(0, 0, 800, 800),
                           inner: UIColor(hex: 0x243641), outer: UIColor(hex: 0x070f1b),
                           from: CGPoint(x: 400, y: 400), 50, to: CGPoint(x: 400, y: 400), 420)
            for index in 0..<700 {
                let x = CGFloat.random(in: 0..<800), y = CGFloat.random(in: 0..<800)
                if index % 3 != 0 {
                    pen.fill(0x9caeab, 0.047)
                } else {
                    pen.fill(0x030a14, 0.376)
                }
                pen.rect(x, y, 1 + CGFloat.random(in: 0..<4), 1 + CGFloat.random(in: 0..<3))
            }
            for _ in 0..<32 {
                let angle = CGFloat.random(in: 0..<(2 * CGFloat.pi))
                let distance = 120 + CGFloat.random(in: 0..<245)
                c.saveGState()
                c.translateBy(x: 400 + cos(angle) * distance, y: 400 + sin(angle) * distance)
                c.rotate(by: angle)
                pen.fill(0x25323d)
                pen.rect(-9, -4, 18, 8)
                pen.fill(0x3a4750)
                pen.rect(-9, -4, 18, 2)
                c.restoreGState()
            }
            // Faint stationary mist ribbons.
            pen.stroke(0x9dbfce, 0.031)
            pen.width(13)
            for index in 0..<4 {
                let start = 0.3 + CGFloat(index), end = 1.6 + CGFloat(index)
                c.beginPath()
                c.addArc(center: CGPoint(x: 400, y: 400), radius: 145 + CGFloat(index) * 53,
                         startAngle: start, endAngle: end, clockwise: false)
                c.strokePath()
            }
            c.restoreGState()

            // Arena boundary (spawn ring) and outer rim.
            pen.stroke(0x344958)
            pen.width(2)
            pen.disc(400, 400, 380, fill: false, stroke: true)
            pen.stroke(0x344c60)
            pen.width(3)
            pen.disc(400, 400, 397, fill: false, stroke: true)
        }
    }

    // MARK: - Searchlight beam

    /// 800 x 800 beam pointing along +x from the centre. Five nested wedges feather the edges.
    static func beam(width beamWidth: Double) -> SKTexture {
        return texture(width: 800, height: 800, scale: 1) { pen in
            let c = pen.c
            let center = CGPoint(x: 400, y: 400)
            let colors = [UIColor(red: 1, green: 234 / 255, blue: 180 / 255, alpha: 0.26).cgColor,
                          UIColor(red: 224 / 255, green: 234 / 255, blue: 209 / 255, alpha: 0.13).cgColor,
                          UIColor(red: 195 / 255, green: 216 / 255, blue: 219 / 255, alpha: 0).cgColor]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors as CFArray,
                                            locations: [0, 0.65, 1]) else { return }
            c.setAlpha(0.25)
            for index in 0..<5 {
                let wedge = CGFloat(beamWidth) * (1.18 - CGFloat(index) * 0.1)
                c.saveGState()
                c.beginPath()
                c.move(to: center)
                c.addArc(center: center, radius: 380, startAngle: -wedge / 2, endAngle: wedge / 2,
                         clockwise: false)
                c.closePath()
                c.clip()
                c.drawRadialGradient(gradient, startCenter: center, startRadius: 45,
                                     endCenter: center, endRadius: 380,
                                     options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                c.restoreGState()
            }
        }
    }

    // MARK: - Drones

    static let droneTileMargin: CGFloat = 8

    private static var droneCache: [String: SKTexture] = [:]

    /// Body state: 0 = intact, 1 = damaged, 2 = hit flash.
    static func drone(_ kind: DroneKind, state: Int) -> SKTexture {
        let key = "\(kind)-\(state)"
        if let cached = droneCache[key] { return cached }
        let r = CGFloat(kind.radius)
        let side = (r + droneTileMargin) * 2
        let made = texture(width: side, height: side, scale: 3) { pen in
            let c = pen.c
            c.translateBy(x: side / 2, y: side / 2)
            let rotorCount = kind.rotorCount
            for index in 0..<rotorCount {
                let angle = (CGFloat(index) + 0.5) * .pi * 2 / CGFloat(rotorCount)
                let x = cos(angle) * r * 0.72, y = sin(angle) * r * 0.72
                pen.stroke(0x8fa5b8)
                pen.width(3)
                pen.line([.zero, CGPoint(x: x, y: y)])
                pen.fill(0x263b4b)
                pen.stroke(0xa1b5c6)
                pen.width(1)
                pen.disc(x, y, r * 0.24, fill: true, stroke: true)
            }
            let bodyColor: UInt32
            switch kind {
            case .heavy: bodyColor = 0x8098ad
            case .armored: bodyColor = 0xa797c9
            case .scout: bodyColor = 0xc77d6c
            }
            pen.fill(state == 2 ? 0xfff4d6 : (state == 1 ? 0x4b5960 : bodyColor))
            pen.stroke(0x1a202b)
            pen.width(2)
            let hull = CGMutablePath()
            hull.move(to: CGPoint(x: r * 0.58, y: 0))
            hull.addLine(to: CGPoint(x: r * 0.25, y: -r * 0.36))
            hull.addLine(to: CGPoint(x: -r * 0.48, y: -r * 0.3))
            hull.addLine(to: CGPoint(x: -r * 0.58, y: 0))
            hull.addLine(to: CGPoint(x: -r * 0.48, y: r * 0.3))
            hull.addLine(to: CGPoint(x: r * 0.25, y: r * 0.36))
            hull.closeSubpath()
            pen.draw(hull, fill: true, stroke: true)
            if kind != .scout {
                pen.stroke(0xd1dce4)
                pen.width(1.5)
                pen.outline(-r * 0.25, -r * 0.22, r * 0.45, r * 0.44)
            }
            pen.glow(0x62dce9, blur: 7)
            pen.fill(0x91e6ed)
            pen.rect(r * 0.3, -2, 4, 4)
            pen.glow(nil)
        }
        droneCache[key] = made
        return made
    }

    // MARK: - Refinery

    static let refinerySide: CGFloat = 220

    /// Foundation, pipes, the five equipment units and the turret bearing.
    static func refinery(_ equipment: [Equipment]) -> SKTexture {
        let side = refinerySide
        return texture(width: side, height: side, scale: 3) { pen in
            let c = pen.c
            c.translateBy(x: side / 2, y: side / 2)

            let pad = Pen.oval(0, 0, 65, 65)
            pen.glow(0x000000, blur: 20)
            pen.fill(0x182a36)
            pen.draw(pad)
            pen.glow(nil)
            pen.radialFill(pad, inner: UIColor(hex: 0x566976), outer: UIColor(hex: 0x182a36),
                           from: CGPoint(x: -15, y: -20), 5, to: .zero, 67)
            pen.stroke(0x82949e)
            pen.width(2)
            pen.draw(pad, fill: false, stroke: true)

            // Pipes from the turret to every unit.
            pen.stroke(0x71858d)
            pen.width(3)
            for unit in equipment {
                let x = CGFloat(unit.x), y = CGFloat(unit.y)
                pen.line([.zero, CGPoint(x: x, y: 0), CGPoint(x: x, y: y)])
            }
            pen.stroke(0xc4ad65)
            pen.width(2)
            c.setLineDash(phase: 0, lengths: [5, 4])
            pen.disc(0, 0, 61, fill: false, stroke: true)
            c.setLineDash(phase: 0, lengths: [])

            for (index, unit) in equipment.enumerated() {
                c.saveGState()
                c.translateBy(x: CGFloat(unit.x), y: CGFloat(unit.y))
                drawUnit(index, destroyed: unit.destroyed, pen: pen)
                c.restoreGState()
            }

            // Fixed turret bearing with bolts.
            pen.fill(0x203542)
            pen.stroke(0xb4bfc0)
            pen.width(3)
            pen.disc(0, 0, 27, fill: true, stroke: true)
            pen.fill(0xd0bf8d)
            for index in 0..<8 {
                let angle = CGFloat(index) * .pi / 4
                pen.disc(cos(angle) * 22, sin(angle) * 22, 2)
            }
        }
    }

    private static func drawUnit(_ index: Int, destroyed: Bool, pen: Pen) {
        let c = pen.c
        let innerSteel = UIColor(hex: destroyed ? 0x596063 : 0xe0ece7)
        let outerSteel = UIColor(hex: destroyed ? 0x262d31 : 0x5f8796)
        let edge: UInt32 = destroyed ? 0x554941 : 0xa7c4cb

        // Steel-shaded shape with a soft drop shadow and an optional outline.
        func steel(_ path: CGPath, outlined: Bool = false) {
            pen.glow(0x081219, blur: 5, dy: 3)
            c.setFillColor(outerSteel.cgColor)
            pen.draw(path)
            pen.glow(nil)
            pen.radialFill(path, inner: innerSteel, outer: outerSteel,
                           from: CGPoint(x: -6, y: -12), 1, to: .zero, 27)
            if outlined {
                pen.stroke(edge)
                pen.width(1.3)
                pen.draw(path, fill: false, stroke: true)
            }
        }

        pen.stroke(edge)
        pen.width(1.3)

        switch index {
        case 0:
            // Storage tank: curved wall, domed roof, hatch and ladder.
            steel(Pen.box(-15, -8, 30, 18))
            let base = CGMutablePath()
            base.addArc(center: .zero, radius: 15, startAngle: 0, endAngle: .pi, clockwise: false,
                        transform: CGAffineTransform(translationX: 0, y: 10).scaledBy(x: 1, y: 0.4))
            steel(base, outlined: true)
            steel(Pen.oval(0, -8, 15, 9), outlined: true)
            pen.stroke(edge)
            pen.width(1.3)
            pen.draw(Pen.oval(0, -8, 11, 6), fill: false, stroke: true)
            pen.fill(0x435f6c)
            pen.rect(3, -13, 5, 4)
            pen.stroke(0xd3c08a)
            pen.line([CGPoint(x: -10, y: -5), CGPoint(x: -10, y: 12)])
            for y in stride(from: CGFloat(-3), to: 12, by: 4) {
                pen.line([CGPoint(x: -13, y: y), CGPoint(x: -8, y: y)])
            }
        case 1:
            // Rectification column: tray bands, platform, ladder and side pipe.
            steel(Pen.box(-7, -20, 14, 36))
            steel(Pen.oval(0, -20, 7, 4), outlined: true)
            pen.stroke(0xb9d0d6)
            pen.width(1.3)
            for y in stride(from: CGFloat(-12), through: 12, by: 8) {
                pen.outline(-8, y, 16, 3)
            }
            pen.stroke(0xd3c08a)
            pen.line([CGPoint(x: 11, y: -20), CGPoint(x: 11, y: 18)])
            pen.line([CGPoint(x: 15, y: -20), CGPoint(x: 15, y: 18)])
            for y in stride(from: CGFloat(-18), to: 18, by: 5) {
                pen.line([CGPoint(x: 11, y: y), CGPoint(x: 15, y: y)])
            }
            pen.outline(-10, -7, 28, 3)
            pen.stroke(0x91afb9)
            pen.width(3)
            pen.line([CGPoint(x: -7, y: -14), CGPoint(x: -14, y: -14), CGPoint(x: -14, y: 8)])
        case 2:
            // Heat exchanger: horizontal shell on two saddles.
            pen.fill(0x344e5c)
            pen.rect(-13, 7, 5, 7)
            pen.rect(8, 7, 5, 7)
            steel(Pen.box(-16, -8, 32, 16))
            steel(Pen.oval(16, 0, 5, 8), outlined: true)
            pen.stroke(0xd1deda)
            pen.width(1.3)
            pen.outline(-14, -9, 3, 18)
            pen.outline(10, -9, 3, 18)
            pen.stroke(0x94b7bf)
            pen.width(3)
            pen.line([CGPoint(x: -8, y: -7), CGPoint(x: -8, y: -14), CGPoint(x: -17, y: -14)])
            pen.line([CGPoint(x: 6, y: 8), CGPoint(x: 6, y: 15), CGPoint(x: 16, y: 15)])
            pen.fill(0xeff1d7)
            pen.rect(-9, -5, 19, 2)
        case 3:
            // Pump station: ribbed motor, round pump and inlet/outlet pipes.
            pen.fill(0x344e5b)
            pen.rect(-18, 8, 36, 6)
            steel(Pen.box(-15, -7, 17, 16), outlined: true)
            pen.stroke(0x365565)
            pen.width(1.3)
            for x in stride(from: CGFloat(-12), to: 0, by: 3) {
                pen.line([CGPoint(x: x, y: -5), CGPoint(x: x, y: 7)])
            }
            pen.fill(0xc8b577)
            pen.disc(9, 1, 8, fill: true, stroke: true)
            pen.stroke(0x83b6b9)
            pen.width(4)
            pen.line([CGPoint(x: 16, y: 1), CGPoint(x: 22, y: 1), CGPoint(x: 22, y: -9)])
            pen.line([CGPoint(x: 9, y: -7), CGPoint(x: 9, y: -15), CGPoint(x: 1, y: -15)])
        default:
            // Cooling tower: tapered shell, dark fan throat and steam.
            let shell = CGMutablePath()
            shell.move(to: CGPoint(x: -14, y: 15))
            shell.addCurve(to: CGPoint(x: -11, y: -13),
                           control1: CGPoint(x: -6, y: 3), control2: CGPoint(x: -7, y: -5))
            shell.addLine(to: CGPoint(x: 11, y: -13))
            shell.addCurve(to: CGPoint(x: 14, y: 15),
                           control1: CGPoint(x: 7, y: -5), control2: CGPoint(x: 6, y: 3))
            shell.closeSubpath()
            steel(shell, outlined: true)
            pen.fill(0x203845)
            pen.stroke(edge)
            pen.width(1.3)
            pen.draw(Pen.oval(0, -13, 11, 5), fill: true, stroke: true)
            pen.stroke(0x8daab4)
            pen.line([CGPoint(x: -8, y: -13), CGPoint(x: 8, y: -13)])
            pen.line([CGPoint(x: 0, y: -17), CGPoint(x: 0, y: -9)])
            pen.stroke(0x405e6e)
            for x in stride(from: CGFloat(-9), through: 9, by: 6) {
                pen.line([CGPoint(x: x, y: 9), CGPoint(x: x, y: 15)])
            }
            if !destroyed {
                c.setFillColor(UIColor(red: 198 / 255, green: 220 / 255, blue: 226 / 255, alpha: 0.22).cgColor)
                for puff in 0..<3 {
                    let step = CGFloat(puff)
                    pen.draw(Pen.oval(-3 + step * 3, -22 - step * 7, 6 + step * 2, 4 + step))
                }
            }
        }

        if destroyed {
            // Charred wreckage with embers.
            pen.stroke(0x161d21)
            pen.width(4)
            pen.line([CGPoint(x: -12, y: -11), CGPoint(x: 9, y: 7), CGPoint(x: 3, y: 13)])
            pen.fill(0xef854d)
            pen.rect(-5, 5, 4, 3)
            pen.rect(5, -2, 3, 3)
        } else {
            // Green "operational" indicator.
            pen.glow(0x69e99c, blur: 7)
            pen.fill(0x7ef0a7)
            pen.rect(-3, 17, 6, 3)
            pen.glow(nil)
        }
    }

    // MARK: - Cannon

    static let cannonSize = CGSize(width: 100, height: 32)
    /// Where the turret's rotation centre sits inside the cannon tile.
    static let cannonAnchor = CGPoint(x: 17.0 / 100.0, y: 0.5)

    /// Cannon pointing along +x; the rotation centre is 17 px from the left edge.
    static let cannon: SKTexture = texture(width: 100, height: 32, scale: 3) { pen in
        pen.c.translateBy(x: 17, y: 16)
        pen.fill(0x263b49)
        pen.rect(-15, -14, 39, 28)
        pen.stroke(0x8ca1ab)
        pen.width(2)
        pen.outline(-15, -14, 39, 28)
        pen.fill(0x728994)
        pen.rect(-10, -10, 28, 6)
        pen.fill(0x8c9fa5)
        pen.rect(15, -6, 63, 12)
        pen.fill(0xced6cf)
        pen.rect(15, -5, 63, 3)
        pen.fill(0x3c5361)
        for x in stride(from: CGFloat(30), to: 66, by: 8) {
            pen.rect(x, -8, 3, 16)
        }
        pen.fill(0x405867)
        pen.rect(70, -10, 12, 20)
        pen.fill(0x101f2a)
        pen.rect(78, -6, 4, 12)
        pen.fill(0xd6c38b)
        pen.rect(-4, -3, 10, 6)
    }

    static let muzzleSize = CGSize(width: 90, height: 80)
    /// Centre of the muzzle-flash tile, measured from the turret's rotation centre.
    static let muzzleOffset: CGFloat = 97

    static let muzzleFlash: SKTexture = texture(width: 90, height: 80) { pen in
        // Tile origin corresponds to cannon-space (52, -40).
        pen.c.translateBy(x: -52, y: 40)
        pen.glow(0xffbf55, blur: 25)
        pen.fill(0xffe9a6)
        let flame = CGMutablePath()
        flame.move(to: CGPoint(x: 82, y: -9))
        flame.addLine(to: CGPoint(x: 108, y: 0))
        flame.addLine(to: CGPoint(x: 82, y: 9))
        flame.closeSubpath()
        pen.draw(flame)
    }
}
