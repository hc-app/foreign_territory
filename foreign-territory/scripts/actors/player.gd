extends CharacterBody2D
class_name PlayerController

signal status_changed
signal died

const BASE_HEALTH = 8.0
const BASE_DAMAGE = 6.0
const BASE_SPEED = 120.0
const BASE_ATTACK_INTERVAL = 0.5
const BASE_CRIT_CHANCE = 0.05
const BASE_CRIT_DAMAGE = 0.5
const DAMAGE_FLASH_DURATION = 0.25
const HIT_SHAKE_DURATION: float = 0.18
const HIT_SHAKE_STRENGTH: float = 5.0
const HIT_SCREEN_ALPHA: float = 0.18
const SPRITE_SCENE = preload("res://scenes/actors/player_sprite.tscn")

var attack_damage: float = BASE_DAMAGE
var move_speed: float = BASE_SPEED
var attack_interval: float = BASE_ATTACK_INTERVAL
var crit_chance: float = BASE_CRIT_CHANCE
var crit_damage: float = BASE_CRIT_DAMAGE
var luck: float = 0.0
var area_radius: float = 1.0
var status_potency: float = 1.0
var dash_speed: float = 360.0
var dash_duration: float = 0.25
var dash_cooldown: float = 1.5
var max_dash_charges: int = 1
var dash_charges: int = 1
var arena_bounds: Rect2 = Rect2(-610, -325, 1220, 650)

var health_component: HealthComponent
var basic_attack: BasicAttack
var relic_controller: RelicController
var sprite: AnimatedSprite2D
var _dash_direction: Vector2 = Vector2.RIGHT
var _dash_time_left: float = 0.0
var _dash_recharge_time: float = 0.0
var _invulnerable_time: float = 0.0
var _damage_flash_time: float = 0.0
var _damage_flash_color: Color = Color(1.0, 0.18, 0.18)
var _hit_overlay: ColorRect
var _hit_tween: Tween
var _shake_time: float = 0.0
var _shake_camera: Camera2D
var _camera_original_offset: Vector2 = Vector2.ZERO
var _hurt_time: float = 0.0

# sets up movement collision, combat, and the player's permanent bonuses
func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	collision_mask = 4
	var collision := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(14, 16)
	collision.shape = box
	collision.position = Vector2(0, 2)
	add_child(collision)

	sprite = SPRITE_SCENE.instantiate() as AnimatedSprite2D
	add_child(sprite)
	sprite.play("idle")

	health_component = HealthComponent.new()
	add_child(health_component)
	health_component.setup(BASE_HEALTH)
	health_component.changed.connect(_on_health_changed)
	health_component.died.connect(_on_died)

	basic_attack = BasicAttack.new()
	basic_attack.player = self
	add_child(basic_attack)
	relic_controller = RelicController.new()
	relic_controller.player = self
	add_child(relic_controller)
	basic_attack.attack_fired.connect(relic_controller.on_attack_fired)
	_apply_meta_upgrades()
	_setup_hit_effect()


# moves the player and manages dash charges and immunity frames
func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	_invulnerable_time = maxf(0.0, _invulnerable_time - delta)
	_damage_flash_time = maxf(0.0, _damage_flash_time - delta)
	_hurt_time = maxf(0.0, _hurt_time - delta)
	_update_hit_shake(delta)
	if dash_charges < max_dash_charges:
		_dash_recharge_time -= delta
		if _dash_recharge_time <= 0.0:
			dash_charges += 1
			_dash_recharge_time = dash_cooldown
			status_changed.emit()
	if Input.is_action_just_pressed("dash"):
		_try_dash()
	if _dash_time_left > 0.0:
		velocity = _dash_direction * dash_speed
	else:
		velocity = Input.get_vector("move_left", "move_right", "move_up", "move_down") * move_speed
	move_and_slide()
	position = position.clamp(arena_bounds.position, arena_bounds.end)
	_update_sprite()
	if _dash_time_left > 0.0:
		_dash_time_left = maxf(0.0, _dash_time_left - delta)
		if is_zero_approx(_dash_time_left):
			_dash_time_left = 0.0
	queue_redraw()


# picks the animation and facing direction for the player sprite
func _update_sprite() -> void:
	if sprite == null:
		return
	var color := Color.WHITE
	if _invulnerable_time > 0.0:
		color = Color(0.67, 0.85, 1.0)
	if _damage_flash_time > 0.0:
		color = color.lerp(_damage_flash_color, clampf(_damage_flash_time / DAMAGE_FLASH_DURATION, 0.0, 1.0))
	sprite.modulate = color
	if velocity.x != 0.0:
		sprite.flip_h = velocity.x < 0.0
	if _dash_time_left > 0.0:
		sprite.play("dash")
	elif _hurt_time > 0.0:
		sprite.play("hurt")
	elif velocity.length() > 0.0:
		sprite.play("walk")
	else:
		sprite.play("idle")


