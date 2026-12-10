# Night Siege 3D

A separate, fixed-position first-person castle defence game. The original 2D game remains at the repository root.

The player stays at `(0, 5.8, 0)` on the turret. Aim rotates yaw and pitch; no input changes position. A searchlight reveals approaching enemies. The gun fires physical, swept-collision bullets, independently of visibility. Decorative ruins and industrial equipment are scenery and do not block bullets. Low storage tanks, pipework and perimeter markers surround the turret; distant process buildings and rectification columns sit beyond the drone spawn area.

## Play

First-time players enter a short, safe playable introduction: sweep right to reveal a stationary practice drone, shoot it, then use the radar to find a second drone outside the beam. Complete training to begin a fresh wave 1; practice rewards and time do not carry over. Completion is remembered locally. Skip directly into combat or replay using Practice controls. Training completion explains waves and between-wave resupply. Full rules remain available in a collapsed opening-screen section.

The committed build is served at `/castle_defence/3d/` on GitHub Pages once merged and deployed. It must be served over HTTP; opening the module bundle through `file://` is unsupported.

- Desktop: drag the mouse or hold arrow keys to aim; click or hold Space to fire. Once equipped, press P or tap the radar's JAM button to activate the jammer.
- Touch: drag the battlefield to aim, swipe the horizontal bottom roller left/right to turn the turret, and double-tap the battlefield for one shot or tap/hold FIRE. The roller, battlefield aiming and firing support simultaneous pointers. Right swipes turn right and left swipes turn left, with proportional movement and no turn on initial contact. Two brief battlefield taps within 320ms and 32 CSS pixels fire once; aiming drags, long presses, cancellation and pauses reset the tap sequence. Vertical swipes do not affect rotation; pause/cancel clears the interaction. Touch drags ease over 25ms and firing applies any pending drag first. Optional gentle assistance nudges toward visible targets within four degrees of the crosshair; it is enabled by default on touch devices.
- Each wave must finish spawning and every target must be shot down or breach before it clears. Start with three castle health and three in-flight bullet slots. Targets are low-flying drones with spinning rotors, gentle altitude changes and engine glow: scouts take one hit, armored drones from wave 3 take two, and six-rotor heavies from wave 5 take three. Flight heights range from about 2.8 to 4 metres, below the turret. Aim at the drone body; hits and impacts follow its actual altitude. Layered propeller buzz and electric motor whine are audible from the arena edge and grow louder as drones approach. The nearest three drones have separate stereo positions relative to your current facing direction; heavy drones sound lower than scouts. Headphones make the direction cues easiest to hear.
- Phone motion (optional): open **Settings → Enable motion aiming** and allow motion access if prompted. Hold the phone upright in front of you, close Settings, then turn your body to rotate the turret and tilt the phone up/down to aim. Portrait and either landscape grip work, including full 360° turns. Tap or hold **FIRE** as usual. **Recenter** keeps your current heading, levels the gun and uses your next phone reading as the new reference. Touch dragging and the roller remain available for adjustments. Motion is one-to-one with light smoothing; touch sensitivity and turret upgrades do not scale it. Existing gun elevation limits still apply.
- Motion access requires HTTPS (or localhost) and a browser/device with orientation sensors. It starts only after an explicit tap each visit; denied, unavailable or missing readings leave touch controls available. Pausing, resupply, switching apps, screen rotation and interrupted readings reset the reference to avoid aim jumps. Recenter whenever drift becomes noticeable; disable motion in Settings to return to touch-only aiming.

