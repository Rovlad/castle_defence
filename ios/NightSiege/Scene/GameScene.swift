import SpriteKit
import UIKit

/// One drone: a rotating body sprite with spinning rotor blades, plus hit-point pips
/// that stay level above it.
final class DroneNode: SKNode {
    private let body: SKSpriteNode
    private let kind: DroneKind
    private var blades: [SKSpriteNode] = []
    private var pips: [SKSpriteNode] = []
    private var bodyState = 0

    init(kind: DroneKind, maxHp: Int) {
        self.kind = kind
        let r = CGFloat(kind.radius)
        let side = (r + Art.droneTileMargin) * 2
        body = SKSpriteNode(texture: Art.drone(kind, state: 0), size: CGSize(width: side, height: side))
        super.init()
        addChild(body)

        let rotorCount = kind.rotorCount
        for index in 0..<rotorCount {
            let angle = (CGFloat(index) + 0.5) * .pi * 2 / CGFloat(rotorCount)
            let blade = SKSpriteNode(color: UIColor(hex: 0xd5e3e9), size: CGSize(width: r * 0.58, height: 2))
            // Art is drawn with y down; SpriteKit's y is up.
            blade.position = CGPoint(x: cos(angle) * r * 0.72, y: -sin(angle) * r * 0.72)
            blade.zPosition = 0.1
            body.addChild(blade)
            blades.append(blade)
        }

        if maxHp > 1 {
            for index in 0..<maxHp {
                let pip = SKSpriteNode(color: UIColor(hex: 0xe7ca89), size: CGSize(width: 6, height: 3))
                pip.position = CGPoint(x: CGFloat(index * 8 - maxHp * 4 + 3), y: r + 8.5)
                pip.zPosition = 0.2
                addChild(pip)
                pips.append(pip)
            }
        }
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func apply(_ drone: Drone) {
        position = CGPoint(x: drone.x, y: -drone.y)
        alpha = CGFloat(drone.reveal)
        isHidden = drone.reveal <= 0
        // Nose points at the refinery.
        body.zRotation = CGFloat(-atan2(-drone.y, -drone.x))

        let state = drone.hitFlash > 0 ? 2 : (drone.hp < drone.maxHp ? 1 : 0)
        if state != bodyState {
            bodyState = state
            body.texture = Art.drone(kind, state: state)
        }
        for (index, blade) in blades.enumerated() {
            blade.zRotation = CGFloat(drone.rotorPhase) * (index % 2 == 0 ? 1 : -1)
        }
        for (index, pip) in pips.enumerated() {
            pip.color = UIColor(hex: index < drone.hp ? 0xe7ca89 : 0x334354)
        }
    }
}

/// Draws the battlefield from the game model every frame. It holds no game rules.
final class GameScene: SKScene {
    weak var controller: GameController?

    private var lastTime: TimeInterval = 0
    private var built = false
    private var modelToken: ObjectIdentifier?

    private let beam = SKSpriteNode()
    private var renderedBeamWidth = -1.0
    private let droneLayer = SKNode()
    private let shotLayer = SKNode()
    private let particleLayer = SKNode()
    private let refinery = SKSpriteNode()
    private var renderedDamage = -1
    private let cannon = SKSpriteNode()
    private let muzzle = SKSpriteNode()
    private let damageRing = SKShapeNode(circleOfRadius: 380)

    private var droneNodes: [Int: DroneNode] = [:]
    private var bulletNodes: [Int: SKNode] = [:]
    private var ricochetNodes: [Int: SKSpriteNode] = [:]
    private var particleSprites: [SKSpriteNode] = []

    // Radar (north up, refinery at the centre), drawn in the top-right corner.
    private let radar = SKNode()
    private let radarSector = SKShapeNode()
    private var radarBlips: [SKShapeNode] = []
    private let radarUrgent = SKShapeNode(circleOfRadius: 6)
    private let radarCount = SKLabelNode(fontNamed: "HelveticaNeue-Medium")
    private var renderedCount = -1

    private static let radarRange: CGFloat = 52
    private static let coral = UIColor(hex: 0xee947d)

    override func didMove(to view: SKView) {
        guard !built else { return }
        built = true
        build()
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 0 : currentTime - lastTime
        lastTime = currentTime
        guard let controller = controller else { return }
        controller.tick(dt)
        if built {
            sync(controller.model)
        }
    }

    // MARK: - Scene construction

