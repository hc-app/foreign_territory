# Revamping to a simpler model

# extends AttackData
# class_name MeleeAttackData

# @export_group("Hitbox")
# @export var hitbox_shape: Shape2D
# @export_range(0.0, 4.0, 0.1) var hitbox_offset_tiles: float = 0.6
# # false lets a sustained swing damage the player on every overlap tick
# @export var hits_once: bool = true

# @export_group("Lunge")
# # 1.0 keeps chase speed; the Feral Dog lunges at 1.8x
# @export_range(1.0, 5.0, 0.1) var lunge_speed_multiplier: float = 1.0
# # 0.0 means a stationary swing; the Feral Dog lunges for 0.25s
# @export_range(0.0, 2.0, 0.05) var lunge_time: float = 0.0
# # locks aim at windup so a dodge during the lunge actually works
# @export var lunge_locks_direction: bool = true


# # routes melee attacks to the lunge-capable attack state
# func get_attack_state() -> StringName:
# 	return &"melee_attack"

# # returns how far in front of the body the hitbox sits, in pixels
# func get_hitbox_offset() -> float:
# 	return EnemyConstants.tiles_to_pixels(hitbox_offset_tiles)

# # will attack drive enemy forward while active
# func is_lunge() -> bool:
# 	return lunge_time > 0.0 and lunge_speed_multiplier > 1.0

# # build hitbox transform to attack state apply to HitboxComponent
# func get_hitbox_transform(aim: Vector2) -> Transform2D:
# 	return Transform2D.IDENTITY
