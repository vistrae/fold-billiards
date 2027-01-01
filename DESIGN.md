# Fold Billiards — Design Document (`DESIGN.md`)

**Engine:** Godot 4.7.2 (`Mobile` / `Compatibility` renderer for fast Android 60 fps)
**Target:** Android phones, tablets, and **foldables** (cover screen, unfolded inner screen, seamless mid-shot continuity)
**Location:** `D:\Antigravity\fold-billiards\`

---

## 1. Visual Style (Stylized 3D)
Warm, tactile, stylized **3D billiard hall table** — crisp shapes, clean readable ball silhouettes, subtle warm overhead pendant light, walnut rails, brushed brass corner castings, and emerald tournament felt with gentle grain. Zero heavy post-processing so it stays silky smooth on mobile GPUs.
- Balls have generated crisp **numbered textures** (solids 1–7, black 8-ball, stripes 9–15, ivory cue ball with subtle red dot so English/spin reads clearly as it rolls).
- Ghost-ball **aim guide** projects a clean dashed path on the felt plus short predicted deflection lines for the cue ball and target object ball.

## 2. Game Modes (All Modes Requested)
1. **8-Ball** — Full standard rules: break, open table until first legally pocketed group (solids vs stripes), ball-in-hand on fouls (scratch, wrong first hit, no rail contact), legal 8-ball win/loss rules.
2. **9-Ball** — Full standard rules: balls 1–9 racked in a diamond, must always strike the lowest numbered ball first, combination shots allowed, pocket 9-ball legally to win, ball-in-hand on fouls.
3. **Practice / Trick-Shot** — Solo sandbox with free cue-ball placement, instant re-rack, shot undo, and resettable trick-shot presets (rail bank, combo, jump-free massé curve / English spin drill).

**Opponent options for 8-Ball & 9-Ball:**
- **Vs AI** (Easy / Medium / Hard — simulates real candidate pocket shots against the exact same physics engine, with slight angular jitter scaled by difficulty).
- **Pass-and-Play** (2 players on one device; unfolded foldable inner screen shines here).

## 3. Core Physics (Custom Deterministic 2D-Plane Solver Driving 3D Meshes)
Instead of `RigidBody3D` (which tunnels on fast breaks and drifts across platforms), physics runs in a pure GDScript **fixed-timestep substepped solver** (`8` substeps per `1/60 s` tick) inside `table/billiards_physics.gd`:
- Exact **circle-vs-circle** elastic ball collisions with friction throw.
- Exact **circle-vs-cushion** segment reflections with corner-jaw bevels and restitution.
- **Pocket capture** funnels (6 pockets: 4 corners, 2 sides) with 3D drop-in animation.
- **Cue-ball spin (English):** top-spin (follow), back-spin (draw), left/right side English (affects cushion rebound angle and visual 3D quaternion roll).
- **Slide-to-roll friction** transition so balls realistically glide then roll to a clean stop.
- Zero external dependencies; exact same math powers **aim-line preview** and **AI shot selection**.

## 4. Controls & Minimal Touch HUD
- **Drag on table:** Rotate aim angle cleanly (with fine-aim toggle/sensitivity zone for long shots).
- **Pull-back Power Bar:** Drag down to set shot power (`0–100%`), release to shoot (drag back to top to cancel).
- **Spin / English Pad:** Small cue-ball icon button opens a compact touch dot to set top/draw/side spin.
- **Ball-in-Hand:** When awarded after a foul (or in Practice), drag the cue ball directly to any unobstructed felt spot (live ghost preview shows valid green vs blocked red).
- **Camera Switch:** Toggle between **Shot View** (angled 3D behind cue) and **Overhead View** (crisp top-down tactical view).

## 5. Foldable & Responsive Layout Support
- `display/window/handheld/orientation = SCREEN_SENSOR` (seamless portrait ↔ landscape).
- `display/window/stretch/mode = "canvas_items"` and `aspect = "expand"` so nothing ever stretches or letterboxes when folding/unfolding.
- **Safe Area insets:** All controls respect `DisplayServer.get_display_safe_area()` for camera cutouts and rounded corners.
- **Cover Screen (portrait / narrow, `aspect < 0.85`):** Table camera frames lengthwise vertically with a compact bottom shot deck (power slider + spin/cam/menu buttons).
- **Unfolded Inner Screen (near-square / landscape, `aspect >= 0.85`):** Camera rotates smoothly to fit the full table wide with generous felt breathing room; HUD docks cleanly to side rails so thumbs never block pockets.
- **Mid-Shot Continuity:** One plain `MatchState` object holds ball positions, velocities, turn, mode, and shot settings — `viewport.size_changed` only updates camera framing and HUD layout, never resetting physics or turns.
- **Desktop Foldable Testing:** Includes a debug/test layout toggle (`F9` or menu button) to preview **Cover**, **Unfolded Square**, **Landscape**, and **Tabletop Split** ratios right on PC.

> [!NOTE]
> True Android **hinge-angle tabletop posture** (`androidx.window.FoldingFeature`) requires a tiny optional Kotlin AAR plugin on top of the responsive layout. We will build full responsive Cover / Unfolded / Landscape continuity natively in GDScript first (plus a tabletop-ready split UI layout), and offer the Kotlin hinge-angle plugin once the core game is verified.

## 6. Folder Layout (By Feature — Scenes, Resources, Code)
```text
D:\Antigravity\fold-billiards\
  project.godot
  DESIGN.md
  assets/
    textures/       # generated ball textures (1-15 + cue) & felt/wood procedural textures
    audio/          # synthesized crisp SFX (ball clack, cue tap, cushion thud, pocket drop)
  config/
    table_config.tres   # TableConfig Resource (felt size, ball radius, cushion & friction tuning)
    ai_profiles.tres    # Easy/Medium/Hard jitter & planning weights
    trick_shots.tres    # Practice preset layouts
  table/
    table.tscn          # 3D stylized billiard table, pockets, lighting, cue stick
    table_visuals.gd    # Drives 3D ball meshes, quaternion roll, pocket drop, cue pull-back
    billiards_physics.gd# Fixed-timestep substepped solver + aim-preview raycast
    ball_textures.gd    # Runtime/baked crisp numbered ball & felt CanvasTextures
  rules/
    match_rules.gd      # Pure 8-Ball, 9-Ball, and Practice state & foul rules
    match_state.gd      # Plain continuity state (survives resize/fold/unfold)
  ai/
    billiards_ai.gd     # Candidate shot evaluator using the exact table solver
  audio/
    sfx_player.gd       # Velocity-scaled procedural Web/GDScript SFX bank
  ui/
    hud.tscn            # Adaptive Cover / Unfolded / Tabletop-ready HUD + menus
    fold_layout.gd      # Safe-area + aspect classifier (COVER / UNFOLDED / LANDSCAPE)
    spin_pad.gd         # Interactive cue-ball English selector control
    power_bar.gd        # Pull-back touch power bar with cancel zone
  main/
    main.tscn           # Root scene tying table, camera rig, rules, AI, audio, and HUD
    main.gd             # State flow, touch input routing, shot execution
```

## 7. Build & Verification Plan
1. **Milestone 1 (Core Playable):** Project setup, `table_config.tres`, crisp 3D stylized table & numbered balls, substepped physics solver, aim guide, touch/mouse drag-to-aim + power bar + cue-ball spin, Practice mode.
2. **Milestone 2 (All Rules & AI):** Full 8-Ball & 9-Ball rule engines, foul/ball-in-hand placement, AI (Easy/Medium/Hard), Pass-and-Play, Trick-Shot presets, velocity-scaled SFX.
3. **Milestone 3 (Foldable & Polish):** Adaptive Cover / Unfolded / Landscape camera & HUD layout, safe-area padding, mid-shot continuity test, layout-ratio preview keys.
4. **Milestone 4 (Android Export):** Configure `export_presets.cfg` using installed `4.7.2.stable` templates & `I:\Android\sdk` (note: check `JAVA_HOME` / JDK availability before building APK).
