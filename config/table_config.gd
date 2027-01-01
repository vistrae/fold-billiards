class_name TableConfig
extends Resource
## Tuning parameters for billiard table dimensions, physics, and shot feel.
## Used by billiards_physics.gd, table_visuals.gd, and main.gd.

@export_group("Dimensions (meters)")
## Interior playing width (X axis, short side).
@export var play_width: float = 1.12
## Interior playing length (Z axis, long side).
@export var play_length: float = 2.24
## Regulation pool ball radius scaled to table.
@export var ball_radius: float = 0.0285
## Height of the felt surface above table base origin.
@export var felt_y: float = 0.0
## Cushion rail height above felt surface.
@export var rail_height: float = 0.038
## Corner pocket capture radius.
@export var corner_pocket_radius: float = 0.062
## Side pocket capture radius.
@export var side_pocket_radius: float = 0.056

@export_group("Physics Tuning")
@export var substeps: int = 8
@export var ball_restitution: float = 0.94
@export var cushion_restitution: float = 0.80
@export var throw_friction: float = 0.06
@export var rolling_decel: float = 0.42
@export var sliding_decel: float = 1.95
@export var spin_decel: float = 1.4
@export var side_spin_cushion_factor: float = 0.34
@export var stop_speed: float = 0.012
@export var max_shot_speed: float = 5.4
@export var min_shot_speed: float = 0.35
@export var max_english: float = 1.0

@export_group("Layout Ratios")
## Head string distance from back rail (foot spot mirrors this at front).
@export var head_string_ratio: float = 0.25
@export var foot_spot_ratio: float = 0.25
@export var rack_gap: float = 0.0008


func half_width() -> float:
	return play_width * 0.5


func half_length() -> float:
	return play_length * 0.5


func pocket_positions() -> Array[Dictionary]:
	var hw := half_width()
	var hl := half_length()
	var corner_inset := ball_radius * 0.42
	var side_inset := ball_radius * 0.58
	return [
		{"pos": Vector2(-hw - corner_inset, -hl - corner_inset), "radius": corner_pocket_radius},
		{"pos": Vector2(hw + corner_inset, -hl - corner_inset), "radius": corner_pocket_radius},
		{"pos": Vector2(-hw - side_inset, 0.0), "radius": side_pocket_radius},
		{"pos": Vector2(hw + side_inset, 0.0), "radius": side_pocket_radius},
		{"pos": Vector2(-hw - corner_inset, hl + corner_inset), "radius": corner_pocket_radius},
		{"pos": Vector2(hw + corner_inset, hl + corner_inset), "radius": corner_pocket_radius},
	]
