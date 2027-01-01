class_name PixelTableView
extends Node2D
## Crisp top-down hand-pixelled 2D billiard renderer matching the reference art style.
## Shares MatchState & BilliardsPhysics identically with the 3D view; used by main.gd.

const BALL_SHADER := preload("res://shaders/pixel_ball.gdshader")

var config: TableConfig
var _ppm: float = PixelArtAssets.PPM
var _table_w: float = 360.0
var _table_h: float = 650.0
var _zoom_cue: bool = false

var _bg_rect: ColorRect
var _table_shadow: ColorRect
var _table_root: Node2D
var _table_sprite: Sprite2D
var _aim_layer: Node2D
var _shadow_root: Node2D
var _ball_root: Node2D
var _cue_sprite: Sprite2D

var _white_tex: ImageTexture
var _eight_badge_tex: ImageTexture
var _shadow_tex: ImageTexture
var _ball_sprites: Dictionary = {}
var _shadow_sprites: Dictionary = {}

# Cached state for custom crisp dashed aim drawing
var _draw_aim: bool = false
var _aim_pred: Dictionary = {}
var _aim_invalid: bool = false


func setup(cfg: TableConfig) -> void:
	config = cfg
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var pack := PixelArtAssets.build_table_pack(cfg)
	_ppm = float(pack["ppm"])
	_table_w = float(pack["width"])
	_table_h = float(pack["height"])

	var white_img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	white_img.fill(Color.WHITE)
	_white_tex = ImageTexture.create_from_image(white_img)
	_eight_badge_tex = PixelArtAssets.build_eight_badge_texture()
	_shadow_tex = PixelArtAssets.build_shadow_texture(16)

	_bg_rect = ColorRect.new()
	_bg_rect.color = Color(0.115, 0.038, 0.092)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_rect)

	_table_root = Node2D.new()
	_table_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_table_root)

	_table_shadow = ColorRect.new()
	_table_shadow.color = Color(0.03, 0.02, 0.025, 0.55)
	_table_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table_shadow.position = Vector2(-_table_w * 0.5 + 8.0, -_table_h * 0.5 + 10.0)
	_table_shadow.size = Vector2(_table_w, _table_h)
	_table_root.add_child(_table_shadow)

	_table_sprite = Sprite2D.new()
	_table_sprite.texture = pack["texture"]
	_table_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_table_root.add_child(_table_sprite)

	_aim_layer = _AimCanvas.new(self)
	_aim_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_table_root.add_child(_aim_layer)

	_shadow_root = Node2D.new()
	_shadow_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_table_root.add_child(_shadow_root)

	_ball_root = Node2D.new()
	_ball_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_table_root.add_child(_ball_root)

	_cue_sprite = Sprite2D.new()
	_cue_sprite.texture = PixelArtAssets.build_cue_texture()
	_cue_sprite.centered = false
	_cue_sprite.offset = Vector2(0.0, -6.5)
	_cue_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_table_root.add_child(_cue_sprite)


func set_zoom_cue(zoom: bool) -> void:
	_zoom_cue = zoom


func update_view(
	state: MatchState,
	show_aim: bool,
	pull_power: float,
	placement_valid: bool,
	vp_size: Vector2
) -> void:
	_bg_rect.position = Vector2.ZERO
	_bg_rect.size = vp_size
	_fit_table_transform(state, vp_size)
	_sync_balls(state)
	_update_aim_and_cue(state, show_aim, pull_power, placement_valid)


func _fit_table_transform(state: MatchState, vp_size: Vector2) -> void:
	var posture := FoldLayout.classify(vp_size)
	var is_land := (posture == FoldLayout.Posture.LANDSCAPE)
	var rot := -PI * 0.5 if is_land else 0.0

	var avail_w := vp_size.x - (136.0 if posture == FoldLayout.Posture.COVER else (300.0 if is_land else 340.0))
	var avail_h := vp_size.y - (285.0 if posture == FoldLayout.Posture.COVER else (130.0 if is_land else 175.0))
	var eff_w := _table_h if is_land else _table_w
	var eff_h := _table_w if is_land else _table_h
	var fit_scale := minf(avail_w / eff_w, avail_h / eff_h)

	var target_pos := Vector2(vp_size.x * 0.5, vp_size.y * 0.5)
	if posture == FoldLayout.Posture.COVER:
		target_pos.y = vp_size.y * 0.5 - 64.0
		target_pos.x = vp_size.x * 0.5 - 8.0
	elif is_land:
		target_pos.y = vp_size.y * 0.5 - 30.0
		target_pos.x = vp_size.x * 0.5 + 8.0
	elif posture == FoldLayout.Posture.UNFOLDED:
		target_pos.y = vp_size.y * 0.5 - 42.0
		target_pos.x = vp_size.x * 0.5 - 6.0

	var cue := state.get_ball(0)
	if _zoom_cue and not cue.is_empty() and not cue["pocketed"]:
		fit_scale *= 1.65
		var c_local := (cue["pos"] as Vector2) * _ppm
		var rotated := c_local.rotated(rot) * fit_scale
		target_pos -= rotated * 0.68

	_table_root.rotation = rot
	_table_root.scale = Vector2.ONE * fit_scale
	_table_root.position = target_pos


func screen_to_felt(screen_pos: Vector2) -> Vector2:
	var local_px := _table_root.to_local(screen_pos)
	return local_px / _ppm


