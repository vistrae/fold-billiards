class_name AppUpdater
extends Node
## Checks GitHub Releases for a newer APK and opens its browser download link.
## Used by main.gd and tests/rules_and_ai_test.gd; avoids fragile self-install permissions.

signal update_available(version: String, notes: String, apk_url: String)
signal status_changed(message: String)

const API_TEMPLATE := "https://api.github.com/repos/%s/releases/latest"

var config: UpdateConfig
var _http: HTTPRequest
var _checking: bool = false
var _silent: bool = false
var latest_apk_url: String = ""
var latest_version: String = ""


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 12.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func configure(cfg: UpdateConfig) -> void:
	config = cfg


func check_for_updates(silent: bool = false) -> void:
	if _checking or config == null:
		return
	var repo := config.github_repo.strip_edges()
	if repo == "" or not repo.contains("/"):
		if not silent:
			status_changed.emit("Set github_repo in update_config.tres")
		return

	_checking = true
	_silent = silent
	if not silent:
		status_changed.emit("Checking GitHub...")

	var url := API_TEMPLATE % repo
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: FoldBilliards-Updater/%s" % config.app_version,
	])
	var err := _http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_checking = false
		if not silent:
			status_changed.emit("Update check unavailable")


func open_download(apk_url: String = "") -> void:
	var target := apk_url if apk_url != "" else latest_apk_url
	if target == "":
		return
	OS.shell_open(target)


func _on_request_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	_checking = false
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
	var notes := str(payload.get("body", "")).strip_edges()
	var apk_url := _extract_apk_url(payload.get("assets", []))
	var html_url := str(payload.get("html_url", ""))

	if tag == "":
		if not _silent:
			status_changed.emit("No release tag found")
		return

	if compare_versions(tag, config.app_version) > 0:
		latest_version = tag
		latest_apk_url = apk_url if apk_url != "" else html_url
		status_changed.emit("Update %s available!" % tag)
		update_available.emit(tag, notes, latest_apk_url)
	elif not _silent:
		status_changed.emit("Up to date (v%s)" % config.app_version)


func _extract_apk_url(assets: Variant) -> String:
	if not (assets is Array):
		return ""
	var suffix := config.apk_suffix.to_lower() if config != null else ".apk"
	for item in assets:
		if not (item is Dictionary):
			continue
		var name := str(item.get("name", "")).to_lower()
		var dl := str(item.get("browser_download_url", ""))
		if name.ends_with(suffix) and dl != "":
			return dl
	return ""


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
	var parts := cleaned.split(".")
	var nums: Array[int] = []
	for p in parts:
		if p.is_valid_int():
			nums.append(p.to_int())
		else:
			nums.append(0)
	return nums
