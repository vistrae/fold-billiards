extends Node3D
## Root controller for Fold Billiards (8-Ball, 9-Ball, Practice, AI, SFX, Pixel style, Updater).
## Connects TableVisuals, BilliardsPhysics, MatchRules, BilliardsAI, SfxPlayer, and GameHud.

@export var table_config: TableConfig = preload("res://config/table_config.tres")
@export var update_config: UpdateConfig = preload("res://config/update_config.tres")

@onready var table_visuals: TableVisuals = $Table
@onready var camera: Camera3D = $Camera3D
@onready var pixel_filter: ColorRect = $PixelLayer/PixelFilter
@onready var pixel_2d_layer: CanvasLayer = $Pixel2DLayer
@onready var hud: GameHud = $CanvasLayer/HUD

enum VisualStyle { PIXEL_2D, PIXEL_3D, SMOOTH_3D }

var state := MatchState.new()
var sfx := SfxPlayer.new()
var updater := AppUpdater.new()
var pixel_table: PixelTableView

var _pull_power := 0.0
var _shot_camera := false
var _visual_style: VisualStyle = VisualStyle.PIXEL_2D
var _dragging_aim := false
var _dragging_cue := false
var _placement_valid := true
var _last_drag_pos := Vector2.ZERO
var _preview_ratio_idx := 0
var _pending_move := false
var _aim_hold_rate := 0.0
var _aim_hold_delay := 0.0

var _vs_ai := true
var _ai_difficulty := 1
var _trick_idx := 0
var _winner := -1
var _status_note := ""

var _shot_pocketed: Array[int] = []
var _shot_first_hit_id := -1
var _shot_hit_rail_after := false
var _shot_was_break := true
var _shot_pre_lowest := -1

var _ai_phase := 0 # 0=idle, 1=thinking, 2=aiming
var _ai_timer := 0.0
var _ai_plan: Dictionary = {}

const PREVIEW_SIZES := [
	Vector2i(540, 960),
	Vector2i(760, 820),
	Vector2i(1060, 560),
]


func _ready() -> void:
	add_child(sfx)
	add_child(updater)
	updater.configure(update_config)
	updater.status_changed.connect(hud.set_update_status)
	updater.update_available.connect(_on_update_available)
	updater.patch_ready.connect(hud.show_patch_ready)

	state.mode = MatchState.Mode.EIGHT_BALL
	pixel_table = PixelTableView.new()
	pixel_2d_layer.add_child(pixel_table)
	pixel_table.setup(table_config)
	table_visuals.setup(table_config, false)
	_apply_visual_style()
	_start_new_rack()
	_connect_hud()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_update_camera(true)
	if update_config.check_on_launch:
		updater.check_for_updates(true)


func _connect_hud() -> void:
	hud.power_changed.connect(func(p: float) -> void: _pull_power = p)
	hud.shot_released.connect(_on_shot_released)
	hud.spin_changed.connect(func(s: Vector2) -> void: state.spin = s)
	hud.aim_nudge.connect(_on_aim_nudge)
	hud.aim_hold_changed.connect(_on_aim_hold_changed)
	hud.camera_toggled.connect(_on_toggle_camera)
	hud.undo_pressed.connect(_on_undo)
	hud.rerack_pressed.connect(_start_new_rack)
	hud.mode_selected.connect(_on_mode_selected)
	hud.opponent_toggled.connect(_on_opponent_toggled)
	hud.difficulty_selected.connect(_on_difficulty_selected)
	hud.style_toggled.connect(_on_style_toggled)
	hud.trick_shot_cycled.connect(_on_trick_shot_cycled)
	hud.check_update_pressed.connect(func() -> void: updater.check_for_updates(false))
	hud.download_update_pressed.connect(func() -> void: updater.apply_update())


