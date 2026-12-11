extends CharacterBody2D
class_name EnemyActor

signal defeated(enemy: EnemyActor, xp_reward: int, tier: String)

signal spawned_minion(minion: EnemyActor)

# multipliers for enemy data
const TIER_HEALTH := {"normal": 1.0, "elite": 3.0, "boss": 1.0}
const TIER_DAMAGE := {"normal": 1.0, "elite": 1.5, "boss": 1.0}
const TIER_SPEED := {"normal": 1.0, "elite": 1.15, "boss": 1.0}
const TIER_SIZE := {"normal": 1.0, "elite": 1.3, "boss": 1.0}
const TIER_XP := {"normal": 1.0, "elite": 4.0, "boss": 12.0}

# select sprite scene by enemy type
# enemies without an entry keep the placeholder circle
const SPRITE_SCENES := {
	"feral_dog": "res://scenes/actors/feral_dog.tscn",
	"archer": "res://scenes/actors/archer.tscn",
	"irradiated_dog": "res://scenes/actors/feral_dog.tscn",
	"irradiated_archer": "res://scenes/actors/archer.tscn",
	"executioner": "res://scenes/actors/executioner.tscn",
	"charger": "res://scenes/actors/charger.tscn",
	"rat": "res://scenes/actors/rat.tscn",
	"rat_king": "res://scenes/actors/rat.tscn", 
}

# shadow per enemy type: [down, half width, half height] in pixels
const SHADOWS := {
	"feral_dog": [12, 10, 3],
	"irradiated_dog": [8, 10, 2],
	"archer": [8, 10, 3],
	"irradiated_archer": [11, 7, 3],
	"charger": [22, 11, 5],
	"executioner": [20, 14, 4],
}

# extra size for specific enemy types 
const SPRITE_SCALES := {
	"rat_king": 2.5,
}

# seconds before an enemy can play its hurt animation again
const HURT_COOLDOWNS := {
	"executioner": 2.0,
	"melee": 1.0,
}

# projectile art per enemy type; enemies without an entry fire the placeholder circle
const PROJECTILE_STYLES := {
	"archer": {
		"texture": "res://assets/projectiles/Arrow_Red_16_Right.png",
		"frames": 2,
		"fps": 14.0,
		"impact": "res://assets/projectiles/Arrow_Stuck_Red_16_Right.png",
		"impact_frames": 8,
		"impact_fps": 16.0,
	},
	"executioner": {
		"texture": "res://assets/projectiles/Throwing_Axe_Steel_16_Right.png",
		"frames": 8,
		"fps": 25.0,
		"impact": "res://assets/projectiles/Dust_Hit_Stone_16_Right.png",
		"impact_frames": 6,
		"impact_fps": 18.0,
		"scale": 2.0,
	},
}
var _hurt_cooldown: float = 0.0
const THROW_FRAMES := {"executioner": 3}  # attack frame to release executioner projectile
const ELITE_SCALE := 1.5
var _pending_shot: bool = false  # waiting for the throw frame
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
var data: EnemyData
var damage_scalar: float = 1.0
var body_radius: float = 14.0
var _brain: EnemyBrain


# Charger state machine.
enum ChargerState { APPROACH, PREPARE, CHARGE, RECOVER }
var _charger_state: ChargerState = ChargerState.APPROACH
var _charger_timer: float = 0.0
var _charge_direction: Vector2 = Vector2.RIGHT
var _charge_hit_player: bool = false
const CHARGER_TRIGGER_RANGE: float = 400.0
const CHARGER_PREPARE_TIME: float = 0.8
const CHARGER_HARD_PREPARE_TIME: float = 0.4
const CHARGER_CHARGE_TIME: float = 0.9
const CHARGER_RECOVER_TIME: float = 1.0
const CHARGER_SPEED: float = 600.0
const CHARGER_HARD_SPEED: float = 800.0
const CHARGER_HIT_RADIUS: float = 26.0


