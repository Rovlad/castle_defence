import SwiftUI
import SpriteKit
import UIKit

struct ShopItem: Equatable, Identifiable {
    let kind: UpgradeKind
    let title: String
    let detail: String
    let price: String
    let enabled: Bool

    var id: UpgradeKind { kind }
}

/// Everything the SwiftUI interface shows. It is rebuilt every frame and only
/// published when a value actually changed, so the interface redraws rarely.
struct HUD: Equatable {
    var phase: GamePhase = .ready
    var wave = 1
    var health = 5
    var ammo = 3
    var ammoMax = 3
    var threats = 0
    var kills = 0
    var points = 0
    var cleared = 0
    var waveSize = 5
    var remaining = 5
    var waveTime = "0:00"
    var waveStatus = "Ready"
    var nextArrival = "—"
    var arrivalStatus = "On start"
    var warning: String?
    var breakRemaining = 0
    var results: WaveResults?
    var shop: [ShopItem] = []
    var runSummary = ""
}

/// Owns the game model, the SpriteKit scene, sound and scores, and connects them
/// to the SwiftUI interface.
@MainActor
final class GameController: ObservableObject {
    @Published private(set) var hud = HUD()
    @Published private(set) var topScores: [ScoreEntry] = []
    @Published private(set) var muted = false
    @Published private(set) var soundStatus = ""
    @Published var showSettings = false {
        didSet { model.clearInput() }
    }

    private(set) var model = GameModel()
    private let sound = SoundEngine()
    private let scores = ScoreStore()
    private let lightTap: UIImpactFeedbackGenerator
    private let heavyTap: UIImpactFeedbackGenerator
    private var active = true

    lazy var scene: GameScene = {
        let scene = GameScene(size: CGSize(width: 800, height: 800))
        scene.scaleMode = .aspectFit
        scene.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        scene.backgroundColor = .clear
        scene.controller = self
        return scene
    }()

    init() {
        lightTap = UIImpactFeedbackGenerator(style: .light)
        heavyTap = UIImpactFeedbackGenerator(style: .heavy)
        muted = sound.muted
        topScores = scores.top(3)
        refreshSoundStatus()
        refreshHUD()
    }

    // MARK: - Frame loop (called by the scene)

    func tick(_ dt: TimeInterval) {
        if active && !showSettings {
            model.update(dt)
        }
        for event in model.drainSounds() {
            sound.play(event)
            if case .breach = event { heavyTap.impactOccurred() }
        }
        refreshHUD()
    }

    // MARK: - Player commands

    func startGame() {
        sound.prepare()
        model.start()
        refreshHUD()
    }

    func fire() {
        guard active, !showSettings else { return }
        sound.prepare()
        if model.fire() {
            lightTap.impactOccurred()
        }
    }

    func rotateLeft(_ pressed: Bool) {
        model.rotatingLeft = pressed && model.phase == .combat
    }

    func rotateRight(_ pressed: Bool) {
        model.rotatingRight = pressed && model.phase == .combat
    }

    func buy(_ kind: UpgradeKind) {
        model.buy(kind)
        refreshHUD()
    }

    func nextWave() {
        sound.prepare()
        model.nextWave()
        refreshHUD()
    }

    func returnToStart() {
        model = GameModel()
        refreshHUD()
    }

    func playAgain() {
        model = GameModel()
        startGame()
    }

    func saveScore(name: String) {
        scores.add(name: name, level: model.level, kills: model.kills, time: model.survivalTime)
        topScores = scores.top(3)
        returnToStart()
    }

    // MARK: - Sound settings

    func toggleSound() {
        sound.setMuted(!sound.muted)
        muted = sound.muted
        refreshSoundStatus()
    }

    func testSound() {
        sound.setMuted(false)
        muted = false
        soundStatus = "Starting sound…"
        sound.prepare { [weak self] in
            guard let self = self else { return }
            self.sound.play(.clear)
            self.soundStatus = self.sound.isReady
                ? "Test chime played. If silent, check the volume or connected headphones."
                : "Audio is unavailable right now."
        }
    }

