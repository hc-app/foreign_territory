extends CharacterBody2D
class_name EnemyActor

signal defeated(enemy: EnemyActor, xp_reward: int, tier: String)

# select sprite scene by enemy type, then enemy kind
# enemies without an entry keep the placeholder circle
const SPRITE_SCENES := {
	"feral_dog": "res://scenes/actors/feral_dog.tscn",
	"archer": "res://scenes/actors/archer.tscn"
}

var tier: String = "normal"
var enemy_kind: String = "melee"
var enemy_type: String = "melee"
var enemy_name: String = "Melee"
var floor_number: int = 1
var room_number: int = 1
var move_speed: float = 100.0
var contact_damage: float = 1.0
var xp_reward: int = 5
var health_component: HealthComponent
var armor_component: ArmorComponent
var starts_armored: bool = false
var sprite: AnimatedSprite2D
var _action_time: float = 0.0
var _burn_remaining: float = 0.0
var _burn_dps: float = 0.0
var _burn_tick_timer: float = 0.5
var player: PlayerController
var _attack_timer: float = 1.0
var _crit_flash_time: float = 0.0
var _pull_target: Vector2 = Vector2.ZERO
var _pull_strength: float = 0.0
var _pull_time: float = 0.0
var weak_point_bonus: float = 0.0
var weak_point_time: float = 0.0
var infection_time: float = 0.0
var infection_dps: float = 0.0
var _infection_tick: float = 0.5


# configures the enemy type and room difficulty before it enters the scene
func configure(kind: String, rank: String, floor_index: int, target: PlayerController, room_index: int = 1, type_id: String = "", display_name: String = "") -> void:
	enemy_kind = kind
	enemy_type = type_id if not type_id.is_empty() else kind
	enemy_name = display_name if not display_name.is_empty() else kind.capitalize()
	tier = rank
	floor_number = floor_index
	room_number = room_index
	player = target


# creates the enemy's health and collision setup
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 4
	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0 if tier == "normal" else (20.0 if tier == "elite" else 32.0)
	collision.shape = circle
	add_child(collision)
	if SPRITE_SCENES.has(enemy_type):
		sprite = load(SPRITE_SCENES[enemy_type]).instantiate()
		add_child(sprite)
	var floor_depth := float(maxi(0, floor_number - 1))
	var room_depth := float(maxi(0, room_number - 1))
	var health_scale := pow(2.4, floor_depth) * pow(1.45, room_depth)
	var speed_scale := minf(1.65, pow(1.10, floor_depth) * pow(1.05, room_depth))
	var damage_scale := pow(1.45, floor_depth) * pow(1.15, room_depth)
	var start_health := 10.0 * health_scale
	contact_damage = 1.0 * damage_scale
	if tier == "elite":
		start_health *= 6.0
		contact_damage *= 1.4
	elif tier == "boss":
		start_health *= 18.0
		contact_damage *= 1.75
	move_speed = (110.0 if enemy_kind == "melee" else 85.0) * speed_scale
	if tier == "elite":
		move_speed *= 1.15
	elif tier == "boss":
		move_speed = 92.0 * speed_scale
	xp_reward = 5 + floor_number * 2
	if tier == "elite":
		xp_reward *= 4
	elif tier == "boss":
		xp_reward *= 12
	health_component = HealthComponent.new()
	add_child(health_component)
	health_component.setup(start_health)
	health_component.changed.connect(queue_redraw)
	health_component.died.connect(_on_died)
	armor_component = ArmorComponent.new()
	add_child(armor_component)
	if starts_armored:
		var armor_amount := start_health * (0.8 if tier == "normal" else 0.5)
		armor_component.setup(armor_amount)
	armor_component.changed.connect(queue_redraw)
	if enemy_kind == "ranged" or tier == "boss":
		var initial_delay := 0.9 if tier == "normal" else 0.35
		_attack_timer = maxf(0.15, initial_delay * pow(0.6, floor_depth))


