class_name BilliardsPhysics
extends RefCounted
## Deterministic substepped 2D-plane billiards solver with spin and ghost-ball preview.
## Used by main.gd, table_visuals.gd, and (in Milestone 2) billiards_ai.gd.

const EIGHT_BALL_ORDER := [
	1,
	9, 2,
	10, 8, 3,
	4, 11, 12, 5,
	13, 6, 14, 15, 7,
]

const NINE_BALL_ORDER := [
	1,
	2, 3,
	4, 9, 5,
	6, 7,
	8,
]


static func build_rack(state: MatchState, cfg: TableConfig) -> void:
	state.balls.clear()
	state.undo_stack.clear()
	var cue_z := cfg.half_length() * (1.0 - cfg.head_string_ratio * 2.0)
	state.balls.append(state.make_ball(0, Vector2(0.0, cue_z)))
	var foot_z := -cfg.half_length() * (1.0 - cfg.foot_spot_ratio * 2.0)
	if state.mode == MatchState.Mode.NINE_BALL:
		_add_diamond_rack(state, cfg, foot_z)
	else:
		_add_triangle_rack(state, cfg, foot_z)
	state.aim_angle = -PI * 0.5
	state.spin = Vector2.ZERO
	state.is_break_shot = true
	state.ball_in_hand = (state.mode == MatchState.Mode.PRACTICE)


static func _add_triangle_rack(state: MatchState, cfg: TableConfig, foot_z: float) -> void:
	var d := cfg.ball_radius * 2.0 + cfg.rack_gap
	var row_dz := d * sqrt(3.0) * 0.5
	var idx := 0
	for row in range(5):
		var z := foot_z - row * row_dz
		var x_start := -row * d * 0.5
		for col in range(row + 1):
			state.balls.append(state.make_ball(EIGHT_BALL_ORDER[idx], Vector2(x_start + col * d, z)))
			idx += 1


static func _add_diamond_rack(state: MatchState, cfg: TableConfig, foot_z: float) -> void:
	var d := cfg.ball_radius * 2.0 + cfg.rack_gap
	var row_dz := d * sqrt(3.0) * 0.5
	var counts := [1, 2, 3, 2, 1]
	var idx := 0
	for row in range(counts.size()):
		var count: int = counts[row]
		var z := foot_z - row * row_dz
		var x_start := -(count - 1) * d * 0.5
		for col in range(count):
			state.balls.append(state.make_ball(NINE_BALL_ORDER[idx], Vector2(x_start + col * d, z)))
			idx += 1


static func shoot_cue_ball(
	state: MatchState,
	cfg: TableConfig,
	angle: float,
	power: float,
	spin: Vector2
) -> void:
	var cue := state.get_ball(0)
	if cue.is_empty() or cue["pocketed"]:
		return
	var clamped_power := clampf(power, 0.0, 1.0)
	var speed := lerpf(cfg.min_shot_speed, cfg.max_shot_speed, clamped_power * clamped_power)
	var dir := Vector2(cos(angle), sin(angle))
	cue["vel"] = dir * speed
	cue["spin_fb"] = clampf(spin.y, -1.0, 1.0) * speed * 1.45
	cue["spin_side"] = clampf(spin.x, -1.0, 1.0) * speed * 1.35 * cfg.max_english
	state.is_break_shot = false
	state.shots_taken += 1


static func step(balls: Array[Dictionary], cfg: TableConfig, dt: float) -> Dictionary:
	var events := {
		"pocketed_ids": [] as Array[int],
		"ball_hit_speed": 0.0,
		"cushion_hit_speed": 0.0,
		"first_hit_id": -1,
		"hit_rail_after_contact": false,
	}
	var sub_dt := dt / float(maxi(cfg.substeps, 1))
	var pockets := cfg.pocket_positions()
	for _s in range(maxi(cfg.substeps, 1)):
		_integrate_and_friction(balls, cfg, sub_dt)
		_resolve_ball_collisions(balls, cfg, events)
		_resolve_cushions_and_pockets(balls, cfg, pockets, events)
	_update_visual_rolls(balls, cfg, dt)
	return events


