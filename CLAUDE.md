# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

"Castle Defense: Night Siege" — a browser canvas game contained entirely in `index.html`. HTML, CSS, and JS are in that one file; there is no build step, no package manager, no dependencies, a dependency-free Node regression check (`node check.cjs`), and no linter. `README.md` contains play and verification instructions.

## Separate 3D game

`game3d/` contains a separate Babylon.js / TypeScript / Vite game. The player stays at a fixed station and can rotate yaw/pitch and shoot, with no walking controls. Run `npm ci`, `npm test`, and `npm run build` from that directory. The build type-checks and replaces the adjacent committed `3d/` directory for GitHub Pages; commit rebuilt assets with source edits. Refer to `game3d/README.md` for architecture and controls. Existing guidance below applies to the original 2D game.

## Native iPhone app

`ios/` contains a separate Xcode project: a Swift port of the original 2D game, with SpriteKit drawing the battlefield and SwiftUI providing the HUD, shop and menus. It has no dependencies and no asset files apart from the app icon. All rules live in `ios/NightSiege/Game/GameModel.swift`, which imports only Foundation and keeps this file's conventions: refinery at the origin with y growing down, speeds in pixels per 60fps frame multiplied by `dt * 60`, and the 0.033s delta clamp. `GameScene.swift` only draws from the model and flips y when placing nodes. When a 2D rule or number changes in `index.html`, mirror it in `GameModel.swift`. There are no automated tests for the app; build and run it from Xcode (iOS 17+). Refer to `ios/README.md`.

## Running

```bash
open index.html                 # opens directly via file:// — works, no server needed
python3 -m http.server 8000     # optional: serve at http://localhost:8000
```

Run `node check.cjs` for game logic regression checks. Browser rendering and real touch interactions still need manual verification. The responsive grid scales the 800×800 canvas to the viewport, places a compact two-line status bar above it and wave progress/timing plus controls below it. A 44px Settings button replaces the large audio controls in the gameplay header. The leaderboard is inside the start screen and is not shown during play. Pointer buttons support held rotation; Fire, Start, record score and restart use clickable buttons.

## Architecture

All script code lives inside a single `DOMContentLoaded` callback. Nothing is attached to `window`, so `gameState` is **not** reachable from the console for debugging — add a temporary `window.gameState = gameState` if you need to poke at it.

**Loop.** `gameLoop()` is a `requestAnimationFrame` recursion calling `updateGame()` then `draw()`. It starts immediately on load and never stops; `updateGame()` early-returns when `gameState.gameStarted` is false or `gameState.gameOver` is true, so the start screen and the game-over screens are just DOM overlays on a loop that keeps running.

**Time base.** `updateGame()` computes `deltaTime` in seconds from `Date.now()`. Everything that moves multiplies by `deltaTime * 60`, so the stored speed constants (`Bullet.vx = 8`, `Monster.speed = 0.65 + ...`) are still expressed as *pixels per frame at 60fps*. Keep that convention when adding motion — mixing raw per-frame increments back in will make the game framerate-dependent again (see commit `c6ff6f1`, which fixed exactly that). Countdown values (`Monster.hitFlash`, `BouncingBullet.lifetime`) follow the same convention: stored in frame units, decayed with `-= deltaTime * 60`.

`deltaTime` is clamped to `MAX_DELTA_TIME` (0.033s, one 30fps frame). `requestAnimationFrame` stops while a tab is backgrounded, and an unclamped resume step would move monsters hundreds of pixels and jump bullets clean through hitboxes in a single frame. Don't remove the clamp — a bullet travels 8px per 60fps frame against a 19px combined collision radius, so anything past ~0.04s starts tunnelling.

**Geometry.** Fixed 800×800 canvas; `gameRadius = 380` is the spawn ring and bullet despawn boundary, `castleRadius = 60` is the breach threshold. Monsters spawn at a random angle on the ring and steer toward the center. Everything is polar math around `centerX/centerY`.

**The beam is visibility only, not a weapon.** `Monster.update()` sets `this.visible` by comparing the monster's angle to `gameState.beamAngle` within `beamWidth / 2`. A `reveal` value fades enemies over 0.35s after they leave the beam. Bullet–monster collision is plain distance checking and ignores visibility entirely — you can kill what you can't see.

**Wave HUD.** The bottom panel shows wave progress (resolved enemies / planned wave size), enemies remaining, elapsed wave time, and time until the next planned spawn. There is no fixed wave-end deadline; after all spawns it says All enemies spawned. waveStartTime resets each wave and shifts with hidden-page pauses; waveElapsed freezes in intermission and defeat. Timing is display state, not a change to wave completion rules.

**Waves.** `level` is the wave index. Wave 1 has 5 enemies; each wave adds 2 up to 25. `waveSpawned` counts spawns within this wave. The first enemy of each wave arrives after 2.5s, and only the first enemy of the run is placed in the beam. Spawn spacing starts at 2.6s, decreases 0.15s per wave, and bottoms at 0.8s. Wave completion requires all planned enemies to have spawned and all monsters to be resolved. Enemy speed is 0.65 + 0.1 per additional wave (pixels per 60fps frame). Scouts zigzag from wave 2, armored drones fly steadily from wave 3, and heavies make periodic 1.6× attack bursts for the last two seconds of each six-second flight cycle; heavies start at wave 5. Armored enemies have 2 HP and 85% speed; heavies 3 HP and 65% speed.