    private func refreshSoundStatus() {
        soundStatus = muted ? "Sound is muted." : "Sound is on."
    }

    // MARK: - App lifecycle

    func setActive(_ isActive: Bool) {
        guard isActive != active else { return }
        active = isActive
        model.clearInput()
        if isActive {
            sound.resume()
        } else {
            sound.suspend()
        }
    }

    // MARK: - HUD

    static func formatTime(_ seconds: Double) -> String {
        let whole = max(0, Int(seconds))
        return "\(whole / 60):" + String(format: "%02d", whole % 60)
    }

    private func refreshHUD() {
        let model = self.model
        var next = HUD()
        next.phase = model.phase
        next.wave = model.level
        next.health = model.health
        next.ammo = model.ammoAvailable
        next.ammoMax = model.bulletLimit
        next.threats = model.drones.count
        next.kills = model.kills
        next.points = model.points
        next.cleared = model.enemiesResolved
        next.waveSize = model.waveSize
        next.remaining = model.enemiesRemaining
        next.waveTime = GameController.formatTime(model.waveElapsed)

        let pending = model.pendingSpawns
        if model.health == 0 {
            next.waveStatus = "Refinery lost"
        } else if model.phase == .intermission {
            next.waveStatus = "Wave cleared"
        } else if model.phase == .ready {
            next.waveStatus = "Ready"
        } else if pending == 0 {
            next.waveStatus = "Finish the last enemies"
        } else {
            next.waveStatus = "Hold the line"
        }

        next.nextArrival = (model.phase == .combat && pending > 0)
            ? GameController.formatTime(Double(model.nextArrivalSeconds)) : "—"
        if model.phase == .intermission {
            next.arrivalStatus = "Resupply"
        } else if model.phase == .ready {
            next.arrivalStatus = "On start"
        } else if model.health == 0 {
            next.arrivalStatus = "Run ended"
        } else if pending == 0 {
            next.arrivalStatus = "All enemies spawned"
        } else {
            next.arrivalStatus = "Incoming"
        }

        if let threat = model.breachThreat() {
            let side: String
            if abs(threat.bearing) > Double.pi * 0.65 {
                side = "behind"
            } else if threat.bearing < -0.3 {
                side = "left"
            } else if threat.bearing > 0.3 {
                side = "right"
            } else {
                side = "ahead"
            }
            next.warning = "BREACH WARNING · Drone \(side)"
        }

        if model.phase == .intermission {
            next.breakRemaining = model.breakRemaining
            next.results = model.lastResults
            next.shop = UpgradeKind.allCases.map { shopItem($0, model: model) }
        }
        if model.phase == .gameOver {
            next.runSummary = "Wave \(model.level) • \(model.kills) kills • "
                + "\(model.earnedPoints) points earned • \(model.survivalTime)s survived"
        }

        if next != hud {
            hud = next
        }
    }

    private func shopItem(_ kind: UpgradeKind, model: GameModel) -> ShopItem {
        let title: String
        let detail: String
        switch kind {
        case .beam:
            title = "Wider searchlight"
            detail = "+5° visibility · maximum 90°"
        case .rotation:
            title = "Faster turret"
            detail = "Turn faster to track approaching enemies · up to 6 upgrades"
        case .ammo:
            title = "Extra ammunition"
            detail = "+1 bullet slot · maximum 6"
        case .damage:
            title = "Stronger shots"
            detail = "+1 direct damage · maximum 3"
        case .velocity:
            title = "Faster rounds"
            detail = "Faster travel · two upgrades"
        case .blast:
            title = "Explosive shells"
            detail = "Nearby drones take 1 splash damage"
        case .repair:
            title = "Repair equipment"
            detail = "Restore one destroyed unit"
        }
        let available = model.canUpgrade(kind)
        let affordable = model.points >= kind.cost
        let price: String
        if !available {
            price = kind == .repair ? "All equipment operational" : "MAXED"
        } else {
            price = "\(kind.cost) points" + (affordable ? "" : " · Not enough points")
        }
        return ShopItem(kind: kind, title: title, detail: detail, price: price,
                        enabled: available && affordable)
    }
}