static func _integrate_and_friction(
	balls: Array[Dictionary],
	cfg: TableConfig,
	dt: float
) -> void:
	for ball in balls:
		if ball["pocketed"]:
			continue
		var vel: Vector2 = ball["vel"]
		var speed := vel.length()
		var spin_fb: float = ball["spin_fb"]
		var spin_side: float = ball["spin_side"]

		if speed > cfg.stop_speed:
			var dir := vel / speed
			# Slide-to-roll transfer from top-spin / back-spin
			var decel := cfg.rolling_decel
			if absf(spin_fb) > 0.02:
				var fb_pull := clampf(spin_fb, -cfg.sliding_decel, cfg.sliding_decel)
				vel += dir * (fb_pull * 0.65 * dt)
				spin_fb = move_toward(spin_fb, 0.0, cfg.sliding_decel * dt)
			speed = vel.length()
			speed = maxf(0.0, speed - decel * dt)
			vel = dir * speed if speed > cfg.stop_speed else Vector2.ZERO
		elif absf(spin_fb) > 0.08:
			# Very low residual spin never restarts a dead ball unnaturally
			spin_fb = 0.0
			vel = Vector2.ZERO
		else:
			vel = Vector2.ZERO

		spin_side = move_toward(spin_side, 0.0, cfg.spin_decel * dt)
		ball["pos"] = (ball["pos"] as Vector2) + vel * dt
		ball["vel"] = vel
		ball["spin_fb"] = spin_fb
		ball["spin_side"] = spin_side


static func _resolve_ball_collisions(
	balls: Array[Dictionary],
	cfg: TableConfig,
	events: Dictionary
) -> void:
	var min_dist := cfg.ball_radius * 2.0
	var min_dist_sq := min_dist * min_dist
	var count := balls.size()
	for i in range(count):
		var a := balls[i]
		if a["pocketed"]:
			continue
		for j in range(i + 1, count):
			var b := balls[j]
			if b["pocketed"]:
				continue
			var delta := (b["pos"] as Vector2) - (a["pos"] as Vector2)
			var dist_sq := delta.length_squared()
			if dist_sq >= min_dist_sq or dist_sq < 1e-10:
				continue
			_apply_pair_impulse(a, b, delta, sqrt(dist_sq), min_dist, cfg, events)


static func _apply_pair_impulse(
	a: Dictionary,
	b: Dictionary,
	delta: Vector2,
	dist: float,
	min_dist: float,
	cfg: TableConfig,
	events: Dictionary
) -> void:
	var normal := delta / dist
	var overlap := (min_dist - dist) * 0.5
	a["pos"] = (a["pos"] as Vector2) - normal * overlap
	b["pos"] = (b["pos"] as Vector2) + normal * overlap

	var va: Vector2 = a["vel"]
	var vb: Vector2 = b["vel"]
	var rel_n := (va - vb).dot(normal)
	if rel_n <= 0.0:
		return

	if events["first_hit_id"] == -1:
		if a["id"] == 0:
			events["first_hit_id"] = b["id"]
		elif b["id"] == 0:
			events["first_hit_id"] = a["id"]

	var impulse := (1.0 + cfg.ball_restitution) * 0.5 * rel_n
	va -= normal * impulse
	vb += normal * impulse

	# Slight friction throw along tangent
	var tangent := Vector2(-normal.y, normal.x)
	var rel_t := (va - vb).dot(tangent)
	var throw_j := clampf(rel_t * cfg.throw_friction, -impulse * 0.25, impulse * 0.25)
	va -= tangent * throw_j
	vb += tangent * throw_j

	# Transfer a fraction of cue follow/draw along forward motion for realistic stun/draw
	if a["id"] == 0:
		var follow_kick := (a["spin_fb"] as float) * 0.38
		va += normal * follow_kick * clampf(absf(va.length()) + 0.4, 0.2, 1.2)
		a["spin_fb"] = (a["spin_fb"] as float) * 0.25
	elif b["id"] == 0:
		var follow_kick_b := (b["spin_fb"] as float) * 0.38
		vb -= normal * follow_kick_b * clampf(absf(vb.length()) + 0.4, 0.2, 1.2)
		b["spin_fb"] = (b["spin_fb"] as float) * 0.25

	a["vel"] = va
	b["vel"] = vb
	events["ball_hit_speed"] = maxf(events["ball_hit_speed"], rel_n)


