import Foundation

// Pure game rules for Night Siege. No UIKit, SpriteKit or SwiftUI in this file,
// so the rules can be unit-tested and reused (for example by a later 3D build).
//
// Coordinates follow the original browser prototype: the refinery is at (0, 0),
// x grows to the right and y grows DOWN the screen. Angles are in radians and a
// growing angle turns clockwise on screen. Speeds keep the prototype's
// "pixels per frame at 60 fps" convention and are multiplied by dt * 60.

enum DroneKind {
    case scout, armored, heavy

    var hitPoints: Int {
        switch self {
        case .scout: return 1
        case .armored: return 2
        case .heavy: return 3
        }
    }

    var radius: Double {
        switch self {
        case .scout: return 13
        case .armored: return 18
        case .heavy: return 22
        }
    }

    var speedFactor: Double {
        switch self {
        case .scout: return 1
        case .armored: return 0.85
        case .heavy: return 0.65
        }
    }

    var reward: Int {
        switch self {
        case .scout: return 10
        case .armored: return 20
        case .heavy: return 30
        }
    }

    var rotorCount: Int {
        return self == .heavy ? 6 : 4
    }
}

enum GamePhase {
    case ready          // start screen
    case combat
    case intermission   // resupply shop between waves
    case defeat         // short freeze after the last unit is lost
    case gameOver
}

enum UpgradeKind: CaseIterable {
    case beam, rotation, ammo, damage, velocity, blast, repair

    var cost: Int {
        switch self {
        case .beam: return 30
        case .rotation: return 40
        case .ammo: return 50
        case .damage: return 100
        case .velocity: return 60
        case .blast: return 150
        case .repair: return 50
        }
    }
}

enum SoundEvent {
    case shot, hit, armor, breach, clear, upgrade
    case warning(pan: Double)
    case drone(pan: Double, strength: Double)
}

enum ParticleKind {
    case spark, debris, smoke
}

struct Particle {
    var x: Double
    var y: Double
    var vx: Double
    var vy: Double
    var life: Double
    var color: UInt32
    var kind: ParticleKind
    var size: Double
}

struct Equipment {
    let name: String
    let x: Double
    let y: Double
    var destroyed = false
}

final class Drone {
    let id: Int
    let kind: DroneKind
    let radius: Double
    let speed: Double
    let maxHp: Int
    var x: Double
    var y: Double
    var hp: Int
    var visible = false
    var reveal = 0.0
    var hitFlash = 0.0      // frame units, decays with dt * 60
    var flightAge = 0.0
    var smokeElapsed = 0.0
    var rotorPhase: Double

    init(id: Int, kind: DroneKind, x: Double, y: Double, speed: Double, rotorPhase: Double) {
        self.id = id
        self.kind = kind
        self.radius = kind.radius
        self.speed = speed
        self.maxHp = kind.hitPoints
        self.hp = kind.hitPoints
        self.x = x
        self.y = y
        self.rotorPhase = rotorPhase
    }
}

struct Bullet {
    let id: Int
    var x: Double
    var y: Double
    let vx: Double
    let vy: Double
    var previousX: Double
    var previousY: Double
    let radius = 4.0
    let damage: Int
    let blast: Double
}

struct Ricochet {
    let id: Int
    var x: Double
    var y: Double
    let vx: Double
    let vy: Double
    var lifetime = 30.0     // frame units
}

struct WaveResults: Equatable {
    var wave = 1
    var kills = 0
    var breaches = 0
    var shots = 0
    var hits = 0
    var combatSeconds = 0.0
    var points = 0
    var flawless = false

    var accuracy: Int {
        return shots > 0 ? Int((Double(hits) / Double(shots) * 100).rounded()) : 0
    }
}

struct BreachThreat {
    let drone: Drone
    let eta: Double
    let bearing: Double     // relative to the gun, -pi...pi, positive = clockwise (right)
}

