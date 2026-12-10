import SwiftUI

// MARK: - Start screen

struct StartScreen: View {
    @ObservedObject var game: GameController

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(hex: 0x142638, opacity: 0.97), Color(hex: 0x040b14, opacity: 0.99)],
                           center: .center, startRadius: 0, endRadius: 600)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    Text("Castle Defense:\nNight Siege")
                        .font(.system(size: 34, weight: .bold, design: .serif))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.title)
                        .padding(.top, 36)

                    Text("Keep the light moving. Find what lurks in the dark. Protect the refinery through the night.")
                        .font(.system(size: 17))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color(hex: 0xb1c7d8))

                    Button("Start game") {
                        game.startGame()
                    }
                    .buttonStyle(GameButtonStyle(gold: true))

                    Button("Settings") {
                        game.showSettings = true
                    }
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.dim)
                    .frame(minHeight: 44)

                    VStack(alignment: .leading, spacing: 8) {
                        rule("Hold Left or Right to turn the turret and its searchlight.")
                        rule("Tap Fire to shoot. You start with 3 bullets in flight at once.")
                        rule("The light only reveals drones. Bullets hit what you cannot see.")
                        rule("Each drone that gets through destroys one of five refinery units. Lose all five and the run ends.")
                        rule("Clear a wave to buy upgrades, or repair one unit for 50 points.")
                    }
                    .padding(14)
                    .panel()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("TOP 3 SCORES")
                            .font(.system(size: 14, weight: .bold))
                            .tracking(2)
                            .foregroundStyle(Color(hex: 0xe8c887))
                            .frame(maxWidth: .infinity)
                        if game.topScores.isEmpty {
                            Text("No scores yet")
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.dim)
                        } else {
                            ForEach(Array(game.topScores.enumerated()), id: \.element.id) { index, score in
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text("#\(index + 1)").fontWeight(.bold).foregroundStyle(Color(hex: 0xffaa00))
                                        Text(score.name).foregroundStyle(Color.white)
                                    }
                                    .font(.system(size: 15))
                                    Text("Wave \(score.level) • \(score.kills) kills • \(score.time)s")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color(hex: 0xcccccc))
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .panel()
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 30)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func rule(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•").foregroundStyle(Theme.gold)
            Text(text).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 14))
    }
}

// MARK: - Resupply shop

struct ShopView: View {
    @ObservedObject var game: GameController

    private static func summary(of results: WaveResults) -> String {
        let combat = GameController.formatTime(results.combatSeconds)
        var parts: [String] = []
        parts.append("\(results.kills) kills")
        parts.append("\(results.breaches) breaches")
        parts.append("\(results.accuracy)% accuracy (\(results.hits)/\(results.shots) shots)")
        parts.append("\(combat) combat")
        parts.append("\(results.points) points earned")
        return parts.joined(separator: " · ")
    }

    var body: some View {
        let hud = game.hud
        ZStack {
            Color(hex: 0x040b14, opacity: 0.91).ignoresSafeArea()

            VStack(spacing: 8) {
                Text("Wave \(hud.wave) cleared")
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.title)

                Text("\(hud.health) / 5 equipment operational. +20 points for clearing the wave.")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: 0xb1c7d8))
                    .multilineTextAlignment(.center)

                if let results = hud.results {
                    Text(ShopView.summary(of: results))
                        .font(.system(size: 12))
                        .foregroundStyle(Color(hex: 0xb1c7d8))
                        .multilineTextAlignment(.center)
                    Text(results.flawless ? "FLAWLESS DEFENCE · +50 bonus points"
                                          : "No flawless bonus this wave. Keep every drone out to earn +50.")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color(hex: 0xeed397))
                        .multilineTextAlignment(.center)
                }

                Text("Available: \(hud.points) points")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color(hex: 0xf0d497))
                    .monospacedDigit()

                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(hud.shop) { item in
                            Button {
                                game.buy(item.kind)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(Color.white)
                                    Text(item.detail)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color(hex: 0xb1c7d8))
                                        .multilineTextAlignment(.leading)
                                    Text(item.price)
                                        .font(.system(size: 13))
                                        .foregroundStyle(Color(hex: 0xefd397))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 9)
                                .padding(.horizontal, 12)
                                .background(GameButtonFace(gold: false, pressed: false))
                            }
                            .buttonStyle(.plain)
                            .disabled(!item.enabled)
                        }
                    }
                    .padding(.vertical, 2)
                }

                Text(hud.breakRemaining > 0
                     ? "Resupply: \(hud.breakRemaining)s · Purchases are optional"
                     : "Ready when you are. Buy upgrades or save points.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.dim)

                Button("Start next wave") {
                    game.nextWave()
                }
                .buttonStyle(GameButtonStyle(gold: true))
                .disabled(hud.breakRemaining > 0)
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.cardBorder, lineWidth: 1))
            .padding(14)
            .frame(maxWidth: 620)
        }
    }
}

// MARK: - Game over

struct GameOverView: View {
    @ObservedObject var game: GameController
    @State private var recording = false
    @State private var name = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        ZStack {
            Color(hex: 0x040b14, opacity: 0.8).ignoresSafeArea()

            VStack(spacing: 16) {
                Text(recording ? "Record your result" : "GAME OVER")
                    .font(.system(size: recording ? 24 : 34, weight: .bold))
                    .foregroundStyle(Color(hex: 0xefb1a2))

                Text(game.hud.runSummary)
                    .font(.system(size: 15))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)

                if recording {
                    TextField("Enter your name", text: $name)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                        .onChange(of: name) { _, value in
                            if value.count > 20 { name = String(value.prefix(20)) }
                        }
                        .frame(maxWidth: 260)

                    HStack(spacing: 12) {
                        Button("Save score", action: save)
                            .buttonStyle(GameButtonStyle(gold: true))
                            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                        Button("Skip") {
                            game.returnToStart()
                        }
                        .buttonStyle(GameButtonStyle())
                    }
                } else {
                    HStack(spacing: 12) {
                        Button("Record score") {
                            recording = true
                            nameFocused = true
                        }
                        .buttonStyle(GameButtonStyle())
                        Button("Play again") {
                            game.playAgain()
                        }
                        .buttonStyle(GameButtonStyle(gold: true))
                    }
                }
            }
            .padding(22)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x0c1b2b, opacity: 0.95)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: 0xaa6859), lineWidth: 1))
            .padding(20)
            .frame(maxWidth: 460)
        }
    }

    private func save() {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        game.saveScore(name: name)
    }
}

// MARK: - Settings

struct SettingsView: View {
    @ObservedObject var game: GameController

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Settings")
                .font(.system(size: 24, weight: .bold, design: .serif))
                .foregroundStyle(Theme.title)

            Text("The game pauses while you adjust settings.")
                .font(.system(size: 14))
                .foregroundStyle(Color(hex: 0xa9bdcf))

            HStack {
                Text("Game sound")
                    .foregroundStyle(Theme.text)
                Spacer()
                Button(game.muted ? "Sound off" : "Sound on") {
                    game.toggleSound()
                }
                .buttonStyle(GameButtonStyle())
            }

            Button("Test sound") {
                game.testSound()
            }
            .buttonStyle(GameButtonStyle())

            Text(game.soundStatus)
                .font(.system(size: 14))
                .foregroundStyle(Color(hex: 0xa9bdcf))

            Spacer(minLength: 0)

            Button {
                game.showSettings = false
            } label: {
                Text("Done").frame(maxWidth: .infinity)
            }
            .buttonStyle(GameButtonStyle(gold: true))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(hex: 0x112436).ignoresSafeArea())
    }
}
