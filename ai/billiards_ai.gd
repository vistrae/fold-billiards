class_name BilliardsAI
extends RefCounted
## Evaluates legal pocket shots against the exact table geometry for AI turns.
## Used by main.gd and tests/rules_and_ai_test.gd; difficulty controls angular jitter.


static func choose_shot(
	state: MatchState,
	cfg: TableConfig,
	difficulty: int,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var cue := state.get_ball(0)
	if cue.is_empty() or cue["pocketed"]:
		return {"angle": -PI * 0.5, "power": 0.4, "spin": Vector2.ZERO}

	var targets := MatchRules.legal_target_ids(state)
	if targets.is_empty():
		return {"angle": -PI * 0.5, "power": 0.4, "spin": Vector2.ZERO}

	var best := _find_best_pocket_shot(state, cfg, targets, cue["pos"])
	var angle: float
	var power: float
	if not best.is_empty():
		angle = best["angle"]
		power = best["power"]
	else:
		# Fallback: aim solidly at nearest legal target ball
		var fallback := _aim_at_nearest_target(state, targets, cue["pos"])
		angle = fallback["angle"]
		power = 0.58

	# Scale angular inaccuracy & power wobble by difficulty (0=Easy, 1=Med, 2=Hard)
	var jitter_rad := 0.085
	var power_jit := 0.14
	if difficulty == 1:
		jitter_rad = 0.032
		power_jit = 0.07
	elif difficulty >= 2:
		jitter_rad = 0.008
		power_jit = 0.03

	return {
		"angle": angle + rng.randf_range(-jitter_rad, jitter_rad),
		"power": clampf(power + rng.randf_range(-power_jit, power_jit), 0.25, 0.96),
		"spin": Vector2.ZERO,
	}


static func _find_best_pocket_shot(
	state: MatchState,
	cfg: TableConfig,
	targets: Array[int],
	cue_pos: Vector2
) -> Dictionary:
	var pockets := cfg.pocket_positions()
	var best_score := -1.0
	var best_shot := {}
	var r := cfg.ball_radius

	for tid in targets:
		var t_ball := state.get_ball(tid)
		if t_ball.is_empty() or t_ball["pocketed"]:
			continue
		var obj_pos: Vector2 = t_ball["pos"]
		for pocket in pockets:
			var p_pos: Vector2 = pocket["pos"]
			var to_pocket := p_pos - obj_pos
			var p_dist := to_pocket.length()
			if p_dist < 0.01:
				continue
			var p_dir := to_pocket / p_dist
			var ghost := obj_pos - p_dir * (r * 2.0)

			var to_ghost := ghost - cue_pos
			var c_dist := to_ghost.length()
			if c_dist < r * 1.5:
				continue
			var c_dir := to_ghost / c_dist
			var cut_cos := c_dir.dot(p_dir)
			if cut_cos < 0.22:
				continue

			if not _segment_clear(cue_pos, ghost, state.balls, [0, tid], r * 2.02):
				continue
			if not _segment_clear(obj_pos, p_pos, state.balls, [0, tid], r * 1.98):
				continue

			var score := cut_cos * 2.2 - (c_dist + p_dist) * 0.42
			if score > best_score:
				best_score = score
				var power := clampf(0.32 + (c_dist + p_dist) * 0.24, 0.34, 0.88)
				best_shot = {"angle": atan2(c_dir.y, c_dir.x), "power": power, "target_id": tid}

	return best_shot


static func _aim_at_nearest_target(
	state: MatchState,
	targets: Array[int],
	cue_pos: Vector2
) -> Dictionary:
	var best_d := 999.0
	var best_angle := -PI * 0.5
	for tid in targets:
		var b := state.get_ball(tid)
		if b.is_empty() or b["pocketed"]:
			continue
		var d := cue_pos.distance_to(b["pos"])
		if d < best_d:
			best_d = d
			var v := (b["pos"] as Vector2) - cue_pos
			best_angle = atan2(v.y, v.x)
	return {"angle": best_angle}


static func _segment_clear(
	a: Vector2,
	b: Vector2,
	balls: Array[Dictionary],
	ignore_ids: Array[int],
	clearance: float
) -> bool:
	var ab := b - a
	var ab_len_sq := ab.length_squared()
	if ab_len_sq < 1e-6:
		return true
	var cl_sq := clearance * clearance
	for ball in balls:
		if ball["pocketed"] or ignore_ids.has(ball["id"]):
			continue
		var p: Vector2 = ball["pos"]
		var t := clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest := a + ab * t
		if p.distance_squared_to(closest) < cl_sq:
			return false
	return true
