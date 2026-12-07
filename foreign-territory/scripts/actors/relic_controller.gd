extends Node2D
class_name RelicController

var player: PlayerController
var relic_ids: Array[String] = []
var relic_levels: Dictionary = {}
var relic_rarities: Dictionary = {}
var _aura_timer: float = 0.6
var _railgun_timer: float = 3.0
var _porcupine_cooldown: float = 0.0
var _metal_timer: float = 0.2
var _orbit_angle: float = 0.0
var _chain_cooldown: float = 0.0
var _gravity_timer: float = 7.0
var _gravity_duration: float = 0.0
var _gravity_position: Vector2 = Vector2.ZERO
var armor_capacity: float = 0.0
var armor_durability: float = 0.0
var _timers: Dictionary = {}
var _engineering_boost: float = 0.0
var _energy_boost: float = 0.0
var _adaptation_time: float = 0.0
var _evolution_stacks: int = 0
var _evolution_time: float = 0.0
var _basic_attacks: int = 0
var _movement_charge: float = 0.0
var _shield_charge: float = 0.0
var _last_shield: float = 0.0
var _orbit_bonus: int = 0
var _orbit_bonus_time: float = 0.0
var _previous_position: Vector2 = Vector2.ZERO
var _position_initialized: bool = false

const PERIODS = {
	"meteor": 5.0, "combat_drone": 2.0, "target_scanner": 4.0, "sniper": 3.0,
	"execution": 5.0, "parallel_processing": 6.0, "twin_drones": 2.5,
	"autonomous_network": 4.0, "recursive_targeting": 4.0, "singularity_core": 5.0,
	"regenerative_tissue": 4.0, "symbiotic_organism": 4.0, "capacitor": 3.0,
	"reactor_overload": 8.0, "salvage_drone": 4.0, "cybernetics": 5.0,
	"overclock": 6.0, "metabolism": 5.0,
}
const ENGINEERING_TIMERS = ["meteor", "combat_drone", "target_scanner", "sniper", "execution", "parallel_processing", "twin_drones", "autonomous_network", "recursive_targeting", "singularity_core", "salvage_drone", "cybernetics", "overclock"]


# runs periodic relic effects independently of the basic attack
func _physics_process(delta: float) -> void:
	if player == null or not player.is_alive():
		return
	_porcupine_cooldown = maxf(0.0, _porcupine_cooldown - delta)
	_chain_cooldown = maxf(0.0, _chain_cooldown - delta)
	if relic_ids.has("gravity_well"):
		_gravity_timer -= delta
		if _gravity_timer <= 0.0:
			_start_gravity_well()
			_gravity_timer = maxf(3.5, 7.0 - 0.6 * float(get_level("gravity_well") - 1))
			_on_energy_activation()
		if _gravity_duration > 0.0:
			_tick_gravity_well(delta)
	_tick_augmentations(delta)
	if relic_ids.has("aura"):
		_aura_timer -= delta
		if _aura_timer <= 0.0:
			_tick_aura()
			_aura_timer = 0.6
			_on_energy_activation()
	if relic_ids.has("piercing_shot"):
		_railgun_timer -= delta
		if _railgun_timer <= 0.0:
			_fire_piercing_shot()
			_railgun_timer = maxf(1.2, 3.0 - 0.3 * float(get_level("piercing_shot") - 1))
			_on_energy_activation()
	if relic_ids.has("metallokinesis"):
		_orbit_angle += delta * 2.2
		_metal_timer -= delta
		if _metal_timer <= 0.0:
			_tick_metal()
			_metal_timer = 0.2
		queue_redraw()


# draws orbiting scrap metal and the active gravity field
func _draw() -> void:
	if relic_ids.has("metallokinesis"):
		for index in range(_metal_count()):
			var offset := _metal_offset(index)
			draw_circle(offset, 10.0, Color(0.76, 0.82, 0.88))
			draw_circle(offset, 4.0, Color(0.28, 0.39, 0.47))
	if relic_ids.has("combat_drone"):
		draw_circle(Vector2(-30.0, -24.0), 7.0, Color(0.48, 0.72, 0.95))
	if relic_ids.has("twin_drones"):
		draw_circle(Vector2(30.0, -24.0), 7.0, Color(0.48, 0.72, 0.95))
	if _gravity_duration > 0.0:
		var radius := 140.0 * player.area_radius * get_power("gravity_well")
		draw_circle(to_local(_gravity_position), radius, Color(0.5, 0.35, 1.0, 0.08))
		draw_arc(to_local(_gravity_position), radius, 0.0, TAU, 48, Color(0.68, 0.49, 1.0, 0.65), 3.0)


