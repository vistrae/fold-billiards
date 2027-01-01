class_name AppUpdater
extends Node
## Checks GitHub Releases for a newer .pck hot-patch (preferred) or .apk fallback.
## Downloads .pck patches directly to user://update.pck for instant next-launch updates.

signal update_available(version: String, is_patch: bool, download_url: String)
signal patch_ready(version: String)
signal status_changed(message: String)

const API_TEMPLATE := "https://api.github.com/repos/%s/releases/latest"
const PATCH_PATH := "user://update.pck"
const PATCH_TMP_PATH := "user://update.pck.tmp"
const META_PATH := "user://patch_meta.json"

var config: UpdateConfig
var _http: HTTPRequest
var _mode := "" # "", "check", "download_pck"
var _silent: bool = false
var latest_version: String = ""
var latest_download_url: String = ""
var latest_is_patch: bool = false
var ready_to_restart: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 30.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func configure(cfg: UpdateConfig) -> void:
	config = cfg


func active_version() -> String:
	var base := config.app_version if config != null else "1.0.0"
	var installed := read_installed_patch_version()
	if installed != "" and compare_versions(installed, base) > 0:
		return installed
	return base


func check_for_updates(silent: bool = false) -> void:
	if _mode != "" or config == null:
		return
	var repo := config.github_repo.strip_edges()
	if repo == "" or not repo.contains("/"):
		if not silent:
			status_changed.emit("Set github_repo in update_config.tres")
		return

	_mode = "check"
	_silent = silent
	if not silent:
		status_changed.emit("Checking GitHub...")

	var url := API_TEMPLATE % repo
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: FoldBilliards-Updater/%s" % active_version(),
	])
	_http.download_file = ""
	var err := _http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_mode = ""
		if not silent:
			status_changed.emit("Update check unavailable")


func apply_update() -> void:
	if ready_to_restart:
		get_tree().quit()
		return
	if latest_download_url == "" or _mode != "":
		return
	if not latest_is_patch:
		OS.shell_open(latest_download_url)
		return

	_mode = "download_pck"
	_silent = false
	status_changed.emit("Downloading patch %s..." % latest_version)
	_http.download_file = PATCH_TMP_PATH
	var headers := PackedStringArray([
		"User-Agent: FoldBilliards-Updater/%s" % active_version(),
	])
	var err := _http.request(latest_download_url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_mode = ""
		_http.download_file = ""
		status_changed.emit("Patch download failed")


func _on_request_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	var finished_mode := _mode
	_mode = ""
	_http.download_file = ""

	if finished_mode == "download_pck":
		_finish_patch_download(result, response_code)
		return

	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		if not _silent:
			status_changed.emit("Offline or no release (%d)" % response_code)
		return

	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or not (json.data is Dictionary):
		if not _silent:
			status_changed.emit("Invalid update response")
		return

	var payload: Dictionary = json.data
	var tag := str(payload.get("tag_name", "")).strip_edges()
	var assets: Variant = payload.get("assets", [])
	var pck_url := _extract_asset_url(assets, config.pck_suffix)
	var apk_url := _extract_asset_url(assets, config.apk_suffix)
	var html_url := str(payload.get("html_url", ""))

	if tag == "":
		if not _silent:
			status_changed.emit("No release tag found")
		return

	var current := active_version()
	if compare_versions(tag, current) > 0:
		latest_version = tag
		ready_to_restart = false
		if pck_url != "":
			latest_is_patch = true
			latest_download_url = pck_url
			status_changed.emit("Patch %s ready (fast update)" % tag)
		else:
			latest_is_patch = false
			latest_download_url = apk_url if apk_url != "" else html_url
			status_changed.emit("Update %s available (APK)" % tag)
		update_available.emit(tag, latest_is_patch, latest_download_url)
	elif not _silent:
		status_changed.emit("Up to date (v%s)" % current)


func _finish_patch_download(result: int, response_code: int) -> void:
	var tmp_abs := ProjectSettings.globalize_path(PATCH_TMP_PATH)
	var dst_abs := ProjectSettings.globalize_path(PATCH_PATH)

	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or not validate_pck_file(PATCH_TMP_PATH):
		if FileAccess.file_exists(PATCH_TMP_PATH):
			DirAccess.remove_absolute(tmp_abs)
		status_changed.emit("Patch download failed — try again")
		return

	if FileAccess.file_exists(PATCH_PATH):
		DirAccess.remove_absolute(dst_abs)
	var rename_err := DirAccess.rename_absolute(tmp_abs, dst_abs)
	if rename_err != OK:
		status_changed.emit("Could not save patch")
		return

	var meta := FileAccess.open(META_PATH, FileAccess.WRITE)
	if meta != null:
		meta.store_string(JSON.stringify({"version": latest_version}))
		meta.close()

	ready_to_restart = true
	status_changed.emit("Patch %s saved! Reopen app to apply" % latest_version)
	patch_ready.emit(latest_version)


func _extract_asset_url(assets: Variant, raw_suffix: String) -> String:
	if not (assets is Array):
		return ""
	var suffix := raw_suffix.to_lower()
	for item in assets:
		if not (item is Dictionary):
			continue
		var name := str(item.get("name", "")).to_lower()
		var dl := str(item.get("browser_download_url", ""))
		if name.ends_with(suffix) and dl != "":
			return dl
	return ""


static func validate_pck_file(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	if file.get_length() < 1024:
		file.close()
		return false
	var magic := file.get_buffer(4).get_string_from_ascii()
	file.close()
	return magic == "GDPC"


static func read_installed_patch_version() -> String:
	if not FileAccess.file_exists(META_PATH):
		return ""
	var file := FileAccess.open(META_PATH, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return ""
	return str((json.data as Dictionary).get("version", "")).strip_edges()


static func compare_versions(candidate: String, current: String) -> int:
	var a := _parse_version(candidate)
	var b := _parse_version(current)
	var count := maxi(a.size(), b.size())
	for i in range(count):
		var av := a[i] if i < a.size() else 0
		var bv := b[i] if i < b.size() else 0
		if av > bv:
			return 1
		if av < bv:
			return -1
	return 0


static func _parse_version(raw: String) -> Array[int]:
	var cleaned := raw.strip_edges()
	if cleaned.begins_with("v") or cleaned.begins_with("V"):
		cleaned = cleaned.substr(1)
	var dash_idx := cleaned.find("-")
	if dash_idx != -1:
		cleaned = cleaned.substr(0, dash_idx)
	var nums: Array[int] = []
	for p in cleaned.split("."):
		nums.append(p.to_int() if p.is_valid_int() else 0)
	return nums
