extends SceneTree
## Headless test suite for 8-Ball/9-Ball rules, AI target selection, TrickShots, and AppUpdater.
## Run with: Godot --headless --script res://tests/rules_and_ai_test.gd


func _init() -> void:
	var cfg: TableConfig = load("res://config/table_config.tres")
	_test_eight_ball_rules(cfg)
	_test_nine_ball_rules(cfg)
	_test_ai_and_trick_shots(cfg)
	_test_version_compare()
	print("FOLD_BILLIARDS_RULES_AI_UPDATER_TEST_OK")
	quit(0)


func _test_eight_ball_rules(cfg: TableConfig) -> void:
	var s := MatchState.new()
	s.mode = MatchState.Mode.EIGHT_BALL
	BilliardsPhysics.build_rack(s, cfg)

	# Open table non-break pocket assigns groups
	var ev_assign := {"pocketed_ids": [3], "first_hit_id": 3, "hit_rail_after_contact": true}
	var res := MatchRules.evaluate_shot(s, ev_assign, 1, false)
	assert(s.player_groups[0] == "solids", "P1 should get solids")
	assert(s.player_groups[1] == "stripes", "P2 should get stripes")
	assert(bool(res["keep_turn"]), "Player keeps turn after legal pocket")

	# Scratch causes foul
	var ev_scratch := {"pocketed_ids": [0], "first_hit_id": 2, "hit_rail_after_contact": true}
	var res_foul := MatchRules.evaluate_shot(s, ev_scratch, 1, false)
	assert(bool(res_foul["foul"]), "Scratch must be a foul")
	assert(not bool(res_foul["keep_turn"]), "Foul ends turn")

	# Early 8-ball pocket loses match
	var ev_early8 := {"pocketed_ids": [8], "first_hit_id": 8, "hit_rail_after_contact": true}
	var res_loss := MatchRules.evaluate_shot(s, ev_early8, 1, false)
	assert(int(res_loss["winner"]) == 1, "Early 8-ball hands win to opponent")

	# Legal 8-ball win when all solids pocketed
	for b in s.balls:
		if b["id"] >= 1 and b["id"] <= 7:
			b["pocketed"] = true
	var ev_win8 := {"pocketed_ids": [8], "first_hit_id": 8, "hit_rail_after_contact": true}
	var res_win := MatchRules.evaluate_shot(s, ev_win8, 8, false)
	assert(int(res_win["winner"]) == 0, "Legal 8-ball wins match")


func _test_nine_ball_rules(cfg: TableConfig) -> void:
	var s := MatchState.new()
	s.mode = MatchState.Mode.NINE_BALL
	BilliardsPhysics.build_rack(s, cfg)

	# Wrong first hit is a foul
	var ev_wrong := {"pocketed_ids": [], "first_hit_id": 2, "hit_rail_after_contact": true}
	var res_foul := MatchRules.evaluate_shot(s, ev_wrong, 1, false)
	assert(bool(res_foul["foul"]), "Hitting 2 before 1 must foul in 9-ball")

	# Legal combo pocketing 9-ball wins
	var ev_combo := {"pocketed_ids": [9], "first_hit_id": 1, "hit_rail_after_contact": true}
	var res_win := MatchRules.evaluate_shot(s, ev_combo, 1, false)
	assert(int(res_win["winner"]) == 0, "Legal 1-into-9 combo wins 9-ball")

	# Foul while pocketing 9-ball respots it instead of winning
	var ev_foul9 := {"pocketed_ids": [0, 9], "first_hit_id": 1, "hit_rail_after_contact": true}
	var res_respot := MatchRules.evaluate_shot(s, ev_foul9, 1, false)
	assert(int(res_respot["winner"]) == -1, "Scratch on 9-ball must not win")
	assert(bool(res_respot.get("respot_nine", false)), "9-ball must respot on foul")


func _test_ai_and_trick_shots(cfg: TableConfig) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7

	var s8 := MatchState.new()
	s8.mode = MatchState.Mode.EIGHT_BALL
	BilliardsPhysics.build_rack(s8, cfg)
	var shot8 := BilliardsAI.choose_shot(s8, cfg, 2, rng)
	assert(float(shot8["power"]) >= 0.25 and float(shot8["power"]) <= 0.96, "Valid 8-ball AI power")

	var s9 := MatchState.new()
	s9.mode = MatchState.Mode.NINE_BALL
	BilliardsPhysics.build_rack(s9, cfg)
	var targets9 := MatchRules.legal_target_ids(s9)
	assert(targets9.size() == 1 and targets9[0] == 1, "9-ball legal target is 1")
	var shot9 := BilliardsAI.choose_shot(s9, cfg, 1, rng)
	assert(float(shot9["power"]) >= 0.25, "Valid 9-ball AI power")

	var st := MatchState.new()
	for i in range(TrickShots.preset_names().size()):
		var label := TrickShots.apply_preset(st, cfg, i)
		assert(label != "", "Preset label should be non-empty")
		assert(st.balls.size() >= 2, "Preset must place cue + target balls")


func _test_version_compare() -> void:
	assert(AppUpdater.compare_versions("v1.0.1", "1.0.0") == 1, "1.0.1 > 1.0.0")
	assert(AppUpdater.compare_versions("v2.0.0", "1.9.9") == 1, "2.0.0 > 1.9.9")
	assert(AppUpdater.compare_versions("1.0.0", "v1.0.0") == 0, "equal versions")
	assert(AppUpdater.compare_versions("1.0.0", "1.1.0") == -1, "1.0.0 < 1.1.0")
	assert(AppUpdater.compare_versions("1.2", "1.2.0") == 0, "missing patch equals 0")

	var tmp_pck := "user://_test_validate.pck"
	var bad := FileAccess.open(tmp_pck, FileAccess.WRITE)
	bad.store_string("not a pck")
	bad.close()
	assert(not AppUpdater.validate_pck_file(tmp_pck), "Corrupt file must fail PCK check")

	var good := FileAccess.open(tmp_pck, FileAccess.WRITE)
	good.store_buffer("GDPC".to_ascii_buffer())
	var pad := PackedByteArray()
	pad.resize(2048)
	good.store_buffer(pad)
	good.close()
	assert(AppUpdater.validate_pck_file(tmp_pck), "Valid GDPC header must pass PCK check")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_pck))
