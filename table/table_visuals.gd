class_name TableVisuals
extends Node3D
## Builds the stylized 3D billiard table, rolling numbered balls, cue stick, and quad aim guide.
## Supports both crisp pixel-art toon+outline styling and smooth PBR styling; used by main.gd.

const OUTLINE_SHADER := preload("res://shaders/ball_outline.gdshader")

@export var config: TableConfig

@onready var geometry_root: Node3D = $GeometryRoot
@onready var balls_root: Node3D = $BallsRoot
@onready var aim_guide: MeshInstance3D = $AimGuide
@onready var cue_pivot: Node3D = $CuePivot

var _pixel_style: bool = true
var _ball_nodes: Dictionary = {}
var _ball_textures: Dictionary = {}
var _ball_mesh: SphereMesh
var _outline_mat: ShaderMaterial
var _felt_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _cushion_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _ghost_mesh: MeshInstance3D
var _aim_im: ImmediateMesh
var _aim_mat: StandardMaterial3D
var _cue_stick: Node3D


func setup(cfg: TableConfig, pixel_style: bool = true) -> void:
	config = cfg
	_pixel_style = pixel_style
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = OUTLINE_SHADER
	_build_table_geometry()
	_build_cue_stick()
	_build_aim_visuals()
	_ball_mesh = SphereMesh.new()
	_ball_mesh.radius = config.ball_radius
	_ball_mesh.height = config.ball_radius * 2.0
	_ball_mesh.radial_segments = 24
	_ball_mesh.rings = 16


func set_pixel_style(enabled: bool) -> void:
	_pixel_style = enabled
	_apply_table_material_style()
	for bid in _ball_nodes.keys():
		var inst := _ball_nodes[bid] as MeshInstance3D
		if inst != null and inst.material_override is StandardMaterial3D:
			_configure_ball_material(inst.material_override as StandardMaterial3D)


func _apply_table_material_style() -> void:
	if _felt_mat != null:
		_felt_mat.albedo_texture = BallTextures.create_felt_texture(_pixel_style)
		_felt_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if _pixel_style else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_felt_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON if _pixel_style else BaseMaterial3D.DIFFUSE_BURLEY
		_felt_mat.uv1_scale = Vector3(4.0, 8.0, 1.0) if _pixel_style else Vector3(3.0, 6.0, 1.0)
	if _wood_mat != null:
		_wood_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if _pixel_style else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_wood_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON if _pixel_style else BaseMaterial3D.DIFFUSE_BURLEY
	if _cushion_mat != null:
		_cushion_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON if _pixel_style else BaseMaterial3D.DIFFUSE_BURLEY
	if _brass_mat != null:
		_brass_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON if _pixel_style else BaseMaterial3D.DIFFUSE_BURLEY
		_brass_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON if _pixel_style else BaseMaterial3D.SPECULAR_SCHLICK_GGX


