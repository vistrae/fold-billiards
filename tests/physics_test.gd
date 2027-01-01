extends SceneTree
## Headless verification test for Fold Billiards Milestone 1.
## Verifies rack counts, full-power break stability, zero tunneling/NaN, and aim preview.

func _init() -> void:
	var cfg: TableConfig = load("res://config/table_config.tres")
	assert(cfg != null, "Failed to load TableConfig")

	# 1. Verify 8-Ball & 9-Ball rack counts and valid positions
	var s8 := MatchState.new()
	s8.mode = MatchState.Mode.EIGHT_BALL
	BilliardsPhysics.build_rack(s8, cfg)
	assert(s8.balls.size() == 16, "8-Ball rack should have 16 balls")

	var s9 := MatchState.new()
	s9.mode = MatchState.Mode.NINE_BALL
	BilliardsPhysics.build_rack(s9, cfg)
	assert(s9.balls.size() == 10, "9-Ball rack should have 10 balls")

	# 2. Verify aim preview finds head ball (ball 1) on straight break
	var pred := BilliardsPhysics.predict_shot(s8.balls, cfg, -PI * 0.5)
	assert(pred["hit_ball_id"] == 1, "Straight break aim should hit ball 1, got %s" % pred["hit_ball_id"])

	# 3. Full-power break shot with slight side spin: verify zero NaN & zero OOB tunneling
	var pocketed := 0
	var max_hit := 0.0
	BilliardsPhysics.shoot_cue_ball(s8, cfg, -PI * 0.5 + 0.008, 1.0, Vector2(0.3, 0.4))
	var hw := cfg.half_width() + cfg.corner_pocket_radius * 1.5
	var hl := cfg.half_length() + cfg.corner_pocket_radius * 1.5
	for _tick in range(420):
		var ev := BilliardsPhysics.step(s8.balls, cfg, 1.0 / 60.0)
		max_hit = maxf(max_hit, ev["ball_hit_speed"])
		pocketed += (ev["pocketed_ids"] as Array).size()
		for b in s8.balls:
			var p: Vector2 = b["pos"]
			assert(not is_nan(p.x) and not is_nan(p.y), "NaN ball position!")
			if not b["pocketed"]:
				assert(absf(p.x) <= hw and absf(p.y) <= hl, "Ball tunneled OOB: %s" % p)

	# 4. Verify undo restores exact initial rack state
	var s_undo := MatchState.new()
	BilliardsPhysics.build_rack(s_undo, cfg)
	var cue_start: Vector2 = s_undo.get_ball(0)["pos"]
	s_undo.push_undo()
	BilliardsPhysics.shoot_cue_ball(s_undo, cfg, -PI * 0.5, 0.9, Vector2.ZERO)
	for _t in range(30):
		BilliardsPhysics.step(s_undo.balls, cfg, 1.0 / 60.0)
	assert(s_undo.pop_undo(), "Undo failed")
	assert(s_undo.get_ball(0)["pos"].distance_to(cue_start) < 1e-5, "Undo did not restore cue ball")

	print("FOLD_BILLIARDS_TEST_OK: 8ball=16, 9ball=10, hit_ball_id=1, max_hit=%.2f, pocketed_on_break=%d, moving_after_7s=%s" % [
		max_hit, pocketed, str(s8.is_any_moving(cfg.stop_speed))
	])
	quit(0)
