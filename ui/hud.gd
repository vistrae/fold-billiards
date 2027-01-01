class_name GameHud
extends Control
## Adaptive HUD for Cover, Unfolded Square, and Landscape foldable layouts.
## Handles controls, fine-aim arrow keypad, style toggle, menu, win overlay, and updates.

signal power_changed(power: float)
signal shot_released(power: float)
signal spin_changed(spin: Vector2)
signal aim_nudge(delta_rad: float)
signal aim_hold_changed(rate_rad_per_sec: float)
signal camera_toggled
signal undo_pressed
signal rerack_pressed
signal mode_selected(mode: int)
signal opponent_toggled
signal difficulty_selected(difficulty: int)
signal style_toggled
signal trick_shot_cycled
signal check_update_pressed
signal download_update_pressed

const FINE_STEP_RAD := 0.0035     # ~0.2 deg per tap
const COARSE_STEP_RAD := 0.0175   # ~1.0 deg per tap
const FINE_HOLD_RATE := 0.14      # rad/s while held
const COARSE_HOLD_RATE := 0.62    # rad/s while held

@onready var status_panel: PanelContainer = $StatusPanel
@onready var mode_label: Label = $StatusPanel/VBox/ModeLabel
@onready var info_label: Label = $StatusPanel/VBox/InfoLabel
@onready var posture_badge: Label = $StatusPanel/VBox/PostureLabel
@onready var action_row: BoxContainer = $ActionRow
@onready var fine_aim_row: HBoxContainer = $FineAimRow
@onready var power_bar: PowerBar = $PowerBar
@onready var spin_pad: SpinPad = $SpinPad

@onready var btn_menu: Button = $ActionRow/BtnMenu
@onready var btn_cam: Button = $ActionRow/BtnCam
@onready var btn_undo: Button = $ActionRow/BtnUndo
@onready var btn_rerack: Button = $ActionRow/BtnRerack

@onready var btn_aim_cl: Button = $FineAimRow/BtnAimCoarseL
@onready var btn_aim_fl: Button = $FineAimRow/BtnAimFineL
@onready var btn_aim_fr: Button = $FineAimRow/BtnAimFineR
@onready var btn_aim_cr: Button = $FineAimRow/BtnAimCoarseR

@onready var menu_panel: PanelContainer = $MenuPanel
@onready var btn_eight: Button = $MenuPanel/Margin/VBox/ModeRow/BtnEight
@onready var btn_nine: Button = $MenuPanel/Margin/VBox/ModeRow/BtnNine
@onready var btn_practice: Button = $MenuPanel/Margin/VBox/ModeRow/BtnPractice
@onready var btn_opponent: Button = $MenuPanel/Margin/VBox/BtnOpponent
@onready var diff_row: HBoxContainer = $MenuPanel/Margin/VBox/DiffRow
@onready var btn_easy: Button = $MenuPanel/Margin/VBox/DiffRow/BtnEasy
@onready var btn_med: Button = $MenuPanel/Margin/VBox/DiffRow/BtnMed
@onready var btn_hard: Button = $MenuPanel/Margin/VBox/DiffRow/BtnHard
@onready var btn_style: Button = $MenuPanel/Margin/VBox/BtnStyle
@onready var btn_trick_shot: Button = $MenuPanel/Margin/VBox/BtnTrickShot
@onready var version_label: Label = $MenuPanel/Margin/VBox/UpdateRow/VersionLabel
@onready var btn_check_update: Button = $MenuPanel/Margin/VBox/UpdateRow/BtnCheckUpdate
@onready var update_status: Label = $MenuPanel/Margin/VBox/UpdateStatus
@onready var btn_download_update: Button = $MenuPanel/Margin/VBox/BtnDownloadUpdate
@onready var btn_close_menu: Button = $MenuPanel/Margin/VBox/BtnCloseMenu

@onready var win_panel: PanelContainer = $WinPanel
@onready var win_label: Label = $WinPanel/Margin/VBox/WinLabel
@onready var btn_rematch: Button = $WinPanel/Margin/VBox/BtnRematch
@onready var btn_win_menu: Button = $WinPanel/Margin/VBox/BtnWinMenu


func _ready() -> void:
	_wire_controls()
	get_viewport().size_changed.connect(apply_layout)
	apply_layout()


