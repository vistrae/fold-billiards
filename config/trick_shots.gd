class_name TrickShots
extends RefCounted
## Built-in Practice trick-shot presets (bank, combo, follow, draw).
## Used by main.gd so players can reset and drill classic billiard shots instantly.

static func preset_names() -> Array[String]:
	return ["Rack", "Bank Drill", "9-Ball Combo", "Follow & Draw"]


static func apply_preset(state: MatchState, cfg: TableConfig, idx: int) -> String:
	state.mode = MatchState.Mode.PRACTICE
	state.undo_stack.clear()
	state.spin = Vector2.ZERO
	state.is_break_shot = false
	state.ball_in_hand = true

	if idx == 0:
		BilliardsPhysics.build_rack(state, cfg)
		return "Full Practice Rack"

	state.balls.clear()
	if idx == 1:
		# Clean side-rail bank into middle pocket
		state.balls.append(state.make_ball(0, Vector2(-0.22, 0.56)))
		state.balls.append(state.make_ball(3, Vector2(0.32, 0.02)))
		state.aim_angle = atan2(0.02 - 0.56, 0.32 - (-0.22))
		return "Bank Drill: bounce 3-ball off right rail"
	if idx == 2:
		# Crisp 1-into-9 combination shot toward top-right corner
		state.balls.append(state.make_ball(0, Vector2(-0.08, 0.36)))
		state.balls.append(state.make_ball(1, Vector2(0.10, -0.22)))
		state.balls.append(state.make_ball(9, Vector2(0.34, -0.78)))
		state.aim_angle = atan2(-0.22 - 0.36, 0.10 - (-0.08))
		return "Combo Drill: clip 1-ball into the 9"
	# Follow & Draw precision drill
	state.balls.append(state.make_ball(0, Vector2(0.0, 0.55)))
	state.balls.append(state.make_ball(2, Vector2(0.0, -0.35)))
	state.balls.append(state.make_ball(8, Vector2(0.28, -0.72)))
	state.aim_angle = -PI * 0.5
	return "Spin Drill: try top-follow or bottom-draw"
