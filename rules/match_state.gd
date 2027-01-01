class_name MatchState
extends RefCounted
## Plain match state surviving screen resize, fold/unfold, and shot undo.
## Used by billiards_physics.gd, table_visuals.gd, and main.gd.

enum Mode { PRACTICE, EIGHT_BALL, NINE_BALL }

var mode: Mode = Mode.PRACTICE
var balls: Array[Dictionary] = []
var current_player: int = 0
var player_groups: Array[String] = ["", ""]
var ball_in_hand: bool = false
var is_break_shot: bool = true
var shots_taken: int = 0
var aim_angle: float = -PI * 0.5
var spin: Vector2 = Vector2.ZERO
var undo_stack: Array[Array] = []


func make_ball(ball_id: int, pos: Vector2) -> Dictionary:
	return {
		"id": ball_id,
		"pos": pos,
		"vel": Vector2.ZERO,
		"spin_fb": 0.0,
		"spin_side": 0.0,
		"quat": Quaternion.IDENTITY,
		"pocketed": false,
		"pocket_pos": Vector2.ZERO,
		"drop_t": 0.0,
	}


func get_ball(ball_id: int) -> Dictionary:
	for ball in balls:
		if ball["id"] == ball_id:
			return ball
	return {}


func is_any_moving(stop_speed: float) -> bool:
	var min_sq := stop_speed * stop_speed
	for ball in balls:
		if ball["pocketed"]:
			continue
		if (ball["vel"] as Vector2).length_squared() > min_sq:
			return true
	return false


func push_undo() -> void:
	var snap: Array[Dictionary] = []
	for ball in balls:
		snap.append(ball.duplicate(true))
	undo_stack.append(snap)
	if undo_stack.size() > 20:
		undo_stack.pop_front()


func pop_undo() -> bool:
	if undo_stack.is_empty():
		return false
	balls.clear()
	for ball in undo_stack.pop_back():
		balls.append(ball.duplicate(true))
	return true