**Intermission and upgrades.** `phase` is combat or intermission. `finishWave()` clears projectiles and held keys, preserves equipment damage, awards 20 points, displays the shop and starts a four-second resupply break. Scout, armored and heavy kills award 10/20/30 points; breaches award none. `chooseUpgrade()` buys beam (+5°, cap 90°) for 30, rotation (+0.4 radians/s, cap 5.4) for 40, or ammo (+1 slot, cap 6) for 50. Multiple purchases are permitted with sufficient points. `nextWave()` requires elapsed resupply time but no purchase. Weapon upgrades add direct damage (100 points, cap 3), faster rounds (60 points, two levels up to 14 pixels per 60fps frame), and explosive shells (150 points, one splash damage within 55 world pixels). Bullets snapshot their payload and use swept-segment collision, resolving the closest direct target. `damageDrone()` handles direct and splash kills; splash does not count as another accurate shot. Wave statistics reset in `nextWave()` and results freeze in `finishWave()`. Fully spawned waves with zero breaches earn a 50-point flawless bonus in addition to the 20-point clear reward. Keyboard 1–7 buy upgrades, and Tab stays inside the dialog. Points, earned total and upgrades reset on a new run.

**Radar and warnings.** The separate radar canvas displays all active drones regardless of reveal, keeps north up, and draws the searchlight sector. `breachThreat()` selects the shortest estimated breach time among drones within 180 world pixels; HUD warnings express bearing relative to the gun and clear outside combat. Warning tones are rate-limited and follow the usual audio mute/pause behavior. Damage smoke, explosion sparks and debris share the existing 160-effect cap.

**Fire limit.** `bulletLimit` starts at 3. Both keyboard and button shooting compare the in-flight count to that field. `keys.spacePressed` is the keyboard edge-detect latch; holding SPACE fires once.

**Settings.** The native settingsDialog contains sound toggle, Test sound and audio status. It opens from the gameplay gear or start-screen Settings button. settingsOpen pauses simulation and firing. Closing via Done or the native dialog close event shifts combat/spawn/wave/break/defeat timestamps to exclude the pause, clears held keys and restores focus to Fire. Hidden-page pause also shifts settingsOpenedAt, avoiding double counting when backgrounded with Settings open.

**Audio.** Synthesized Web Audio needs no assets. On supported browsers, unlockAudio() sets navigator.audioSession.type to playback so iOS does not use the default ambient session that can follow Silent Mode. Gameplay taps retry context resume; closed contexts are recreated with a new voice generation. State changes update an audio status message. Test sound unmutes, resumes and waits for running state before scheduling the chime; a running context does not establish that output is audible on the actual device. The context is created/resumed after a user gesture; unavailable audio does not prevent play. A master gain controls mute, which is persisted under castle-defense-muted. There are at most 12 active oscillators, each stopped and disconnected after its short sound. Footsteps pan horizontally toward the nearest approaching monster. Shot, impact, armor, breach, clear and upgrade sounds are bounded in duration.

**Backgrounding and score time.** visibilitychange clears held inputs, suspends audio and records the pause. Resume shifts spawn, break, defeat and score timestamps and resets lastUpdateTime. Hidden pages do not simulate combat. Starting the next wave also removes intermission time from gameStartTime, so survivalTime measures combat time only.

**Refinery damage and death.** Start with five intact equipment units around the central turret. Health is derived from intact units, never independently mutated. Each monster reaching the refinery destroys the nearest intact unit once, emits particles and is removed by returning false from update(). The shop repair option costs 50 points and restores one destroyed unit per purchase, only during intermission while equipment remains alive. Wave clears do not repair automatically. Nonfatal breaches keep play running; the final breach freezes `survivalTime`, starts `blinkingPhase`, and stops combat. After 1.2s, gameOver and showGameOverOptions reveal the score/restart overlay. Destroyed equipment renders as charred wreckage. `updateHud()` refreshes health, ammo and statistics, including after a reset.

**Rendering.** Terrain is generated once on an offscreen canvas, then copied each frame. Five translucent wedges feather the beam. Bullet trails, muzzle flash, sparks and death fragments provide feedback. Particles are capped at 160 and cleaned up by updateEffects(); effects and damage flashes decay with deltaTime. Cosmetic drawing must not mutate combat state.

**State reset.** `createState(highScores)` is the one definition of the state shape — add new fields there. `resetToStartScreen()` **reassigns `gameState` to a fresh object** rather than mutating it, passing `highScores` through as the only thing that survives a game. Because the object is swapped wholesale, nothing may cache a long-lived reference to `gameState` itself; read it through the binding each time. Timestamps captured in `createState()` are page-load-relative, so the Enter handler re-stamps `lastSpawnTime` / `lastLevelTime` / `gameStartTime` / `lastUpdateTime` at the moment play actually begins.

**High scores** — stored locally under `castle-defense-scores-v1`, validated when loaded and capped at 100 entries. Storage errors fall back to session-only scores. `updateTopScores()` sorts by level desc → kills desc → time asc and renders the top 3 with HTML-escaped names. `survivalTime` freezes at the final castle breach, so the blink sequence and name entry do not increase it. New scores carry mode=waves and rank ahead of retained pre-wave scores, which are labeled Legacy level; these modes are not directly comparable. Input events leave name typing alone; blur, visibility changes and resets clear held keys.

## Conventions

Style matches what's already there: 4-space indent, `document.getElementById` with truthiness guards, classes with `update(deltaTime)` returning a boolean that `Array.filter` uses as "keep alive", and section comments above each block. Several `console.log` debug lines in the score-saving path are intentional leftovers.