# returns how long an animation takes to play once, based on its frames and FPS
func _get_animation_length(animation_name: String) -> float:
	if sprite == null or not sprite.sprite_frames.has_animation(animation_name):
		return 0.0
	var fps := sprite.sprite_frames.get_animation_speed(animation_name)
	if fps <= 0.0:
		return 0.0
	return float(sprite.sprite_frames.get_frame_count(animation_name)) / fps


# draws the equipped aura, shield strength, and damage flash ring around the sprite
func _draw() -> void:
	_draw_pixel_shadow(Vector2(0, 11), 8, 3.5) 
	if relic_controller != null and relic_controller.relic_ids.has("aura"):
		var radius := (88.0 + 10.0 * float(relic_controller.get_level("aura") - 1)) * area_radius
		draw_circle(Vector2.ZERO, radius, Color(0.35, 0.95, 0.4, 0.08))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.5, 1.0, 0.6, 0.38), 2.0)
	if health_component != null:
		var capacity := health_component.shield_capacity
		if capacity > 0.0 and health_component.shield > 0.0:
			var ratio := clampf(health_component.shield / capacity, 0.0, 1.0)
			draw_circle(Vector2.ZERO, 24.0, Color(0.27, 0.65, 1.0, 0.12 * ratio))
			draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 48, Color(0.28, 0.48, 0.66, 0.32), 2.0)
			draw_arc(Vector2.ZERO, 24.0, -PI / 2.0, -PI / 2.0 + TAU * ratio, 48, Color(0.37, 0.82, 1.0), 3.5)
		if health_component.temporary_shield > 0.0:
			draw_circle(Vector2.ZERO, 29.0, Color(0.44, 1.0, 0.87, 0.06))
			draw_arc(Vector2.ZERO, 29.0, 0.0, TAU, 48, Color(0.42, 1.0, 0.91), 2.8)
	if _damage_flash_time > 0.0:
		var strength := clampf(_damage_flash_time / DAMAGE_FLASH_DURATION, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 32.0, 0.0, TAU, 48, Color(_damage_flash_color, strength), 3.0)


func _draw_pixel_shadow(center: Vector2, half_width: int, half_height: int) -> void:
	for y in range(-half_height, half_height + 1):
		var row := float(y) / float(half_height)
		var half := int(round(half_width * sqrt(maxf(0.0, 1.0 - row * row))))
		draw_rect(Rect2(round(center.x) - half, round(center.y) + y, half * 2, 1), Color(0, 0, 0, 0.3))



# tries to spend one dash charge and trigger dash relics
func _try_dash() -> void:
	if dash_charges <= 0 or _dash_time_left > 0.0:
		return
	var input_direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_dash_direction = input_direction if input_direction != Vector2.ZERO else _dash_direction
	var was_full := dash_charges == max_dash_charges
	dash_charges -= 1
	if was_full:
		_dash_recharge_time = dash_cooldown
	_dash_time_left = dash_duration
	if sprite != null:
		sprite.play("dash")
		sprite.set_frame_and_progress(0, 0.0)
	AudioManager.play_sfx("player_dash", -3.0)
	_invulnerable_time = dash_duration + 0.08
	relic_controller.on_dashed()
	status_changed.emit()


# reduces player health unless a dash or recent hit prevents damage
func take_damage(amount: float) -> void:
	if bool(GameData.setting("invincible", false)):
		return
	if _invulnerable_time > 0.0 or not is_alive():
		return
	var previous_shield := health_component.total_shield()
	var previous_health := health_component.health
	health_component.take_damage(relic_controller.mitigate_damage(amount))
	if health_component.health < previous_health:
		_damage_flash_color = Color(1.0, 0.18, 0.18)
		_damage_flash_time = DAMAGE_FLASH_DURATION
		if is_alive():
			_play_hit_effect()
		if is_alive() and sprite != null:
			_hurt_time = _get_animation_length("hurt")
			sprite.play("hurt")
			sprite.frame = 0
	elif health_component.total_shield() < previous_shield:
		_damage_flash_color = Color(0.2, 0.95, 1.0)
		_damage_flash_time = DAMAGE_FLASH_DURATION
	queue_redraw()
	_invulnerable_time = 0.45
	if is_alive():
		relic_controller.on_damaged(previous_shield)
	status_changed.emit()


