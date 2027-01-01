class_name OrnateAimBar
extends Control
## Ornate gold-and-plum left/right fine-aim arrow bar matching the reference design.
## Tap for ultra-fine 0.2 deg nudge; hold to sweep smoothly from fine to coarse speed.

signal aim_nudge(delta_rad: float)
signal aim_hold_changed(rate_rad_per_sec: float)

const FINE_STEP_RAD := 0.0035
const FINE_RATE := 0.14
const COARSE_RATE := 0.56

var _enabled: bool = true
var _active_dir: int = 0 # -1 left, +1 right, 0 none
var _hold_time: float = 0.0
var _pointer_id: int = -1


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not _enabled and _active_dir != 0:
		_release()
	modulate = Color.WHITE if _enabled else Color(0.6, 0.6, 0.6, 0.65)
	queue_redraw()


func _process(delta: float) -> void:
	if _active_dir == 0:
		return
	_hold_time += delta
	if _hold_time > 0.20:
		# Smoothly accelerate from ultra-fine sweep to coarse sweep while held
		var t := clampf((_hold_time - 0.20) / 0.65, 0.0, 1.0)
		var rate := lerpf(FINE_RATE, COARSE_RATE, t) * float(_active_dir)
		aim_hold_changed.emit(rate)


func _gui_input(event: InputEvent) -> void:
	if not _enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var hit_dir := _hit_test_dir(event.position)
			if hit_dir != 0:
				_active_dir = hit_dir
				_hold_time = 0.0
				aim_nudge.emit(FINE_STEP_RAD * float(hit_dir))
				aim_hold_changed.emit(0.0)
				queue_redraw()
				accept_event()
		elif _active_dir != 0:
			_release()
			accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			var hit_dir := _hit_test_dir(event.position)
			if hit_dir != 0 and _pointer_id == -1:
				_pointer_id = event.index
				_active_dir = hit_dir
				_hold_time = 0.0
				aim_nudge.emit(FINE_STEP_RAD * float(hit_dir))
				aim_hold_changed.emit(0.0)
				queue_redraw()
				accept_event()
		elif event.index == _pointer_id:
			_release()
			accept_event()


func _release() -> void:
	_active_dir = 0
	_hold_time = 0.0
	_pointer_id = -1
	aim_hold_changed.emit(0.0)
	queue_redraw()


func _left_rect() -> Rect2:
	var h := size.y
	var bw := minf(size.x * 0.32, h * 2.1)
	var gap := size.x * 0.20
	var start_x := (size.x - (bw * 2.0 + gap)) * 0.5
	return Rect2(start_x, 0.0, bw, h)


func _right_rect() -> Rect2:
	var l := _left_rect()
	var gap := size.x * 0.20
	return Rect2(l.end.x + gap, 0.0, l.size.x, l.size.y)


func _hit_test_dir(pos: Vector2) -> int:
	if _left_rect().grow(10.0).has_point(pos):
		return -1
	if _right_rect().grow(10.0).has_point(pos):
		return 1
	return 0


func _draw() -> void:
	var l := _left_rect()
	var r := _right_rect()
	var mid := Vector2(size.x * 0.5, size.y * 0.5)
	var bar_y := mid.y
	var outer_pad := minf(26.0, l.position.x - 8.0)

	# Horizontal ornate gold connecting bar + dark border
	var bar_l := maxf(10.0, l.position.x - outer_pad)
	var bar_r := minf(size.x - 10.0, r.end.x + outer_pad)
	draw_line(Vector2(bar_l, bar_y), Vector2(bar_r, bar_y), PixelUiSkin.INK, 9.0)
	draw_line(Vector2(bar_l, bar_y), Vector2(bar_r, bar_y), PixelUiSkin.GOLD_MID, 4.5)

	# Outer tiny gold finial diamonds
	var fin_r := maxf(6.0, size.y * 0.13)
	PixelUiSkin.draw_gold_diamond(self, Vector2(bar_l, bar_y), fin_r)
	PixelUiSkin.draw_gold_diamond(self, Vector2(bar_r, bar_y), fin_r)

	# Left & right chamfered plum/gold arrow buttons
	PixelUiSkin.draw_chamfer_button(self, l, -1, _active_dir == -1)
	PixelUiSkin.draw_chamfer_button(self, r, 1, _active_dir == 1)

	# Center gold diamond ornament
	PixelUiSkin.draw_gold_diamond(self, mid, maxf(10.0, size.y * 0.22))
