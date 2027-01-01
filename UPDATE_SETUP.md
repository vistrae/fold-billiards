# Fold Billiards — GitHub Releases Auto-Update Setup

Fold Billiards supports **fast `.pck` hot-updates** (typically well under 1 MB, downloaded straight
inside the app) plus full **`.apk` fallback** if the Godot engine or native Android settings change.

## How It Works
- `project.godot` boots into `boot/boot.tscn` (`boot/boot.gd`), a tiny immutable loader.
- On launch, `boot.gd` checks `user://update.pck` + `user://patch_meta.json`. If the patch version
  is newer than the base APK (`application/config/version`), it mounts it via
  `ProjectSettings.load_resource_pack("user://update.pck", true)` before loading `main.tscn`.
- In-app (`update/updater.gd`), **MENU → Check Updates** queries
  `https://api.github.com/repos/vistrae/fold-billiards/releases/latest`.
  - If the release attaches `FoldBilliards.pck`, the app downloads it directly, checks its `GDPC`
    header, saves it atomically, and shows **QUIT TO APPLY** (reopen the app to run the new version).
  - If a release only attaches `FoldBilliards.apk`, it opens the browser download link as fallback.

## Publishing a Fast Patch (no APK re-install!)
1. Bump `app_version` in `config/update_config.tres` (e.g. `"1.2.1"`).
2. Run:
   ```powershell
   .\publish_release.ps1 -Tag v1.2.1 -PatchOnly -Notes "Your changes"
   ```
   (Uploads only `FoldBilliards.pck` — existing installs update inside the app!)

## Publishing a Full Release (engine/native changes or new installs)
1. Bump `app_version` / `version_code` in `config/update_config.tres`, `config/version` in
   `project.godot`, and `version/name` / `version/code` in `export_presets.cfg`.
2. Run:
   ```powershell
   .\publish_release.ps1 -Tag v1.3.0 -Notes "Major update"
   ```
   (Uploads both `FoldBilliards.pck` and `FoldBilliards.apk`.)
3. Keep signing APKs with the same keystore (`%APPDATA%\Godot\keystores\debug.keystore`) so full
   APK installs upgrade in place.
