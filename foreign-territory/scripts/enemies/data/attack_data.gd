extends Resource
class_name AttackData

enum Kind { LUNGE, SHOOT, CHARGE, SWOOP, ERUPT, SWEEP, SUMMON }

@export var id: StringName = &""
@export var kind: Kind = Kind.LUNGE

@export_group("Range (tiles)")
@export_range(0.0, 40.0, 0.5) var range_min_tiles: float = 0.0
@export_range(0.0, 40.0, 0.5) var range_max_tiles: float = 3.0

@export_group("Timing (seconds)")
# telegraph window
@export_range(0.0, 5.0, 0.05) var windup: float = 0.5
# how long attack lasts
@export_range(0.0, 5.0, 0.05) var active: float = 0.25
# punish window
@export_range(0.0, 5.0, 0.05) var recover: float = 0.4
@export_range(0.0, 20.0, 0.1) var cooldown: float = 3.0
# back to back
@export_range(1, 5) var repeats: int = 1

@export_group("Damage")
@export var damage_hearts: float = 0.5
# false = ignore 3 attackers at once limit(noob/j)
@export var uses_token: bool = true

@export_group("Movement attacks")
# Lunge / Swoop / Charge speed relative to move_speed
@export_range(0.0, 6.0, 0.1) var speed_mult: float = 1.8
# Charge stops after this distance or at a room edge
@export_range(0.0, 60.0, 0.5) var max_distance_tiles: float = 12.0
@export var drops_hazard: bool = false
@export var hazard_hearts: float = 0.5

@export_group("Projectiles")
@export_range(1, 64) var count: int = 1
@export_range(0.0, 360.0, 1.0) var spread_deg: float = 0.0
# ~= 40-60% player base speed
@export_range(20.0, 400.0, 1.0) var projectile_speed: float = 115.0
@export var lead_target: bool = false

@export_group("Area attacks")
# ERUPT radius / SWEEP length
@export_range(0.0, 10.0, 0.25) var radius_tiles: float = 1.0
@export_range(0.0, 360.0, 5.0) var cone_deg: float = 90.0

@export_group("Summon")
@export var summon_data: EnemyData

# if target distance in pixels allows for attack
func is_in_range(distance_pixels: float) -> bool:
	return distance_pixels >= EnemyConstants.tiles_to_pixels(range_min_tiles) \
		and distance_pixels <= EnemyConstants.tiles_to_pixels(range_max_tiles)

# damage in HealthComponent
func resolve_damage(scalar: float = 1.0) -> float:
	return EnemyConstants.hearts_to_damage(damage_hearts) * scalar

# Old code

# extends Resource
# class_name AttackData

# @export_group("Identity")
# @export var id: StringName = &""

# @export_group("Loop timing (seconds)")
# # telegraph window
# @export_range(0.0, 3.0, 0.05) var windup_time: float = 0.3
# # window where hitbox is live, projectile is released
# @export_range(0.0, 3.0, 0.05) var active_time: float = 0.1
# # punish window if atk misses
# @export_range(0.0, 3.0, 0.05) var recover_time: float = 0.4
# @export_range(0.0, 20.0, 0.1) var cooldown: float = 3.0

# @export_group("Targeting (tiles)")
# @export_range(0.0, 40.0, 0.5) var range_tiles: float = 3.0
# # attacks with dead zone, for example, boss cannot charge point blank
# @export_range(0.0, 40.0, 0.5) var minimum_range_tiles: float = 0.0
# @export var requires_line_of_sight: bool = true

# @export_group("Damage")
# @export var damage_hearts: float = 0.5
# @export_range(0.0, 600.0, 10.0) var knockback: float = 0.0

# @export_group("Presentation")
# @export var windup_animation: StringName = &"windup"
# @export var attack_animation: StringName = &"attack"
# @export var recover_animation: StringName = &"recover"
# # wip.
# #@export var windup_sfx: AudioStream
# #@export var attack_sfx: AudioStream

# # returns state the machine enters to execute attack, but subclasses override
# func get_attack_state() -> StringName:
# 	return &"attack"

# # returns trigger range in pixels
# func get_range() -> float:
# 	return EnemyConstants.tiles_to_pixels(range_tiles)

# # returns closest distance this attack should start from
# func get_minimum_range() -> float:
# 	return EnemyConstants.tiles_to_pixels(minimum_range_tiles)

# # reports whether target distance allows attack to start
# func is_in_range(distance_pixels: float) -> bool:
# 	return distance_pixels <= get_range() and distance_pixels >= get_minimum_range()

# # returns damage in HealthComponent units after depth scaling
# func resolve_damage(difficulty_scalar: float = 1.0) -> float:
# 	return EnemyConstants.hearts_to_damage(damage_hearts) * difficulty_scalar

# # returns how long full windup will be, active and recover sequence takes
# func get_total_time() -> float:
# 	return windup_time + active_time + recover_time
