class_name PowerBar
extends Control
## Pull-back touch/mouse cue power bar with drag-back-to-top cancel zone.
## Emits power_changed while pulling and shot_released when released past min power.

signal power_changed(power: float)
signal shot_released(power: float)

var _dragging := false
var _power := 0.0
var _enabled := true


func set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		_dragging = false
		_power = 0.0
		power_changed.emit(0.0)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not _enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_update_power(event.position.y)
			accept_event()
		elif _dragging:
			_dragging = false
			var shot_p := _power
			_power = 0.0
			power_changed.emit(0.0)
			if shot_p >= 0.06:
				shot_released.emit(shot_p)
			queue_redraw()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_update_power(event.position.y)
		accept_event()


func _update_power(local_y: float) -> void:
	var pad := 14.0
	var span := maxf(1.0, size.y - pad * 2.0)
	_power = clampf((local_y - pad) / span, 0.0, 1.0)
	power_changed.emit(_power)
	queue_redraw()


func _draw() -> void:
	var bg := Color(0.09, 0.08, 0.07, 0.80) if _enabled else Color(0.09, 0.08, 0.07, 0.35)
	draw_rect(Rect2(Vector2.ZERO, size), bg, true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.82, 0.66, 0.32, 0.72), false, 2.0)

	var pad := 12.0
	var bar_h := maxf(0.0, (size.y - pad * 2.0) * _power)
	if bar_h > 1.0:
		var col := Color(0.26, 0.80, 0.44).lerp(Color(0.95, 0.28, 0.20), _power)
		draw_rect(Rect2(pad, pad, size.x - pad * 2.0, bar_h), col, true)

	# Stylized miniature cue tip handle
	var knob_y := pad + bar_h
	draw_line(Vector2(6, knob_y), Vector2(size.x - 6, knob_y), Color(0.96, 0.93, 0.86), 4.0)