# Sniper state machine.
enum SniperState { APPROACH, AIM, RECOVER }
var _sniper_state: SniperState = SniperState.APPROACH
var _sniper_timer: float = 0.0
var _sniper_direction: Vector2 = Vector2.RIGHT
const SNIPER_RANGE: float = 800.0
const SNIPER_SPEED: float = 900.0
const SNIPER_HARD_SPEED: float = 1200.0
const SNIPER_AIM_TIME: float = 0.6
const SNIPER_HARD_AIM_TIME: float = 0.3
const SNIPER_COOLDOWN: float = 3.0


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
# creates the enemy's health and collision setup
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 4
	var start_health := _apply_data() if data != null else _apply_legacy_stats()
	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	collision.shape = circle
	add_child(collision)
	if SPRITE_SCENES.has(enemy_type): # no more circles :D
		var sprite_scene := load(SPRITE_SCENES[enemy_type]) as PackedScene
		if sprite_scene != null:
			sprite = sprite_scene.instantiate() as AnimatedSprite2D
			if sprite != null:
				add_child(sprite)
				sprite.scale *= float(SPRITE_SCALES.get(enemy_type, 1.0))
				sprite.play("idle")
	health_component = HealthComponent.new()
	add_child(health_component)
	health_component.setup(start_health)
	health_component.changed.connect(queue_redraw)
	health_component.died.connect(_on_died)
	armor_component = ArmorComponent.new()
	add_child(armor_component)
	var armor_amount := 0.0
	if data != null and data.armor_fraction > 0.0:
		armor_amount = start_health * data.armor_fraction
	elif starts_armored:
		armor_amount = start_health * (0.8 if tier == "normal" else 0.5)
	if armor_amount > 0.0:
		armor_component.setup(armor_amount)
	armor_component.changed.connect(queue_redraw)
	if data != null:
		_brain = EnemyBrain.new()
		add_child(_brain)
		_brain.setup(self)


# sets stats from EnemyData and returns starting health
func _apply_data() -> float:
	var scalar := EnemyConstants.get_level_scalar(floor_number, room_number)
	body_radius = data.radius_px * float(TIER_SIZE.get(tier, 1.0))
	damage_scalar = scalar * float(TIER_DAMAGE.get(tier, 1.0))
	contact_damage = EnemyConstants.hearts_to_damage(data.contact_damage_hearts) * damage_scalar
	move_speed = data.resolve_move_speed(floor_number, room_number, float(TIER_SPEED.get(tier, 1.0)))
	xp_reward = data.resolve_xp(floor_number, float(TIER_XP.get(tier, 1.0)))
	return data.resolve_health(floor_number, room_number, float(TIER_HEALTH.get(tier, 1.0)))


# original stat block, kept for enemy ids that have no EnemyData yet
func _apply_legacy_stats() -> float:
	body_radius = 14.0 if tier == "normal" else (20.0 if tier == "elite" else 32.0)
	var floor_depth := float(maxi(0, floor_number - 1))
	var room_depth := float(maxi(0, room_number - 1))
	var health_scale := pow(2.4, floor_depth) * pow(1.45, room_depth)
	var speed_scale := minf(1.65, pow(1.10, floor_depth) * pow(1.05, room_depth))
	var damage_scale := pow(1.45, floor_depth) * pow(1.15, room_depth)
	var start_health := 10.0 * health_scale
	contact_damage = 1.0 * damage_scale
	if enemy_kind == "sniper":
		start_health *= 0.6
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
	if enemy_kind == "ranged" or tier == "boss":
		var initial_delay := 0.9 if tier == "normal" else 0.35
		_attack_timer = maxf(0.15, initial_delay * pow(0.6, floor_depth))
	return start_health


# Counts living melee enemies chasing the player.
func _count_chasing_enemies() -> int:
	var count: int = 0

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is EnemyActor:
			if enemy == self:
				continue

			if enemy.enemy_kind == "melee" and enemy.tier != "boss":
				if enemy.is_alive():
					count += 1

	return count


func _get_predictive_direction(projectile_speed: float = 255.0, aim_delay: float = 0.0) -> Vector2:
	if player == null:
		return Vector2.RIGHT

	var player_velocity: Vector2 = player.velocity
	var to_player: Vector2 = player.global_position - global_position

	var distance: float = to_player.length()
	var travel_time: float = minf(
		distance / projectile_speed + aim_delay,
		1.5
	)

	var prediction_strength: float = 0.65

	if tier == "elite":
		prediction_strength = 0.85
	elif tier == "boss":
		prediction_strength = 1.0

	var predicted_position: Vector2 = (
		player.global_position
		+ player_velocity * travel_time * prediction_strength
	)

	return (
		predicted_position - global_position
	).normalized()