    private func build() {
        let ground = SKSpriteNode(texture: Art.terrain(), size: CGSize(width: 800, height: 800))
        ground.zPosition = 0
        addChild(ground)

        beam.size = CGSize(width: 800, height: 800)
        beam.zPosition = 1
        addChild(beam)

        droneLayer.zPosition = 2
        addChild(droneLayer)
        shotLayer.zPosition = 3
        addChild(shotLayer)

        particleLayer.zPosition = 4
        addChild(particleLayer)
        for _ in 0..<GameModel.particleCap {
            let sprite = SKSpriteNode(color: .white, size: CGSize(width: 3, height: 3))
            sprite.isHidden = true
            sprite.colorBlendFactor = 1
            particleLayer.addChild(sprite)
            particleSprites.append(sprite)
        }

        refinery.size = CGSize(width: Art.refinerySide, height: Art.refinerySide)
        refinery.zPosition = 5
        addChild(refinery)

        cannon.texture = Art.cannon
        cannon.size = Art.cannonSize
        cannon.anchorPoint = Art.cannonAnchor
        cannon.zPosition = 6
        addChild(cannon)

        muzzle.texture = Art.muzzleFlash
        muzzle.size = Art.muzzleSize
        muzzle.position = CGPoint(x: Art.muzzleOffset, y: 0)
        muzzle.zPosition = 0.1
        muzzle.isHidden = true
        cannon.addChild(muzzle)

        damageRing.lineWidth = 14
        damageRing.fillColor = .clear
        damageRing.strokeColor = UIColor(red: 235 / 255, green: 121 / 255, blue: 93 / 255, alpha: 1)
        damageRing.alpha = 0
        damageRing.zPosition = 7
        addChild(damageRing)

        buildRadar()
    }

    private func buildRadar() {
        radar.position = CGPoint(x: 322, y: 322)
        radar.setScale(1.3)
        radar.zPosition = 10
        addChild(radar)

        let face = SKShapeNode(circleOfRadius: 55)
        face.fillColor = UIColor(hex: 0x091522, alpha: 0.92)
        face.strokeColor = UIColor(hex: 0x557183)
        face.lineWidth = 1
        radar.addChild(face)

        for radius in [CGFloat(27), GameScene.radarRange] {
            let ring = SKShapeNode(circleOfRadius: radius)
            ring.fillColor = .clear
            ring.strokeColor = UIColor(hex: 0x4c687a)
            ring.lineWidth = 1
            ring.zPosition = 0.1
            radar.addChild(ring)
        }

        radarSector.fillColor = UIColor(hex: 0xdfc47b, alpha: 0.19)
        radarSector.strokeColor = .clear
        radarSector.lineWidth = 0
        radarSector.zPosition = 0.2
        radar.addChild(radarSector)

        let base = SKSpriteNode(color: UIColor(hex: 0xedd69b), size: CGSize(width: 6, height: 6))
        base.zPosition = 0.3
        radar.addChild(base)

        for _ in 0..<25 {
            let blip = SKShapeNode(circleOfRadius: 3)
            blip.lineWidth = 1
            blip.isHidden = true
            blip.zPosition = 0.4
            radar.addChild(blip)
            radarBlips.append(blip)
        }

        radarUrgent.fillColor = .clear
        radarUrgent.strokeColor = UIColor(hex: 0xffe0a0)
        radarUrgent.lineWidth = 2
        radarUrgent.isHidden = true
        radarUrgent.zPosition = 0.5
        radar.addChild(radarUrgent)

        let north = SKLabelNode(fontNamed: "HelveticaNeue-Medium")
        north.text = "N"
        north.fontSize = 9
        north.fontColor = UIColor(hex: 0xb0c7d5)
        north.verticalAlignmentMode = .center
        north.position = CGPoint(x: 0, y: 47)
        north.zPosition = 0.6
        radar.addChild(north)

        radarCount.fontSize = 10
        radarCount.fontColor = UIColor(hex: 0xe4bb8b)
        radarCount.verticalAlignmentMode = .center
        radarCount.position = CGPoint(x: 0, y: -64)
        radarCount.zPosition = 0.6
        radar.addChild(radarCount)
    }

    private func sectorPath(width: Double) -> CGPath {
        let half = CGFloat(width) / 2
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addArc(center: .zero, radius: GameScene.radarRange, startAngle: -half, endAngle: half,
                    clockwise: false)
        path.closeSubpath()
        return path
    }

    // MARK: - Per-frame sync

    private func clearDynamicNodes() {
        droneNodes.values.forEach { $0.removeFromParent() }
        droneNodes.removeAll()
        bulletNodes.values.forEach { $0.removeFromParent() }
        bulletNodes.removeAll()
        ricochetNodes.values.forEach { $0.removeFromParent() }
        ricochetNodes.removeAll()
        renderedDamage = -1
        renderedBeamWidth = -1
    }

    private func sync(_ model: GameModel) {
        let token = ObjectIdentifier(model)
        if token != modelToken {
            modelToken = token
            clearDynamicNodes()
        }

        // Searchlight and cannon share the turret angle.
        if model.beamWidth != renderedBeamWidth {
            renderedBeamWidth = model.beamWidth
            beam.texture = Art.beam(width: model.beamWidth)
            radarSector.path = sectorPath(width: model.beamWidth)
        }
        let heading = CGFloat(-model.beamAngle)
        beam.zRotation = heading
        radarSector.zRotation = heading

        let recoil = CGFloat(min(1, model.muzzleFlash / 0.1) * 5)
        cannon.zRotation = heading
        cannon.position = CGPoint(x: -cos(heading) * recoil, y: -sin(heading) * recoil)
        muzzle.isHidden = model.muzzleFlash <= 0

        // Refinery art only changes when a unit is destroyed or repaired.
        var damage = 0
        for (index, unit) in model.equipment.enumerated() where unit.destroyed {
            damage |= 1 << index
        }
        if damage != renderedDamage {
            renderedDamage = damage
            refinery.texture = Art.refinery(model.equipment)
        }

        damageRing.alpha = CGFloat(max(0, min(1, model.damageFlash * 0.7)))

        syncDrones(model)
        syncShots(model)
        syncParticles(model)
        syncRadar(model)
    }