final class GameModel {
    static let gameRadius = 380.0
    static let castleRadius = 60.0
    static let maxDelta = 0.033
    static let breakDuration = 4.0
    static let firstSpawnDelay = 2.5
    static let particleCap = 160

    // Run state
    private(set) var phase: GamePhase = .ready
    private(set) var level = 1
    private(set) var kills = 0
    private(set) var points = 0
    private(set) var earnedPoints = 0
    private(set) var combatTime = 0.0
    private(set) var survivalTime = 0

    // Wave state
    private(set) var waveSize = 5
    private(set) var waveSpawned = 0
    private(set) var waveElapsed = 0.0
    private(set) var spawnInterval = 2.6
    private(set) var spawnTimer = 0.0
    private(set) var firstSpawn = true
    private(set) var waveKills = 0
    private(set) var waveShots = 0
    private(set) var waveHits = 0
    private(set) var waveBreaches = 0
    private(set) var wavePoints = 0
    private(set) var breakElapsed = 0.0
    private(set) var lastResults: WaveResults?

    // Loadout
    private(set) var beamAngle = -Double.pi / 2
    private(set) var beamWidth = Double.pi / 6
    private(set) var rotationSpeed = 3.0
    private(set) var bulletLimit = 3
    private(set) var shotDamage = 1
    private(set) var projectileSpeed = 8.0
    private(set) var blastRadius = 0.0

    // World
    private(set) var equipment: [Equipment]
    private(set) var drones: [Drone] = []
    private(set) var bullets: [Bullet] = []
    private(set) var ricochets: [Ricochet] = []
    private(set) var particles: [Particle] = []
    private(set) var damageFlash = 0.0
    private(set) var muzzleFlash = 0.0

    // Input
    var rotatingLeft = false
    var rotatingRight = false

    /// Random source in 0..<1. Replace in tests for deterministic runs.
    var random: () -> Double = { Double.random(in: 0..<1) }

    private var droneCount = 0
    private var idCounter = 0
    private var blinkElapsed = 0.0
    private var sinceDroneSound = 10.0
    private var sinceWarning = 10.0
    private var pendingSounds: [SoundEvent] = []

    init() {
        let names = ["Storage tank", "Rectification column", "Heat exchanger", "Pump station", "Cooling tower"]
        var units: [Equipment] = []
        for (index, name) in names.enumerated() {
            let angle = -Double.pi / 2 + Double(index) * Double.pi * 2 / 5
            units.append(Equipment(name: name, x: cos(angle) * 44, y: sin(angle) * 44))
        }
        equipment = units
    }

    // MARK: - Derived values

    var health: Int {
        return equipment.filter { !$0.destroyed }.count
    }

    var ammoAvailable: Int {
        return max(0, bulletLimit - bullets.count)
    }

    var enemiesRemaining: Int {
        return waveSize - waveSpawned + drones.count
    }

    var enemiesResolved: Int {
        return waveSpawned - drones.count
    }

    var pendingSpawns: Int {
        return waveSize - waveSpawned
    }

    var nextArrivalSeconds: Int {
        let delay = firstSpawn ? GameModel.firstSpawnDelay : spawnInterval
        return max(0, Int((delay - spawnTimer).rounded(.up)))
    }

    var breakRemaining: Int {
        return max(0, Int((GameModel.breakDuration - breakElapsed).rounded(.up)))
    }

    static func waveSize(for level: Int) -> Int {
        return min(25, 5 + (level - 1) * 2)
    }

    static func spawnInterval(for level: Int) -> Double {
        return max(0.8, 2.6 - Double(level - 1) * 0.15)
    }

    static func motion(kind: DroneKind, age: Double, wave: Int) -> (drift: Double, pace: Double) {
        let drift = (kind == .scout && wave >= 2) ? sin(age * 2.5) * 0.65 : 0
        let pace = (kind == .heavy && age.truncatingRemainder(dividingBy: 6) >= 4) ? 1.6 : 1.0
        return (drift, pace)
    }