func _physics_process(delta: float) -> void:
	var was_moving := state.is_any_moving(table_config.stop_speed) or _pending_move
	if was_moving:
		var ev := BilliardsPhysics.step(state.balls, table_config, delta)
		_record_step_events(ev)
		_pending_move = state.is_any_moving(table_config.stop_speed)
		if not _pending_move:
			_on_balls_settled()
	elif _ai_phase > 0:
		_tick_ai(delta)
	elif _is_human_turn() and _winner == -1 and not hud.is_overlay_open():
		_tick_fine_aim(delta)

	var can_shoot := _is_human_turn() and not _pending_move and _winner == -1
	var show_cue := not _pending_move and _winner == -1 and (_is_human_turn() or _ai_phase == 2)
	if _visual_style == VisualStyle.PIXEL_2D:
		pixel_table.set_zoom_cue(_shot_camera)
		pixel_table.update_view(
			state, show_cue, _pull_power, _placement_valid, get_viewport().get_visible_rect().size
		)
	else:
		table_visuals.sync_balls(state)
		table_visuals.update_aim_and_cue(state, show_cue, _pull_power, _placement_valid)
		_update_camera(false, delta)
	hud.set_shot_enabled(can_shoot and _placement_valid)


func _tick_fine_aim(delta: float) -> void:
	if absf(_aim_hold_rate) > 1e-4:
		if _aim_hold_delay > 0.0:
			_aim_hold_delay -= delta
		else:
			state.aim_angle += _aim_hold_rate * delta
		return

	var key_dir := 0.0
	if Input.is_key_pressed(KEY_LEFT):
		key_dir -= 1.0
	if Input.is_key_pressed(KEY_RIGHT):
		key_dir += 1.0
	if key_dir != 0.0:
		var speed := 0.14 if Input.is_key_pressed(KEY_SHIFT) else 0.55
		state.aim_angle += key_dir * speed * delta


func _on_aim_nudge(delta_rad: float) -> void:
	if _pending_move or not _is_human_turn() or _winner != -1 or hud.is_overlay_open():
		return
	state.aim_angle += delta_rad


func _on_aim_hold_changed(rate_rad_per_sec: float) -> void:
	_aim_hold_rate = rate_rad_per_sec
	_aim_hold_delay = 0.22 if absf(rate_rad_per_sec) > 1e-4 else 0.0


func _on_style_toggled() -> void:
	_visual_style = ((int(_visual_style) + 1) % 3) as VisualStyle
	_apply_visual_style()
	_sync_menu_ui()


func _apply_visual_style() -> void:
	var is_2d := (_visual_style == VisualStyle.PIXEL_2D)
	var is_pix_3d := (_visual_style == VisualStyle.PIXEL_3D)
	pixel_table.visible = is_2d
	pixel_2d_layer.visible = is_2d
	table_visuals.visible = not is_2d
	table_visuals.set_pixel_style(is_pix_3d)
	var mat := pixel_filter.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("enabled", is_pix_3d)
	pixel_filter.visible = is_pix_3d


func _record_step_events(ev: Dictionary) -> void:
	var hit_spd := float(ev.get("ball_hit_speed", 0.0))
	var rail_spd := float(ev.get("cushion_hit_speed", 0.0))
	if hit_spd > 0.05:
		sfx.play_ball_hit(hit_spd)
	if rail_spd > 0.05:
		sfx.play_cushion_hit(rail_spd)

	var step_first := int(ev.get("first_hit_id", -1))
	if step_first != -1 and _shot_first_hit_id == -1:
		_shot_first_hit_id = step_first
		if bool(ev.get("hit_rail_after_contact", false)):
			_shot_hit_rail_after = true
	elif rail_spd > 0.01 and _shot_first_hit_id != -1:
		_shot_hit_rail_after = true

	for pid in ev.get("pocketed_ids", []):
		var id := int(pid)
		if not _shot_pocketed.has(id):
			_shot_pocketed.append(id)
			sfx.play_pocket()


func _on_balls_settled() -> void:
	var shot_events := {
		"pocketed_ids": _shot_pocketed,
		"first_hit_id": _shot_first_hit_id,
		"hit_rail_after_contact": _shot_hit_rail_after,
	}
	var outcome := MatchRules.evaluate_shot(state, shot_events, _shot_pre_lowest, _shot_was_break)
	_status_note = str(outcome.get("message", ""))

	if bool(outcome.get("respot_eight", false)):
		_respot_ball(8)
	if bool(outcome.get("respot_nine", false)):
		_respot_ball(9)

	var scratched := _shot_pocketed.has(0)
	if scratched:
		_return_cue_ball()

	var winner := int(outcome.get("winner", -1))
	if winner != -1:
		_winner = winner
		sfx.play_win()
		var who := "AI" if (_vs_ai and winner == 1) else ("PLAYER %d" % [winner + 1])
		hud.show_winner("%s WINS!\n%s" % [who, _status_note])
		_refresh_status()
		return

	var is_foul := bool(outcome.get("foul", false))
	if is_foul:
		sfx.play_foul()
		state.ball_in_hand = true
	elif scratched and state.mode == MatchState.Mode.PRACTICE:
		state.ball_in_hand = true
	else:
		state.ball_in_hand = (state.mode == MatchState.Mode.PRACTICE)

	if state.mode != MatchState.Mode.PRACTICE and not bool(outcome.get("keep_turn", false)):
		state.current_player = 1 - state.current_player

	_queue_ai_if_needed()
	_refresh_status()