    private func syncDrones(_ model: GameModel) {
        var seen = Set<Int>()
        for drone in model.drones {
            seen.insert(drone.id)
            let node: DroneNode
            if let existing = droneNodes[drone.id] {
                node = existing
            } else {
                node = DroneNode(kind: drone.kind, maxHp: drone.maxHp)
                droneNodes[drone.id] = node
                droneLayer.addChild(node)
            }
            node.apply(drone)
        }
        for (id, node) in droneNodes where !seen.contains(id) {
            node.removeFromParent()
            droneNodes[id] = nil
        }
    }

    private func syncShots(_ model: GameModel) {
        var seen = Set<Int>()
        for bullet in model.bullets {
            seen.insert(bullet.id)
            let node: SKNode
            if let existing = bulletNodes[bullet.id] {
                node = existing
            } else {
                node = SKNode()
                let speed = CGFloat(hypot(bullet.vx, bullet.vy))
                let trail = SKSpriteNode(color: UIColor(hex: 0xe9bd73),
                                         size: CGSize(width: speed * 2.5, height: 2))
                trail.anchorPoint = CGPoint(x: 1, y: 0.5)
                node.addChild(trail)
                let glow = SKSpriteNode(texture: Art.bulletGlow, size: CGSize(width: 40, height: 40))
                glow.zPosition = 0.1
                node.addChild(glow)
                node.zRotation = CGFloat(-atan2(bullet.vy, bullet.vx))
                bulletNodes[bullet.id] = node
                shotLayer.addChild(node)
            }
            node.position = CGPoint(x: bullet.x, y: -bullet.y)
        }
        for (id, node) in bulletNodes where !seen.contains(id) {
            node.removeFromParent()
            bulletNodes[id] = nil
        }

        seen.removeAll()
        for ricochet in model.ricochets {
            seen.insert(ricochet.id)
            let node: SKSpriteNode
            if let existing = ricochetNodes[ricochet.id] {
                node = existing
            } else {
                node = SKSpriteNode(texture: Art.dot, size: CGSize(width: 6, height: 6))
                node.color = UIColor(hex: 0xffaa00)
                node.colorBlendFactor = 1
                ricochetNodes[ricochet.id] = node
                shotLayer.addChild(node)
            }
            node.position = CGPoint(x: ricochet.x, y: -ricochet.y)
            node.alpha = CGFloat(max(0, ricochet.lifetime / 30))
        }
        for (id, node) in ricochetNodes where !seen.contains(id) {
            node.removeFromParent()
            ricochetNodes[id] = nil
        }
    }

    private func syncParticles(_ model: GameModel) {
        let particles = model.particles
        for (index, sprite) in particleSprites.enumerated() {
            guard index < particles.count else {
                sprite.isHidden = true
                continue
            }
            let particle = particles[index]
            sprite.isHidden = false
            sprite.position = CGPoint(x: particle.x, y: -particle.y)
            sprite.color = UIColor(hex: particle.color)
            switch particle.kind {
            case .smoke:
                sprite.texture = Art.dot
                sprite.size = CGSize(width: particle.size * 2, height: particle.size * 2)
                sprite.alpha = CGFloat(max(0, min(0.35, particle.life * 0.35)))
            case .debris:
                sprite.texture = nil
                sprite.size = CGSize(width: particle.size, height: 2)
                sprite.alpha = CGFloat(max(0, min(1, particle.life * 3)))
            case .spark:
                sprite.texture = nil
                sprite.size = CGSize(width: 3, height: 3)
                sprite.alpha = CGFloat(max(0, min(1, particle.life * 3)))
            }
        }
    }

    private func syncRadar(_ model: GameModel) {
        let scale = GameScene.radarRange / CGFloat(GameModel.gameRadius)
        let urgent = model.breachThreat()
        radarUrgent.isHidden = true

        let drones = model.drones
        for (index, blip) in radarBlips.enumerated() {
            guard index < drones.count else {
                blip.isHidden = true
                continue
            }
            let drone = drones[index]
            blip.isHidden = false
            blip.position = CGPoint(x: CGFloat(drone.x) * scale, y: CGFloat(-drone.y) * scale)
            blip.setScale(drone.kind == .heavy ? 4.0 / 3.0 : 1)
            blip.strokeColor = GameScene.coral
            blip.fillColor = drone.kind == .armored ? .clear : GameScene.coral
            if let urgent = urgent, urgent.drone === drone {
                radarUrgent.isHidden = false
                radarUrgent.position = blip.position
                radarUrgent.setScale(CGFloat(6 + sin(model.waveElapsed * 6)) / 6)
            }
        }

        if drones.count != renderedCount {
            renderedCount = drones.count
            radarCount.text = "\(drones.count) targets"
        }
    }
}