func _wire_controls() -> void:
	power_bar.power_changed.connect(func(p: float) -> void: power_changed.emit(p))
	power_bar.shot_released.connect(func(p: float) -> void: shot_released.emit(p))
	spin_pad.spin_changed.connect(func(s: Vector2) -> void: spin_changed.emit(s))
	btn_menu.pressed.connect(toggle_menu)
	btn_cam.pressed.connect(func() -> void: camera_toggled.emit())
	btn_undo.pressed.connect(func() -> void: undo_pressed.emit())
	btn_rerack.pressed.connect(func() -> void: rerack_pressed.emit())

	_bind_aim_button(btn_aim_cl, -COARSE_STEP_RAD, -COARSE_HOLD_RATE)
	_bind_aim_button(btn_aim_fl, -FINE_STEP_RAD, -FINE_HOLD_RATE)
	_bind_aim_button(btn_aim_fr, FINE_STEP_RAD, FINE_HOLD_RATE)
	_bind_aim_button(btn_aim_cr, COARSE_STEP_RAD, COARSE_HOLD_RATE)

	btn_eight.pressed.connect(func() -> void: _pick_mode(MatchState.Mode.EIGHT_BALL))
	btn_nine.pressed.connect(func() -> void: _pick_mode(MatchState.Mode.NINE_BALL))
	btn_practice.pressed.connect(func() -> void: _pick_mode(MatchState.Mode.PRACTICE))
	btn_opponent.pressed.connect(func() -> void: opponent_toggled.emit())
	btn_easy.pressed.connect(func() -> void: difficulty_selected.emit(0))
	btn_med.pressed.connect(func() -> void: difficulty_selected.emit(1))
	btn_hard.pressed.connect(func() -> void: difficulty_selected.emit(2))
	btn_style.pressed.connect(func() -> void: style_toggled.emit())
	btn_trick_shot.pressed.connect(func() -> void: trick_shot_cycled.emit())
	btn_check_update.pressed.connect(func() -> void: check_update_pressed.emit())
	btn_download_update.pressed.connect(func() -> void: download_update_pressed.emit())
	btn_close_menu.pressed.connect(close_menu)

	btn_rematch.pressed.connect(_on_rematch)
	btn_win_menu.pressed.connect(_on_win_menu)


func _bind_aim_button(btn: Button, step_rad: float, hold_rate: float) -> void:
	btn.button_down.connect(func() -> void:
		aim_nudge.emit(step_rad)
		aim_hold_changed.emit(hold_rate)
	)
	btn.button_up.connect(func() -> void: aim_hold_changed.emit(0.0))
	btn.mouse_exited.connect(func() -> void:
		if not btn.button_pressed:
			return
		aim_hold_changed.emit(0.0)
	)


func _pick_mode(mode_id: int) -> void:
	mode_selected.emit(mode_id)
	close_menu()


func _on_rematch() -> void:
	win_panel.visible = false
	rerack_pressed.emit()


func _on_win_menu() -> void:
	win_panel.visible = false
	menu_panel.visible = true
	apply_layout()


func toggle_menu() -> void:
	menu_panel.visible = not menu_panel.visible
	if menu_panel.visible:
		win_panel.visible = false
	apply_layout()


func close_menu() -> void:
	menu_panel.visible = false


func is_overlay_open() -> bool:
	return menu_panel.visible or win_panel.visible


func show_winner(text: String) -> void:
	win_label.text = text
	win_panel.visible = true
	menu_panel.visible = false
	apply_layout()


func hide_winner() -> void:
	win_panel.visible = false


func set_status(mode_text: String, info_text: String, posture_text: String) -> void:
	mode_label.text = mode_text
	info_label.text = info_text
	posture_badge.text = posture_text


func set_shot_enabled(enabled: bool) -> void:
	var allow := enabled and not is_overlay_open()
	power_bar.set_enabled(allow)
	for btn in [btn_aim_cl, btn_aim_fl, btn_aim_fr, btn_aim_cr]:
		(btn as Button).disabled = not allow


func set_spin_display(s: Vector2) -> void:
	spin_pad.set_spin(s)


func set_menu_state(
	mode: int,
	vs_ai: bool,
	difficulty: int,
	pixel_style: bool,
	trick_name: String,
	app_version: String
) -> void:
	var is_practice := mode == MatchState.Mode.PRACTICE
	btn_eight.modulate = Color(1.0, 0.88, 0.45) if mode == MatchState.Mode.EIGHT_BALL else Color.WHITE
	btn_nine.modulate = Color(1.0, 0.88, 0.45) if mode == MatchState.Mode.NINE_BALL else Color.WHITE
	btn_practice.modulate = Color(1.0, 0.88, 0.45) if is_practice else Color.WHITE
	btn_opponent.visible = not is_practice
	btn_opponent.text = "OPPONENT: VS AI" if vs_ai else "OPPONENT: 2P LOCAL"
	diff_row.visible = (not is_practice) and vs_ai
	btn_easy.modulate = Color(1.0, 0.88, 0.45) if difficulty == 0 else Color.WHITE
	btn_med.modulate = Color(1.0, 0.88, 0.45) if difficulty == 1 else Color.WHITE
	btn_hard.modulate = Color(1.0, 0.88, 0.45) if difficulty == 2 else Color.WHITE
	btn_style.text = "STYLE: PIXEL" if pixel_style else "STYLE: SMOOTH"
	btn_trick_shot.visible = is_practice
	btn_trick_shot.text = "DRILL: %s" % trick_name
	version_label.text = "Version %s" % app_version


