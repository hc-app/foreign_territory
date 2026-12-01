extends AttackData
class_name ProjectileAttackData

enum Pattern {SINGLE, FAN, RING, SPIRAL}

@export_group("Pattern")
@export var pattern: Pattern = Pattern.SINGLE
@export_range(1, 64) var projectile_count: int = 1
# # total arc the volley is spread across, for FAN
# wip
# # added to the aim angle each volley, for ATLAS-style rotating spirals
# wip

@export_group("Projectile")
# fraction of PlayerController.BASE_SPEED
@export_range(0.1, 1.5, 0.05) var speed_ratio: float = 0.5
@export_range(0.1, 10.0, 0.1) var lifetime: float = 3.0
@export_range(0.0, 4.0, 0.1) var muzzle_offset_tiles: float = 0.8
@export_range(1, 16) var pierces: int = 1

@export_group("Aim")
# Patrol Drone leads the player velocity instead of position
@export var lead_target: bool = false
# draws the laser sight that makes predictive aim readable
@export var laser_sight: bool = false

# ranged attacks to projectile spawning atk state
func get_attack_state() -> StringName:
	return &"ranged_attack"

# returns projectile speed in pixels/sec
func resolve_speed() -> float:
	return EnemyConstants.base_player_speed() * speed_ratio

# returns distance from body center where projectiles spawn
func get_muzzle_offset() -> float:
	return EnemyConstants.tiles_to_pixels(muzzle_offset_tiles)

# returns one direction per projectile
func get_directions(aim: Vector2, volley_index: int = 0) -> Array[Vector2]:
	# TODO: SINGLE -> [aim]
    # If there is time
        # TODO: FAN    -> projectile_count across spread_degrees, centred on aim
        # TODO: RING   -> projectile_count across TAU
        # TODO: SPIRAL -> RING rotated by volley_index * spiral_step_degrees
	return [aim]

# returns where to aim given target's position and velocity(or directional speed lol)
func resolve_aim(origin: Vector2, target_position: Vector2, target_velocity: Vector2) -> Vector2:
	# TODO: when lead_target, solve the intercept against resolve_speed()
	return (target_position - origin).normalized()

    