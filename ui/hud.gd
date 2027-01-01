class_name GameHud
extends Control
## Minimalist ornate gold-and-plum HUD matching the reference billiards layout.
## Top-right hamburger opens controls; centered bottom arrow bar provides fine cue aiming.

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

@onready var turn_badge: Label = $TurnBadge
@onready var toast_label: Label = $ToastLabel
@onready var btn_menu: TextureButton = $BtnMenu
@onready var aim_bar: OrnateAimBar = $OrnateAimBar
@onready var power_bar: PowerBar = $PowerBar
@onready var spin_pad: SpinPad = $SpinPad

@onready var menu_panel: PanelContainer = $MenuPanel
@onready var btn_cam: Button = $MenuPanel/Margin/VBox/QuickRow/BtnCam
@onready var btn_undo: Button = $MenuPanel/Margin/VBox/QuickRow/BtnUndo
@onready var btn_rerack: Button = $MenuPanel/Margin/VBox/QuickRow/BtnRerack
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

var _has_update_dot := false


func _ready() -> void:
	_apply_ornate_theme()
	_wire_controls()
	get_viewport().size_changed.connect(apply_layout)
	apply_layout()


func _apply_ornate_theme() -> void:
	btn_menu.texture_normal = PixelUiSkin.build_menu_button_texture(false, false)
	btn_menu.texture_pressed = PixelUiSkin.build_menu_button_texture(true, false)
	menu_panel.add_theme_stylebox_override("panel", PixelUiSkin.make_panel_style())
	win_panel.add_theme_stylebox_override("panel", PixelUiSkin.make_panel_style())

	var norm := PixelUiSkin.make_button_style(false, false)
	var press := PixelUiSkin.make_button_style(true, false)
	for btn in [
		btn_cam, btn_undo, btn_rerack, btn_eight, btn_nine, btn_practice,
		btn_opponent, btn_easy, btn_med, btn_hard, btn_style, btn_trick_shot,
		btn_check_update, btn_download_update, btn_close_menu, btn_rematch, btn_win_menu,
	]:
		var b := btn as Button
		b.add_theme_stylebox_override("normal", norm)
		b.add_theme_stylebox_override("hover", norm)
		b.add_theme_stylebox_override("pressed", press)
		b.add_theme_color_override("font_color", PixelUiSkin.CREAM)


func _refresh_menu_icon() -> void:
	btn_menu.texture_normal = PixelUiSkin.build_menu_button_texture(false, _has_update_dot)
	btn_menu.texture_pressed = PixelUiSkin.build_menu_button_texture(true, _has_update_dot)


func _wire_controls() -> void:
	power_bar.power_changed.connect(func(p: float) -> void: power_changed.emit(p))
	power_bar.shot_released.connect(func(p: float) -> void: shot_released.emit(p))
	spin_pad.spin_changed.connect(func(s: Vector2) -> void: spin_changed.emit(s))
	aim_bar.aim_nudge.connect(func(d: float) -> void: aim_nudge.emit(d))
	aim_bar.aim_hold_changed.connect(func(r: float) -> void: aim_hold_changed.emit(r))
	btn_menu.pressed.connect(toggle_menu)
	btn_cam.pressed.connect(func() -> void:
		camera_toggled.emit()
		close_menu()
	)
	btn_undo.pressed.connect(func() -> void:
		undo_pressed.emit()
		close_menu()
	)
	btn_rerack.pressed.connect(func() -> void:
		rerack_pressed.emit()
		close_menu()
	)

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


func set_status(mode_text: String, info_text: String, _posture_text: String) -> void:
	turn_badge.text = mode_text
	var is_default := info_text.begins_with("Drag felt") or info_text == "Rolling..."
	toast_label.visible = (info_text != "" and not is_default)
	toast_label.text = info_text


func set_shot_enabled(enabled: bool) -> void:
	var allow := enabled and not is_overlay_open()
	power_bar.set_enabled(allow)
	aim_bar.set_enabled(allow)


func set_spin_display(s: Vector2) -> void:
	spin_pad.set_spin(s)


