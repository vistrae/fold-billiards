class_name PixelUiSkin
extends RefCounted
## Generates ornate pixel-art gold, mahogany, and dark-plum UI chrome matching the reference art.
## Used by ui/hud.gd and ui/ornate_aim_bar.gd so zero external sprite files are needed.

const INK := Color(0.08, 0.03, 0.05)
const PLUM_BG := Color(0.115, 0.045, 0.095)
const PLUM_FILL := Color(0.205, 0.095, 0.145)
const PLUM_HI := Color(0.28, 0.13, 0.185)
const PLUM_DK := Color(0.14, 0.055, 0.105)
const GOLD_HI := Color(0.99, 0.85, 0.36)
const GOLD_MID := Color(0.88, 0.56, 0.15)
const GOLD_DK := Color(0.56, 0.28, 0.07)
const CREAM := Color(0.98, 0.94, 0.86)


static func make_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.06, 0.11, 0.95)
	sb.border_color = GOLD_MID
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


static func make_button_style(pressed: bool = false, highlight: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PLUM_DK if pressed else (Color(0.30, 0.16, 0.12) if highlight else PLUM_FILL)
	sb.border_color = GOLD_HI if (pressed or highlight) else GOLD_MID
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func build_menu_button_texture(pressed: bool = false, dot: bool = false) -> ImageTexture:
	var s := 28
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var chamfer := 6

	for y in range(s):
		for x in range(s):
			var dx := mini(x, s - 1 - x)
			var dy := mini(y, s - 1 - y)
			var edge := dx + dy
			if edge < chamfer:
				continue
			var outer := (edge == chamfer or dx == 0 or dy == 0)
			var gold_ring := (edge <= chamfer + 2 or dx <= 2 or dy <= 2)
			var inner_line := (edge == chamfer + 3 or dx == 3 or dy == 3)
			var col := PLUM_DK if pressed else (PLUM_HI if y < s / 2 else PLUM_FILL)
			if outer:
				col = INK
			elif gold_ring:
				col = GOLD_HI if (x + y < s - 2 and not pressed) else (GOLD_DK if (x + y > s + 6) else GOLD_MID)
			elif inner_line:
				col = INK
			img.set_pixel(x, y, col)

	# Three crisp cream hamburger bars
	var offset_y := 1 if pressed else 0
	for bar_y in [8, 13, 18]:
		for y in range(bar_y + offset_y, bar_y + 3 + offset_y):
			for x in range(7, s - 7):
				var c := CREAM if y == bar_y + offset_y else GOLD_HI.lerp(CREAM, 0.45)
				img.set_pixel(x, y, c)
		for x in range(7, s - 7):
			if bar_y + 3 + offset_y < s - 4:
				img.set_pixel(x, bar_y + 3 + offset_y, INK)

	# Small bright notification dot when an update is available
	if dot:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if dx * dx + dy * dy <= 4:
					img.set_pixel(s - 5 + dx, 5 + dy, Color(0.32, 0.96, 0.48))

	return ImageTexture.create_from_image(img)


static func draw_chamfer_button(
	canvas: CanvasItem,
	rect: Rect2,
	dir: int,
	pressed: bool
) -> void:
	var c := minf(rect.size.x, rect.size.y) * 0.24
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y

	var outer := PackedVector2Array([
		Vector2(x0 + c, y0), Vector2(x1 - c, y0),
		Vector2(x1, y0 + c), Vector2(x1, y1 - c),
		Vector2(x1 - c, y1), Vector2(x0 + c, y1),
		Vector2(x0, y1 - c), Vector2(x0, y0 + c),
	])
	canvas.draw_colored_polygon(outer, INK)

	var g_in := 3.0
	var gold_poly := PackedVector2Array([
		Vector2(x0 + c + 1.0, y0 + g_in), Vector2(x1 - c - 1.0, y0 + g_in),
		Vector2(x1 - g_in, y0 + c + 1.0), Vector2(x1 - g_in, y1 - c - 1.0),
		Vector2(x1 - c - 1.0, y1 - g_in), Vector2(x0 + c + 1.0, y1 - g_in),
		Vector2(x0 + g_in, y1 - c - 1.0), Vector2(x0 + g_in, y0 + c + 1.0),
	])
	canvas.draw_colored_polygon(gold_poly, GOLD_HI if pressed else GOLD_MID)

	var f_in := 8.5
	var inner_poly := PackedVector2Array([
		Vector2(x0 + c + 3.0, y0 + f_in), Vector2(x1 - c - 3.0, y0 + f_in),
		Vector2(x1 - f_in, y0 + c + 3.0), Vector2(x1 - f_in, y1 - c - 3.0),
		Vector2(x1 - c - 3.0, y1 - f_in), Vector2(x0 + c + 3.0, y1 - f_in),
		Vector2(x0 + f_in, y1 - c - 3.0), Vector2(x0 + f_in, y0 + c + 3.0),
	])
	canvas.draw_colored_polygon(inner_poly, INK)

	var p_in := 11.0
	var fill_poly := PackedVector2Array([
		Vector2(x0 + c + 3.5, y0 + p_in), Vector2(x1 - c - 3.5, y0 + p_in),
		Vector2(x1 - p_in, y0 + c + 3.5), Vector2(x1 - p_in, y1 - c - 3.5),
		Vector2(x1 - c - 3.5, y1 - p_in), Vector2(x0 + c + 3.5, y1 - p_in),
		Vector2(x0 + p_in, y1 - c - 3.5), Vector2(x0 + p_in, y0 + c + 3.5),
	])
	canvas.draw_colored_polygon(fill_poly, PLUM_DK if pressed else PLUM_FILL)

	# Crisp top highlight bevel
	canvas.draw_line(
		Vector2(x0 + c + 2.0, y0 + g_in + 1.5),
		Vector2(x1 - c - 2.0, y0 + g_in + 1.5),
		GOLD_HI,
		2.0
	)

	# Bold cream chevron arrow centered inside
	var center := rect.get_center() + Vector2(0, 1.5 if pressed else 0.0)
	var aw := rect.size.y * 0.22
	var ah := rect.size.y * 0.24
	var pts: PackedVector2Array
	if dir < 0:
		pts = PackedVector2Array([
			center + Vector2(aw * 0.65, -ah),
			center + Vector2(-aw * 0.65, 0.0),
			center + Vector2(aw * 0.65, ah),
		])
	else:
		pts = PackedVector2Array([
			center + Vector2(-aw * 0.65, -ah),
			center + Vector2(aw * 0.65, 0.0),
			center + Vector2(-aw * 0.65, ah),
		])
	canvas.draw_polyline(pts + PackedVector2Array([]), INK, 11.0, false)
	canvas.draw_polyline(pts, CREAM, 6.5, false)


static func draw_gold_diamond(canvas: CanvasItem, center: Vector2, rad: float) -> void:
	var outer := PackedVector2Array([
		center + Vector2(0, -rad - 3.0), center + Vector2(rad + 3.0, 0),
		center + Vector2(0, rad + 3.0), center + Vector2(-rad - 3.0, 0),
	])
	var gold := PackedVector2Array([
		center + Vector2(0, -rad), center + Vector2(rad, 0),
		center + Vector2(0, rad), center + Vector2(-rad, 0),
	])
	var inner := PackedVector2Array([
		center + Vector2(0, -rad * 0.48), center + Vector2(rad * 0.48, 0),
		center + Vector2(0, rad * 0.48), center + Vector2(-rad * 0.48, 0),
	])
	canvas.draw_colored_polygon(outer, INK)
	canvas.draw_colored_polygon(gold, GOLD_MID)
	canvas.draw_colored_polygon(inner, GOLD_HI)
