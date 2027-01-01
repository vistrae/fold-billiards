class_name BallTextures
extends RefCounted
## Generates crisp procedural billiard ball textures (0-15) and emerald felt grain.
## Used by table_visuals.gd so the project needs zero external image files.

const BALL_COLORS := {
	0: Color(0.96, 0.94, 0.89),
	1: Color(0.96, 0.78, 0.12),
	2: Color(0.11, 0.34, 0.84),
	3: Color(0.86, 0.16, 0.16),
	4: Color(0.46, 0.18, 0.68),
	5: Color(0.95, 0.44, 0.10),
	6: Color(0.10, 0.56, 0.28),
	7: Color(0.56, 0.12, 0.15),
	8: Color(0.09, 0.09, 0.11),
	9: Color(0.96, 0.78, 0.12),
	10: Color(0.11, 0.34, 0.84),
	11: Color(0.86, 0.16, 0.16),
	12: Color(0.46, 0.18, 0.68),
	13: Color(0.95, 0.44, 0.10),
	14: Color(0.10, 0.56, 0.28),
	15: Color(0.56, 0.12, 0.15),
}

const IVORY := Color(0.96, 0.94, 0.89)
const RED_DOT := Color(0.82, 0.14, 0.14)

static func create_ball_texture(ball_id: int) -> ImageTexture:
	var w := 256
	var h := 128
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	var base: Color = BALL_COLORS.get(ball_id, IVORY)
	var is_stripe := ball_id >= 9

	for y in range(h):
		var v := float(y) / float(h - 1)
		var in_stripe := absf(v - 0.5) < 0.24
		var row_col := base if (not is_stripe or in_stripe) else IVORY
		for x in range(w):
			img.set_pixel(x, y, row_col)

	if ball_id == 0:
		# Classic pro-cup measles dots so English/spin roll reads clearly in 3D
		_draw_disc(img, 64, 64, 10, RED_DOT)
		_draw_disc(img, 192, 64, 10, RED_DOT)
		_draw_disc(img, 128, 22, 9, RED_DOT)
		_draw_disc(img, 128, 106, 9, RED_DOT)
	else:
		# Crisp opposite white medallions carrying simple dark accent dots
		_draw_disc(img, 64, 64, 22, IVORY)
		_draw_disc(img, 192, 64, 22, IVORY)
		_draw_ring(img, 64, 64, 22, 2, Color(0.15, 0.15, 0.18))
		_draw_ring(img, 192, 64, 22, 2, Color(0.15, 0.15, 0.18))
		_draw_number_badge(img, 64, 64, ball_id)
		_draw_number_badge(img, 192, 64, ball_id)

	return ImageTexture.create_from_image(img)


static func create_felt_texture() -> ImageTexture:
	var size := 256
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4072
	for y in range(size):
		for x in range(size):
			var n := rng.randf_range(-0.025, 0.025)
			var col := Color(
				clampf(0.085 + n, 0.0, 1.0),
				clampf(0.395 + n * 1.3, 0.0, 1.0),
				clampf(0.245 + n, 0.0, 1.0)
			)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _draw_disc(img: Image, cx: int, cy: int, radius: int, color: Color) -> void:
	var r_sq := radius * radius
	var w := img.get_width()
	var h := img.get_height()
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy <= r_sq:
				var px := (cx + dx + w) % w
				var py := clampi(cy + dy, 0, h - 1)
				img.set_pixel(px, py, color)


static func _draw_ring(img: Image, cx: int, cy: int, radius: int, thick: int, color: Color) -> void:
	var inner_sq := (radius - thick) * (radius - thick)
	var outer_sq := radius * radius
	var w := img.get_width()
	var h := img.get_height()
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var d_sq := dx * dx + dy * dy
			if d_sq >= inner_sq and d_sq <= outer_sq:
				var px := (cx + dx + w) % w
				var py := clampi(cy + dy, 0, h - 1)
				img.set_pixel(px, py, color)


static func _draw_number_badge(img: Image, cx: int, cy: int, number: int) -> void:
	var glyphs := {
		"0": ["111", "101", "101", "101", "111"],
		"1": ["010", "110", "010", "010", "111"],
		"2": ["111", "001", "111", "100", "111"],
		"3": ["111", "001", "111", "001", "111"],
		"4": ["101", "101", "111", "001", "001"],
		"5": ["111", "100", "111", "001", "111"],
		"6": ["111", "100", "111", "101", "111"],
		"7": ["111", "001", "001", "010", "010"],
		"8": ["111", "101", "111", "101", "111"],
		"9": ["111", "101", "111", "001", "111"],
	}
	var text := str(number)
	var scale := 3 if text.length() == 1 else 2
	var total_w := text.length() * (3 * scale) + (text.length() - 1) * scale
	var start_x := cx - total_w / 2
	var start_y := cy - (5 * scale) / 2
	var ink := Color(0.08, 0.08, 0.10)

	for ci in range(text.length()):
		var rows: Array = glyphs[text[ci]]
		var gx := start_x + ci * (4 * scale)
		for ry in range(5):
			var row_str: String = rows[ry]
			for rx in range(3):
				if row_str[rx] == "1":
					for sy in range(scale):
						for sx in range(scale):
							img.set_pixel(gx + rx * scale + sx, start_y + ry * scale + sy, ink)
