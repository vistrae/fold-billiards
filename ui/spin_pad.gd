class_name SpinPad
extends Control
## Interactive cue-ball English (top/draw/left/right) touch pad.
## Emits spin_changed with normalized Vector2 inside unit circle (radius <= 0.85).

signal spin_changed(spin: Vector2)

var spin: Vector2 = Vector2.ZERO
var _dragging := false


func set_spin(val: Vector2) -> void:
	spin = val.limit_length(0.85)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_update_spin(event.position)
			accept_event()
		elif _dragging:
			_dragging = false
			accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		set_spin(Vector2.ZERO)
		spin_changed.emit(spin)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_update_spin(event.position)
		accept_event()


func _update_spin(pos: Vector2) -> void:
	var center := size * 0.5
	var rad := minf(size.x, size.y) * 0.44
	var raw := (pos - center) / maxf(rad, 1.0)
	spin = Vector2(raw.x, -raw.y).limit_length(0.85)
	spin_changed.emit(spin)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var rad := minf(size.x, size.y) * 0.44
	draw_circle(center, rad + 4.0, Color(0.10, 0.09, 0.08, 0.82))
	draw_circle(center, rad, Color(0.95, 0.92, 0.86))
	draw_arc(center, rad, 0.0, TAU, 36, Color(0.82, 0.66, 0.32), 2.5)
	draw_line(center + Vector2(-rad * 0.65, 0), center + Vector2(rad * 0.65, 0), Color(0.75, 0.72, 0.68), 1.5)
	draw_line(center + Vector2(0, -rad * 0.65), center + Vector2(0, rad * 0.65), Color(0.75, 0.72, 0.68), 1.5)
	var dot_pos := center + Vector2(spin.x, -spin.y) * rad
	draw_circle(dot_pos, 7.0, Color(0.86, 0.16, 0.16))
	draw_arc(dot_pos, 7.0, 0.0, TAU, 16, Color.WHITE, 1.5)
