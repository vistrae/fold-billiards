class_name MatchRules
extends RefCounted
## Pure rule evaluator for 8-Ball, 9-Ball, and Practice modes.
## Used by main.gd and tests/rules_and_ai_test.gd to keep shot rules clean and testable.


static func group_of_ball(ball_id: int) -> String:
	if ball_id >= 1 and ball_id <= 7:
		return "solids"
	if ball_id >= 9 and ball_id <= 15:
		return "stripes"
	return ""


static func lowest_remaining_id(balls: Array[Dictionary]) -> int:
	var best := 999
	for ball in balls:
		var bid: int = ball["id"]
		if bid > 0 and not ball["pocketed"] and bid < best:
			best = bid
	return -1 if best == 999 else best


static func count_group_remaining(balls: Array[Dictionary], group: String) -> int:
	if group == "":
		return 0
	var count := 0
	for ball in balls:
		if not ball["pocketed"] and group_of_ball(ball["id"]) == group:
			count += 1
	return count


static func legal_target_ids(state: MatchState) -> Array[int]:
	var ids: Array[int] = []
	if state.mode == MatchState.Mode.PRACTICE:
		for ball in state.balls:
			if ball["id"] > 0 and not ball["pocketed"]:
				ids.append(ball["id"])
		return ids

	if state.mode == MatchState.Mode.NINE_BALL:
		var low := lowest_remaining_id(state.balls)
		if low != -1:
			ids.append(low)
		return ids

	var my_group: String = state.player_groups[state.current_player]
	if my_group == "":
		for ball in state.balls:
			var bid: int = ball["id"]
			if bid > 0 and bid != 8 and not ball["pocketed"]:
				ids.append(bid)
		return ids

	if count_group_remaining(state.balls, my_group) == 0:
		var eight := state.get_ball(8)
		if not eight.is_empty() and not eight["pocketed"]:
			ids.append(8)
		return ids

	for ball in state.balls:
		if not ball["pocketed"] and group_of_ball(ball["id"]) == my_group:
			ids.append(ball["id"])
	return ids


static func evaluate_shot(
	state: MatchState,
	shot_events: Dictionary,
	pre_lowest_id: int,
	was_break: bool
) -> Dictionary:
	var result := {
		"keep_turn": false,
		"foul": false,
		"foul_reason": "",
		"winner": -1,
		"message": "",
		"assign_message": "",
	}
	var pocketed: Array[int] = []
	for pid in shot_events.get("pocketed_ids", []):
		pocketed.append(int(pid))
	var scratched := pocketed.has(0)

	if state.mode == MatchState.Mode.PRACTICE:
		result["keep_turn"] = true
		if scratched:
			result["message"] = "Scratch — cue ball returned (ball in hand)"
		elif not pocketed.is_empty():
			result["message"] = "Pocketed: %s" % _join_ids(pocketed)
		return result

	if state.mode == MatchState.Mode.NINE_BALL:
		return _eval_nine_ball(state, shot_events, pocketed, scratched, pre_lowest_id, was_break, result)
	return _eval_eight_ball(state, shot_events, pocketed, scratched, was_break, result)


static func _eval_nine_ball(
	state: MatchState,
	shot_events: Dictionary,
	pocketed: Array[int],
	scratched: bool,
	pre_lowest_id: int,
	was_break: bool,
	result: Dictionary
) -> Dictionary:
	var first_hit: int = int(shot_events.get("first_hit_id", -1))
	var rail_after: bool = bool(shot_events.get("hit_rail_after_contact", false))
	var foul := false
	var reason := ""

	if scratched:
		foul = true
		reason = "Scratch"
	elif first_hit == -1:
		foul = true
		reason = "No ball hit"
	elif first_hit != pre_lowest_id:
		foul = true
		reason = "Hit %d instead of %d" % [first_hit, pre_lowest_id]
	elif not was_break and pocketed.is_empty() and not rail_after:
		foul = true
		reason = "No rail after contact"

	if pocketed.has(9):
		if foul:
			# Respot 9-ball on foul and award opponent ball-in-hand
			result["respot_nine"] = true
		else:
			result["winner"] = state.current_player
			result["message"] = "9-Ball pocketed legally — wins!"
			return result

	if foul:
		result["foul"] = true
		result["foul_reason"] = reason
		result["keep_turn"] = false
		result["message"] = "Foul: %s — ball in hand" % reason
		return result

	var made_obj := false
	for pid in pocketed:
		if pid > 0:
			made_obj = true
	result["keep_turn"] = made_obj
	result["message"] = "Legal pocket — shoot again" if made_obj else ""
	return result


static func _eval_eight_ball(
	state: MatchState,
	shot_events: Dictionary,
	pocketed: Array[int],
	scratched: bool,
	was_break: bool,
	result: Dictionary
) -> Dictionary:
	var player := state.current_player
	var other := 1 - player
	var my_group: String = state.player_groups[player]
	var first_hit: int = int(shot_events.get("first_hit_id", -1))
	var rail_after: bool = bool(shot_events.get("hit_rail_after_contact", false))

	var need_eight := my_group != "" and count_group_remaining(state.balls, my_group) == 0
	var eight_dropped := pocketed.has(8)
	var foul := false
	var reason := ""

	if scratched:
		foul = true
		reason = "Scratch"
	elif first_hit == -1:
		foul = true
		reason = "No ball hit"
	elif my_group != "":
		if need_eight and first_hit != 8:
			foul = true
			reason = "Must hit 8-ball first"
		elif not need_eight and group_of_ball(first_hit) != my_group:
			foul = true
			reason = "Hit opponent ball first"
	elif first_hit == 8 and not was_break:
		foul = true
		reason = "Cannot hit 8-ball first on open table"

	if not foul and not was_break and pocketed.is_empty() and not rail_after:
		foul = true
		reason = "No rail after contact"

	if eight_dropped:
		if was_break:
			# Friendly rule: respot 8-ball if made on break without scratch
			if foul:
				result["winner"] = other
				result["message"] = "Scratch on 8-ball break!"
				return result
			result["respot_eight"] = true
			result["keep_turn"] = true
			result["message"] = "8-Ball made on break — respotted"
			return result
		if not need_eight or foul:
			result["winner"] = other
			result["message"] = "Illegal 8-ball pocket — opponent wins!"
			return result
		result["winner"] = player
		result["message"] = "8-Ball pocketed legally — wins!"
		return result

	if foul:
		result["foul"] = true
		result["foul_reason"] = reason
		result["keep_turn"] = false
		result["message"] = "Foul: %s — ball in hand" % reason
		return result

	# Assign open table groups on first legal non-break pocket
	var obj_pockets: Array[int] = []
	for pid in pocketed:
		if pid > 0 and pid != 8:
			obj_pockets.append(pid)

	if not was_break and my_group == "" and not obj_pockets.is_empty():
		var assigned := group_of_ball(obj_pockets[0])
		if assigned != "":
			state.player_groups[player] = assigned
			state.player_groups[other] = "stripes" if assigned == "solids" else "solids"
			result["assign_message"] = "P%d takes %s" % [player + 1, assigned.to_upper()]
			my_group = assigned

	var keep := false
	for pid in obj_pockets:
		if was_break or my_group == "" or group_of_ball(pid) == my_group:
			keep = true
	result["keep_turn"] = keep
	if result["assign_message"] != "":
		result["message"] = result["assign_message"]
	elif keep:
		result["message"] = "Nice shot — shoot again"
	return result


static func _join_ids(ids: Array[int]) -> String:
	var parts := PackedStringArray()
	for id in ids:
		parts.append(str(id))
	return ", ".join(parts)