# approaches the player with reduced speed nearby until enemy AI is replaced
func _physics_process(delta: float) -> void:
	_crit_flash_time = maxf(0.0, _crit_flash_time - delta)
	_action_time = maxf(0.0, _action_time - delta)
	_hurt_cooldown = maxf(0.0, _hurt_cooldown - delta)
	_tick_burn(delta)
	_tick_infection(delta)
	weak_point_time = maxf(0.0, weak_point_time - delta)
	if player == null or not player.is_alive() or not is_alive():
		velocity = Vector2.ZERO
		return
	_pull_time = maxf(0.0, _pull_time - delta)
	if _brain != null:
		velocity = _brain.physics_update(delta)
		if _pull_time > 0.0:
			velocity += (_pull_target - global_position).normalized() * _pull_strength
		move_and_slide()
		var bounds := player.arena_bounds.grow(-body_radius)
		position = position.clamp(bounds.position, bounds.end)
		if sprite != null:
			sprite.flip_h = player.global_position.x < global_position.x
			if _action_time <= 0.0:
				sprite.play("walk" if velocity.length() > 1.0 else "idle")
		queue_redraw()
		return
	var to_player := player.global_position - global_position
	var distance := to_player.length()
	if sprite != null:
		sprite.flip_h = to_player.x < 0.0
		if _action_time <= 0.0:
			sprite.play("walk" if velocity.length() > 1.0 else "idle")
	var desired_range := 215.0 if enemy_kind == "ranged" or tier == "boss" else 20.0
	var approach_speed := move_speed
	if enemy_kind == "melee" and tier != "boss":
		approach_speed *= clampf((distance - desired_range) / 85.0, 0.0, 1.0)
	
	if enemy_kind == "charger" and tier != "boss" and bool(GameData.setting("charger", true)):
		_process_charger(delta, to_player, distance)
		queue_redraw()
		return

	if enemy_kind == "sniper" and tier != "boss" and bool(GameData.setting("sniper", true)):
		_process_sniper(delta, to_player, distance)
		queue_redraw()
		return

	# Hard Mode only: stop ranged enemies when more than 10 melee enemies are alive.
	var should_stop: bool = false
	if bool(GameData.setting("stop", GameData.is_hard_mode())) and enemy_kind == "ranged" and tier != "boss":
		should_stop = _count_chasing_enemies() > 10

	if should_stop:
		velocity = Vector2.ZERO
	else:
		velocity = to_player.normalized() * approach_speed if distance > desired_range else Vector2.ZERO

	if _pull_time > 0.0:
		velocity += (_pull_target - global_position).normalized() * _pull_strength
	move_and_slide()
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		if enemy_kind == "ranged" or tier == "boss":
			if distance <= 370.0:
				if distance <= 370.0:
					if THROW_FRAMES.has(enemy_type) and sprite != null:  # wait for the throw frame
						_pending_shot = true
					else:
						_shoot_at_player()  # other enemies still fire right away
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
			if velocity.length() > 1.0:
				sprite.play("walk")
			else:
				sprite.play("idle")
	queue_redraw()


func _shoot_at_player() -> void:
	if player == null or not is_alive():
		return
	if bool(GameData.setting("predict", GameData.is_hard_mode())):
		_fire_projectile(_get_predictive_direction())
	else:
		_fire_projectile((player.global_position - global_position).normalized())


func _on_sprite_frame_changed() -> void:
	if _pending_shot and sprite.animation == "attack" and sprite.frame == THROW_FRAMES.get(enemy_type, -1):
		_pending_shot = false
		_shoot_at_player()