# adds a new relic with its rolled rarity or increases the level of an owned relic
func add_relic(relic_id: String, rarity: String = "common") -> bool:
	var entry := GameCatalog.find_entry(GameCatalog.RELICS, relic_id)
	if entry.is_empty():
		return false
	var previous_bonus := _extra_dash_bonus() if relic_id == "extra_dash" else 0
	var previous_armor := armor_capacity
	var previous_period := get_period(relic_id) if PERIODS.has(relic_id) else 0.0
	if relic_ids.has(relic_id):
		if get_level(relic_id) >= int(entry.get("max_level", GameCatalog.MAX_RELIC_LEVEL)):
			return false
		relic_levels[relic_id] = get_level(relic_id) + 1
	else:
		relic_ids.append(relic_id)
		relic_levels[relic_id] = 1
		relic_rarities[relic_id] = rarity
	if relic_id == "extra_dash":
		var added_charges := _extra_dash_bonus() - previous_bonus
		player.max_dash_charges += added_charges
		player.dash_charges += added_charges
	if relic_id == "shield_conversion" and get_level(relic_id) == 1:
		player.health_component.add_shield_capacity(2.0)
		_last_shield = player.health_component.shield
	if relic_id == "reinforced_plating":
		armor_capacity = 4.0 * get_power(relic_id)
		armor_durability += armor_capacity - previous_armor
	if PERIODS.has(relic_id):
		if _timers.has(relic_id):
			_timers[relic_id] = float(_timers[relic_id]) * get_period(relic_id) / previous_period
		else:
			_timers[relic_id] = get_period(relic_id)
	queue_redraw()
	player.status_changed.emit()
	return true


# returns the current level of an owned relic
func get_level(relic_id: String) -> int:
	return int(relic_levels.get(relic_id, 0))


# returns the rarity assigned when the relic was acquired
func get_rarity(relic_id: String) -> String:
	return str(relic_rarities.get(relic_id, "common"))


# scales an owned relic's effect according to its level
func get_power(relic_id: String) -> float:
	if not relic_ids.has(relic_id):
		return 0.0
	var power := (1.0 + 0.3 * float(get_level(relic_id) - 1)) * (1.0 + 0.25 * (GameCatalog.rarity_scale(get_rarity(relic_id)) - 1.0))
	if _energy_boost > 0.0 and relic_id != "reactor_overload":
		var entry := GameCatalog.find_entry(GameCatalog.RELICS, relic_id)
		if entry.get("archetype") == "Energy":
			power *= 1.0 + 0.3 * get_power("reactor_overload")
	return power


# calculates additional dash charges granted by the reserve thruster
func _extra_dash_bonus() -> int:
	if not relic_ids.has("extra_dash"):
		return 0
	return 1 + int(floor(float(get_level("extra_dash") - 1) / 2.0)) + (1 if get_rarity("extra_dash") == "legendary" else 0)


# returns the number of additional plasma shots granted by twin plasma
func get_additional_shots() -> int:
	if not relic_ids.has("extra_shot"):
		return 0
	return mini(5, get_level("extra_shot") + int(floor(GameCatalog.rarity_scale(get_rarity("extra_shot")) - 1.0)))


# triggers scrap volleys and additional auto-targeted plasma shots
func on_attack_fired(_target_position: Vector2) -> void:
	_basic_attacks += 1
	if relic_ids.has("adaptive_arsenal") and _basic_attacks % 4 == 0:
		var aim := (_target_position - player.global_position).normalized()
		for index in range(2 + get_level("adaptive_arsenal")):
			_spawn_round(player.global_position, aim.rotated((float(index) - 1.0) * 0.18), player.attack_damage * 0.5 * get_power("adaptive_arsenal"))
	var additional := get_additional_shots()
	if player.basic_attack.aimed_mode or additional == 0:
		return
	var targets := player.basic_attack.get_nearest_enemies()
	if targets.is_empty():
		return
	for index in range(additional):
		var target := targets[mini(index + 1, targets.size() - 1)]
		player.basic_attack.fire_at(target.global_position)


# applies relic effects that trigger on a successful dash
func on_dashed() -> void:
	if relic_ids.has("dash_shield"):
		player.health_component.grant_temporary_shield(2.0 * get_power("dash_shield"))
		AudioManager.play_sfx("shield_generate", -3.0)
		_on_energy_activation()


# applies burn and occasionally chains lightning from a successful hit
func on_enemy_hit(enemy: EnemyActor) -> void:
	if relic_ids.has("parasitic_seed") and enemy.is_alive():
		enemy.apply_infection(player.attack_damage * 0.2 * get_power("parasitic_seed") * player.status_potency, 3.0)
	if relic_ids.has("burn") and enemy.is_alive():
		enemy.apply_burn(1.5 * get_power("burn") * player.status_potency, (3.0 + float(get_level("burn") - 1) * 0.5) * player.status_potency)
	if relic_ids.has("chain_lightning") and _chain_cooldown <= 0.0:
		var chance := minf(0.75, 0.22 + 0.08 * float(get_level("chain_lightning") - 1))
		if randf() < chance:
			_chain_cooldown = 0.6
			_chain_lightning(enemy)
			_on_energy_activation()


# returns the amount of extra damage attacks apply to an armor layer
func get_armor_damage_multiplier() -> float:
	if not relic_ids.has("armor_breaker"):
		return 1.0
	return 1.0 + (1.5 + 0.6 * float(get_level("armor_breaker") - 1)) * (1.0 + 0.25 * (GameCatalog.rarity_scale(get_rarity("armor_breaker")) - 1.0))