static func _resolve_cushions_and_pockets(
	balls: Array[Dictionary],
	cfg: TableConfig,
	pockets: Array[Dictionary],
	events: Dictionary
) -> void:
	var hw := cfg.half_width() - cfg.ball_radius
	var hl := cfg.half_length() - cfg.ball_radius
	for ball in balls:
		if ball["pocketed"]:
			continue
		var pos: Vector2 = ball["pos"]
		var pocket_hit := _find_pocket_capture(pos, pockets)
		if not pocket_hit.is_empty():
			ball["pocketed"] = true
			ball["vel"] = Vector2.ZERO
			ball["spin_fb"] = 0.0
			ball["spin_side"] = 0.0
			ball["pocket_pos"] = pocket_hit["pos"]
			ball["drop_t"] = 0.0
			(events["pocketed_ids"] as Array[int]).append(ball["id"])
			continue

		if _near_pocket_mouth(pos, cfg):
			continue

		var vel: Vector2 = ball["vel"]
		var hit_speed := 0.0
		var side: float = ball["spin_side"]

		if pos.x < -hw:
			pos.x = -hw
			hit_speed = maxf(hit_speed, absf(vel.x))
			vel.x = absf(vel.x) * cfg.cushion_restitution
			vel.y -= side * cfg.side_spin_cushion_factor
			ball["spin_side"] = side * 0.55
		elif pos.x > hw:
			pos.x = hw
			hit_speed = maxf(hit_speed, absf(vel.x))
			vel.x = -absf(vel.x) * cfg.cushion_restitution
			vel.y += side * cfg.side_spin_cushion_factor
			ball["spin_side"] = side * 0.55

		if pos.y < -hl:
			pos.y = -hl
			hit_speed = maxf(hit_speed, absf(vel.y))
			vel.y = absf(vel.y) * cfg.cushion_restitution
			vel.x += side * cfg.side_spin_cushion_factor
			ball["spin_side"] = side * 0.55
		elif pos.y > hl:
			pos.y = hl
			hit_speed = maxf(hit_speed, absf(vel.y))
			vel.y = -absf(vel.y) * cfg.cushion_restitution
			vel.x -= side * cfg.side_spin_cushion_factor
			ball["spin_side"] = side * 0.55

		if hit_speed > 0.01:
			events["cushion_hit_speed"] = maxf(events["cushion_hit_speed"], hit_speed)
			if events["first_hit_id"] != -1:
				events["hit_rail_after_contact"] = true
		ball["pos"] = pos
		ball["vel"] = vel


static func _find_pocket_capture(pos: Vector2, pockets: Array[Dictionary]) -> Dictionary:
	for p in pockets:
		var center: Vector2 = p["pos"]
		var rad: float = p["radius"]
		if pos.distance_squared_to(center) <= rad * rad:
			return p
	return {}


static func _near_pocket_mouth(pos: Vector2, cfg: TableConfig) -> bool:
	var hw := cfg.half_width()
	var hl := cfg.half_length()
	var corner_gap := cfg.corner_pocket_radius * 1.12
	var side_gap := cfg.side_pocket_radius * 1.05
	if absf(pos.x) > hw - corner_gap and absf(pos.y) > hl - corner_gap:
		return true
	if absf(pos.y) < side_gap and absf(pos.x) > hw - cfg.ball_radius * 1.4:
		return true
	return false