- From wave 2, scouts zigzag; armored drones fly steadily and heavies make brief attack runs. All paths keep closing on the castle. Drones have sensor cameras, metallic avionics covers, red/green navigation lights and distinct scout stabilizers or heavy payload pods; high quality adds cooling vents and landing gear. Impacts briefly flash the hull, surviving damaged drones show scorched armor and smoke, and destroyed drones burst into sparks, debris and smoke. Effects are capped at 160 on high quality and 64 on low, with reduced emission on low. Debris tumbles, sparks stretch along their flight, and high-quality explosions briefly illuminate the scene using one shared light. Effects and lighting reset after expiry or restart. Low quality hides optional scenery and drone detail and disables explosion lighting. Render resolution is independent of detail: Low renders at 1× CSS size, Automatic up to 1.5× on touch devices (1.7× desktop), and High up to 2×, capped by device pixel density. Babylon hardware scaling uses the reciprocal of this density to avoid undersampling high-DPI phones. Gunfire combines a sharp filtered-noise muzzle crack, low report and metallic bolt clack for sustained machine-gun fire. The mounted cannon has cooling rings, a shield, recoil and bright elongated tracers; a generated radial texture feathers the searchlight over atmospheric fog.
- Clear a wave to repair one health and open the upgrade shop. Scouts, armored drones and heavies award 10, 20 and 30 points per kill, including splash kills; clearing a wave adds 20 points and a zero-breach wave earns another 50. A mission debrief presents a defence shield/badge, performance cards, a highlighted payout and a radar-style next-mission briefing. Frozen results show kills, direct-hit accuracy, breaches, combat time and points; splash kills do not inflate accuracy. Each shop option shows a segmented battery meter for purchased levels (gold), becoming green at maximum. Labels distinguish base level, upgrade level and equipped status; exact capabilities stay below the meter. These indicators update after purchases. Buy multiple upgrades with your available balance, or save points and continue without a purchase. After four seconds, explicitly start the next wave. A new run resets upgrades. Existing searchlight, turret and ammo upgrades are joined by stronger shots (up to 3 damage), faster rounds (up to 100m/s), explosive shells (1 splash damage within 4m of the hit drone, excluding the direct target), and a radar jammer (slows all incoming drones to 45% speed for 4s, recharges over 18 combat seconds). Shell damage/speed are captured when fired; explosions can hit drones outside the beam. Ability timers pause with combat. All-maxed loadouts can still continue.
- Settings pauses play and contains sound, a test chime, sensitivity, aim assistance and graphics quality. The aim-assistance selection applies to every input device, including mouse and hybrid touch/trackpad devices. Hidden tabs pause simulation. Sound starts after a gesture and attempts the playback audio session on supported iOS versions. Actual iPhone audio output still needs a device test.
- The bottom HUD shows resolved enemies, remaining enemies and elapsed wave time. Best results stay on the opening screen, are tracked separately for each difficulty, and are local to this browser.
- The radar stays north-up with the castle at its centre. The gold sector follows the searchlight heading and width; coral markers show all live targets, including those outside the beam. Markers move inward as targets approach, pulse red nearby, and disappear after a kill or breach. Rings identify armored enemies and diamonds identify heavies.
- Within 24m, a directional badge and radar rim arc warn about the drone with the shortest estimated time to breach, including drones behind the player. The arrow turns relative to your aim; warning sounds pan toward the threat. A cyan radar ring shows an active jammer. Ammo status shows READY, CYCLING or IN FLIGHT.

## Bosses and special waves

The pattern repeats every five waves: standard approach, coordinated swarms (groups of three), a two-front attack from opposite sectors, a blackout wave, and a carrier boss. Resupply previews the next encounter; a combat banner shows the active event. In blackout waves, the searchlight switches off from 8 to 12 combat seconds, while radar, bullets and directional sounds stay available. Pause/settings/hidden tabs freeze the blackout timer, and the light returns afterward.

Every fifth wave replaces the first normal drone with a slower, larger carrier. Wave 5 has 10 HP; each subsequent boss adds two HP. Its glowing front core takes double direct-shot damage, and it can launch one scout at 8 seconds and another at 16 seconds of flight. Deployed scouts are included in wave progress and must be resolved before resupply. Destroying the carrier awards 100 points; each breach still costs one health. Radar marks carriers with a large square, and the combat banner displays carrier HP. Aim assistance targets the core. Splash damage does not receive the weak-point multiplier.

## Support drone roles

Support roles replace specific normal-wave slots, keeping the base wave count unchanged. Each is previewed in the next-mission briefing and announced on arrival. A green repair drone appears from wave 6 (slot 2), a cyan shield emitter from wave 8 (slot 3), and a violet decoy from wave 10 (slot 4). Bosses remain in slot 1.

