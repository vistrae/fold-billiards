class_name BallTextures
extends RefCounted
## Generates crisp procedural pixel-art billiard ball textures (0-15), felt weave, and walnut grain.
## Used by table_visuals.gd so the project needs zero external image files.

const BALL_COLORS := {
	0: Color(0.98, 0.95, 0.86),
	1: Color(0.98, 0.80, 0.14),
	2: Color(0.14, 0.42, 0.94),
	3: Color(0.92, 0.20, 0.18),
	4: Color(0.54, 0.22, 0.80),
	5: Color(0.98, 0.48, 0.12),
	6: Color(0.12, 0.64, 0.30),
	7: Color(0.64, 0.14, 0.18),
	8: Color(0.11, 0.11, 0.15),
	9: Color(0.98, 0.80, 0.14),
	10: Color(0.14, 0.42, 0.94),
	11: Color(0.92, 0.20, 0.18),
	12: Color(0.54, 0.22, 0.80),
	13: Color(0.98, 0.48, 0.12),
	14: Color(0.12, 0.64, 0.30),
	15: Color(0.64, 0.14, 0.18),
}

const IVORY := Color(0.98, 0.95, 0.86)
const RED_DOT := Color(0.86, 0.16, 0.16)
const INK := Color(0.08, 0.08, 0.12)

static func create_ball_texture(ball_id: int) -> ImageTexture:
	var w := 128
	var h := 64
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	var base: Color = BALL_COLORS.get(ball_id, IVORY)
	var is_stripe := ball_id >= 9

	for y in range(h):
		var v := float(y) / float(h - 1)
		var in_stripe := absf(v - 0.5) < 0.24
		var is_border := is_stripe and absf(absf(v - 0.5) - 0.24) < 0.024
		var row_col := INK if is_border else (base if (not is_stripe or in_stripe) else IVORY)
		for x in range(w):
			img.set_pixel(x, y, row_col)

	if ball_id == 0:
		_draw_disc(img, 32, 32, 5, RED_DOT)
		_draw_disc(img, 96, 32, 5, RED_DOT)
		_draw_disc(img, 64, 11, 4, RED_DOT)
		_draw_disc(img, 64, 53, 4, RED_DOT)
	else:
		_draw_disc(img, 32, 32, 12, IVORY)
		_draw_disc(img, 96, 32, 12, IVORY)
		_draw_ring(img, 32, 32, 12, 1, INK)
		_draw_ring(img, 96, 32, 12, 1, INK)
		_draw_number_badge(img, 32, 32, ball_id)
		_draw_number_badge(img, 96, 32, ball_id)

	return ImageTexture.create_from_image(img)


static func create_felt_texture(pixel_style: bool = true) -> ImageTexture:
	var size := 64 if pixel_style else 256
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4072
	for y in range(size):
		for x in range(size):
			if pixel_style:
				# Crisp woven cloth checker with slight pixel grain
				var weave := 0.016 if ((x + y) % 2 == 0) else -0.014
				var speck := rng.randf_range(-0.010, 0.010)
				var d := weave + speck
				img.set_pixel(x, y, Color(
					clampf(0.055 + d * 0.8, 0.0, 1.0),
					clampf(0.365 + d * 1.25, 0.0, 1.0),
					clampf(0.215 + d * 0.95, 0.0, 1.0)
				))
			else:
				var n := rng.randf_range(-0.025, 0.025)
				img.set_pixel(x, y, Color(
					clampf(0.085 + n, 0.0, 1.0),
					clampf(0.395 + n * 1.3, 0.0, 1.0),
					clampf(0.245 + n, 0.0, 1.0)
				))
	return ImageTexture.create_from_image(img)


static func create_wood_texture() -> ImageTexture:
	var w := 64
	var h := 64
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	for y in range(h):
		var stripe := sin(float(y) * 0.45) * 0.032 + rng.randf_range(-0.015, 0.015)
		for x in range(w):
			var wave := sin(float(x) * 0.14 + float(y) * 0.08) * 0.018
			var plank := -0.035 if (y % 16 == 0) else 0.0
			var v := stripe + wave + plank
			img.set_pixel(x, y, Color(
				clampf(0.30 + v * 1.2, 0.0, 1.0),
				clampf(0.16 + v * 0.75, 0.0, 1.0),
				clampf(0.09 + v * 0.45, 0.0, 1.0)
			))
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
	var scale := 2 if text.length() == 1 else 1
	var total_w := text.length() * (3 * scale) + (text.length() - 1) * scale
	var start_x := cx - total_w / 2
	var start_y := cy - (5 * scale) / 2

	for ci in range(text.length()):
		var rows: Array = glyphs[text[ci]]
		var gx := start_x + ci * (4 * scale)
		for ry in range(5):
			var row_str: String = rows[ry]
			for rx in range(3):
				if row_str[rx] == "1":
					for sy in range(scale):
						for sx in range(scale):
							img.set_pixel(gx + rx * scale + sx, start_y + ry * scale + sy, INK)