# applies an in-run or permanent stat modifier by its stat id
func apply_stat_upgrade(stat: String, value: float) -> void:
	match stat:
		"damage":
			attack_damage += value
		"move_speed":
			move_speed += value
		"max_health":
			health_component.increase_max_health(value)
		"attack_speed":
			attack_interval = maxf(0.15, attack_interval * (1.0 - value))
		"shield":
			health_component.add_shield_capacity(value)
		"crit_chance":
			var total_chance := crit_chance + maxf(0.0, value)
			crit_damage += maxf(0.0, total_chance - 1.0) * 1.5
			crit_chance = minf(1.0, total_chance)
		"crit_damage":
			crit_damage += value
		"luck":
			luck += value
		"dash_recharge":
			var old_cooldown := dash_cooldown
			dash_cooldown = maxf(0.35, dash_cooldown * (1.0 - value))
			if dash_charges < max_dash_charges:
				_dash_recharge_time *= dash_cooldown / old_cooldown
		"area_radius":
			area_radius += maxf(0.0, value)
		"status_potency":
			status_potency += maxf(0.0, value)
	status_changed.emit()


# rolls critical damage and converts excess special crit chance into extra crit damage
func roll_attack_hit(base_damage: float, bonus_crit_chance: float = 0.0) -> Dictionary:
	if relic_controller != null:
		base_damage *= relic_controller.get_damage_multiplier()
	var chance := crit_chance + bonus_crit_chance
	var excess := maxf(0.0, chance - 1.0)
	var critical := randf() < minf(1.0, chance)
	var multiplier := 1.0 + crit_damage + excess * 1.5
	return {"damage": base_damage * multiplier if critical else base_damage, "critical": critical}


# returns the resulting damage of an attack without critical hit metadata
func roll_attack_damage(base_damage: float) -> float:
	return float(roll_attack_hit(base_damage)["damage"])


# returns progress toward the next recharged dash charge
func get_dash_recharge_ratio() -> float:
	if dash_charges >= max_dash_charges:
		return 1.0
	return clampf(1.0 - _dash_recharge_time / dash_cooldown, 0.0, 1.0)


# applies meta-upgrade levels once at the beginning of a run
func _apply_meta_upgrades() -> void:
	for entry in GameCatalog.META_UPGRADES:
		if entry["stat"] == "reward_option":
			continue
		var times := GameData.get_level(entry["id"])
		for i in range(times):
			apply_stat_upgrade(entry["stat"], float(entry["value"]))


# reports whether the player can still fight
func is_alive() -> bool:
	return health_component != null and health_component.health > 0.0


# forwards changes to the user interface
func _on_health_changed() -> void:
	status_changed.emit()


# plays the death animation and ends the run
func _on_died() -> void:
	if is_instance_valid(_shake_camera):
		_shake_camera.offset = _camera_original_offset
	_shake_time = 0.0
	if sprite != null:
		sprite.process_mode = Node.PROCESS_MODE_ALWAYS
		sprite.play("death")
	died.emit()


func _setup_hit_effect() -> void:
	var hit_layer := CanvasLayer.new()
	hit_layer.layer = 5
	add_child(hit_layer)

	_hit_overlay = ColorRect.new()
	_hit_overlay.color = Color(1.0, 0.0, 0.0, 0.0)
	_hit_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit_layer.add_child(_hit_overlay)
	_hit_overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)


func _play_hit_effect() -> void:
	# Brief red screen flash.
	if is_instance_valid(_hit_overlay):
		if _hit_tween != null:
			_hit_tween.kill()

		_hit_overlay.color.a = HIT_SCREEN_ALPHA
		_hit_tween = create_tween()
		_hit_tween.tween_property(
			_hit_overlay,
			"color:a",
			0.0,
			DAMAGE_FLASH_DURATION
		)

	# Start camera shake.
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		if _shake_time <= 0.0 or _shake_camera != camera:
			_camera_original_offset = camera.offset
		_shake_camera = camera
		_shake_time = HIT_SHAKE_DURATION


func _update_hit_shake(delta: float) -> void:
	if _shake_time <= 0.0:
		return

	_shake_time = maxf(0.0, _shake_time - delta)

	if not is_instance_valid(_shake_camera):
		return

	if _shake_time > 0.0:
		var strength := HIT_SHAKE_STRENGTH * (
			_shake_time / HIT_SHAKE_DURATION
		)

		_shake_camera.offset = _camera_original_offset + Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		)
	else:
		_shake_camera.offset = _camera_original_offset
