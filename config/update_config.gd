class_name UpdateConfig
extends Resource
## Configuration for GitHub Releases in-app PCK patch and APK fallback updates.
## Loaded by update/updater.gd; edit config/update_config.tres to point at your repo.

@export var app_version: String = "1.2.0"
@export var version_code: int = 3
## Format: "owner/repo" (for example, "vistrae/fold-billiards"). Leave empty to skip auto-check.
@export var github_repo: String = "vistrae/fold-billiards"
@export var check_on_launch: bool = true
@export var pck_suffix: String = ".pck"
@export var apk_suffix: String = ".apk"