func _sync_balls(state: MatchState) -> void:
	var seen := {}
	var ball_px := config.ball_radius * 2.0 * _ppm
	var sprite_scale := (ball_px + 1.4) / 16.0

	for ball in state.balls:
		var bid: int = ball["id"]
		seen[bid] = true
		var sp: Sprite2D = _ball_sprites.get(bid)
		var sh: Sprite2D = _shadow_sprites.get(bid)
		if sp == null:
			sp = _create_ball_sprite(bid)
			_ball_sprites[bid] = sp
			sh = Sprite2D.new()
			sh.texture = _shadow_tex
			sh.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_shadow_root.add_child(sh)
			_shadow_sprites[bid] = sh

		if ball["pocketed"]:
			var t: float = ball["drop_t"]
			if t >= 1.0:
				sp.visible = false
				sh.visible = false
				continue
			sp.visible = true
			sh.visible = false
			var p2: Vector2 = ball["pocket_pos"] * _ppm
			sp.position = p2
			sp.scale = Vector2.ONE * sprite_scale * maxf(0.12, 1.0 - t * 0.55)
			sp.modulate.a = 1.0 - t * 0.85
		else:
			sp.visible = true
			sh.visible = true
			sp.modulate.a = 1.0
			var pos_px: Vector2 = (ball["pos"] as Vector2) * _ppm
			sp.position = pos_px
			sp.scale = Vector2.ONE * sprite_scale
			sh.position = pos_px + Vector2(2.0, 2.5)
			sh.scale = Vector2.ONE * (sprite_scale * 1.04)
			var mat := sp.material as ShaderMaterial
			var b := Basis(ball["quat"] as Quaternion)
			mat.set_shader_parameter("rot_x", b.x)
			mat.set_shader_parameter("rot_y", b.y)
			mat.set_shader_parameter("rot_z", b.z)

	for bid in _ball_sprites.keys():
		if not seen.has(bid):
			(_ball_sprites[bid] as Node2D).queue_free()
			(_shadow_sprites[bid] as Node2D).queue_free()
			_ball_sprites.erase(bid)
			_shadow_sprites.erase(bid)


func _create_ball_sprite(ball_id: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = _white_tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = BALL_SHADER
	mat.set_shader_parameter("base_color", BallTextures.BALL_COLORS.get(ball_id, Color.WHITE))
	mat.set_shader_parameter("is_stripe", ball_id >= 9)
	mat.set_shader_parameter("is_cue", ball_id == 0)
	mat.set_shader_parameter("ball_id", ball_id)
	mat.set_shader_parameter("sprite_px", 16.0)
	mat.set_shader_parameter("badge_tex", _eight_badge_tex)
	sp.material = mat
	_ball_root.add_child(sp)
	return sp


func _update_aim_and_cue(
	state: MatchState,
	show_aim: bool,
	pull_power: float,
	placement_valid: bool
) -> void:
	var cue := state.get_ball(0)
	if not show_aim or cue.is_empty() or cue["pocketed"]:
		_cue_sprite.visible = false
		_draw_aim = false
		_aim_layer.queue_redraw()
		return

	var c_px: Vector2 = (cue["pos"] as Vector2) * _ppm
	var aim_dir := Vector2(cos(state.aim_angle), sin(state.aim_angle))
	var pullback_px := 10.0 + pull_power * 62.0
	var side_offset := Vector2(-aim_dir.y, aim_dir.x) * (state.spin.x * config.ball_radius * _ppm * 0.45)

	_cue_sprite.visible = true
	_cue_sprite.position = c_px - aim_dir * pullback_px + side_offset
	_cue_sprite.rotation = state.aim_angle + PI

	_aim_pred = BilliardsPhysics.predict_shot(state.balls, config, state.aim_angle)
	_draw_aim = not _aim_pred.is_empty()
	_aim_invalid = state.ball_in_hand and not placement_valid
	_aim_layer.queue_redraw()


class _AimCanvas extends Node2D:
	var owner_view: PixelTableView

	func _init(v: PixelTableView) -> void:
		owner_view = v

	func _draw() -> void:
		if not owner_view._draw_aim:
			return
		var pred := owner_view._aim_pred
		var ppm := owner_view._ppm
		var origin: Vector2 = (pred["origin"] as Vector2) * ppm
		var ghost: Vector2 = (pred["ghost"] as Vector2) * ppm
		var r_px: float = owner_view.config.ball_radius * ppm

		_draw_dashed(origin, ghost, 6.0, 5.0, 2.0, Color(0.95, 0.98, 0.88, 0.85))
		var ring_col := Color(0.98, 0.28, 0.24, 0.88) if owner_view._aim_invalid else Color(0.96, 0.98, 0.92, 0.72)
		draw_arc(ghost, r_px, 0.0, TAU, 20, ring_col, 1.5)

		if int(pred["hit_ball_id"]) != -1:
			var obj_p: Vector2 = (pred["object_pos"] as Vector2) * ppm
			var obj_d: Vector2 = pred["object_dir"]
			_draw_dashed(obj_p, obj_p + obj_d * 68.0, 5.0, 4.0, 2.0, Color(1.0, 0.88, 0.34, 0.92))
			var cue_d: Vector2 = pred["cue_deflect"]
			if cue_d.length_squared() > 0.01:
				_draw_dashed(ghost, ghost + cue_d * 42.0, 4.0, 4.0, 1.5, Color(0.68, 0.92, 1.0, 0.76))

	func _draw_dashed(
		a: Vector2,
		b: Vector2,
		dash_len: float,
		gap_len: float,
		width: float,
		color: Color
	) -> void:
		var ab := b - a
		var total := ab.length()
		if total < 2.0:
			return
		var dir := ab / total
		var d := 8.0
		while d < total - 2.0:
			var seg_end := minf(d + dash_len, total)
			draw_line(a + dir * d, a + dir * seg_end, color, width)
			d += dash_len + gap_len
