# Revamping to a simpler model

# extends AttackData
# class_name ChargeAttackData

# @export_group("Charge")
# @export_range(0.0, 1200.0, 10.0) var charge_speed: float = 420.0
# @export_range(0.0, 6.0, 0.1) var charge_max_time: float = 1.6
# @export var stops_on_wall: bool = true
# @export var stops_on_hit: bool = false

# @export_group("Reposition")
# # the Groundskeeper drives to a room edge before each charge
# @export var repositions_to_edge: bool = true
# # how long turning around takes; the doc's punish window for this boss
# @export_range(0.0, 6.0, 0.1) var turn_time: float = 2.0

# @export_group("Trail")
# ##the Groundskeeper's scattered dirt; 0.0 leaves no trail
# @export var trail_damage_hearts: float = 0.0
# @export_range(0.0, 1.0, 0.02) var trail_spawn_interval: float = 0.0
# @export_range(0.0, 6.0, 0.1) var trail_lifetime: float = 0.0

# # charges to drive-and-slam attack state
# func get_attack_state() -> StringName:
# 	return &"charge"

# # if furthest distance a single charge can cover
# func get_charge_distance() -> float:
# 	return charge_speed * charge_max_time

# # if charge leaves damaging ground behind it
# func has_trail() -> bool:
# 	return trail_damage_hearts > 0.0 and trail_spawn_interval > 0.0

# # point enemy repositions to charge
# func pick_launch_point(arena_bounds: Rect2, target_position: Vector2) -> Vector2:
# 	# TODO: pick room edge opposite the player, alternating sides per charge
# 	return arena_bounds.get_center()