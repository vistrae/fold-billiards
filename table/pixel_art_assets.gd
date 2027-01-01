class_name PixelArtAssets
extends RefCounted
## Generates crisp hand-pixelled 2D textures matching the reference billiard aesthetic.
## Produces the table canvas (felt, beveled cushions, wood rails, brass pockets), cue, and 8-badge.

const PPM := 260.0 # Pixels per meter: 1.12m felt = 292px wide (exact 3x integer on 1080px phone!)

const INK := Color(0.09, 0.055, 0.04)
const INK_SOFT := Color(0.16, 0.09, 0.06)

const FELT_MID := Color(0.115, 0.495, 0.275)
const FELT_EDGE := Color(0.085, 0.375, 0.205)
const FELT_SHADOW := Color(0.045, 0.245, 0.130)
const FELT_CHALK := Color(0.76, 0.89, 0.78, 0.58)

const CUSH_HI := Color(0.24, 0.70, 0.37)
const CUSH_MID := Color(0.12, 0.54, 0.28)
const CUSH_DK := Color(0.06, 0.33, 0.17)

const WOOD_HI := Color(0.73, 0.40, 0.20)
const WOOD_MID := Color(0.56, 0.27, 0.12)
const WOOD_DK := Color(0.39, 0.17, 0.075)
const WOOD_DEEP := Color(0.24, 0.10, 0.045)

const GOLD_HI := Color(0.99, 0.85, 0.40)
const GOLD_MID := Color(0.88, 0.59, 0.17)
const GOLD_DK := Color(0.55, 0.30, 0.07)


static func build_table_pack(cfg: TableConfig) -> Dictionary:
	var felt_w := int(round(cfg.play_width * PPM))
	var felt_h := int(round(cfg.play_length * PPM))
	var cush_t := 9
	var rail_t := 22
	var margin := cush_t + rail_t + 3
	var w := felt_w + margin * 2
	var h := felt_h + margin * 2

	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var felt_rect := Rect2i(margin, margin, felt_w, felt_h)
	var inner_rect := Rect2i(margin - cush_t, margin - cush_t, felt_w + cush_t * 2, felt_h + cush_t * 2)
	var outer_rect := Rect2i(0, 0, w, h)

	_draw_wood_frame(img, outer_rect, inner_rect)
	_draw_cushions(img, inner_rect, felt_rect)
	_draw_felt(img, felt_rect, cfg)
	_draw_diamonds(img, outer_rect, felt_rect, cfg)
	_draw_pockets(img, felt_rect, outer_rect, cfg)
	_round_outer_corners(img, w, h, 8)

	return {
		"texture": ImageTexture.create_from_image(img),
		"width": w,
		"height": h,
		"felt_rect": felt_rect,
		"ppm": PPM,
	}