# Runs charger movement separately from regular melee/ranged AI.
func _process_charger(delta: float, to_player: Vector2, distance: float) -> void:
	var was_charging := _charger_state == ChargerState.CHARGE
	_charger_timer -= delta
	match _charger_state:
		ChargerState.APPROACH:
			if distance <= CHARGER_TRIGGER_RANGE:
				_charger_state = ChargerState.PREPARE
				_charger_timer = float(GameData.setting("prepare", CHARGER_HARD_PREPARE_TIME if GameData.is_hard_mode() else CHARGER_PREPARE_TIME))
				velocity = Vector2.ZERO
			else:
				velocity = to_player.normalized() * move_speed
		ChargerState.PREPARE:
			velocity = Vector2.ZERO
			if _charger_timer <= 0.0:
				_charge_direction = to_player.normalized()
				_charger_state = ChargerState.CHARGE
				AudioManager.play_sfx("charger_dash", -6.0)	
				_charger_timer = CHARGER_CHARGE_TIME
				_charge_hit_player = false
		ChargerState.CHARGE:
			var charge_speed: float = float(GameData.setting("charge_speed", CHARGER_HARD_SPEED if GameData.is_hard_mode() else CHARGER_SPEED))
			velocity = _charge_direction * charge_speed
			if _charger_timer <= 0.0:
				_charger_state = ChargerState.RECOVER
				_charger_timer = CHARGER_RECOVER_TIME
				velocity = Vector2.ZERO
		ChargerState.RECOVER:
			velocity = Vector2.ZERO
			if _charger_timer <= 0.0:
				_charger_state = ChargerState.APPROACH

	# Preserve the game's existing gravity-pull effect.
	if _pull_time > 0.0:
		velocity += (_pull_target - global_position).normalized() * _pull_strength
	var previous_position := global_position
	move_and_slide()
	
	# Keep the Charger inside the arena.
	var bounds: Rect2 = player.arena_bounds
	var margin := Vector2(22.0, 22.0)

	var min_position := bounds.position + margin
	var max_position := bounds.end - margin

	var clamped_position := position.clamp(
		min_position,
		max_position
	)

	var hit_x := not is_equal_approx(position.x, clamped_position.x)
	var hit_y := not is_equal_approx(position.y, clamped_position.y)

	position = clamped_position

	# Slide along walls instead of ending the charge.
	if _charger_state == ChargerState.CHARGE:
		if hit_x:
			var slide_y := _charge_direction.y
			if absf(slide_y) < 0.01:
				slide_y = 1.0 if to_player.y >= 0.0 else -1.0
			_charge_direction = Vector2(0.0, signf(slide_y))

		if hit_y:
			var slide_x := _charge_direction.x
			if absf(slide_x) < 0.01:
				slide_x = 1.0 if to_player.x >= 0.0 else -1.0
			_charge_direction = Vector2(signf(slide_x), 0.0)

		# At a corner, redirect toward the player.
		if hit_x and hit_y:
			_charge_direction = (
				player.global_position - global_position
			).normalized()

	# Check the entire dash segment to avoid missing hits at high speed.
	if was_charging and not _charge_hit_player:
		var closest := Geometry2D.get_closest_point_to_segment(
			player.global_position, previous_position, global_position
		)
		if closest.distance_to(player.global_position) <= CHARGER_HIT_RADIUS:
			player.take_damage(contact_damage * 2.0)
			_charge_hit_player = true
	if sprite != null and _action_time <= 0.0:  # animate each charger state
		var facing := _charge_direction.x if _charger_state == ChargerState.CHARGE else to_player.x
		sprite.flip_h = facing < 0.0
		match _charger_state:
			ChargerState.PREPARE:
				_play_if_exists("prepare", "idle")
			ChargerState.CHARGE:
				_play_if_exists("charge", "walk")
			ChargerState.RECOVER:
				_play_if_exists("recover", "idle")
			_:
				sprite.play("walk" if velocity.length() > 1.0 else "idle")



func _play_if_exists(animation_name: String, fallback: String) -> void:
	sprite.play(animation_name if sprite.sprite_frames.has_animation(animation_name) else fallback)


# Snipers lock their aim before firing, giving the player time to dodge.
func _process_sniper(delta: float, to_player: Vector2, distance: float) -> void:
	_sniper_timer -= delta
	velocity = Vector2.ZERO
	match _sniper_state:
		SniperState.APPROACH:
			if distance <= SNIPER_RANGE:
				_sniper_direction = to_player.normalized()
				_sniper_state = SniperState.AIM
				AudioManager.play_sfx("sniper_warning", -2.0)
				_sniper_timer = float(GameData.setting("aim", SNIPER_HARD_AIM_TIME if GameData.is_hard_mode() else SNIPER_AIM_TIME))
			else:
				velocity = to_player.normalized() * move_speed
		SniperState.AIM:
			if bool(GameData.setting("tracking", true)):
				_sniper_direction = to_player.normalized()
			if _sniper_timer <= 0.0:
				var bullet_speed: float = float(GameData.setting("bullet_speed", SNIPER_HARD_SPEED if GameData.is_hard_mode() else SNIPER_SPEED))
				_fire_projectile(_sniper_direction, bullet_speed, 3.0)
				_sniper_state = SniperState.RECOVER
				_sniper_timer = SNIPER_COOLDOWN
		SniperState.RECOVER:
			if distance > SNIPER_RANGE:
				velocity = to_player.normalized() * move_speed
			if _sniper_timer <= 0.0:
				_sniper_state = SniperState.APPROACH
	if _pull_time > 0.0:
		velocity += (_pull_target - global_position).normalized() * _pull_strength
	move_and_slide()