func _build_table_geometry() -> void:
	for child in geometry_root.get_children():
		child.queue_free()

	var hw := config.half_width()
	var hl := config.half_length()
	_felt_mat = StandardMaterial3D.new()
	_felt_mat.roughness = 0.92

	_wood_mat = StandardMaterial3D.new()
	_wood_mat.albedo_texture = BallTextures.create_wood_texture()
	_wood_mat.uv1_scale = Vector3(2.0, 4.0, 1.0)
	_wood_mat.roughness = 0.42

	_cushion_mat = StandardMaterial3D.new()
	_cushion_mat.albedo_color = Color(0.05, 0.34, 0.21)
	_cushion_mat.roughness = 0.85

	_brass_mat = StandardMaterial3D.new()
	_brass_mat.albedo_color = Color(0.90, 0.72, 0.30)
	_brass_mat.metallic = 0.72
	_brass_mat.roughness = 0.28

	_apply_table_material_style()

	var pocket_mat := StandardMaterial3D.new()
	pocket_mat.albedo_color = Color(0.02, 0.02, 0.03)
	pocket_mat.roughness = 1.0

	var apron_mat := StandardMaterial3D.new()
	apron_mat.albedo_color = Color(0.14, 0.08, 0.06)
	apron_mat.roughness = 0.52

	_add_box(Vector3(config.play_width + 0.08, 0.06, config.play_length + 0.08),
		Vector3(0, config.felt_y - 0.03, 0), _felt_mat)
	_add_box(Vector3(config.play_width + 0.24, 0.16, config.play_length + 0.24),
		Vector3(0, config.felt_y - 0.14, 0), apron_mat)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.055, 0.048, 0.055)
	floor_mat.roughness = 0.95
	_add_box(Vector3(8.0, 0.04, 8.0), Vector3(0, -0.82, 0), floor_mat)

	var rw := 0.105
	var rh := config.rail_height + 0.022
	var cw := 0.042
	var rail_y := config.felt_y + rh * 0.5 - 0.015
	var cush_y := config.felt_y + config.rail_height * 0.5
	var side_seg := hl - 0.095

	_add_box(Vector3(rw, rh, config.play_length + rw * 2.0 + 0.03),
		Vector3(-hw - rw * 0.5 - cw * 0.4, rail_y, 0), _wood_mat)
	_add_box(Vector3(rw, rh, config.play_length + rw * 2.0 + 0.03),
		Vector3(hw + rw * 0.5 + cw * 0.4, rail_y, 0), _wood_mat)
	_add_box(Vector3(config.play_width + cw * 0.8, rh, rw),
		Vector3(0, rail_y, -hl - rw * 0.5 - cw * 0.4), _wood_mat)
	_add_box(Vector3(config.play_width + cw * 0.8, rh, rw),
		Vector3(0, rail_y, hl + rw * 0.5 + cw * 0.4), _wood_mat)

	_add_box(Vector3(cw, config.rail_height, side_seg),
		Vector3(-hw - cw * 0.5, cush_y, -hl * 0.5 - 0.012), _cushion_mat)
	_add_box(Vector3(cw, config.rail_height, side_seg),
		Vector3(-hw - cw * 0.5, cush_y, hl * 0.5 + 0.012), _cushion_mat)
	_add_box(Vector3(cw, config.rail_height, side_seg),
		Vector3(hw + cw * 0.5, cush_y, -hl * 0.5 - 0.012), _cushion_mat)
	_add_box(Vector3(cw, config.rail_height, side_seg),
		Vector3(hw + cw * 0.5, cush_y, hl * 0.5 + 0.012), _cushion_mat)
	var end_seg := config.play_width - 0.145
	_add_box(Vector3(end_seg, config.rail_height, cw), Vector3(0, cush_y, -hl - cw * 0.5), _cushion_mat)
	_add_box(Vector3(end_seg, config.rail_height, cw), Vector3(0, cush_y, hl + cw * 0.5), _cushion_mat)

	for i in range(-3, 4):
		if i == 0:
			continue
		var z := (float(i) / 4.0) * hl
		_add_box(Vector3(0.020, 0.008, 0.020),
			Vector3(-hw - rw * 0.52 - cw * 0.4, config.felt_y + rh - 0.014, z), _brass_mat)
		_add_box(Vector3(0.020, 0.008, 0.020),
			Vector3(hw + rw * 0.52 + cw * 0.4, config.felt_y + rh - 0.014, z), _brass_mat)

	for pocket in config.pocket_positions():
		var p: Vector2 = pocket["pos"]
		var r: float = pocket["radius"]
		var well := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r * 0.96
		cyl.bottom_radius = r * 0.85
		cyl.height = 0.03
		cyl.radial_segments = 16
		well.mesh = cyl
		well.material_override = pocket_mat
		well.position = Vector3(p.x, config.felt_y - 0.012, p.y)
		geometry_root.add_child(well)

		var collar := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = r * 0.90
		ring.outer_radius = r * 1.15
		ring.rings = 16
		ring.ring_segments = 8
		collar.mesh = ring
		collar.material_override = _brass_mat
		collar.position = Vector3(p.x, config.felt_y + config.rail_height - 0.012, p.y)
		geometry_root.add_child(collar)

	var chalk_mat := StandardMaterial3D.new()
	chalk_mat.albedo_color = Color(0.88, 0.96, 0.88, 0.52)
	chalk_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var head_z := hl * (1.0 - config.head_string_ratio * 2.0)
	_add_box(Vector3(config.play_width - 0.04, 0.002, 0.008), Vector3(0, config.felt_y + 0.001, head_z), chalk_mat)
	var foot_z := -hl * (1.0 - config.foot_spot_ratio * 2.0)
	_add_box(Vector3(0.024, 0.002, 0.024), Vector3(0, config.felt_y + 0.001, foot_z), chalk_mat)


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	geometry_root.add_child(inst)