static func _draw_wood_frame(img: Image, outer: Rect2i, inner: Rect2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	for y in range(outer.position.y, outer.end.y):
		var grain_y := sin(float(y) * 0.42) * 0.045 + rng.randf_range(-0.015, 0.015)
		for x in range(outer.position.x, outer.end.x):
			if inner.has_point(Vector2i(x, y)):
				continue
			var d_left := x - outer.position.x
			var d_right := outer.end.x - 1 - x
			var d_top := y - outer.position.y
			var d_bot := outer.end.y - 1 - y
			var d_edge := mini(mini(d_left, d_right), mini(d_top, d_bot))

			var dx_in := maxi(0, maxi(inner.position.x - x, x - (inner.end.x - 1)))
			var dy_in := maxi(0, maxi(inner.position.y - y, y - (inner.end.y - 1)))
			var d_in := maxi(dx_in, dy_in)

			var col := WOOD_MID
			if d_edge == 0:
				col = INK
			elif d_in <= 1:
				col = INK
			elif d_in == 2:
				col = WOOD_DEEP
			elif d_edge <= 2:
				col = WOOD_HI if (d_top <= 2 or d_left <= 2) else WOOD_DEEP
			elif d_edge <= 4:
				col = WOOD_HI if (d_top <= 4 or d_left <= 4) else WOOD_DK
			else:
				var grain_x := sin(float(x) * 0.35 + float(y) * 0.09) * 0.03
				var is_side := (y >= inner.position.y and y < inner.end.y)
				var g := (grain_x if is_side else grain_y) + rng.randf_range(-0.012, 0.012)
				col = Color(
					clampf(WOOD_MID.r + g * 1.3, 0.0, 1.0),
					clampf(WOOD_MID.g + g * 0.85, 0.0, 1.0),
					clampf(WOOD_MID.b + g * 0.5, 0.0, 1.0),
					1.0
				)
				if (d_right < 8 or d_bot < 8) and d_edge > 4:
					col = col.darkened(0.16)
				# Subtle wood groove seam framing the rails
				if d_edge == 10 or d_edge == 11:
					col = col.darkened(0.10)
			img.set_pixel(x, y, col)


static func _draw_cushions(img: Image, inner: Rect2i, felt: Rect2i) -> void:
	for y in range(inner.position.y, inner.end.y):
		for x in range(inner.position.x, inner.end.x):
			if felt.has_point(Vector2i(x, y)):
				continue
			var d_left := x - felt.position.x
			var d_right := felt.end.x - 1 - x
			var d_top := y - felt.position.y
			var d_bot := felt.end.y - 1 - y
			var dist_out := maxi(maxi(-d_left, d_right - (felt.size.x - 1)), maxi(-d_top, d_bot - (felt.size.y - 1)))

			var col := CUSH_MID
			if dist_out == 1:
				col = INK
			elif dist_out == 2:
				col = CUSH_HI if (d_top < 0 or d_left < 0) else CUSH_DK
			elif dist_out <= 4:
				col = CUSH_HI if (d_top < 0 or d_left < 0) else CUSH_MID
			elif dist_out >= 8:
				col = CUSH_DK
			else:
				col = CUSH_MID
			img.set_pixel(x, y, col)


static func _draw_felt(img: Image, felt: Rect2i, cfg: TableConfig) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4072
	var cx := float(felt.position.x) + float(felt.size.x) * 0.5
	var cy := float(felt.position.y) + float(felt.size.y) * 0.5
	var rx := float(felt.size.x) * 0.5
	var ry := float(felt.size.y) * 0.5

	for y in range(felt.position.y, felt.end.y):
		for x in range(felt.position.x, felt.end.x):
			var d_edge := mini(
				mini(x - felt.position.x, felt.end.x - 1 - x),
				mini(y - felt.position.y, felt.end.y - 1 - y)
			)
			var vx := (float(x) - cx) / rx
			var vy := (float(y) - cy) / ry
			var vign := clampf(sqrt(vx * vx * 0.7 + vy * vy * 0.35), 0.0, 1.0)
			var col := FELT_MID.lerp(FELT_EDGE, vign * 0.55)
			var n := rng.randf_range(-0.012, 0.012)
			col = Color(clampf(col.r + n, 0.0, 1.0), clampf(col.g + n * 1.2, 0.0, 1.0), clampf(col.b + n, 0.0, 1.0))

			# Soft inner drop shadow cast by raised cushions onto emerald felt
			if d_edge < 2:
				col = FELT_SHADOW
			elif d_edge < 5:
				col = col.lerp(FELT_SHADOW, 0.52)
			elif d_edge < 9:
				col = col.lerp(FELT_SHADOW, 0.22)
			img.set_pixel(x, y, col)

	# Pale chalk head-string line with 2 subtle vertical tick marks + foot spot
	var head_y := felt.position.y + int(round(float(felt.size.y) * (1.0 - cfg.head_string_ratio)))
	for x in range(felt.position.x + 2, felt.end.x - 2):
		var c := img.get_pixel(x, head_y).lerp(Color(FELT_CHALK.r, FELT_CHALK.g, FELT_CHALK.b), FELT_CHALK.a)
		img.set_pixel(x, head_y, c)
	for tx in [felt.position.x + int(felt.size.x * 0.25), felt.position.x + int(felt.size.x * 0.75)]:
		for dy in range(-3, 4):
			var py := clampi(head_y + dy, felt.position.y, felt.end.y - 1)
			img.set_pixel(tx, py, img.get_pixel(tx, py).lerp(Color(FELT_CHALK.r, FELT_CHALK.g, FELT_CHALK.b), 0.75))

	var foot_y := felt.position.y + int(round(float(felt.size.y) * cfg.foot_spot_ratio))
	var foot_x := felt.position.x + felt.size.x / 2
	_plot_disc(img, foot_x, foot_y, 2, Color(0.84, 0.94, 0.84))


static func _draw_diamonds(img: Image, _outer: Rect2i, felt: Rect2i, cfg: TableConfig) -> void:
	var left_x := felt.position.x - 20
	var right_x := felt.end.x + 19
	for i in range(-3, 4):
		if i == 0:
			continue
		var y := felt.position.y + int(round(float(felt.size.y) * (0.5 + float(i) * 0.125)))
		_plot_diamond_sight(img, left_x, y)
		_plot_diamond_sight(img, right_x, y)
	var top_y := felt.position.y - 20
	var bot_y := felt.end.y + 19
	for j in [-1, 0, 1]:
		var x := felt.position.x + int(round(float(felt.size.x) * (0.5 + float(j) * 0.25)))
		_plot_diamond_sight(img, x, top_y)
		_plot_diamond_sight(img, x, bot_y)


static func _plot_diamond_sight(img: Image, cx: int, cy: int) -> void:
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var col := GOLD_MID
			if abs(dx) == 3 or abs(dy) == 3:
				col = INK
			elif dx <= 0 and dy <= 0:
				col = GOLD_HI
			elif dx >= 1 or dy >= 1:
				col = GOLD_DK
			img.set_pixel(cx + dx, cy + dy, col)


static func _draw_pockets(img: Image, felt: Rect2i, _outer: Rect2i, cfg: TableConfig) -> void:
	var center_x := float(felt.position.x) + float(felt.size.x) * 0.5
	var center_y := float(felt.position.y) + float(felt.size.y) * 0.5
	for pocket in cfg.pocket_positions():
		var p: Vector2 = pocket["pos"]
		var r_px := int(round(float(pocket["radius"]) * PPM))
		var px := int(round(center_x + p.x * PPM))
		var py := int(round(center_y + p.y * PPM))
		var is_side := absf(p.y) < 0.05

		# Beveled gold pocket collar tucked snugly into corners & rails
		var outer_r := r_px + (4 if is_side else 5)
		var inner_r := maxi(9, r_px - 2)
		for dy in range(-outer_r - 1, outer_r + 2):
			for dx in range(-outer_r - 1, outer_r + 2):
				var ix := px + dx
				var iy := py + dy
				if ix < 1 or iy < 1 or ix >= img.get_width() - 1 or iy >= img.get_height() - 1:
					continue
				if is_side:
					var side_dir := -1.0 if p.x < 0.0 else 1.0
					if float(dx) * side_dir < -2.0:
						continue
				var dist := sqrt(float(dx * dx + dy * dy))
				if dist <= float(inner_r):
					img.set_pixel(ix, iy, Color(0.03, 0.025, 0.03, 1.0))
				elif dist <= float(outer_r) + 0.5:
					var col := GOLD_MID
					if dist >= float(outer_r) - 0.5 or dist <= float(inner_r) + 1.0:
						col = INK
					elif dx + dy < -2:
						col = GOLD_HI
					elif dx + dy > 4:
						col = GOLD_DK
					img.set_pixel(ix, iy, col)


static func _round_outer_corners(img: Image, w: int, h: int, rad: int) -> void:
	for y in range(rad):
		for x in range(rad):
			var d := sqrt(float((rad - x) * (rad - x) + (rad - y) * (rad - y)))
			if d > float(rad) + 0.3:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				img.set_pixel(w - 1 - x, y, Color(0, 0, 0, 0))
				img.set_pixel(x, h - 1 - y, Color(0, 0, 0, 0))
				img.set_pixel(w - 1 - x, h - 1 - y, Color(0, 0, 0, 0))
			elif d > float(rad) - 1.1:
				img.set_pixel(x, y, INK)
				img.set_pixel(w - 1 - x, y, INK)
				img.set_pixel(x, h - 1 - y, INK)
				img.set_pixel(w - 1 - x, h - 1 - y, INK)


static func _plot_disc(img: Image, cx: int, cy: int, radius: int, color: Color) -> void:
	var r2 := radius * radius
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy <= r2:
				img.set_pixel(cx + dx, cy + dy, color)


static func build_cue_texture() -> ImageTexture:
	# Horizontal pixel-art cue stick pointing LEFT (tip at x=0, bumper at x=w-1)
	var w := 196
	var h := 13
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cy := 6.0

	var tip_blue := Color(0.24, 0.68, 0.96)
	var ferrule := Color(0.95, 0.92, 0.85)
	var maple_hi := Color(0.98, 0.84, 0.56)
	var maple_mid := Color(0.88, 0.64, 0.34)
	var maple_dk := Color(0.66, 0.42, 0.18)
	var wrap_hi := Color(0.45, 0.24, 0.18)
	var wrap_dk := Color(0.24, 0.11, 0.08)

	for x in range(w):
		var half_t := lerpf(2.2, 4.8, float(x) / float(w - 1))
		var top_y := int(floor(cy - half_t))
		var bot_y := int(ceil(cy + half_t))
		for y in range(maxi(0, top_y), mini(h, bot_y + 1)):
			var is_border := (x == 0 or x == w - 1 or y == top_y or y == bot_y)
			if is_border:
				img.set_pixel(x, y, INK)
				continue
			var shade := float(y - top_y) / maxf(1.0, float(bot_y - top_y))
			var col: Color
			if x < 5:
				col = tip_blue if shade < 0.7 else tip_blue.darkened(0.28)
			elif x < 10:
				col = ferrule if shade < 0.7 else ferrule.darkened(0.18)
			elif x < 98:
				col = maple_hi if shade < 0.36 else (maple_mid if shade < 0.72 else maple_dk)
			elif x < 108:
				col = GOLD_HI if shade < 0.45 else (GOLD_MID if shade < 0.75 else GOLD_DK)
				if x == 102 or x == 103:
					col = INK_SOFT
			elif x < 182:
				var rib := (x % 2 == 0)
				col = (wrap_hi if shade < 0.45 else wrap_dk)
				if rib:
					col = col.darkened(0.14)
			elif x < 190:
				col = WOOD_MID if shade < 0.5 else WOOD_DK
			else:
				col = GOLD_HI if shade < 0.45 else (GOLD_MID if shade < 0.78 else GOLD_DK)
			img.set_pixel(x, y, col)

	return ImageTexture.create_from_image(img)


static func build_eight_badge_texture() -> ImageTexture:
	# 9x9 white circle carrying crisp centered 3x5 pixel "8"
	var s := 9
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	var rows := [
		"111",
		"101",
		"111",
		"101",
		"111",
	]
	for ry in range(5):
		var row_str: String = rows[ry]
		for rx in range(3):
			if row_str[rx] == "1":
				img.set_pixel(3 + rx, 2 + ry, Color.BLACK)
	return ImageTexture.create_from_image(img)


static func build_shadow_texture(size: int = 16) -> ImageTexture:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - c) / (c * 0.85)
			var dy := (float(y) + 0.5 - c) / (c * 0.85)
			var d := dx * dx + dy * dy
			if d < 0.55:
				img.set_pixel(x, y, Color(0.02, 0.08, 0.04, 0.46))
			elif d < 0.92:
				img.set_pixel(x, y, Color(0.02, 0.08, 0.04, 0.24))
	return ImageTexture.create_from_image(img)