    /// Earliest point (0...1) along segment A→B that touches a circle, or nil.
    static func sweptHit(ax: Double, ay: Double, bx: Double, by: Double,
                         x: Double, y: Double, radius: Double) -> Double? {
        let dx = bx - ax, dy = by - ay, ox = ax - x, oy = ay - y
        let a = dx * dx + dy * dy
        let c = ox * ox + oy * oy - radius * radius
        if c <= 0 { return 0 }
        if a < 1e-9 { return nil }
        let b = 2 * (ox * dx + oy * dy)
        let discriminant = b * b - 4 * a * c
        if discriminant < 0 { return nil }
        let t = (-b - discriminant.squareRoot()) / (2 * a)
        return (t >= 0 && t <= 1) ? t : nil
    }

    // MARK: - Commands

    func start() {
        guard phase == .ready else { return }
        phase = .combat
        spawnTimer = 0
        waveElapsed = 0
        combatTime = 0
    }

    @discardableResult
    func fire() -> Bool {
        guard phase == .combat, bullets.count < bulletLimit else { return false }
        let muzzle = GameModel.castleRadius + 20
        let x = cos(beamAngle) * muzzle
        let y = sin(beamAngle) * muzzle
        bullets.append(Bullet(id: nextID(), x: x, y: y,
                              vx: cos(beamAngle) * projectileSpeed,
                              vy: sin(beamAngle) * projectileSpeed,
                              previousX: x, previousY: y,
                              damage: shotDamage, blast: blastRadius))
        waveShots += 1
        muzzleFlash = 0.09
        pendingSounds.append(.shot)
        return true
    }

    func clearInput() {
        rotatingLeft = false
        rotatingRight = false
    }

    func canUpgrade(_ kind: UpgradeKind) -> Bool {
        switch kind {
        case .beam: return beamWidth < Double.pi / 2 - 0.001
        case .rotation: return rotationSpeed < 5.4 - 0.001
        case .ammo: return bulletLimit < 6
        case .damage: return shotDamage < 3
        case .velocity: return projectileSpeed < 14
        case .blast: return blastRadius == 0
        case .repair: return health > 0 && health < equipment.count
        }
    }

    @discardableResult
    func buy(_ kind: UpgradeKind) -> Bool {
        guard phase == .intermission, canUpgrade(kind), points >= kind.cost else { return false }
        switch kind {
        case .beam: beamWidth = min(Double.pi / 2, beamWidth + Double.pi / 36)
        case .rotation: rotationSpeed = min(5.4, rotationSpeed + 0.4)
        case .ammo: bulletLimit += 1
        case .damage: shotDamage += 1
        case .velocity: projectileSpeed = min(14, projectileSpeed + 3)
        case .blast: blastRadius = 55
        case .repair:
            if let index = equipment.firstIndex(where: { $0.destroyed }) {
                equipment[index].destroyed = false
            }
        }
        points -= kind.cost
        pendingSounds.append(.upgrade)
        return true
    }

    @discardableResult
    func nextWave() -> Bool {
        guard phase == .intermission, breakElapsed >= GameModel.breakDuration else { return false }
        waveKills = 0
        waveShots = 0
        waveHits = 0
        waveBreaches = 0
        wavePoints = 0
        level += 1
        waveElapsed = 0
        waveSize = GameModel.waveSize(for: level)
        waveSpawned = 0
        spawnInterval = GameModel.spawnInterval(for: level)
        spawnTimer = 0
        firstSpawn = true
        clearInput()
        phase = .combat
        return true
    }

    func drainSounds() -> [SoundEvent] {
        let events = pendingSounds
        pendingSounds.removeAll()
        return events
    }

    // MARK: - Simulation