func set_update_status(text: String) -> void:
	update_status.text = text


func show_update_download(version: String, is_patch: bool = true) -> void:
	btn_download_update.visible = true
	btn_download_update.text = ("PATCH %s (FAST)" % version) if is_patch else ("DOWNLOAD APK %s" % version)
	btn_menu.text = "MENU •"


func show_patch_ready(version: String) -> void:
	btn_download_update.visible = true
	btn_download_update.text = "QUIT TO APPLY %s" % version
	btn_menu.text = "MENU •"


func apply_layout() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var v_size := vp.get_visible_rect().size
	var margins := FoldLayout.get_safe_margins(vp)
	var posture := FoldLayout.classify(v_size)

	var left := float(margins["left"])
	var top := float(margins["top"])
	var right := float(margins["right"])
	var bottom := float(margins["bottom"])

	status_panel.position = Vector2(left, top)
	if posture == FoldLayout.Posture.COVER:
		mode_label.add_theme_font_size_override("font_size", 32)
		info_label.add_theme_font_size_override("font_size", 22)
		posture_badge.add_theme_font_size_override("font_size", 18)
		status_panel.custom_minimum_size = Vector2(v_size.x - left - right, 0.0)
		status_panel.size = Vector2(v_size.x - left - right, 0.0)
		status_panel.call_deferred("reset_size")

		power_bar.position = Vector2(v_size.x - right - 92.0, v_size.y - bottom - 470.0)
		power_bar.size = Vector2(86.0, 320.0)
		spin_pad.position = Vector2(left + 6.0, v_size.y - bottom - 270.0)
		spin_pad.size = Vector2(142.0, 142.0)

		fine_aim_row.position = Vector2(left + 168.0, v_size.y - bottom - 216.0)
		fine_aim_row.size = Vector2(minf(460.0, v_size.x - left - right - 290.0), 86.0)
		for btn in [btn_aim_cl, btn_aim_fl, btn_aim_fr, btn_aim_cr]:
			(btn as Button).custom_minimum_size = Vector2(72.0, 82.0)
			(btn as Button).add_theme_font_size_override("font_size", 38)

		action_row.vertical = false
		for btn in [btn_menu, btn_cam, btn_undo, btn_rerack]:
			(btn as Button).custom_minimum_size = Vector2(0.0, 82.0)
			(btn as Button).add_theme_font_size_override("font_size", 26)
		action_row.position = Vector2(left, v_size.y - bottom - 96.0)
		action_row.size = Vector2(v_size.x - left - right, 86.0)
	else:
		mode_label.add_theme_font_size_override("font_size", 24)
		info_label.add_theme_font_size_override("font_size", 16)
		posture_badge.add_theme_font_size_override("font_size", 13)
		status_panel.custom_minimum_size = Vector2(minf(440.0, v_size.x - left - right - 104.0), 0.0)
		status_panel.size = Vector2(minf(440.0, v_size.x - left - right - 104.0), 0.0)
		status_panel.call_deferred("reset_size")

		power_bar.position = Vector2(v_size.x - right - 82.0, v_size.y * 0.5 - 150.0)
		power_bar.size = Vector2(72.0, 300.0)
		spin_pad.position = Vector2(left + 8.0, v_size.y - bottom - 134.0)
		spin_pad.size = Vector2(118.0, 118.0)

		fine_aim_row.position = Vector2(v_size.x - right - 280.0, v_size.y - bottom - 68.0)
		fine_aim_row.size = Vector2(272.0, 56.0)
		for btn in [btn_aim_cl, btn_aim_fl, btn_aim_fr, btn_aim_cr]:
			(btn as Button).custom_minimum_size = Vector2(58.0, 54.0)
			(btn as Button).add_theme_font_size_override("font_size", 26)

		action_row.vertical = true
		for btn in [btn_menu, btn_cam, btn_undo, btn_rerack]:
			(btn as Button).custom_minimum_size = Vector2(0.0, 48.0)
			(btn as Button).add_theme_font_size_override("font_size", 16)
		action_row.position = Vector2(left, top + 112.0)
		action_row.size = Vector2(156.0, 232.0)

	var menu_w := minf(400.0, v_size.x - left - right - 24.0)
	menu_panel.size = Vector2(menu_w, 0.0)
	menu_panel.position = (v_size - menu_panel.get_combined_minimum_size()) * 0.5

	var win_w := minf(360.0, v_size.x - left - right - 32.0)
	win_panel.size = Vector2(win_w, 0.0)
	win_panel.position = (v_size - win_panel.get_combined_minimum_size()) * 0.5