# heals the player after an enemy wave is cleared
func on_room_cleared() -> void:
	_evolution_stacks = 0
	_evolution_time = 0.0
	_orbit_bonus = 0
	_gravity_duration = 0.0
	_position_initialized = false
	_movement_charge = 0.0
	if relic_ids.has("emergency_repairs"):
		player.health_component.heal((1.0 + 0.7 * float(get_level("emergency_repairs") - 1)) * (1.0 + 0.25 * (GameCatalog.rarity_scale(get_rarity("emergency_repairs")) - 1.0)))


# returns how close a pickup can be before it is collected automatically
func get_pickup_radius() -> float:
	if not relic_ids.has("scrap_collector"):
		return 17.0
	return 24.0 + 40.0 * get_power("scrap_collector")


# releases porcupine spikes after an accepted hit when the cooldown is ready
func on_damaged(previous_shield: float = 0.0) -> void:
	if relic_ids.has("adaptive_membrane"):
		_adaptation_time = 3.0
	if relic_ids.has("spore_release") and _ready_event("spore_release", 4.0):
		for enemy in player.basic_attack.get_nearest_enemies():
			if enemy.global_position.distance_to(player.global_position) <= 110.0 * player.area_radius:
				enemy.apply_infection(player.attack_damage * 0.25 * get_power("spore_release") * player.status_potency, 3.0)
	if relic_ids.has("volatile_shield") and previous_shield > 0.0 and player.health_component.total_shield() <= 0.0 and _ready_event("volatile_shield", 3.0):
		_pulse(player.global_position, 120.0, player.attack_damage * get_power("volatile_shield"), true)
		_on_energy_activation()
	if not relic_ids.has("porcupine") or _porcupine_cooldown > 0.0:
		return
	_porcupine_cooldown = 5.0
	var count := 10 + (get_level("porcupine") - 1) * 2
	var scene_root := player.get_parent()
	for index in range(count):
		var direction := Vector2.RIGHT.rotated(TAU * float(index) / float(count))
		var spike := CombatProjectile.new()
		spike.source = player
		spike.secondary = true
		spike.direction = direction
		spike.speed = 400.0
		spike.lifetime = 1.1
		var hit := player.roll_attack_hit(player.attack_damage * 0.7 * get_power("porcupine"))
		spike.damage = float(hit["damage"])
		spike.critical_hit = bool(hit["critical"])
		spike.position = scene_root.to_local(player.global_position + direction * 24.0)
		scene_root.call_deferred("add_child", spike)


# calls down a meteor near a currently living enemy
func _spawn_meteor() -> void:
	var target := player.basic_attack.find_nearest_enemy()
	if target == null:
		return
	var meteor := MeteorStrike.new()
	meteor.player = player
	meteor.damage = player.attack_damage * (1.6 * get_power("meteor")) + 4.0
	meteor.radius = (78.0 + 10.0 * float(get_level("meteor") - 1)) * player.area_radius
	player.get_parent().add_child(meteor)
	meteor.global_position = target.global_position


# damages all enemies within the radiation field radius
func _tick_aura() -> void:
	var radius := (88.0 + 10.0 * float(get_level("aura") - 1)) * player.area_radius
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as EnemyActor
		if enemy != null and enemy.is_alive() and player.global_position.distance_to(enemy.global_position) <= radius:
			var hit := player.roll_attack_hit(player.attack_damage * 0.45 * get_power("aura"))
			enemy.take_damage(float(hit["damage"]), bool(hit["critical"]), player, true, true)


# fires a lingering railgun beam through the highest-health target and beyond
func _fire_piercing_shot() -> void:
	var target: EnemyActor
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as EnemyActor
		if enemy != null and enemy.is_alive():
			if target == null or enemy.health_component.max_health > target.health_component.max_health:
				target = enemy
	if target == null:
		return
	var to_target := target.global_position - player.global_position
	var direction := to_target.normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var beam := RailgunBeam.new()
	beam.z_index = 12
	beam.direction = direction
	beam.beam_length = maxf(900.0, to_target.length() + 450.0)
	player.get_parent().add_child(beam)
	beam.global_position = player.global_position
	var hit := player.roll_attack_hit(player.attack_damage * 1.6 * get_power("piercing_shot"), 0.5)
	var maximum_hits := 2 + int(floor(float(get_level("piercing_shot")) / 2.0))
	beam.fire(player, float(hit["damage"]), bool(hit["critical"]), maximum_hits, target)

# returns the number of orbiting metal pieces at the current relic level
func _metal_count() -> int:
	return 2 + get_level("metallokinesis") + _orbit_bonus


# positions each metal piece evenly around the player's orbit
func _metal_offset(index: int) -> Vector2:
	var count := _metal_count()
	var radius := (75.0 + float(get_level("metallokinesis") - 1) * 5.0) * player.area_radius
	return Vector2.RIGHT.rotated(_orbit_angle + TAU * float(index) / float(count)) * radius