func _return_cue_ball() -> void:
	var cue := state.get_ball(0)
	if cue.is_empty():
		return
	var z := table_config.half_length() * (1.0 - table_config.head_string_ratio * 2.0)
	var pos := _find_open_spot(Vector2(0.0, z))
	cue["pocketed"] = false
	cue["drop_t"] = 0.0
	cue["pos"] = pos
	cue["vel"] = Vector2.ZERO
	cue["spin_fb"] = 0.0
	cue["spin_side"] = 0.0
	_placement_valid = true


func _respot_ball(ball_id: int) -> void:
	var ball := state.get_ball(ball_id)
	if ball.is_empty():
		return
	var foot_z := -table_config.half_length() * (1.0 - table_config.foot_spot_ratio * 2.0)
	ball["pocketed"] = false
	ball["drop_t"] = 0.0
	ball["pos"] = _find_open_spot(Vector2(0.0, foot_z))
	ball["vel"] = Vector2.ZERO
	ball["spin_fb"] = 0.0
	ball["spin_side"] = 0.0


func _find_open_spot(preferred: Vector2) -> Vector2:
	var candidate := preferred
	var step_z := table_config.ball_radius * 2.18
	for _i in range(12):
		if BilliardsPhysics.is_valid_cue_placement(candidate, state.balls, table_config):
			return candidate
		candidate.y += step_z
	return preferred


func _on_shot_released(power: float) -> void:
	if _pending_move or not _placement_valid or not _is_human_turn() or _winner != -1:
		return
	_execute_shot(state.aim_angle, power, state.spin)


func _execute_shot(angle: float, power: float, spin: Vector2) -> void:
	state.push_undo()
	_shot_pocketed.clear()
	_shot_first_hit_id = -1
	_shot_hit_rail_after = false
	_shot_was_break = state.is_break_shot
	_shot_pre_lowest = MatchRules.lowest_remaining_id(state.balls)

	state.aim_angle = angle
	BilliardsPhysics.shoot_cue_ball(state, table_config, angle, power, spin)
	sfx.play_cue_shot(power)
	state.ball_in_hand = false
	_pull_power = 0.0
	_aim_hold_rate = 0.0
	_pending_move = true
	_ai_phase = 0
	_status_note = ""
	_refresh_status()


func _queue_ai_if_needed() -> void:
	if _vs_ai and state.mode != MatchState.Mode.PRACTICE and state.current_player == 1 and _winner == -1:
		_ai_phase = 1
		_ai_timer = 0.72
	else:
		_ai_phase = 0


func _tick_ai(delta: float) -> void:
	_ai_timer -= delta
	if _ai_timer > 0.0:
		if _ai_phase == 2:
			var t := 1.0 - clampf(_ai_timer / 0.48, 0.0, 1.0)
			_pull_power = sin(t * PI * 0.85) * float(_ai_plan.get("power", 0.5)) * 0.8
		return

	if _ai_phase == 1:
		if state.ball_in_hand:
			var cue := state.get_ball(0)
			if not cue.is_empty():
				var head_z := table_config.half_length() * (1.0 - table_config.head_string_ratio * 2.0)
				cue["pos"] = _find_open_spot(Vector2(0.0, head_z))
				_placement_valid = true
		_ai_plan = BilliardsAI.choose_shot(state, table_config, _ai_difficulty)
		state.aim_angle = float(_ai_plan.get("angle", -PI * 0.5))
		_ai_phase = 2
		_ai_timer = 0.48
		_refresh_status()
	else:
		var power := float(_ai_plan.get("power", 0.55))
		var spin: Vector2 = _ai_plan.get("spin", Vector2.ZERO)
		_execute_shot(state.aim_angle, power, spin)