# approaches the player with reduced speed nearby until enemy AI is replaced
func _physics_process(delta: float) -> void:
	_crit_flash_time = maxf(0.0, _crit_flash_time - delta)
	_action_time = maxf(0.0, _action_time - delta)
	_tick_burn(delta)
	_tick_infection(delta)
	weak_point_time = maxf(0.0, weak_point_time - delta)
	if player == null or not player.is_alive() or not is_alive():
		velocity = Vector2.ZERO
		return
	_pull_time = maxf(0.0, _pull_time - delta)
	var to_player := player.global_position - global_position
	var distance := to_player.length()
	var desired_range := 215.0 if enemy_kind == "ranged" or tier == "boss" else 20.0
	var approach_speed := move_speed
	if enemy_kind == "melee" and tier != "boss":
		approach_speed *= clampf((distance - desired_range) / 85.0, 0.0, 1.0)
	velocity = to_player.normalized() * approach_speed if distance > desired_range else Vector2.ZERO
	if _pull_time > 0.0:
		velocity += (_pull_target - global_position).normalized() * _pull_strength
	move_and_slide()
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		if enemy_kind == "ranged" or tier == "boss":
			if distance <= 370.0:
				_fire_projectile(to_player.normalized())
				_play_once("attack")
				var base_cooldown := 1.7 if tier == "normal" else (0.9 if tier == "elite" else 0.7)
				_attack_timer = maxf(0.35, base_cooldown * pow(0.82, float(floor_number - 1)))
		elif distance <= 35.0:
			player.take_damage(contact_damage)
			_play_once("attack")
			_attack_timer = maxf(0.5, 0.9 * pow(0.93, float(floor_number - 1)))
	if sprite != null:
		sprite.flip_h = to_player.x < 0.0
		if _action_time <= 0.0:
			sprite.play("walk" if velocity.length() > 1.0 else "idle")
	queue_redraw()


# plays attack or hurt once, then lets walk/idle take over again
func _play_once(animation_name: String) -> void:
	if sprite == null or not is_alive():
		return
	sprite.play(animation_name)
	sprite.frame = 0
	_action_time = sprite.sprite_frames.get_frame_count(animation_name) / sprite.sprite_frames.get_animation_speed(animation_name)


# draws an enemy body, health bar, and type label with distinct elite and boss colors
func _draw() -> void:
	if not is_alive():
		return
	var color := Color(0.95, 0.45, 0.37)
	var radius := 14.0
	if enemy_kind == "ranged":
		color = Color(0.98, 0.72, 0.3)
	if tier == "elite":
		color = Color(0.78, 0.42, 0.95)
		radius = 20.0
	elif tier == "boss":
		color = Color(0.97, 0.25, 0.57)
		radius = 32.0
	if sprite == null:
		draw_circle(Vector2.ZERO, radius, color)
	if armor_component != null and armor_component.armor > 0.0:
		draw_arc(Vector2.ZERO, radius + 5.0, 0.0, TAU, 32, Color(0.35, 0.78, 1.0), 4.0)
	if _crit_flash_time > 0.0:
		draw_arc(Vector2.ZERO, radius + 3.0, 0.0, TAU, 32, Color(1.0, 0.83, 0.25), 4.0)
	if weak_point_time > 0.0:
		draw_arc(Vector2.ZERO, radius + 8.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.25), 2.0)
	if infection_time > 0.0:
		draw_circle(Vector2(0.0, 6.0), 5.0, Color(0.35, 1.0, 0.45))
	if sprite == null:
		draw_circle(Vector2(0.0, -4.0), 4.0, Color(0.22, 0.1, 0.2))
	if armor_component != null and armor_component.armor > 0.0:
		var armor_ratio := armor_component.armor / armor_component.max_armor
		draw_rect(Rect2(-22.0, -radius - 23.0, 44.0 * armor_ratio, 5.0), Color(0.3, 0.8, 1.0))
	if health_component != null and health_component.health < health_component.max_health:
		var ratio := health_component.health / health_component.max_health
		draw_rect(Rect2(-22.0, -radius - 14.0, 44.0, 5.0), Color(0.2, 0.2, 0.2))
		draw_rect(Rect2(-22.0, -radius - 14.0, 44.0 * ratio, 5.0), Color(0.45, 1.0, 0.53))

	_draw_type_label(radius)


# draws the enemy name above its armor and health bars
func _draw_type_label(radius: float) -> void:
	var label_text := enemy_name
	if tier == "elite":
		label_text = "Elite " + label_text
	elif tier == "boss":
		label_text = "Boss: " + label_text
	var font := ThemeDB.fallback_font
	var font_size := 12
	var text_width := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var baseline := -radius - 30.0
	var label_rect := Rect2(-text_width * 0.5 - 4.0, baseline - font.get_ascent(font_size) - 2.0, text_width + 8.0, font.get_height(font_size) + 4.0)
	draw_rect(label_rect, Color(0.08, 0.08, 0.1, 0.85))
	draw_string(font, Vector2(-text_width * 0.5, baseline), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)


# creates a hostile projectile with the shared combat behavior
func _fire_projectile(direction: Vector2) -> void:
	var projectile := CombatProjectile.new()
	projectile.source = self
	projectile.hostile = true
	projectile.direction = direction
	projectile.speed = 255.0
	projectile.damage = contact_damage * (1.0 if tier == "normal" else 2.0)
	get_parent().add_child(projectile)
	projectile.global_position = global_position + direction * 24.0