- **Repair:** 2 HP, 30 points. Every four combat seconds it restores one HP to one damaged ally within 10m, capped at that ally's maximum. Destroy it to stop repairs. Green cross on hull and radar.
- **Shield:** 2 HP, 35 points. Protects allies within 8m by absorbing one point of damage per hit, including splash. Three shared charges refresh every six combat seconds. Shield emitters cannot shield themselves or each other; destroy the emitter or exhaust its charges. Cyan emitter, ally envelopes and hexagonal radar marker.
- **Decoy:** 1 HP, 15 points. Creates two hollow violet radar echoes; these have no hitboxes, rewards, threat alerts or effect on wave counts. Destroy the real violet antenna drone (solid triangle marker) to remove the echoes.

Support abilities pause with combat and stop when their source is gone. Role markers and core silhouettes remain visible in low graphics settings. Prioritize repair and shield drones to break supported formations.

## Difficulty, points and pause

Choose Easy, Normal, Hard or Suicide before starting. The selection is remembered; restarting retains the selected mode and resets points and upgrades. Drones spawn 65m from the castle (previously 46m), breach at 8m, and the radar scales to the larger approach area.

Normal wave size is `min(23, 5 + 2 * (wave - 1))`. Difficulty multiplies that size (rounded), drone speed, and spawn intervals:

| Mode | Enemy count | Speed | Spawn interval |
| --- | --- | --- | --- |
| Easy | 0.8× | 0.75× | 1.2× |
| Normal | 1× | 1× | 1× |
| Hard | 1.2× | 1.25× | 0.85× |
| Suicide | 1.5× | 1.6× | 0.65× |

Normal speed starts at 2.8m/s and increases 0.2m/s per wave before enemy-type modifiers. The first spawn takes 2.5s; subsequent intervals are `max(0.9, 2.8 - 0.12 * (wave - 1))` seconds before difficulty scaling. Health remains three in every mode.

Upgrade prices per purchase: searchlight width 30, searchlight brightness 40, turret 40, ammo slot 50, bullet speed 60, damage 100, jammer 120, explosive shells 150. Brightness adds 50% of the starting light output per purchase, up to three levels (2.5× total), independently of beam width. Existing upgrade caps still apply. Points carry between waves but not between runs; spending never changes the total points earned shown at defeat. Breaches award no kill points.

Use the pause button or Escape to freeze combat or resupply. Resume restores the same state; held inputs are cleared. The shop also has a pause button. Settings and hidden tabs still pause simulation. P continues to activate the jammer.

## Mobile landscape layout

Rotate a touch phone horizontally for a dedicated layout: the roller and FIRE sit at opposite lower corners, compact wave stats and alerts stay on the left, and a smaller radar stays on the right. If equipped, the jammer moves between the thumb controls. The layout keeps the centre clear for aiming and accounts for display safe-area insets. Rotation preserves the current run and heading; portrait controls remain available when rotating back.

The opening screen uses side-by-side branding and setup, training guidance scrolls on short displays, and wider landscape resupply screens place the debrief beside the armory. Settings and results remain scrollable, with the next-wave button outside the scrolling shop area.

## Develop and verify

Requires Node.js 22.18+ (or a newer LTS) and npm.

```sh
cd game3d
npm ci
npm test
npm run dev
npm run build
```

`npm run build` type-checks TypeScript and replaces the adjacent `3d/` deployment directory. Commit both source changes and rebuilt `3d/` files. No CDN or remote assets are needed at runtime. Babylon.js 9.30.0 powers the scene; Vite bundles the app. Meshes, terrain textures and sound are generated locally.

`check.ts` checks swept hits, the stationary player, pitch limits, projectile limits, armor, castle breaches, finite waves, all upgrade choices/caps, firing after resupply, touch smoothing, assistance boundaries, threat selection, flight patterns, splash damage and combat-only jammer timers. These model tests do not establish real GPU performance or audible output. Browser checks should cover portrait/landscape touch layouts, aiming/firing, settings pauses, restart and audio on Safari as well as Chrome.

`src/model.ts` owns combat state, `arena.ts` owns rendering, `audio.ts` owns synthesized sound and `main.ts` wires input and dialogs. The camera has no built-in movement inputs and is reset to the station each frame.

Motion regression tests cover portrait and both landscape directions, elevation, full turns and angle wraparound, smoothing, invalid data, recalibration and permission/listener lifecycle. Physical iPhone Safari and Android Chrome testing is still needed for sensor drift, permission prompts, simultaneous firing and turning, and orientation changes. Desktop simulation cannot establish real sensor quality.
