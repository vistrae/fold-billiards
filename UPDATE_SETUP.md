# Fold Billiards — GitHub Releases Auto-Update Setup

Fold Billiards includes a lightweight GitHub Releases updater (`update/updater.gd`) that checks
`https://api.github.com/repos/<owner>/<repo>/releases/latest` and opens the newest `.apk` asset
in Android's browser/installer via `OS.shell_open()`.

## 1. Point the app at your GitHub repository
1. Open `config/update_config.tres` (or edit it in Godot Inspector).
2. Set `github_repo` to `"your-username/your-repo-name"` (the repo can be public; private repos
   require auth tokens which should not be embedded in an APK).
3. Keep `app_version` matching `version/name` in `export_presets.cfg`.

## 2. Keep the same signing keystore!
Android **only** allows an in-place upgrade over an existing install if both APKs share:
- The exact same `package/unique_name` (`com.antigravity.foldbilliards`).
- The exact same signing keystore (currently the Godot debug keystore at
  `%APPDATA%\Godot\keystores\debug.keystore`).
- A strictly higher `version/code` integer.

Back up your keystore before sharing builds so future updates install smoothly without losing data.

## 3. Publish a new version
1. Bump `app_version` (e.g. `"1.0.1"`) and `version_code` (e.g. `2`) in:
   - `config/update_config.tres`
   - `export_presets.cfg` (`version/name` and `version/code`)
2. Export the APK:
   ```powershell
   & "H:\Steel Harbor\tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:\Antigravity\fold-billiards" --export-debug "Android" "build/FoldBilliards.apk"
   ```
3. Create a GitHub Release tagged `v1.0.1` and attach `build/FoldBilliards.apk` (or run
   `./publish_release.ps1 -Tag v1.0.1 -Notes "Bug fixes"` if you have the `gh` CLI signed in).
4. On your phone, open **MENU → Check Updates** (or relaunch the app); tap **Download v1.0.1**
   to download and install the update right over the existing app.