# plays attack or hurt once, then lets walk/idle take over again
func _play_once(animation_name: String) -> void:
	if sprite == null or not is_alive() or not sprite.sprite_frames.has_animation(animation_name):
		return
	var fps := sprite.sprite_frames.get_animation_speed(animation_name)
	if fps <= 0.0:
		return
	sprite.play(animation_name)
	sprite.frame = 0
	sprite.frame_progress = 0.0
	_action_time = float(sprite.sprite_frames.get_frame_count(animation_name)) / fps


# draws an enemy body, health bar, and type label with distinct elite and boss colors
func _draw() -> void:
	if _brain != null and _brain.is_hidden():
		_brain.draw_overlay(self)
		return
	if not is_alive():
		return
	var color := Color(0.95, 0.45, 0.37)
	var radius := 14.0
	if enemy_kind == "ranged":
		color = Color(0.98, 0.72, 0.3)
	elif enemy_kind == "charger":
		color = Color(1.0, 0.38, 0.16)
	elif enemy_kind == "sniper":
		color = Color(0.2, 0.8, 0.7)
	if tier == "elite":
		color = Color(0.78, 0.42, 0.95)
		radius = 20.0
	elif tier == "boss":
		color = Color(0.97, 0.25, 0.57)
		radius = 32.0
	if SHADOWS.has(enemy_type):  # hand-tuned shadow for this enemy type
		var s: Array = SHADOWS[enemy_type]
		var grow := ELITE_SCALE if tier == "elite" else 1.0  # NEW: bigger shadow for elites
		_draw_pixel_shadow(Vector2(0, round(s[0] * grow)), int(s[1] * grow), int(s[2] * grow))
	else:  # everyone else: shadow based on size
		_draw_pixel_shadow(Vector2(0, round(radius * 0.5)), int(radius * 0.7), int(radius * 0.2) + 1)
	if enemy_kind == "charger" and _charger_state == ChargerState.PREPARE:
		color = Color(1.0, 0.8, 0.2)
	if enemy_kind == "charger" and _charger_state == ChargerState.CHARGE:
		color = Color(1.0, 0.15, 0.12)
	if enemy_kind == "sniper" and _sniper_state == SniperState.AIM:
		draw_line(Vector2.ZERO, _sniper_direction * SNIPER_RANGE, Color(1.0, 0.15, 0.15, 0.85), 2.0)
	if sprite == null:
		if data != null:
			color = data.color if tier != "elite" else data.color.lerp(Color(0.78, 0.42, 0.95), 0.5)
			radius = body_radius
		draw_circle(Vector2.ZERO, radius, color)
	elif tier != "normal":
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, color, 2.0)
	if enemy_kind == "sniper":
		draw_arc(Vector2.ZERO, radius - 3.0, 0.0, TAU, 24, Color(0.2, 0.9, 0.8), 2.0)
	if enemy_kind == "charger" and _charger_state == ChargerState.PREPARE:
		draw_line(Vector2.ZERO, to_local(player.global_position).normalized() * 55.0, Color(1.0, 0.85, 0.2, 0.75), 3.0)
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
	if _brain != null:
		_brain.draw_overlay(self)

func _draw_pixel_shadow(center: Vector2, half_width: int, half_height: int) -> void:
	for y in range(-half_height, half_height + 1):
		var row := float(y) / float(half_height)
		var half := int(round(half_width * sqrt(maxf(0.0, 1.0 - row * row))))
		draw_rect(Rect2(round(center.x) - half, round(center.y) + y, half * 2, 1), Color(0, 0, 0, 0.3))

# draws the enemy name above its armor and health bars
func _draw_type_label(radius: float) -> void:
	var label_text := enemy_name
	if tier == "elite":
		label_text = "Elite " + label_text
	elif tier == "boss":
		label_text = "Boss: " + label_text
	if data != null and data.shows_boss_label:
		label_text = "Boss: " + enemy_name
	if _brain != null and OS.is_debug_build():
		label_text += " [%s]" % _brain.get_state_name()
	var font := ThemeDB.fallback_font
	var font_size := 8
	var text_width := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var label_bottom := -radius - 4.0
	if armor_component != null and armor_component.armor > 0.0:
		label_bottom = -radius - 25.0
	elif health_component != null and health_component.health < health_component.max_health:
		label_bottom = -radius - 16.0
	var baseline := label_bottom - font.get_descent(font_size) - 1.0
	var label_rect := Rect2(-text_width * 0.5 - 3.0, baseline - font.get_ascent(font_size) - 1.0, text_width + 6.0, font.get_height(font_size) + 2.0)
	draw_rect(label_rect, Color(0.08, 0.08, 0.1, 0.85))
	draw_string(font, Vector2(-text_width * 0.5, baseline), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)


