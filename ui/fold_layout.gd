class_name FoldLayout
extends RefCounted
## Classifies viewport shape for foldables and computes DisplayServer safe-area margins.
## Used by hud.gd and main.gd so layouts adapt seamlessly without resetting match state.

enum Posture { COVER, UNFOLDED, LANDSCAPE }

static func classify(viewport_size: Vector2) -> Posture:
	if viewport_size.y <= 1.0:
		return Posture.LANDSCAPE
	var aspect := viewport_size.x / viewport_size.y
	if aspect < 0.78:
		return Posture.COVER
	if aspect < 1.25:
		return Posture.UNFOLDED
	return Posture.LANDSCAPE


static func get_safe_margins(viewport: Viewport) -> Dictionary:
	var margins := {"left": 18, "top": 20, "right": 18, "bottom": 20}
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		return margins
	var safe := DisplayServer.get_display_safe_area()
	var win_pos := DisplayServer.window_get_position()
	var win_size := DisplayServer.window_get_size()
	if win_size.x <= 0 or win_size.y <= 0:
		return margins
	var scale_x := viewport.get_visible_rect().size.x / float(win_size.x)
	var scale_y := viewport.get_visible_rect().size.y / float(win_size.y)
	margins["left"] = maxi(18, int((safe.position.x - win_pos.x) * scale_x))
	margins["top"] = maxi(20, int((safe.position.y - win_pos.y) * scale_y))
	margins["right"] = maxi(18, int((win_pos.x + win_size.x - safe.end.x) * scale_x))
	margins["bottom"] = maxi(20, int((win_pos.y + win_size.y - safe.end.y) * scale_y))
	return margins
