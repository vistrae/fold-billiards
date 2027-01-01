# Fold Billiards

Stylized 3D billiards for Android phones, tablets, and foldables built with **Godot 4.7**.

## Features
- **Modes:** 8-Ball, 9-Ball, and Practice (with Trick-Shot drills: Rack, Bank Drill, 9-Ball Combo, Follow & Draw).
- **Opponents:** `Vs AI` (Easy / Med / Hard) or `2P Local` pass-and-play.
- **Visual Style:** Hand-pixelled top-down `PIXEL 2D` default (beveled mahogany rails, rounded gold pockets, matte emerald felt with inner rail shadows, glossy outlined rolling pixel balls, detailed cue stick, dashed aim guide), plus `STYLE: PIXEL 2D / PIXEL 3D / SMOOTH 3D` toggle in `MENU`.
- **Foldable Support:** Adaptive safe-area HUD and camera framing for Cover Portrait, Unfolded Square, and Landscape layouts (`F9` previews postures on desktop).
- **Physics & Audio:** Substepped 2D-plane solver with spin/English, quad-ribbon ghost-ball aim guide, and procedural velocity-scaled SFX.
- **In-App Updates:** Checks GitHub Releases (`vistrae/fold-billiards`) for newer `.apk` builds and opens the installer link via `OS.shell_open()`.

## Controls
- **Drag felt:** Aim cue stick
- **Arrow keypad (`« ‹ › »`):** Fine & coarse tap/hold aiming (desktop: `Left`/`Right`, hold `Shift` for ultra-fine)
- **Drag cue ball (ball-in-hand):** Reposition cue ball
- **Pull right bar:** Charge and release shot
- **Bottom-left pad:** Set top/draw/side spin (English)
- **MENU / CAM / UNDO / RE-RACK:** Match controls and update checker

## Download & Updating
Download the latest `FoldBilliards.apk` from the **Releases** tab on GitHub. See [UPDATE_SETUP.md](UPDATE_SETUP.md) for how releases and signing keystores work.

## Running Tests (Godot 4.7)
```powershell
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/physics_test.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/rules_and_ai_test.gd
```
