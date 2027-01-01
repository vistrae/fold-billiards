class_name UpdateConfig
extends Resource
## Configuration for GitHub Releases in-app update checks.
## Loaded by update/updater.gd; edit config/update_config.tres to point at your repo.

@export var app_version: String = "1.0.0"
@export var version_code: int = 1
## Format: "owner/repo" (for example, "yourname/fold-billiards"). Leave empty to skip auto-check.
@export var github_repo: String = ""
@export var check_on_launch: bool = true
@export var apk_suffix: String = ".apk"