func _is_human_turn() -> bool:
	if state.mode == MatchState.Mode.PRACTICE:
		return true
	return not (_vs_ai and state.current_player == 1)


func _start_new_rack() -> void:
	state.current_player = 0
	state.player_groups = ["", ""]
	state.shots_taken = 0
	_winner = -1
	_ai_phase = 0
	_pending_move = false
	_placement_valid = true
	_pull_power = 0.0
	_aim_hold_rate = 0.0
	_status_note = ""
	if state.mode == MatchState.Mode.PRACTICE and _trick_idx > 0:
		_status_note = TrickShots.apply_preset(state, table_config, _trick_idx)
	else:
		BilliardsPhysics.build_rack(state, table_config)
	hud.hide_winner()
	hud.set_spin_display(Vector2.ZERO)
	_sync_menu_ui()
	_refresh_status()


func _on_toggle_camera() -> void:
	_shot_camera = not _shot_camera
	_refresh_status()


func _on_undo() -> void:
	if state.pop_undo():
		_pending_move = false
		_placement_valid = true
		_winner = -1
		_ai_phase = 0
		_aim_hold_rate = 0.0
		hud.hide_winner()
		hud.set_spin_display(state.spin)
		_refresh_status()


func _on_mode_selected(mode_id: int) -> void:
	state.mode = mode_id as MatchState.Mode
	if state.mode != MatchState.Mode.PRACTICE:
		_trick_idx = 0
	_start_new_rack()


func _on_opponent_toggled() -> void:
	_vs_ai = not _vs_ai
	if not _vs_ai:
		_ai_phase = 0
	else:
		_queue_ai_if_needed()
	_sync_menu_ui()
	_refresh_status()


func _on_difficulty_selected(difficulty: int) -> void:
	_ai_difficulty = difficulty
	_sync_menu_ui()


func _on_trick_shot_cycled() -> void:
	var names := TrickShots.preset_names()
	_trick_idx = (_trick_idx + 1) % names.size()
	state.mode = MatchState.Mode.PRACTICE
	_start_new_rack()


func _on_update_available(version: String, is_patch: bool, _url: String) -> void:
	hud.show_update_download(version, is_patch)


func _sync_menu_ui() -> void:
	var names := TrickShots.preset_names()
	var trick_name: String = names[_trick_idx] if _trick_idx < names.size() else "Rack"
	var style_names := ["PIXEL 2D", "PIXEL 3D", "SMOOTH 3D"]
	hud.set_menu_state(
		int(state.mode), _vs_ai, _ai_difficulty, style_names[int(_visual_style)], trick_name, updater.active_version()
	)


func _on_viewport_resized() -> void:
	_update_camera(true)
	_refresh_status()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F9:
		_preview_ratio_idx = (_preview_ratio_idx + 1) % PREVIEW_SIZES.size()
		DisplayServer.window_set_size(PREVIEW_SIZES[_preview_ratio_idx])
		return

	if _pending_move or hud.is_overlay_open() or not _is_human_turn() or _winner != -1:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_last_drag_pos = event.position
			if state.ball_in_hand and _is_over_cue_ball(event.position):
				_dragging_cue = true
			else:
				_dragging_aim = true
		else:
			_dragging_aim = false
			_dragging_cue = false
	elif event is InputEventMouseMotion:
		if _dragging_cue:
			_drag_cue_ball(event.position)
		elif _dragging_aim:
			var dx: float = event.position.x - _last_drag_pos.x
			state.aim_angle += dx * 0.0048
			_last_drag_pos = event.position


func _is_over_cue_ball(screen_pos: Vector2) -> bool:
	var hit: Variant = _ray_to_felt(screen_pos)
	if hit == null:
		return false
	var cue := state.get_ball(0)
	if cue.is_empty() or cue["pocketed"]:
		return false
	return (hit as Vector2).distance_to(cue["pos"]) < table_config.ball_radius * 3.0


