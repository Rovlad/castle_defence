import SwiftUI
import SpriteKit

struct ContentView: View {
    @ObservedObject var game: GameController

    var body: some View {
        ZStack {
            RadialGradient(colors: [Theme.backgroundTop, Theme.backgroundBottom],
                           center: .top, startRadius: 0, endRadius: 720)
                .ignoresSafeArea()

            VStack(spacing: 10) {
                StatusBar(hud: game.hud) {
                    game.showSettings = true
                }
                BattlefieldView(scene: game.scene, warning: game.hud.warning)
                WavePanel(hud: game.hud)
                Spacer(minLength: 0)
                ControlBar(game: game)
            }
            .padding(.horizontal, 10)
            .padding(.top, 6)
            .padding(.bottom, 8)
            .frame(maxWidth: 560)
            // The keyboard (score name entry) must not push the game layout up.
            .ignoresSafeArea(.keyboard)
            // Screens shown on top (start, shop, game over) hide the game controls from VoiceOver.
            .accessibilityHidden(game.hud.phase == .ready || game.hud.phase == .intermission
                                 || game.hud.phase == .gameOver)

            switch game.hud.phase {
            case .ready:
                StartScreen(game: game)
            case .intermission:
                ShopView(game: game)
            case .gameOver:
                GameOverView(game: game)
            case .combat, .defeat:
                EmptyView()
            }
        }
        .sheet(isPresented: $game.showSettings) {
            SettingsView(game: game)
                .presentationDetents([.medium])
        }
    }
}

// MARK: - Status bar

struct StatusBar: View {
    let hud: HUD
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 14) {
                    stat("Wave", "\(hud.wave)")
                    stat("Equipment", "\(hud.health) / 5")
                    stat("Ammo", "\(hud.ammo) / \(hud.ammoMax)")
                }
                .font(.system(size: 14))
                HStack(spacing: 14) {
                    stat("Threats", "\(hud.threats)")
                    stat("Kills", "\(hud.kills)")
                    stat("Points", "\(hud.points)")
                }
                .font(.system(size: 12))
            }
            Spacer(minLength: 0)
            Button(action: onSettings) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.dim)
                    .frame(width: 44, height: 44)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0x3a5367), lineWidth: 1))
            }
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .panel()
    }

    private func stat(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label).foregroundStyle(Theme.dim)
            Text(value).fontWeight(.bold).foregroundStyle(Theme.value).monospacedDigit()
        }
    }
}

// MARK: - Battlefield

struct BattlefieldView: View {
    let scene: GameScene
    let warning: String?

    var body: some View {
        SpriteView(scene: scene, options: [.allowsTransparency])
            .aspectRatio(1, contentMode: .fit)
            .overlay(alignment: .bottom) {
                if let warning = warning {
                    Text(warning)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(hex: 0xffe0b8))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0x371b1d, opacity: 0.91)))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0xc87b66), lineWidth: 1))
                        .padding(.bottom, 10)
                        .allowsHitTesting(false)
                }
            }
    }
}

// MARK: - Wave panel

struct WavePanel: View {
    let hud: HUD

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                label("Wave progress")
                number("\(hud.cleared) / \(hud.waveSize)")
                ProgressView(value: Double(min(hud.cleared, hud.waveSize)), total: Double(max(1, hud.waveSize)))
                    .tint(Theme.gold)
                note("\(hud.remaining) enemies remaining")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                label("Wave time")
                number(hud.waveTime)
                note(hud.waveStatus)
            }
            .frame(width: 96, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                label("Next arrival")
                number(hud.nextArrival)
                note(hud.arrivalStatus)
            }
            .frame(width: 96, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .panel()
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).foregroundStyle(Theme.dim)
    }

    private func number(_ text: String) -> some View {
        Text(text).font(.system(size: 19, weight: .bold)).foregroundStyle(Theme.value).monospacedDigit()
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Controls

struct ControlBar: View {
    @ObservedObject var game: GameController

    var body: some View {
        HStack(spacing: 10) {
            ControlButton(title: "◀ Left") { down in
                game.rotateLeft(down)
            }
            ControlButton(title: "Fire", gold: true) { down in
                if down { game.fire() }
            }
            ControlButton(title: "Right ▶") { down in
                game.rotateRight(down)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0x091522, opacity: 0.93)))
    }
}