func set_menu_state(
	mode: int,
	vs_ai: bool,
	difficulty: int,
	style_label: String,
	trick_name: String,
	app_version: String
) -> void:
	var is_practice := mode == MatchState.Mode.PRACTICE
	var active := PixelUiSkin.make_button_style(false, true)
	var idle := PixelUiSkin.make_button_style(false, false)
	btn_eight.add_theme_stylebox_override("normal", active if mode == MatchState.Mode.EIGHT_BALL else idle)
	btn_nine.add_theme_stylebox_override("normal", active if mode == MatchState.Mode.NINE_BALL else idle)
	btn_practice.add_theme_stylebox_override("normal", active if is_practice else idle)
	btn_opponent.visible = not is_practice
	btn_opponent.text = "OPPONENT: VS AI" if vs_ai else "OPPONENT: 2P LOCAL"
	diff_row.visible = (not is_practice) and vs_ai
	btn_easy.add_theme_stylebox_override("normal", active if difficulty == 0 else idle)
	btn_med.add_theme_stylebox_override("normal", active if difficulty == 1 else idle)
	btn_hard.add_theme_stylebox_override("normal", active if difficulty == 2 else idle)
	btn_style.text = "STYLE: %s" % style_label
	btn_trick_shot.visible = is_practice
	btn_trick_shot.text = "DRILL: %s" % trick_name
	version_label.text = "Version %s" % app_version


func set_update_status(text: String) -> void:
	update_status.text = text


func show_update_download(version: String, is_patch: bool = true) -> void:
	btn_download_update.visible = true
	btn_download_update.text = ("PATCH %s (FAST)" % version) if is_patch else ("DOWNLOAD APK %s" % version)
	_has_update_dot = true
	_refresh_menu_icon()


func show_patch_ready(version: String) -> void:
	btn_download_update.visible = true
	btn_download_update.text = "QUIT TO APPLY %s" % version
	_has_update_dot = true
	_refresh_menu_icon()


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

	if posture == FoldLayout.Posture.COVER:
		# Top-right ornate hamburger menu button + subtle top-left turn label
		btn_menu.position = Vector2(v_size.x - right - 104.0, top + 4.0)
		btn_menu.size = Vector2(104.0, 104.0)

		turn_badge.add_theme_font_size_override("font_size", 28)
		turn_badge.position = Vector2(left + 4.0, top + 6.0)
		turn_badge.size = Vector2(v_size.x - left - right - 140.0, 44.0)

		toast_label.add_theme_font_size_override("font_size", 22)
		toast_label.position = Vector2(left + 4.0, top + 48.0)
		toast_label.size = Vector2(v_size.x - left - right - 140.0, 64.0)

		# Centered bottom ornate < -- ◆ -- > aim bar
		var bar_w := minf(660.0, v_size.x - left - right - 40.0)
		aim_bar.size = Vector2(bar_w, 108.0)
		aim_bar.position = Vector2((v_size.x - bar_w) * 0.5, v_size.y - bottom - 122.0)

		# Sleek power bar on right & spin pad lower-left
		power_bar.position = Vector2(v_size.x - right - 74.0, v_size.y * 0.5 - 150.0)
		power_bar.size = Vector2(68.0, 320.0)
		spin_pad.position = Vector2(left + 4.0, v_size.y - bottom - 266.0)
		spin_pad.size = Vector2(118.0, 118.0)
	else:
		btn_menu.position = Vector2(v_size.x - right - 82.0, top + 4.0)
		btn_menu.size = Vector2(78.0, 78.0)

		turn_badge.add_theme_font_size_override("font_size", 22)
		turn_badge.position = Vector2(left + 4.0, top + 8.0)
		turn_badge.size = Vector2(280.0, 34.0)

		toast_label.add_theme_font_size_override("font_size", 17)
		toast_label.position = Vector2(left + 4.0, top + 44.0)
		toast_label.size = Vector2(240.0, 72.0)

		var bar_w := minf(440.0, v_size.x - left - right - 260.0)
		aim_bar.size = Vector2(bar_w, 72.0)
		aim_bar.position = Vector2((v_size.x - bar_w) * 0.5, v_size.y - bottom - 84.0)

		power_bar.position = Vector2(v_size.x - right - 76.0, v_size.y * 0.5 - 140.0)
		power_bar.size = Vector2(66.0, 280.0)
		spin_pad.position = Vector2(left + 10.0, v_size.y - bottom - 124.0)
		spin_pad.size = Vector2(106.0, 106.0)

	var menu_w := minf(420.0, v_size.x - left - right - 24.0)
	menu_panel.size = Vector2(menu_w, 0.0)
	menu_panel.position = (v_size - menu_panel.get_combined_minimum_size()) * 0.5

	var win_w := minf(380.0, v_size.x - left - right - 32.0)
	win_panel.size = Vector2(win_w, 0.0)
	win_panel.position = (v_size - win_panel.get_combined_minimum_size()) * 0.5