# damages enemies touched by rotating scrap metal
func _tick_metal() -> void:
	for index in range(_metal_count()):
		var point := player.global_position + _metal_offset(index)
		for node in get_tree().get_nodes_in_group("enemies"):
			var enemy := node as EnemyActor
			if enemy != null and enemy.is_alive() and point.distance_to(enemy.global_position) <= 25.0:
				var hit := player.roll_attack_hit(player.attack_damage * 0.4 * get_power("metallokinesis"))
				enemy.take_damage(float(hit["damage"]), bool(hit["critical"]), player)


# jumps lightning between nearby enemies without triggering another chain
func _chain_lightning(first_enemy: EnemyActor) -> void:
	var source_position := first_enemy.global_position
	var hit_ids: Array[int] = [first_enemy.get_instance_id()]
	var jumps := 1 + int(floor(float(get_level("chain_lightning") - 1) / 2.0))
	for _jump in range(jumps):
		var target: EnemyActor
		var best_distance := pow(195.0 * player.area_radius, 2.0)
		for node in get_tree().get_nodes_in_group("enemies"):
			var enemy := node as EnemyActor
			if enemy == null or not enemy.is_alive() or hit_ids.has(enemy.get_instance_id()):
				continue
			var distance := source_position.distance_squared_to(enemy.global_position)
			if distance < best_distance:
				best_distance = distance
				target = enemy
		if target == null:
			break
		_draw_lightning(source_position, target.global_position)
		var hit := player.roll_attack_hit(player.attack_damage * 0.5 * get_power("chain_lightning"))
		target.take_damage(float(hit["damage"]), bool(hit["critical"]), player, false, true)
		hit_ids.append(target.get_instance_id())
		source_position = target.global_position


# briefly draws a lightning arc connecting two combat targets
func _draw_lightning(start: Vector2, finish: Vector2) -> void:
	var line := Line2D.new()
	line.width = 4.0
	line.default_color = Color(0.5, 0.86, 1.0)
	player.get_parent().add_child(line)
	line.add_point(line.to_local(start))
	line.add_point(line.to_local(finish))
	var tween := get_tree().create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 0.2)
	tween.tween_callback(line.queue_free)


# places a gravity field near the closest current enemy
func _start_gravity_well() -> void:
	var target := player.basic_attack.find_nearest_enemy()
	if target == null:
		return
	_gravity_position = target.global_position
	_gravity_duration = 2.0 + 0.25 * float(get_level("gravity_well") - 1)
	queue_redraw()


# applies temporary pulling force to enemies inside the gravity field
func _tick_gravity_well(delta: float) -> void:
	_gravity_duration = maxf(0.0, _gravity_duration - delta)
	var radius := 140.0 * player.area_radius * get_power("gravity_well")
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as EnemyActor
		if enemy != null and enemy.is_alive() and enemy.global_position.distance_to(_gravity_position) < radius:
			enemy.apply_gravity_pull(_gravity_position, 180.0 * get_power("gravity_well") * player.status_potency, 0.15)
	queue_redraw()


# returns the current periodic activation interval for an augmentation
func get_period(relic_id: String) -> float:
	return maxf(0.5, float(PERIODS.get(relic_id, 1.0)) / (1.0 + 0.12 * float(maxi(0, get_level(relic_id) - 1))))


# starts an event cooldown only when the effect is ready
func _ready_event(id: String, cooldown: float) -> bool:
	if float(_timers.get(id, 0.0)) > 0.0:
		return false
	_timers[id] = cooldown
	return true


# advances augmentation timers and tracks movement and shield charge
func _tick_augmentations(delta: float) -> void:
	_engineering_boost = maxf(0.0, _engineering_boost - delta)
	_energy_boost = maxf(0.0, _energy_boost - delta)
	_adaptation_time = maxf(0.0, _adaptation_time - delta)
	_evolution_time = maxf(0.0, _evolution_time - delta)
	_orbit_bonus_time = maxf(0.0, _orbit_bonus_time - delta)
	if _evolution_time <= 0.0 and not relic_ids.has("apex_evolution"):
		_evolution_stacks = 0
	if _orbit_bonus_time <= 0.0:
		_orbit_bonus = 0
	for id in _timers.keys():
		var rate := 1.5 if id in ENGINEERING_TIMERS and _engineering_boost > 0.0 else 1.0
		_timers[id] = maxf(0.0, float(_timers[id]) - delta * rate)
		if PERIODS.has(id) and float(_timers[id]) <= 0.0:
			_timers[id] = get_period(id)
			_activate_periodic(str(id))
	if relic_ids.has("kinetic_charging") and _position_initialized:
		_movement_charge += minf(100.0, player.global_position.distance_to(_previous_position))
		if _movement_charge >= 500.0:
			_movement_charge -= 500.0
			_pulse(player.global_position, 100.0, player.attack_damage * 0.7 * get_power("kinetic_charging"), true)
			_on_energy_activation()
	_previous_position = player.global_position
	_position_initialized = true
	var shield := player.health_component.shield
	if relic_ids.has("shield_conversion"):
		_shield_charge += maxf(0.0, shield - _last_shield)
		if _shield_charge >= 2.0 and _ready_event("shield_conversion", 1.0):
			_shield_charge -= 2.0
			_pulse(player.global_position, 105.0, player.attack_damage * 0.6 * get_power("shield_conversion"), true)
			_on_energy_activation()
	_last_shield = player.health_component.shield


