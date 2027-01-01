extends Node
## Immutable bootloader that mounts any newer user://update.pck BEFORE main.tscn loads.
## Keep this file tiny and self-contained; project.godot points run/main_scene here.

const PATCH_PATH := "user://update.pck"
const META_PATH := "user://patch_meta.json"
const MAIN_SCENE := "res://main/main.tscn"


func _ready() -> void:
	_try_load_patch()
	get_tree().change_scene_to_file.call_deferred(MAIN_SCENE)


func _try_load_patch() -> void:
	if not FileAccess.file_exists(PATCH_PATH) or not FileAccess.file_exists(META_PATH):
		return

	var base_ver := str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var patch_ver := _read_patch_version()
	if patch_ver == "" or _compare_versions(patch_ver, base_ver) <= 0:
		# Base APK is already at or newer than the cached patch — discard stale patch
		_remove_patch()
		return

	if not _has_pck_magic(PATCH_PATH):
		_remove_patch()
		return

	var ok := ProjectSettings.load_resource_pack(PATCH_PATH, true)
	if not ok:
		_remove_patch()


func _read_patch_version() -> String:
	var file := FileAccess.open(META_PATH, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return ""
	return str((json.data as Dictionary).get("version", "")).strip_edges()


func _has_pck_magic(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	if file.get_length() < 1024:
		file.close()
		return false
	var magic := file.get_buffer(4).get_string_from_ascii()
	file.close()
	return magic == "GDPC"


func _remove_patch() -> void:
	if FileAccess.file_exists(PATCH_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATCH_PATH))
	if FileAccess.file_exists(META_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(META_PATH))


func _compare_versions(candidate: String, current: String) -> int:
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


func _parse_version(raw: String) -> Array[int]:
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