    func update(_ elapsed: Double) {
        guard phase == .combat || phase == .intermission || phase == .defeat else { return }
        let dt = min(GameModel.maxDelta, max(0, elapsed))
        updateEffects(dt)

        if phase == .defeat {
            blinkElapsed += dt
            if blinkElapsed >= 1.2 { phase = .gameOver }
            return
        }
        if phase == .intermission {
            breakElapsed += dt
            return
        }

        combatTime += dt
        waveElapsed += dt
        spawnTimer += dt
        sinceDroneSound += dt
        sinceWarning += dt

        // Finite waves: spawn until the planned size is reached.
        let delay = firstSpawn ? GameModel.firstSpawnDelay : spawnInterval
        if waveSpawned < waveSize && spawnTimer > delay {
            spawnDrone()
            waveSpawned += 1
            firstSpawn = false
            spawnTimer = 0
        }

        if rotatingLeft { beamAngle -= rotationSpeed * dt }
        if rotatingRight { beamAngle += rotationSpeed * dt }

        var survivors: [Drone] = []
        for drone in drones where advance(drone, dt) {
            survivors.append(drone)
        }
        drones = survivors
        if phase == .defeat { return }

        var flying: [Bullet] = []
        for var bullet in bullets {
            bullet.previousX = bullet.x
            bullet.previousY = bullet.y
            bullet.x += bullet.vx * dt * 60
            bullet.y += bullet.vy * dt * 60
            if (bullet.x * bullet.x + bullet.y * bullet.y).squareRoot() < GameModel.gameRadius + 50 {
                flying.append(bullet)
            }
        }
        bullets = flying

        resolveHits()

        var bouncing: [Ricochet] = []
        for var ricochet in ricochets {
            ricochet.x += ricochet.vx * dt * 60
            ricochet.y += ricochet.vy * dt * 60
            ricochet.lifetime -= dt * 60
            if ricochet.lifetime > 0 { bouncing.append(ricochet) }
        }
        ricochets = bouncing

        // Rotor buzz follows the nearest drone.
        var nearest: Drone?
        var nearestDistance = Double.infinity
        for drone in drones {
            let distance = (drone.x * drone.x + drone.y * drone.y).squareRoot()
            if distance < nearestDistance {
                nearest = drone
                nearestDistance = distance
            }
        }
        if let nearest = nearest, nearestDistance < GameModel.gameRadius, sinceDroneSound > 0.24 {
            let pan = max(-1, min(1, nearest.x / GameModel.gameRadius))
            let strength = 0.35 + 0.65 * (1 - nearestDistance / GameModel.gameRadius)
            pendingSounds.append(.drone(pan: pan, strength: strength))
            sinceDroneSound = 0
        }

        if let threat = breachThreat(), sinceWarning > 1.5 {
            pendingSounds.append(.warning(pan: sin(threat.bearing)))
            sinceWarning = 0
        }

        if waveSpawned == waveSize && drones.isEmpty {
            finishWave()
        }
    }

    /// The drone that will breach soonest among those within 180 px of the refinery.
    func breachThreat() -> BreachThreat? {
        guard phase == .combat else { return nil }
        var best: BreachThreat?
        for drone in drones {
            let distance = (drone.x * drone.x + drone.y * drone.y).squareRoot()
            if distance > 180 { continue }
            let pace = GameModel.motion(kind: drone.kind, age: drone.flightAge, wave: level).pace
            let eta = max(0, distance - GameModel.castleRadius - drone.radius) / max(0.01, drone.speed * 60 * pace)
            if best == nil || eta < best!.eta {
                let raw = atan2(drone.y, drone.x) - beamAngle
                let bearing = atan2(sin(raw), cos(raw))
                best = BreachThreat(drone: drone, eta: eta, bearing: bearing)
            }
        }
        return best
    }

    // MARK: - Internals

    private func nextID() -> Int {
        idCounter += 1
        return idCounter
    }

    private func awardPoints(_ amount: Int) {
        points += amount
        earnedPoints += amount
        wavePoints += amount
    }