# runs timed engineering, biological, and energy effects
func _activate_periodic(id: String) -> void:
	var power := get_power(id)
	var targets := player.basic_attack.get_nearest_enemies()
	var target: EnemyActor = targets[0] if not targets.is_empty() else null
	match id:
		"meteor":
			_spawn_meteor()
		"combat_drone", "twin_drones":
			if target != null:
				var offset := Vector2(-30.0, -24.0) if id == "combat_drone" else Vector2(30.0, -24.0)
				var origin := player.global_position + offset
				var hit := player.roll_attack_hit(player.attack_damage * 0.8 * power)
				_spawn_round(origin, (target.global_position - origin).normalized(), float(hit["damage"]), 1, [], 470.0, bool(hit["critical"]), true)
		"target_scanner":
			if target != null:
				target.mark_weak_point(0.5 * power, 4.0)
		"sniper":
			for enemy in targets:
				if enemy.health_component.max_health > target.health_component.max_health:
					target = enemy
			if target != null:
				var hit := player.roll_attack_hit(player.attack_damage * 1.8 * power)
				_spawn_round(player.global_position, (target.global_position - player.global_position).normalized(), float(hit["damage"]), 3, [], 900.0, bool(hit["critical"]), true)
		"execution":
			for enemy in targets:
				if enemy.health_component.health / enemy.health_component.max_health <= 0.35:
					_draw_lightning(player.global_position, enemy.global_position)
					var hit := player.roll_attack_hit(player.attack_damage * 2.0 * power)
					enemy.take_damage(float(hit["damage"]), bool(hit["critical"]), player)
					break
		"parallel_processing":
			_engineering_boost = maxf(_engineering_boost, 3.0 * power)
		"autonomous_network":
			for index in range(mini(3, targets.size())):
				var enemy := targets[index]
				var hit := player.roll_attack_hit(player.attack_damage * power)
				_spawn_round(player.global_position, (enemy.global_position - player.global_position).normalized(), float(hit["damage"]), 1, [], 470.0, bool(hit["critical"]), true)
		"recursive_targeting":
			if target != null:
				var hit := player.roll_attack_hit(player.attack_damage * 1.4 * power, 0.5)
				_draw_lightning(player.global_position, target.global_position)
				target.take_damage(float(hit["damage"]), bool(hit["critical"]), player)
		"singularity_core":
			for other in ENGINEERING_TIMERS:
				if other != id and _timers.has(other):
					_timers[other] = maxf(0.15, float(_timers[other]) - 1.5 * power)
		"regenerative_tissue":
			player.health_component.heal(0.8 * power)
		"symbiotic_organism":
			var heal_amount := 1.0 * power
			var excess := maxf(0.0, heal_amount - (player.health_component.max_health - player.health_component.health))
			player.health_component.heal(heal_amount)
			if excess > 0.0 and target != null:
				_spawn_round(player.global_position, (target.global_position - player.global_position).normalized(), player.attack_damage * excess)
		"capacitor":
			if target != null:
				_pulse(player.global_position, 130.0, player.attack_damage * power, true)
				_on_energy_activation()
		"reactor_overload":
			_energy_boost = 3.0
			_on_energy_activation()
		"salvage_drone":
			for index in range(mini(3, targets.size())):
				_spawn_round(player.global_position, (targets[index].global_position - player.global_position).normalized(), player.attack_damage * 0.65 * power)
		"cybernetics":
			player.health_component.heal(0.7 * power)
			_restore_armor(power)
		"overclock":
			if player.health_component.shield_capacity > 0.0 and player.health_component.shield >= player.health_component.shield_capacity - 0.01:
				_engineering_boost = maxf(_engineering_boost, 3.0 * power)
		"metabolism":
			player.health_component.heal(0.5 * power)
			_pulse(player.global_position, 110.0, player.attack_damage * 0.7 * power, true)
			_on_energy_activation()


# spawns a secondary round safely even during a collision callback
func _spawn_round(origin: Vector2, direction: Vector2, damage: float, hits: int = 1, excluded: Array[int] = [], speed: float = 470.0, critical: bool = false, direct: bool = false) -> void:
	var root := player.get_parent() as Node2D
	if root == null:
		return
	var projectile := CombatProjectile.new()
	projectile.source = player
	projectile.secondary = not direct
	projectile.direct_procs = direct
	projectile.critical_hit = critical
	projectile.direction = direction if direction != Vector2.ZERO else Vector2.RIGHT
	projectile.damage = damage
	projectile.max_hits = hits
	projectile.speed = speed
	projectile.lifetime = 1.5
	projectile.excluded_targets.assign(excluded)
	projectile.position = root.to_local(origin)
	root.call_deferred("add_child", projectile)