func _build_cue_stick() -> void:
	for child in cue_pivot.get_children():
		child.queue_free()
	_cue_stick = Node3D.new()
	cue_pivot.add_child(_cue_stick)

	var maple := StandardMaterial3D.new()
	maple.albedo_color = Color(0.90, 0.74, 0.46)
	maple.roughness = 0.28
	maple.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON

	var butt_mat := StandardMaterial3D.new()
	butt_mat.albedo_color = Color(0.20, 0.11, 0.08)
	butt_mat.roughness = 0.30
	butt_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON

	var tip_mat := StandardMaterial3D.new()
	tip_mat.albedo_color = Color(0.26, 0.64, 0.96)
	tip_mat.roughness = 0.85

	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.007
	cyl.bottom_radius = 0.0115
	cyl.height = 0.72
	shaft.mesh = cyl
	shaft.material_override = maple
	shaft.rotation_degrees = Vector3(90, 0, 0)
	shaft.position = Vector3(0, 0, 0.40)
	_cue_stick.add_child(shaft)

	var butt := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.0115
	bcyl.bottom_radius = 0.0165
	bcyl.height = 0.62
	butt.mesh = bcyl
	butt.material_override = butt_mat
	butt.rotation_degrees = Vector3(90, 0, 0)
	butt.position = Vector3(0, 0, 1.07)
	_cue_stick.add_child(butt)

	var tip := MeshInstance3D.new()
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = 0.0068
	tcyl.bottom_radius = 0.007
	tcyl.height = 0.018
	tip.mesh = tcyl
	tip.material_override = tip_mat
	tip.rotation_degrees = Vector3(90, 0, 0)
	tip.position = Vector3(0, 0, 0.036)
	_cue_stick.add_child(tip)

	_cue_stick.rotation_degrees = Vector3(-7.0, 0, 0)


func _build_aim_visuals() -> void:
	_aim_im = ImmediateMesh.new()
	_aim_mat = StandardMaterial3D.new()
	_aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aim_mat.vertex_color_use_as_albedo = true
	_aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aim_guide.mesh = _aim_im
	aim_guide.material_override = _aim_mat

	_ghost_mesh = MeshInstance3D.new()
	var g_sph := SphereMesh.new()
	g_sph.radius = config.ball_radius * 0.98
	g_sph.height = config.ball_radius * 1.96
	_ghost_mesh.mesh = g_sph
	var g_mat := StandardMaterial3D.new()
	g_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.36)
	g_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mesh.material_override = g_mat
	add_child(_ghost_mesh)


func sync_balls(state: MatchState) -> void:
	var seen := {}
	for ball in state.balls:
		var bid: int = ball["id"]
		seen[bid] = true
		var node: MeshInstance3D = _ball_nodes.get(bid)
		if node == null:
			node = _create_ball_node(bid)
			_ball_nodes[bid] = node
		if ball["pocketed"]:
			var t: float = ball["drop_t"]
			if t >= 1.0:
				node.visible = false
			else:
				node.visible = true
				var p2: Vector2 = ball["pocket_pos"]
				node.position = Vector3(p2.x, config.felt_y + config.ball_radius - t * 0.14, p2.y)
				node.scale = Vector3.ONE * maxf(0.1, 1.0 - t * 0.45)
		else:
			node.visible = true
			node.scale = Vector3.ONE
			var p: Vector2 = ball["pos"]
			node.position = Vector3(p.x, config.felt_y + config.ball_radius, p.y)
			node.quaternion = ball["quat"]

	for bid in _ball_nodes.keys():
		if not seen.has(bid):
			(_ball_nodes[bid] as Node3D).queue_free()
			_ball_nodes.erase(bid)


func _create_ball_node(ball_id: int) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh = _ball_mesh
	if not _ball_textures.has(ball_id):
		_ball_textures[ball_id] = BallTextures.create_ball_texture(ball_id)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _ball_textures[ball_id]
	_configure_ball_material(mat)
	inst.material_override = mat
	balls_root.add_child(inst)
	return inst