# creates a hostile projectile with the shared combat behavior
func _fire_projectile(direction: Vector2, speed: float = 255.0, damage_multiplier: float = 1.0) -> void:
	if enemy_kind == "sniper" and tier != "boss":
		AudioManager.play_sfx("sniper_shoot", -4.0)
	else:
		AudioManager.play_sfx("enemy_shoot", -10.0, true)
	var projectile := CombatProjectile.new()
	projectile.source = self
	projectile.hostile = true
	projectile.direction = direction
	projectile.speed = speed
	projectile.damage = contact_damage * damage_multiplier * (1.0 if tier == "normal" else 2.0)
	apply_projectile_style(projectile)
	get_parent().add_child(projectile)
	projectile.global_position = global_position + direction * 24.0

# projectile art for enemy
func apply_projectile_style(projectile: CombatProjectile) -> void:
	if not PROJECTILE_STYLES.has(enemy_type):
		return
	var style: Dictionary = PROJECTILE_STYLES[enemy_type]
	projectile.sprite_texture = load(style["texture"])
	projectile.sprite_frame_count = style["frames"]
	projectile.sprite_fps = style["fps"]
	projectile.impact_texture = load(style["impact"])
	projectile.impact_frame_count = style["impact_frames"]
	projectile.impact_fps = style["impact_fps"]
	projectile.sprite_scale = style.get("scale", 1.0)

# applies damage, armor mitigation, and optional player relic effects
func take_damage(amount: float, is_critical: bool = false, attacker: PlayerController = null, trigger_relics: bool = true, energy_hit: bool = false, direct_hit: bool = false) -> void:
	if not bool(GameData.setting("attacks", true)):
		return
	if amount <= 0.0 or not is_alive():
		return
	if _brain != null and _brain.is_hidden():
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
	var attacking := sprite != null and sprite.animation == "attack" and _action_time > 0.0  # don't interrupt attacks
	if is_alive() and _hurt_cooldown <= 0.0 and not attacking: 
		_play_once("hurt")
		_hurt_cooldown = HURT_COOLDOWNS.get(enemy_type, HURT_COOLDOWNS.get(enemy_kind, 0.0))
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
	label.add_theme_font_override("font", ThemeDB.fallback_font)
	label.add_theme_constant_override("outline_size", 2 if is_critical else 1)
	label.add_theme_font_size_override("font_size", 12 if is_critical else 9)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 20
	get_parent().add_child(label)
	var radius := body_radius
	label.size = label.get_combined_minimum_size()
	var label_bottom := -radius - 4.0
	if armor_component != null and armor_component.armor > 0.0:
		label_bottom = -radius - 25.0
	elif health_component != null and (health_component.health < health_component.max_health or amount > 0.0):
		label_bottom = -radius - 16.0
	var name_top := label_bottom - ThemeDB.fallback_font.get_height(8) - 2.0
	label.global_position = global_position + Vector2(-label.size.x * 0.5, name_top - label.size.y - 3.0)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", label.position + Vector2(0.0, -20.0), 0.7)
	tween.tween_property(label, "modulate:a", 0.0, 0.7)
	tween.chain().tween_callback(label.queue_free)
	if is_critical:
		_crit_flash_time = 0.2
		queue_redraw()


# checks whether the enemy can still be targeted
func is_alive() -> bool:
	return health_component != null and health_component.health > 0.0


# reports enemy's reward values, plays the death animation if it has a sprite, then removes it
func _on_died() -> void:
	if _brain != null:
		_brain.release_token()
		modulate = Color.WHITE
	remove_from_group("enemies")
	if is_instance_valid(player) and player.relic_controller != null:
		player.relic_controller.on_enemy_defeated(self)
	defeated.emit(self, xp_reward, tier)
	velocity = Vector2.ZERO
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	queue_redraw()
	if sprite == null or not sprite.sprite_frames.has_animation("death"):
		queue_free()
		return
	sprite.animation_finished.connect(queue_free, CONNECT_ONE_SHOT)
	sprite.play("death")
	sprite.frame = 0
	sprite.frame_progress = 0.0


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

# remove enemy without rewards or relics, efficiency perchance
func despawn() -> void:
	if not is_alive() or is_queued_for_deletion():
		return
	remove_from_group("enemies")
	defeated.emit(self, 0, tier)
	queue_free()