static func _update_visual_rolls(balls: Array[Dictionary], cfg: TableConfig, dt: float) -> void:
	for ball in balls:
		if ball["pocketed"]:
			ball["drop_t"] = minf(1.0, (ball["drop_t"] as float) + dt * 3.8)
			continue
		var vel: Vector2 = ball["vel"]
		var speed := vel.length()
		if speed < 1e-4:
			continue
		var axis := Vector3(vel.y, 0.0, -vel.x).normalized()
		var angle := (speed * dt) / cfg.ball_radius
		var dq := Quaternion(axis, angle)
		ball["quat"] = (dq * (ball["quat"] as Quaternion)).normalized()


static func is_valid_cue_placement(pos: Vector2, balls: Array[Dictionary], cfg: TableConfig) -> bool:
	var hw := cfg.half_width() - cfg.ball_radius * 1.05
	var hl := cfg.half_length() - cfg.ball_radius * 1.05
	if absf(pos.x) > hw or absf(pos.y) > hl:
		return false
	var min_d := cfg.ball_radius * 2.08
	for ball in balls:
		if ball["id"] == 0 or ball["pocketed"]:
			continue
		if pos.distance_to(ball["pos"]) < min_d:
			return false
	return true


static func predict_shot(
	balls: Array[Dictionary],
	cfg: TableConfig,
	angle: float
) -> Dictionary:
	var cue := {}
	for ball in balls:
		if ball["id"] == 0 and not ball["pocketed"]:
			cue = ball
			break
	if cue.is_empty():
		return {}

	var origin: Vector2 = cue["pos"]
	var dir := Vector2(cos(angle), sin(angle)).normalized()
	var best_t := _ray_to_cushion_t(origin, dir, cfg)
	var hit_ball := {}
	var r_sum := cfg.ball_radius * 2.0
	var r_sq := r_sum * r_sum

	for ball in balls:
		if ball["id"] == 0 or ball["pocketed"]:
			continue
		var oc := (ball["pos"] as Vector2) - origin
		var proj := oc.dot(dir)
		if proj <= 0.0:
			continue
		var perp_sq := oc.length_squared() - proj * proj
		if perp_sq >= r_sq:
			continue
		var t := proj - sqrt(maxf(0.0, r_sq - perp_sq))
		if t >= 0.0 and t < best_t:
			best_t = t
			hit_ball = ball

	var ghost := origin + dir * best_t
	var result := {
		"origin": origin,
		"ghost": ghost,
		"hit_ball_id": -1,
		"object_dir": Vector2.ZERO,
		"cue_deflect": Vector2.ZERO,
	}
	if not hit_ball.is_empty():
		var obj_dir := ((hit_ball["pos"] as Vector2) - ghost).normalized()
		var cue_deflect := dir - obj_dir * dir.dot(obj_dir)
		result["hit_ball_id"] = hit_ball["id"]
		result["object_pos"] = hit_ball["pos"]
		result["object_dir"] = obj_dir
		if cue_deflect.length_squared() > 0.002:
			result["cue_deflect"] = cue_deflect.normalized()
	return result


static func _ray_to_cushion_t(origin: Vector2, dir: Vector2, cfg: TableConfig) -> float:
	var hw := cfg.half_width() - cfg.ball_radius
	var hl := cfg.half_length() - cfg.ball_radius
	var best := 4.0
	if dir.x > 1e-5:
		best = minf(best, (hw - origin.x) / dir.x)
	elif dir.x < -1e-5:
		best = minf(best, (-hw - origin.x) / dir.x)
	if dir.y > 1e-5:
		best = minf(best, (hl - origin.y) / dir.y)
	elif dir.y < -1e-5:
		best = minf(best, (-hl - origin.y) / dir.y)
	return maxf(0.0, best)