# applies damage, armor mitigation, and optional player relic effects
func take_damage(amount: float, is_critical: bool = false, attacker: PlayerController = null, trigger_relics: bool = true, energy_hit: bool = false, direct_hit: bool = false) -> void:
	if amount <= 0.0 or not is_alive():
		return
	if (trigger_relics or direct_hit) and attacker != null and weak_point_time > 0.0:
		amount *= 1.0 + weak_point_bonus
		weak_point_time = 0.0
	var remaining := amount
	if armor_component != null:
		var armor_multiplier := 1.0
		if attacker != null and attacker.relic_controller != null:
			armor_multiplier = attacker.relic_controller.get_armor_damage_multiplier()
		remaining = armor_component.absorb_damage(amount, armor_multiplier)
	_show_damage_feedback(remaining, is_critical)
	health_component.take_damage(remaining)
	if _action_time <= 0.0:
		_play_once("hurt")
	if not is_alive() and energy_hit and attacker != null and attacker.relic_controller != null:
		attacker.relic_controller.on_energy_kill(global_position)
	if trigger_relics and attacker != null and attacker.relic_controller != null:
		attacker.relic_controller.on_enemy_hit(self)


# applies or refreshes a burn without making its ticks reapply the effect
func apply_burn(damage_per_second: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, damage_per_second)
	_burn_remaining = maxf(_burn_remaining, duration)


# applies periodic burning damage while the effect lasts
func _tick_burn(delta: float) -> void:
	if _burn_remaining <= 0.0 or not is_alive():
		return
	_burn_remaining = maxf(0.0, _burn_remaining - delta)
	_burn_tick_timer -= delta
	if _burn_tick_timer <= 0.0:
		take_damage(_burn_dps * 0.5)
		_burn_tick_timer += 0.5
	if _burn_remaining <= 0.0:
		_burn_dps = 0.0


# applies a temporary pull toward a gravity well's position
func apply_gravity_pull(target: Vector2, strength: float, duration: float) -> void:
	_pull_target = target
	_pull_strength = strength * get_stagger_multiplier()
	_pull_time = maxf(_pull_time, duration)


# returns reduced stagger strength while the enemy still has armor
func get_stagger_multiplier() -> float:
	return armor_component.get_stagger_multiplier() if armor_component != null else 1.0


# displays floating damage text and a brief flash for critical hits
func _show_damage_feedback(amount: float, is_critical: bool) -> void:
	var label := Label.new()
	label.text = "CRIT! %.1f" % amount if is_critical else "%.1f" % amount
	var color := Color(1.0, 0.77, 0.2) if is_critical else Color(0.95, 0.97, 1.0)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.08))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_font_size_override("font_size", 26 if is_critical else 17)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 20
	get_parent().add_child(label)
	var radius := 14.0 if tier == "normal" else (20.0 if tier == "elite" else 32.0)
	label.global_position = global_position + Vector2(-34.0 if is_critical else -10.0, -radius - 78.0)
	var tween := get_tree().create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", label.position + Vector2(0.0, -42.0), 0.7)
	tween.tween_property(label, "modulate:a", 0.0, 0.7)
	tween.chain().tween_callback(label.queue_free)
	if is_critical:
		_crit_flash_time = 0.2
		queue_redraw()


# checks whether the enemy can still be targeted
func is_alive() -> bool:
	return health_component != null and health_component.health > 0.0


# reports the enemy's reward values, plays the death animation if it has a sprite, then removes it
func _on_died() -> void:
	remove_from_group("enemies")
	if is_instance_valid(player) and player.relic_controller != null:
		player.relic_controller.on_enemy_defeated(self)
	defeated.emit(self, xp_reward, tier)
	if sprite == null:
		queue_free()
		return
	sprite.play("death")
	sprite.animation_finished.connect(queue_free)


# marks the enemy for one amplified direct hit
func mark_weak_point(bonus: float, duration: float) -> void:
	weak_point_bonus = maxf(weak_point_bonus if weak_point_time > 0.0 else 0.0, bonus)
	weak_point_time = maxf(weak_point_time, duration)


# applies infection separately from burning
func apply_infection(dps: float, duration: float) -> void:
	if not is_alive():
		return
	infection_dps = maxf(infection_dps if infection_time > 0.0 else 0.0, dps)
	infection_time = maxf(infection_time, duration)


# ticks infection without triggering direct-hit effects
func _tick_infection(delta: float) -> void:
	if infection_time <= 0.0 or not is_alive():
		return
	_infection_tick -= delta
	if _infection_tick <= 0.0:
		_infection_tick += 0.5
		take_damage(infection_dps * 0.5, false, player, false)
	infection_time = maxf(0.0, infection_time - delta)
	if infection_time <= 0.0:
		infection_dps = 0.0
		_infection_tick = 0.5