func _configure_ball_material(mat: StandardMaterial3D) -> void:
	if _pixel_style:
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
		mat.roughness = 0.22
		mat.metallic = 0.0
		mat.clearcoat_enabled = false
		mat.next_pass = _outline_mat
	else:
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
		mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		mat.roughness = 0.12
		mat.metallic = 0.04
		mat.clearcoat_enabled = true
		mat.clearcoat = 0.9
		mat.clearcoat_roughness = 0.05
		mat.next_pass = null


func update_aim_and_cue(
	state: MatchState,
	show_aim: bool,
	pull_power: float,
	placement_valid: bool = true
) -> void:
	_aim_im.clear_surfaces()
	var cue := state.get_ball(0)
	if not show_aim or cue.is_empty() or cue["pocketed"]:
		cue_pivot.visible = false
		_ghost_mesh.visible = false
		return

	var pos: Vector2 = cue["pos"]
	var y_line := config.felt_y + config.ball_radius
	cue_pivot.visible = true
	cue_pivot.position = Vector3(pos.x, y_line, pos.y)
	cue_pivot.rotation.y = atan2(-cos(state.aim_angle), -sin(state.aim_angle))
	_cue_stick.position = Vector3(
		state.spin.x * config.ball_radius * 0.45,
		state.spin.y * config.ball_radius * 0.45,
		0.03 + pull_power * 0.34
	)

	var pred := BilliardsPhysics.predict_shot(state.balls, config, state.aim_angle)
	if pred.is_empty():
		_ghost_mesh.visible = false
		return

	var g: Vector2 = pred["ghost"]
	_ghost_mesh.visible = true
	_ghost_mesh.position = Vector3(g.x, y_line, g.y)
	var g_mat := _ghost_mesh.material_override as StandardMaterial3D
	if state.ball_in_hand and not placement_valid:
		g_mat.albedo_color = Color(0.96, 0.24, 0.24, 0.50)
	else:
		g_mat.albedo_color = Color(1.0, 1.0, 0.92, 0.38)

	# Use flat quad ribbons instead of 1px lines so aim stays crisp under pixelization
	_aim_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_draw_ribbon_2d(pred["origin"], g, 0.0065, Color(1.0, 0.98, 0.88, 0.92), config.felt_y + 0.006)
	if pred["hit_ball_id"] != -1:
		var obj_p: Vector2 = pred["object_pos"]
		var obj_d: Vector2 = pred["object_dir"]
		_draw_ribbon_2d(obj_p, obj_p + obj_d * 0.36, 0.0075, Color(1.0, 0.86, 0.28, 0.96), config.felt_y + 0.007)
		var cue_d: Vector2 = pred["cue_deflect"]
		if cue_d.length_squared() > 0.01:
			_draw_ribbon_2d(g, g + cue_d * 0.22, 0.0055, Color(0.68, 0.92, 1.0, 0.82), config.felt_y + 0.007)
	_aim_im.surface_end()


func _draw_ribbon_2d(a: Vector2, b: Vector2, width: float, color: Color, y: float) -> void:
	var ab := b - a
	var len := ab.length()
	if len < 0.002:
		return
	var perp := Vector2(-ab.y, ab.x) / len * (width * 0.5)
	var v0 := Vector3(a.x - perp.x, y, a.y - perp.y)
	var v1 := Vector3(a.x + perp.x, y, a.y + perp.y)
	var v2 := Vector3(b.x + perp.x, y, b.y + perp.y)
	var v3 := Vector3(b.x - perp.x, y, b.y - perp.y)
	_aim_im.surface_set_color(color)
	_aim_im.surface_add_vertex(v0)
	_aim_im.surface_set_color(color)
	_aim_im.surface_add_vertex(v1)
	_aim_im.surface_set_color(color)
	_aim_im.surface_add_vertex(v2)
	_aim_im.surface_set_color(color)
	_aim_im.surface_add_vertex(v0)
	_aim_im.surface_set_color(color)
	_aim_im.surface_add_vertex(v2)
	_aim_im.surface_set_color(color)
	_aim_im.surface_add_vertex(v3)
