extends Node
class_name BasicAttack

signal attack_fired(target_position: Vector2)

const SHOT_SPACING = 14.0
const SHOT_TEXTURE = preload("res://assets/projectiles/Laser_Bolt_White_16_Right.png")
const HIT_TEXTURE = preload("res://assets/projectiles/Energy_Hit_White_16_Right.png")

var player: PlayerController
var aimed_mode: bool = false
var _attack_timer: float = 0.0


# toggles between automatic targeting and cursor aiming
func _unhandled_key_input(event: InputEvent) -> void:
	if player != null and player.is_alive() and event.is_action_pressed("toggle_aim"):
		aimed_mode = not aimed_mode
		get_viewport().set_input_as_handled()


# fires in the selected direction whenever the basic attack is ready
func _physics_process(delta: float) -> void:
	if not bool(GameData.setting("attacks", true)):
		return
	if player == null or not player.is_alive():
		return
	_attack_timer -= delta
	if _attack_timer > 0.0:
		return
	var target_position: Vector2
	if aimed_mode:
		target_position = player.get_global_mouse_position()
		if target_position.is_equal_approx(player.global_position):
			target_position = player.global_position + Vector2.RIGHT
		var count := 1 + player.relic_controller.get_additional_shots()
		for index in range(count):
			var offset := (float(index) - float(count - 1) * 0.5) * SHOT_SPACING
			fire_at(target_position, offset)
	else:
		var target := find_nearest_enemy()
		if target == null:
			_attack_timer = 0.1
			return
		target_position = target.global_position
		fire_at(target_position)
	attack_fired.emit(target_position)
	_attack_timer = player.attack_interval / player.relic_controller.get_attack_speed_multiplier()


# finds the closest living enemy in the current scene
func find_nearest_enemy() -> EnemyActor:
	var targets := get_nearest_enemies()
	return targets[0] if not targets.is_empty() else null


# returns living enemies sorted from nearest to farthest
func get_nearest_enemies() -> Array[EnemyActor]:
	var ordered: Array[EnemyActor] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as EnemyActor
		if enemy != null and enemy.is_alive():
			ordered.append(enemy)
	ordered.sort_custom(func(a: EnemyActor, b: EnemyActor) -> bool:
		return player.global_position.distance_squared_to(a.global_position) < player.global_position.distance_squared_to(b.global_position)
	)
	return ordered


# spawns a plasma ball in the chosen direction with an optional sideways offset
func fire_at(target_position: Vector2, offset: float = 0.0) -> void:
	if not bool(GameData.setting("attacks", true)):
		return
	var aim := (target_position - player.global_position).normalized()
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var projectile := CombatProjectile.new()
	projectile.source = player
	projectile.primary = true
	projectile.energy = true
	projectile.direction = aim
	var hit := player.roll_attack_hit(player.attack_damage)
	projectile.damage = float(hit["damage"])
	projectile.critical_hit = bool(hit["critical"])
	projectile.sprite_texture = SHOT_TEXTURE
	projectile.sprite_frame_count = 2
	projectile.sprite_fps = 20.0
	projectile.impact_texture = HIT_TEXTURE
	projectile.impact_frame_count = 5
	projectile.impact_fps = 22.0
	player.get_parent().add_child(projectile)
	projectile.global_position = player.global_position + aim * 22.0 + aim.orthogonal() * offset
	AudioManager.play_sfx("player_shoot", -8.0, true)