# generates fragments and ricochets without allowing secondary rounds to repeat them
func on_projectile_hit(projectile: CombatProjectile, enemy: EnemyActor) -> void:
	if relic_ids.has("fragmentation") and projectile.primary and not enemy.is_alive():
		var count := get_fragment_count()
		for index in range(count):
			_spawn_round(enemy.global_position, Vector2.RIGHT.rotated(TAU * float(index) / float(count)), projectile.damage * 0.3, 1, [enemy.get_instance_id()])
	if not projectile.primary:
		return
	if relic_ids.has("splinter"):
		var count := get_split_count()
		for index in range(count):
			var angle := lerpf(-0.65, 0.65, float(index) / float(count - 1))
			_spawn_round(enemy.global_position, projectile.direction.rotated(angle), projectile.damage * 0.3, 1, [enemy.get_instance_id()])
	if relic_ids.has("rebound"):
		var next: EnemyActor
		var best := 200.0 * get_power("rebound") * player.area_radius
		for candidate in player.basic_attack.get_nearest_enemies():
			var distance := candidate.global_position.distance_to(enemy.global_position)
			if candidate != enemy and distance < best:
				best = distance
				next = candidate
		if next != null:
			_spawn_round(enemy.global_position, (next.global_position - enemy.global_position).normalized(), projectile.damage * 0.65, 1, [enemy.get_instance_id()])
	if relic_ids.has("charged_rounds") and _ready_event("charged_rounds", 1.0):
		call_deferred("_pulse", enemy.global_position, 75.0, projectile.damage * 0.4 * get_power("charged_rounds"), true)


# restores armor durability without exceeding its capacity
func _restore_armor(amount: float) -> void:
	armor_durability = minf(armor_capacity, armor_durability + amount)


# spends armor and applies temporary biological resistance before shields
func mitigate_damage(amount: float) -> float:
	var reduced := amount
	if _adaptation_time > 0.0:
		reduced *= 1.0 - minf(0.45, 0.15 * get_power("adaptive_membrane"))
	var absorbed := minf(armor_durability, reduced * 0.35)
	armor_durability -= absorbed
	return reduced - absorbed


# rewards kills and spreads infection without recursive direct-hit procs
func on_enemy_defeated(enemy: EnemyActor) -> void:
	if not player.is_alive():
		return
	if relic_ids.has("salvage_recovery"):
		_restore_armor(0.35 * get_power("salvage_recovery"))
	if relic_ids.has("bio_armor"):
		_restore_armor(0.4 * get_power("bio_armor"))
		player.health_component.heal(0.1 * get_power("bio_armor"))
	if relic_ids.has("contagion") and enemy.infection_time > 0.0:
		for target in player.basic_attack.get_nearest_enemies():
			if target.global_position.distance_to(enemy.global_position) <= 110.0 * player.area_radius:
				target.apply_infection(enemy.infection_dps * minf(1.0, 0.65 * get_power("contagion")), 2.5)
	if relic_ids.has("rapid_evolution"):
		_evolution_stacks = mini(10, _evolution_stacks + 1)
		_evolution_time = 6.0
	if relic_ids.has("metallokinesis"):
		_orbit_bonus = mini(4, _orbit_bonus + 1)
		_orbit_bonus_time = 5.0


# calculates conditional damage bonuses without changing permanent base stats
func get_damage_multiplier() -> float:
	var bonus := 0.0
	if relic_ids.has("walking_fortress"):
		bonus += 0.025 * armor_capacity * get_power("walking_fortress")
	if relic_ids.has("rapid_evolution"):
		var evolution := 0.025 * get_power("rapid_evolution")
		if relic_ids.has("apex_evolution"):
			evolution *= 1.0 + 0.5 * get_power("apex_evolution")
		bonus += float(_evolution_stacks) * evolution
	return 1.0 + bonus


# speeds up the basic attack while the player is missing health
func get_attack_speed_multiplier() -> float:
	if not relic_ids.has("predatory_response"):
		return 1.0
	var missing := 1.0 - player.health_component.health / player.health_component.max_health
	return 1.0 + missing * 0.5 * get_power("predatory_response")


# damages enemies within a pulse and displays a short-lived placeholder ring
func _pulse(origin: Vector2, radius: float, damage: float, energy: bool) -> void:
	if not player.is_alive():
		return
	radius *= player.area_radius
	for enemy in player.basic_attack.get_nearest_enemies():
		if enemy.global_position.distance_to(origin) <= radius:
			enemy.take_damage(damage, false, player, false, energy)
	var ring := Line2D.new()
	ring.width = 3.0
	ring.default_color = Color(0.4, 0.8, 1.0) if energy else Color(0.7, 0.9, 0.5)
	player.get_parent().add_child(ring)
	ring.global_position = origin
	for index in range(33):
		ring.add_point(Vector2.RIGHT.rotated(TAU * float(index) / 32.0) * radius)
	var tween := get_tree().create_tween()
	tween.tween_property(ring, "modulate:a", 0.0, 0.25)
	tween.tween_callback(ring.queue_free)