    private func spawnDrone() {
        // Only the very first drone of a run is placed inside the beam.
        let angle = droneCount == 0 ? beamAngle : random() * 2 * Double.pi
        droneCount += 1
        let kind: DroneKind
        if level >= 5 && droneCount % 3 == 0 {
            kind = .heavy
        } else if level >= 3 && droneCount % 2 == 0 {
            kind = .armored
        } else {
            kind = .scout
        }
        let speed = (0.65 + Double(level - 1) * 0.1) * kind.speedFactor
        drones.append(Drone(id: nextID(), kind: kind,
                            x: cos(angle) * GameModel.gameRadius,
                            y: sin(angle) * GameModel.gameRadius,
                            speed: speed, rotorPhase: random() * Double.pi))
    }

    /// Moves one drone. Returns false when it breached and must be removed.
    private func advance(_ drone: Drone, _ dt: Double) -> Bool {
        drone.flightAge += dt
        drone.rotorPhase = (drone.rotorPhase + dt * 35).truncatingRemainder(dividingBy: Double.pi * 2)
        if drone.hitFlash > 0 { drone.hitFlash -= dt * 60 }

        drone.smokeElapsed += dt
        if drone.hp < drone.maxHp && drone.reveal > 0.3 && drone.smokeElapsed >= 0.18 {
            particles.append(Particle(x: drone.x, y: drone.y, vx: -8, vy: -12, life: 0.7,
                                      color: 0x66747d, kind: .smoke, size: 3))
            trimParticles()
            drone.smokeElapsed = 0
        }

        let dx = -drone.x, dy = -drone.y
        let distance = (dx * dx + dy * dy).squareRoot()

        if distance < GameModel.castleRadius + drone.radius {
            breach(by: drone)
            return false
        }

        let motion = GameModel.motion(kind: drone.kind, age: drone.flightAge, wave: level)
        let speedPerSecond = drone.speed * 60 * motion.pace
        var moveX = dx / distance * speedPerSecond * dt
        var moveY = dy / distance * speedPerSecond * dt
        moveX += -dy / distance * motion.drift * speedPerSecond * dt
        moveY += dx / distance * motion.drift * speedPerSecond * dt
        drone.x += moveX
        drone.y += moveY

        // The beam only reveals; it never damages.
        let raw = atan2(drone.y, drone.x) - beamAngle
        let difference = atan2(sin(raw), cos(raw))
        drone.visible = abs(difference) < beamWidth / 2
        drone.reveal = drone.visible ? 1 : max(0, drone.reveal - dt / 0.35)
        return true
    }

    private func breach(by drone: Drone) {
        waveBreaches += 1
        var target: Int?
        var targetDistance = Double.infinity
        for (index, unit) in equipment.enumerated() where !unit.destroyed {
            let distance = hypot(unit.x - drone.x, unit.y - drone.y)
            if distance < targetDistance {
                target = index
                targetDistance = distance
            }
        }
        if let index = target {
            equipment[index].destroyed = true
            spawnParticles(x: equipment[index].x, y: equipment[index].y, color: 0xffb36b, count: 28)
        }
        damageFlash = 0.6
        spawnParticles(x: drone.x, y: drone.y, color: 0xed957c, count: 22)
        pendingSounds.append(.breach)
        if health == 0 {
            phase = .defeat
            blinkElapsed = 0
            survivalTime = Int(combatTime)
            clearInput()
        }
    }