func _drag_cue_ball(screen_pos: Vector2) -> void:
	var hit: Variant = _ray_to_felt(screen_pos)
	if hit == null:
		return
	var cue := state.get_ball(0)
	if cue.is_empty():
		return
	var p := hit as Vector2
	var hw := table_config.half_width() - table_config.ball_radius * 1.05
	var hl := table_config.half_length() - table_config.ball_radius * 1.05
	p.x = clampf(p.x, -hw, hw)
	p.y = clampf(p.y, -hl, hl)
	cue["pos"] = p
	_placement_valid = BilliardsPhysics.is_valid_cue_placement(p, state.balls, table_config)


func _ray_to_felt(screen_pos: Vector2) -> Variant:
	if _visual_style == VisualStyle.PIXEL_2D:
		return pixel_table.screen_to_felt(screen_pos)
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 1e-4:
		return null
	var t := (table_config.felt_y + table_config.ball_radius - origin.y) / dir.y
	if t <= 0.0:
		return null
	var p := origin + dir * t
	return Vector2(p.x, p.z)


func _update_camera(snap: bool, delta: float = 0.016) -> void:
	var vp := get_viewport().get_visible_rect().size
	var posture := FoldLayout.classify(vp)
	var target_pos: Vector3
	var look_at_pt := Vector3.ZERO
	var up_vec := Vector3.UP

	if _shot_camera:
		var cue := state.get_ball(0)
		var cpos: Vector2 = cue["pos"] if not cue.is_empty() else Vector2.ZERO
		var dir := Vector2(cos(state.aim_angle), sin(state.aim_angle))
		var back := cpos - dir * 0.68
		target_pos = Vector3(back.x, 0.34, back.y)
		look_at_pt = Vector3(cpos.x + dir.x * 0.55, table_config.ball_radius, cpos.y + dir.y * 0.55)
	elif posture == FoldLayout.Posture.COVER:
		target_pos = Vector3(0.0, 3.55, 0.14)
		look_at_pt = Vector3(0.0, 0.0, 0.08)
		up_vec = Vector3(0.0, 0.0, -1.0)
	elif posture == FoldLayout.Posture.UNFOLDED:
		target_pos = Vector3(0.0, 3.05, 0.0)
		look_at_pt = Vector3(0.0, 0.0, 0.0)
		up_vec = Vector3(0.0, 0.0, -1.0)
	else:
		target_pos = Vector3(0.0, 2.35, 0.0)
		look_at_pt = Vector3(0.0, 0.0, 0.0)
		up_vec = Vector3(1.0, 0.0, 0.0)

	if snap:
		camera.global_position = target_pos
		camera.look_at(look_at_pt, up_vec)
	else:
		var alpha := minf(1.0, delta * 6.5)
		camera.global_position = camera.global_position.lerp(target_pos, alpha)
		var goal := Transform3D(Basis.IDENTITY, camera.global_position).looking_at(look_at_pt, up_vec)
		camera.global_transform.basis = camera.global_transform.basis.slerp(goal.basis, alpha)


func _refresh_status() -> void:
	var mode_names := ["PRACTICE", "8-BALL", "9-BALL"]
	var header: String = mode_names[int(state.mode)]
	if state.mode != MatchState.Mode.PRACTICE:
		var turn_label := "AI" if (_vs_ai and state.current_player == 1) else ("P%d" % [state.current_player + 1])
		var grp: String = state.player_groups[state.current_player]
		header += " • %s" % turn_label
		if state.mode == MatchState.Mode.EIGHT_BALL and grp != "":
			header += " (%s)" % grp.to_upper()
		elif state.mode == MatchState.Mode.NINE_BALL:
			var low := MatchRules.lowest_remaining_id(state.balls)
			if low != -1:
				header += " (HIT %d)" % low

	var hint := _status_note
	if hint == "":
		if _pending_move:
			hint = "Rolling..."
		elif _ai_phase > 0:
			hint = "AI aiming..."
		elif state.ball_in_hand:
			hint = "Ball in hand: drag cue ball or aim"
		else:
			hint = "Drag felt or « ‹ › » to aim • Pull bar"

	var posture := FoldLayout.classify(get_viewport().get_visible_rect().size)
	var posture_names := ["COVER", "UNFOLDED", "LANDSCAPE"]
	hud.set_status(header, hint, "LAYOUT: %s • v%s" % [posture_names[int(posture)], updater.active_version()])