# limits energy kill explosions to avoid unlimited cascading damage
func on_energy_kill(origin: Vector2) -> void:
	if relic_ids.has("plasma_cascade") and _ready_event("plasma_cascade", 0.6):
		_on_energy_activation()
		call_deferred("_pulse", origin, 95.0, player.attack_damage * 0.8 * get_power("plasma_cascade"), true)


# restores shield and advances other energy timers with a shared cooldown
func _on_energy_activation() -> void:
	if not relic_ids.has("perpetual_reactor") or not _ready_event("perpetual_reactor", 1.0):
		return
	var power := get_power("perpetual_reactor")
	var health := player.health_component
	health.shield = minf(health.shield_capacity, health.shield + 0.5 * power)
	health.changed.emit()
	for id in ["capacitor", "reactor_overload"]:
		if _timers.has(id):
			_timers[id] = maxf(0.15, float(_timers[id]) - 0.3 * power)
	_aura_timer = maxf(0.15, _aura_timer - 0.3 * power)
	_railgun_timer = maxf(0.15, _railgun_timer - 0.3 * power)
	_gravity_timer = maxf(0.15, _gravity_timer - 0.3 * power)


# returns the current fragment count without changing the 30 percent damage ratio
func get_fragment_count() -> int:
	return 5 + maxi(0, get_level("fragmentation") - 1) + int(floor(GameCatalog.rarity_scale(get_rarity("fragmentation")) - 1.0))


# returns the number of impact fragments at the current level and rarity
func get_split_count() -> int:
	return 2 + int(floor(float(maxi(0, get_level("splinter") - 1)) / 2.0)) + int(floor(GameCatalog.rarity_scale(get_rarity("splinter")) - 1.0))


