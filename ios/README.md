# Night Siege (iPhone)

Native iPhone version of the 2D game in this repository (`../index.html`), written in
Swift with SpriteKit for the battlefield and SwiftUI for the interface. No third-party
dependencies, no image or sound files: artwork is drawn in code and sound is
synthesized, as in the browser game.

## Run it

1. Open `NightSiege.xcodeproj` in Xcode 16 or newer.
2. Pick an iPhone simulator in the toolbar and press Run (Cmd+R).
3. To run on a real iPhone: select the NightSiege target, open Signing & Capabilities,
   choose your Team (your Apple ID), connect the phone and press Run.

Requires iOS 17 or later. Portrait only.

## How to play

- Hold **Left** / **Right** to turn the turret and its searchlight.
- Tap **Fire**. You start with three bullets in flight at once.
- The light only reveals drones; bullets hit what you cannot see. Use the radar.
- Each drone that reaches the refinery destroys the nearest of five units. Lose all five and the run ends.
- Clear a wave to open the shop: wider searchlight, faster turret, extra ammunition,
  stronger shots, faster rounds, explosive shells, or repair one unit.

All rules and numbers match the prototype's `index.html` (waves, drone types, speeds,
points, upgrade prices and caps, flawless bonus, breach warning, radar).

## Layout

| Path | What it holds |
| --- | --- |
| `NightSiege/Game/GameModel.swift` | All game rules. Pure Swift, no UI frameworks. |
| `NightSiege/Game/GameController.swift` | Connects model, scene, sound, scores and the SwiftUI interface. |
| `NightSiege/Game/SoundEngine.swift` | Synthesized sound (AVAudioEngine). |
| `NightSiege/Game/ScoreStore.swift` | High scores saved on the device. |
| `NightSiege/Scene/GameScene.swift` | SpriteKit battlefield and radar, redrawn from the model each frame. |
| `NightSiege/Scene/Art.swift` | Code-drawn artwork: terrain, beam, drones, refinery, cannon. |
| `NightSiege/UI/` | SwiftUI status bar, wave panel, controls, start screen, shop, game over, settings. |

Coordinates in the model follow the prototype (refinery at the origin, y grows down,
speeds in pixels per 60 fps frame). The scene flips y when it places nodes.

## Differences from the browser version

- Touch only: no keyboard shortcuts.
- A light haptic tap on each shot and a heavy one on each breach.
- Pauses automatically when the app goes to the background or Settings is open.
- Old "Legacy level" scores are not carried over; scores start fresh on the device.

## Verification

Built with Xcode 27 and play-tested in the iPhone 18 Pro simulator (iOS 27.2): start
screen, firing, rotation, radar, breach warning, shop purchase, next wave, game over,
score saving and settings. There are no automated tests yet. Sound levels, haptics and
two-thumb play need checking on a real iPhone, and waves 3+ (armored and heavy drones)
have not been play-tested.