    /// Sweeps each bullet's travelled segment and resolves the closest direct target.
    private func resolveHits() {
        var index = bullets.count - 1
        while index >= 0 {
            let bullet = bullets[index]
            var closest: Drone?
            var closestT = Double.infinity
            for drone in drones {
                if let t = GameModel.sweptHit(ax: bullet.previousX, ay: bullet.previousY,
                                              bx: bullet.x, by: bullet.y,
                                              x: drone.x, y: drone.y,
                                              radius: drone.radius + bullet.radius), t < closestT {
                    closest = drone
                    closestT = t
                }
            }
            if let target = closest {
                bullets.remove(at: index)
                waveHits += 1
                let impactX = target.x, impactY = target.y
                damage(target, by: bullet.damage)
                if bullet.blast > 0 {
                    spawnParticles(x: impactX, y: impactY, color: 0xffc66c, count: 20)
                    let nearby = drones
                    for drone in nearby where drone !== target
                        && hypot(drone.x - impactX, drone.y - impactY) <= bullet.blast {
                        damage(drone, by: 1)
                    }
                }
                if target.hp > 0 {
                    let angle = atan2(bullet.y - target.y, bullet.x - target.x)
                    ricochets.append(Ricochet(id: nextID(), x: target.x, y: target.y,
                                              vx: cos(angle + Double.pi) * 5,
                                              vy: sin(angle + Double.pi) * 5))
                }
            }
            index -= 1
        }
    }

    private func damage(_ drone: Drone, by amount: Int) {
        drone.hp = max(0, drone.hp - amount)
        drone.hitFlash = 5
        if drone.hp > 0 {
            pendingSounds.append(.armor)
            spawnParticles(x: drone.x, y: drone.y, color: 0xeed6a5, count: 7)
        } else {
            pendingSounds.append(.hit)
            explode(drone)
            drones.removeAll { $0 === drone }
            kills += 1
            waveKills += 1
            awardPoints(drone.kind.reward)
        }
    }

    private func explode(_ drone: Drone) {
        spawnParticles(x: drone.x, y: drone.y, color: 0xffc572, count: 18)
        for index in 0..<12 {
            let angle = random() * Double.pi * 2
            let speed = 20 + random() * 65
            let debris = index < 8
            particles.append(Particle(x: drone.x, y: drone.y,
                                      vx: cos(angle) * speed, vy: sin(angle) * speed,
                                      life: debris ? 0.8 : 1.1,
                                      color: debris ? 0xa3b6c0 : 0x56636c,
                                      kind: debris ? .debris : .smoke,
                                      size: debris ? 4 : 6))
        }
        trimParticles()
    }

    private func spawnParticles(x: Double, y: Double, color: UInt32, count: Int) {
        for _ in 0..<count {
            let angle = random() * Double.pi * 2
            let speed = 30 + random() * 100
            particles.append(Particle(x: x, y: y, vx: cos(angle) * speed, vy: sin(angle) * speed,
                                      life: 0.25 + random() * 0.4, color: color, kind: .spark, size: 3))
        }
        trimParticles()
    }

    private func trimParticles() {
        if particles.count > GameModel.particleCap {
            particles.removeFirst(particles.count - GameModel.particleCap)
        }
    }

    private func updateEffects(_ dt: Double) {
        muzzleFlash = max(0, muzzleFlash - dt)
        damageFlash = max(0, damageFlash - dt)
        var alive: [Particle] = []
        alive.reserveCapacity(particles.count)
        for var particle in particles {
            particle.life -= dt
            particle.x += particle.vx * dt
            particle.y += particle.vy * dt
            if particle.kind == .smoke { particle.size += dt * 8 }
            if particle.life > 0 { alive.append(particle) }
        }
        particles = alive
    }

    private func finishWave() {
        guard phase == .combat else { return }
        phase = .intermission
        breakElapsed = 0
        let flawless = waveBreaches == 0 && waveSpawned == waveSize
        awardPoints(20 + (flawless ? 50 : 0))
        lastResults = WaveResults(wave: level, kills: waveKills, breaches: waveBreaches,
                                  shots: waveShots, hits: waveHits,
                                  combatSeconds: waveElapsed, points: wavePoints, flawless: flawless)
        bullets.removeAll()
        ricochets.removeAll()
        clearInput()
        pendingSounds.append(.clear)
    }
}