# describes an augmentation using the selected level and rarity before temporary combat bonuses
func describe_effect(id: String, level: int, rarity: String) -> String:
	var entry := GameCatalog.find_entry(GameCatalog.RELICS, id)
	var power := (1.0 + 0.3 * float(level - 1)) * (1.0 + 0.25 * (GameCatalog.rarity_scale(rarity) - 1.0))
	var period := maxf(0.5, float(PERIODS.get(id, 1.0)) / (1.0 + 0.12 * float(level - 1)))
	var extra := int(floor(GameCatalog.rarity_scale(rarity) - 1.0))
	match id:
		"reinforced_plating":
			return "%.1f armor durability; absorbs up to 35%% of damage." % (4.0 * power)
		"fragmentation":
			return "Primary projectile kills release %d fragments, each dealing 30%% of the triggering shot's damage." % (5 + level - 1 + extra)
		"rebound":
			return "Primary projectiles ricochet once for 65%% damage within %.0f px (before area bonus)." % (200.0 * power)
		"splinter":
			return "Primary impacts release %d fragments at 30%% of the original shot's damage each." % (2 + int(floor(float(level - 1) / 2.0)) + extra)
		"salvage_recovery":
			return "Kills restore %.2f armor durability." % (0.35 * power)
		"adaptive_arsenal":
			return "Every 4th basic attack fires %d extra rounds for %.0f%% base damage each." % [2 + level, 50.0 * power]
		"walking_fortress":
			return "+%.1f%% attack damage per point of armor capacity." % (2.5 * power)
		"meteor":
			return "Every %.2fs, orbital strike deals %.0f%% base damage +4 in a %.0f px radius." % [period, 160.0 * power, 78.0 + 10.0 * float(level - 1)]
		"combat_drone", "twin_drones":
			return "Drone fires every %.2fs for %.0f%% base damage." % [period, 80.0 * power]
		"target_scanner":
			return "Every %.2fs, mark a target for 4s; next direct hit deals +%.0f%% damage." % [period, 50.0 * power]
		"sniper":
			return "Every %.2fs, fire a physical round through up to 3 targets for %.0f%% base damage." % [period, 180.0 * power]
		"execution":
			return "Every %.2fs, target an enemy at 35%% HP or less for %.0f%% base damage." % [period, 200.0 * power]
		"parallel_processing", "overclock":
			return "Every %.2fs%s, Engineering timers run 50%% faster for %.2fs." % [period, " at full shield" if id == "overclock" else "", 3.0 * power]
		"autonomous_network":
			return "Every %.2fs, fire at up to 3 enemies for %.0f%% base damage each." % [period, 100.0 * power]
		"recursive_targeting":
			return "Every %.2fs, deal %.0f%% base damage with +50%% crit chance." % [period, 140.0 * power]
		"singularity_core":
			return "Every %.2fs, advance other Engineering timers by %.2fs (minimum 0.15s)." % [period, 1.5 * power]
		"parasitic_seed":
			return "Direct hits infect for %.0f%% base damage per second for 3s (before status bonus)." % (20.0 * power)
		"regenerative_tissue":
			return "Heal %.2f HP every %.2fs." % [0.8 * power, period]
		"spore_release":
			return "On damage, infect nearby enemies for %.0f%% base DPS for 3s; 4s cooldown." % (25.0 * power)
		"contagion":
			return "Infected deaths spread %.0f%% infection DPS for 2.5s within 110 px." % (100.0 * minf(1.0, 0.65 * power))
		"adaptive_membrane":
			return "After damage, reduce subsequent damage by %.0f%% for 3s." % (100.0 * minf(0.45, 0.15 * power))
		"predatory_response":
			return "Up to +%.0f%% basic attack speed, scaled by missing health." % (50.0 * power)
		"symbiotic_organism":
			return "Every %.2fs, heal %.2f HP; each excess HP becomes 100%% base damage in a projectile." % [period, power]
		"rapid_evolution":
			return "Kills grant +%.2f%% attack damage per stack (10 max, refreshes 6s)." % (2.5 * power)
		"apex_evolution":
			return "Evolution stacks are %.0f%% stronger and persist until room clear." % (50.0 * power)
		"capacitor":
			return "Every %.2fs, release a 130 px pulse for %.0f%% base damage." % [period, 100.0 * power]
		"volatile_shield":
			return "Shield break releases a 120 px pulse for %.0f%% base damage; 3s cooldown." % (100.0 * power)
		"kinetic_charging":
			return "Every 500 px moved, release a 100 px pulse for %.0f%% base damage." % (70.0 * power)
		"shield_conversion":
			return "Grants +2 shield capacity on acquisition. Every 2 shield restored, pulse for %.0f%% base damage; 1s cooldown." % (60.0 * power)
		"plasma_cascade":
			return "Energy kills explode for %.0f%% base damage in 95 px; 0.6s cooldown." % (80.0 * power)
		"reactor_overload":
			return "Every %.2fs, amplify Energy effect power by %.0f%% for 3s." % [period, 30.0 * power]
		"perpetual_reactor":
			return "Energy activations restore %.2f shield and advance other Energy timers %.2fs; 1s cooldown." % [0.5 * power, 0.3 * power]
		"salvage_drone":
			return "Every %.2fs, fire up to 3 scrap rounds for %.0f%% base damage each." % [period, 65.0 * power]
		"bio_armor":
			return "Kills restore %.2f armor and %.2f HP." % [0.4 * power, 0.1 * power]
		"charged_rounds":
			return "Primary impacts pulse for %.0f%% shot damage in 75 px; 1s cooldown." % (40.0 * power)
		"cybernetics":
			return "Every %.2fs, heal %.2f HP and restore %.2f armor." % [period, 0.7 * power, power]
		"metabolism":
			return "Every %.2fs, heal %.2f HP and pulse for %.0f%% base damage in 110 px." % [period, 0.5 * power, 70.0 * power]
		"extra_shot":
			return "Fire %d additional plasma shots at nearby enemies or side by side when aiming." % mini(5, level + extra)
		"aura":
			return "Every 0.6s, damage enemies for %.0f%% base damage in %.0f px." % [45.0 * power, 88.0 + 10.0 * float(level - 1)]
		"dash_shield":
			return "Gain %.2f temporary shield on dash for 2s." % (2.0 * power)
		"extra_dash":
			return "Gain %d additional dash charges." % (1 + int(floor(float(level - 1) / 2.0)) + (1 if rarity == "legendary" else 0))
		"piercing_shot":
			return "Every %.2fs, railgun pierces %d enemies for %.0f%% base damage; +50%% crit chance." % [maxf(1.2, 3.0 - 0.3 * float(level - 1)), 2 + int(floor(float(level) / 2.0)), 160.0 * power]
		"burn":
			return "Hits burn for %.2f DPS for %.1fs (before status bonus)." % [1.5 * power, 3.0 + float(level - 1) * 0.5]
		"porcupine":
			return "On damage, release %d spikes for %.0f%% base damage; 5s cooldown." % [10 + (level - 1) * 2, 70.0 * power]
		"metallokinesis":
			return "%d orbiting fragments, +1 per kill (up to 4 extra); %.0f%% base damage per 0.2s contact." % [2 + level, 40.0 * power]
		"chain_lightning":
			return "%.0f%% hit chance to chain to %d enemies for %.0f%% base damage; 0.6s cooldown." % [100.0 * minf(0.75, 0.22 + 0.08 * float(level - 1)), 1 + int(floor(float(level - 1) / 2.0)), 50.0 * power]
		"armor_breaker":
			return "Deal %.1fx damage to enemy armor durability." % (1.0 + (1.5 + 0.6 * float(level - 1)) * (1.0 + 0.25 * (GameCatalog.rarity_scale(rarity) - 1.0)))
		"gravity_well":
			return "Every %.2fs, pull enemies for %.2fs in a %.0f px radius." % [maxf(3.5, 7.0 - 0.6 * float(level - 1)), 2.0 + 0.25 * float(level - 1), 140.0 * power]
		"emergency_repairs":
			return "Heal %.2f HP after room clear." % ((1.0 + 0.7 * float(level - 1)) * (1.0 + 0.25 * (GameCatalog.rarity_scale(rarity) - 1.0)))
		"scrap_collector":
			return "Collect pickups within %.0f px." % (24.0 + 40.0 * power)
	return str(entry.get("description", ""))
