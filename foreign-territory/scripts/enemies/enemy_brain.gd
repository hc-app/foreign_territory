extends Node
class_name EnemyBrain

# idle -> move -> windup -> attack -> recover -> move
# change mailbot to archer

enum State { IDLE, MOVE, WINDUP, ATTACK, RECOVER, HIDDEN }

const MAX_ATTACKERS: int = 3                 # guess
const FLANK_RELEASE_TILES: float = 4.0
const SEPARATION_MAX_SPEED: float = 60.0     # guess
const PLAYER_RADIUS: float = 16.0
const CONTACT_COOLDOWN: float = 0.5
const HAZARD_INTERVAL: float = 0.2
const DECOY_SWAP_INTERVAL: float = 8.0
const DECOY_HIDE_TIME: float = 0.5

static var active_attackers: int = 0

var enemy: EnemyActor
var data: EnemyData
var state: State = State.IDLE
var state_time: float = 0.0
var move_style: EnemyData.MoveStyle = EnemyData.MoveStyle.CHASE
var attacks: Array[AttackData] = []
var speed_mult: float = 1.0
var cooldown_mult: float = 1.0
var contact_only: bool = false
var current: AttackData
var cooldowns: Dictionary = {}
var has_token: bool = false
var flank_angle: float = 0.0
var locked_dir: Vector2 = Vector2.RIGHT
var strafe_dir: float = 1.0

var _hidden: bool = false
var _strafe_timer: float = 0.0
var _contact_timer: float = 0.0
var _separation: Vector2 = Vector2.ZERO
var _repeats_left: int = 0
var _attack_hit: bool = false
var _attack_start: Vector2 = Vector2.ZERO
var _hazard_timer: float = 0.0
var _target_point: Vector2 = Vector2.ZERO
var _phase_index: int = -1
var _splits_done: int = 0
var _decoys: Array[EnemyActor] = []
var _decoy_timer: float = 0.0
var _on_fire: bool = false
var _fire_timer: float = 0.0


# clears shared attacker count when a fresh room starts
static func reset_tokens() -> void:
	active_attackers = 0


# binds brain to its enemy and rolls via instance variety
func setup(owner_enemy: EnemyActor) -> void:
	enemy = owner_enemy
	data = enemy.data
	move_style = data.move_style
	_set_attacks(data.attacks)
	if enemy.tier == "elite":
		cooldown_mult = 0.8
	flank_angle = deg_to_rad(randf_range(25.0, 60.0)) * (1.0 if randf() < 0.5 else -1.0)
	strafe_dir = 1.0 if randf() < 0.5 else -1.0
	_strafe_timer = randf_range(1.5, 2.5)
	enemy.health_component.changed.connect(_on_health_changed)
	if not data.boss_phases.is_empty():
		_on_health_changed()

# gives the token back if the enemy is freed mid-attack
func _exit_tree() -> void:
	release_token()

# returns the current state's name for the debug label
func get_state_name() -> String:
	return State.keys()[state]

# reports whether enemy is underground or mid-swap
func is_hidden() -> bool:
	return _hidden

# advances state machine and returns velocity enemy should move with
func physics_update(delta: float) -> Vector2:
	state_time += delta
	_contact_timer = maxf(0.0, _contact_timer - delta)
	for attack in cooldowns.keys():
		cooldowns[attack] = maxf(0.0, cooldowns[attack] - delta)
	_tick_boss_extras(delta)
	var to_player := enemy.player.global_position - enemy.global_position
	var distance := to_player.length()
	var desired := Vector2.ZERO
	match state:
		State.IDLE:
			if distance <= EnemyConstants.tiles_to_pixels(data.aggro_tiles):
				_enter_move()
		State.MOVE:
			desired = _move_step(delta, to_player, distance)
			var attack := _pick_attack(distance)
			if attack != null:
				_begin_windup(attack, to_player)
		State.HIDDEN:
			if distance > 4.0:
				desired = to_player / distance * enemy.move_speed * speed_mult
			if state_time >= data.burrow_time:
				var ready_attack := _pick_attack(distance, true)
				if ready_attack != null:
					_begin_windup(ready_attack, to_player)
		State.WINDUP:
			_flash()
			if current.kind != AttackData.Kind.ERUPT:
				locked_dir = _aim_direction(current)
			if state_time >= current.windup:
				_start_attack()
		State.ATTACK:
			desired = _attack_step(delta, to_player, distance)
		State.RECOVER:
			if state_time >= current.recover:
				release_token()
				_enter_move()
	if state != State.ATTACK and not _hidden:
		desired += _get_separation()
	_try_contact_damage(distance)
	return desired


# states
# switches state and clears windup flash
func _enter(new_state: State) -> void:
	state = new_state
	state_time = 0.0
	enemy.modulate = Color.WHITE


# movement state that fits current move style
func _enter_move() -> void:
	if move_style == EnemyData.MoveStyle.BURROW:
		_set_hidden(true)
		_enter(State.HIDDEN)
		return
	if move_style == EnemyData.MoveStyle.REPOSITION:
		_target_point = _pick_launch_point()
	_enter(State.MOVE)


# first attack off cooldown, in range and allowed token
func _pick_attack(distance: float, ignore_range: bool = false) -> AttackData:
	if contact_only:
		return null
	if move_style == EnemyData.MoveStyle.REPOSITION \
			and enemy.global_position.distance_to(_target_point) > EnemyConstants.TILE:
		return null
	for attack in attacks:
		if attack == null or cooldowns.get(attack, 0.0) > 0.0:
			continue
		if not ignore_range and not attack.is_in_range(distance):
			continue
		if attack.uses_token and not _take_token():
			continue
		return attack
	return null


# starts telegraph for an attack
func _begin_windup(attack: AttackData, to_player: Vector2, reset_repeats: bool = true) -> void:
	current = attack
	if reset_repeats:
		_repeats_left = attack.repeats - 1
	locked_dir = to_player.normalized() if to_player.length() > 0.001 else locked_dir
	if attack.kind == AttackData.Kind.ERUPT:
		_target_point = enemy.player.global_position
	_enter(State.WINDUP)


# fires instant effects, begins active window
func _start_attack() -> void:
	_enter(State.ATTACK)
	enemy._play_once("attack")
	_attack_hit = false
	_attack_start = enemy.global_position
	_hazard_timer = 0.0
	match current.kind:
		AttackData.Kind.SHOOT:
			_fire_volley()
		AttackData.Kind.ERUPT:
			_set_hidden(false)
			enemy.global_position = _target_point
			_area_hit(_target_point, EnemyConstants.tiles_to_pixels(current.radius_tiles), 360.0)
		AttackData.Kind.SWEEP:
			_area_hit(enemy.global_position, EnemyConstants.tiles_to_pixels(current.radius_tiles), current.cone_deg)
		AttackData.Kind.SUMMON:
			spawn_minions(current.summon_data, current.count, enemy.global_position, 2.0)

# moves during lunges, swoops and charges and ends attack when time up
func _attack_step(delta: float, to_player: Vector2, distance: float) -> Vector2:
	var move := Vector2.ZERO
	var done := state_time >= current.active
	match current.kind:
		AttackData.Kind.LUNGE, AttackData.Kind.SWOOP, AttackData.Kind.CHARGE:
			move = locked_dir * enemy.move_speed * speed_mult * current.speed_mult
			if not _attack_hit and distance <= _reach():
				_attack_hit = true
				enemy.player.take_damage(current.resolve_damage(enemy.damage_scalar))
			if current.kind == AttackData.Kind.CHARGE:
				_hazard_timer -= delta
				if current.drops_hazard and _hazard_timer <= 0.0:
					_hazard_timer = HAZARD_INTERVAL
                    # guh
					_drop_hazard(current.hazard_hearts, 0.0, 4.0, 0.6, Color(0.45, 0.31, 0.16, 0.55))
				var traveled := enemy.global_position.distance_to(_attack_start)
				if traveled >= EnemyConstants.tiles_to_pixels(current.max_distance_tiles) or _at_arena_edge(locked_dir):
					done = true
	if done:
		_finish_attack(to_player)
	return move


# starts cooldown, then repeats or recovers
func _finish_attack(to_player: Vector2) -> void:
	cooldowns[current] = current.cooldown * cooldown_mult
	if _repeats_left > 0:
		_repeats_left -= 1
		_begin_windup(current, to_player, false)
	else:
		_enter(State.RECOVER)

# movement
# velocity for current move style
func _move_step(delta: float, to_player: Vector2, distance: float) -> Vector2:
	var speed := enemy.move_speed * speed_mult
	var toward := to_player / maxf(distance, 0.001)
	match move_style:
		EnemyData.MoveStyle.CHASE, EnemyData.MoveStyle.SNATCH:
			# SNATCH is blocked until an item system exists
			if distance <= _reach() - 2.0:
				return Vector2.ZERO
			if data.use_flank and distance > EnemyConstants.tiles_to_pixels(FLANK_RELEASE_TILES):
				return toward.rotated(flank_angle) * speed
			return toward * speed
		EnemyData.MoveStyle.KEEP_DISTANCE:
			var band_min := EnemyConstants.tiles_to_pixels(data.band_min_tiles)
			var band_max := EnemyConstants.tiles_to_pixels(data.band_max_tiles)
			if distance < band_min:
				return -toward * speed
			if distance > band_max:
				return toward * speed
			_strafe_timer -= delta
			if _strafe_timer <= 0.0:
				strafe_dir = -strafe_dir
				_strafe_timer = randf_range(1.5, 2.5)
			return toward.orthogonal() * strafe_dir * speed * 0.6
		EnemyData.MoveStyle.REPOSITION:
			var to_point := _target_point - enemy.global_position
			if to_point.length() <= EnemyConstants.TILE:
				return Vector2.ZERO
			return to_point.normalized() * speed
		EnemyData.MoveStyle.ORBIT:
			var orbit_radius := maxf(1.0, EnemyConstants.tiles_to_pixels(data.orbit_tiles))
			var radial := toward * clampf((distance - orbit_radius) / orbit_radius, -1.0, 1.0)
			return (toward.orthogonal() * strafe_dir + radial).normalized() * speed
	return Vector2.ZERO

# soft push away from nearby enemies calc every third frame
func _get_separation() -> Vector2:
	if (Engine.get_physics_frames() + enemy.get_instance_id()) % 3 != 0:
		return _separation
	_separation = Vector2.ZERO
	var radius := data.get_separation_radius()
	if radius <= 0.0:
		return _separation
	for node in enemy.get_tree().get_nodes_in_group("enemies"):
		var other := node as Node2D
		if other == null or other == enemy:
			continue
		var offset := enemy.global_position - other.global_position
		var gap := offset.length()
		if gap > 0.001 and gap < radius:
			_separation += offset / gap * (1.0 - gap / radius)
	_separation = _separation.limit_length(1.0) * SEPARATION_MAX_SPEED
	return _separation


# pick left or right room edge farthest from the player 
func _pick_launch_point() -> Vector2:
	var bounds := enemy.player.arena_bounds.grow(-EnemyConstants.tiles_to_pixels(2.0))
	var player_local := enemy.player.position
	var y := clampf(player_local.y, bounds.position.y, bounds.end.y)
	var left := Vector2(bounds.position.x, y)
	var right := Vector2(bounds.end.x, y)
	var chosen := left if player_local.distance_to(left) > player_local.distance_to(right) else right
	return (enemy.get_parent() as Node2D).to_global(chosen)

# if enemy has reached the room edge
func _at_arena_edge(direction: Vector2) -> bool:
	var bounds := enemy.player.arena_bounds.grow(-enemy.body_radius - 2.0)
	var p := enemy.position
	return (direction.x < 0.0 and p.x <= bounds.position.x) or (direction.x > 0.0 and p.x >= bounds.end.x) \
		or (direction.y < 0.0 and p.y <= bounds.position.y) or (direction.y > 0.0 and p.y >= bounds.end.y)


# combat
# distance at which the enemy's body touches the player
func _reach() -> float:
	return enemy.body_radius + PLAYER_RADIUS + 4.0


# aim direction, leading player's movement if attack asks for it
func _aim_direction(attack: AttackData) -> Vector2:
	var target := enemy.player.global_position
	if attack.lead_target and attack.projectile_speed > 0.0:
		var travel_time := enemy.global_position.distance_to(target) / attack.projectile_speed
		target += enemy.player.velocity * travel_time
	var direction := target - enemy.global_position
	return direction.normalized() if direction.length() > 0.001 else locked_dir

# fire current atk projectiles across spread
func _fire_volley() -> void:
	AudioManager.play_sfx("enemy_shoot", -10.0, true)
	var count := maxi(1, current.count)
	var spread := deg_to_rad(current.spread_deg)
	for i in range(count):
		var t := 0.0 if count == 1 else float(i) / float(count - 1) - 0.5
		var direction := locked_dir.rotated(spread * t)
		var projectile := CombatProjectile.new()
		projectile.source = enemy
		projectile.hostile = true
		projectile.direction = direction
		projectile.speed = current.projectile_speed
		projectile.damage = current.resolve_damage(enemy.damage_scalar)
		projectile.lifetime = 6.0
		enemy.apply_projectile_style(projectile)
		enemy.get_parent().add_child(projectile)
		projectile.global_position = enemy.global_position + direction * (enemy.body_radius + 8.0)


# dmg player if inside a circle or a cone
func _area_hit(center: Vector2, radius: float, cone_deg: float) -> void:
	var offset := enemy.player.global_position - center
	if offset.length() > radius + PLAYER_RADIUS:
		return
	if cone_deg < 360.0 and offset.length() > 0.001 \
			and absf(locked_dir.angle_to(offset)) > deg_to_rad(cone_deg) * 0.5:
		return
	enemy.player.take_damage(current.resolve_damage(enemy.damage_scalar))


# deal contact damage on touch(+ i-frame)
func _try_contact_damage(distance: float) -> void:
	if _hidden or enemy.contact_damage <= 0.0 or _contact_timer > 0.0:
		return
	if distance <= _reach():
		_contact_timer = CONTACT_COOLDOWN
		enemy.player.take_damage(enemy.contact_damage)

# claim a limited attack slots but bosses always get one
func _take_token() -> bool:
	if has_token or enemy.tier == "boss":
		return true
	if active_attackers >= MAX_ATTACKERS:
		return false
	active_attackers += 1
	has_token = true
	return true


# attack slot; safe to call more than once
func release_token() -> void:
	if has_token:
		has_token = false
		active_attackers = maxi(0, active_attackers - 1)

# attack list, keeping cooldowns of attacks already in use
func _set_attacks(list: Array[AttackData]) -> void:
	attacks = list.duplicate()
	for attack in attacks:
		if attack != null and not cooldowns.has(attack):
			cooldowns[attack] = attack.cooldown * randf_range(0.3, 1.0)


# spawning

# create enemies around a point and hands them to the wave director (point)
func spawn_minions(minion_data: EnemyData, count: int, center: Vector2, spread_tiles: float) -> Array[EnemyActor]:
	var spawned: Array[EnemyActor] = []
	var parent := enemy.get_parent() as Node2D
	if minion_data == null or count <= 0 or parent == null:
		return spawned
	for i in range(count):
		var minion := EnemyActor.new()
		minion.data = minion_data
		minion.configure("melee", "normal", enemy.floor_number, enemy.player, enemy.room_number,
			String(minion_data.id), minion_data.display_name)
		var offset := Vector2.RIGHT.rotated(randf_range(0.0, TAU)) \
			* EnemyConstants.tiles_to_pixels(spread_tiles) * sqrt(randf())
		minion.position = parent.to_local(center + offset)
		enemy.spawned_minion.emit(minion)
		parent.add_child.call_deferred(minion)
		spawned.append(minion)
	return spawned


# leaves a damaging patch on the ground
func _drop_hazard(hearts: float, grow_per_sec: float, lifetime: float, radius_tiles: float, tint: Color) -> void:
	var patch := HazardPatch.new()
	patch.damage = EnemyConstants.hearts_to_damage(hearts) * enemy.damage_scalar
	patch.radius = EnemyConstants.tiles_to_pixels(radius_tiles)
	patch.lifetime = lifetime
	patch.grow_per_sec = grow_per_sec
	patch.color = tint
	enemy.get_parent().add_child(patch)
	patch.global_position = enemy.global_position


# health reactions

# checks split thresholds and boss phases whenever health changes
func _on_health_changed() -> void:
	var health := enemy.health_component
	var fraction := health.health / maxf(health.max_health, 0.001)
	_check_splits(fraction)
	_check_phase(fraction)


# spawns split children once per threshold crossed
func _check_splits(fraction: float) -> void:
	while _splits_done < data.split_at.size() and fraction <= data.split_at[_splits_done]:
		_splits_done += 1
		spawn_minions(data.split_into, data.split_count, enemy.global_position, 1.0)
		speed_mult *= 1.0 + data.speed_gain_per_split
		if data.dies_after_last_split and _splits_done == data.split_at.size() and enemy.is_alive():
			enemy.health_component.take_damage.call_deferred(enemy.health_component.health + 1.0)


# moves to the lowest boss phase whose threshold has been reached
func _check_phase(fraction: float) -> void:
	var phases := data.boss_phases
	if phases.is_empty():
		return
	var target := _phase_index
	for i in range(phases.size()):
		if phases[i] != null and fraction <= phases[i].hp_below:
			target = maxi(target, i)
	if _phase_index == 0 and not _decoys.is_empty() and _all_decoys_gone():
		target = maxi(target, 1)
	while _phase_index < mini(target, phases.size() - 1):
		_phase_index += 1
		_apply_phase(phases[_phase_index])


# copies a phase onto the brain and runs its entry effect
func _apply_phase(phase: BossPhase) -> void:
	if _phase_index > 0:
		_clear_decoys()
		_set_hidden(false)
	move_style = phase.move_style
	speed_mult = phase.speed_mult
	contact_only = phase.contact_only
	_set_attacks(phase.attacks)
	if state == State.MOVE:
		_enter_move()
	match phase.on_enter:
		BossPhase.OnEnter.SUMMON:
			spawn_minions(phase.on_enter_data, phase.on_enter_count, enemy.global_position, 2.0)
		BossPhase.OnEnter.SPAWN_DECOYS:
			_spawn_decoys(phase.on_enter_data, phase.on_enter_count)
		BossPhase.OnEnter.CATCH_FIRE:
			_on_fire = true


# runs decoy swapping and the burning last phase
func _tick_boss_extras(delta: float) -> void:
	if _phase_index == 0 and not _decoys.is_empty():
		if _all_decoys_gone():
			_on_health_changed()
		else:
			_decoy_timer -= delta
			if _decoy_timer <= 0.0 and not _hidden:
				_set_hidden(true)
			if _decoy_timer <= -DECOY_HIDE_TIME:
				_swap_with_decoy()
				_set_hidden(false)
				_decoy_timer = DECOY_SWAP_INTERVAL
	if _on_fire:
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = 1.0
			_drop_hazard(0.5, 8.0, 6.0, 0.8, Color(1.0, 0.45, 0.1, 0.45))
			enemy.take_damage(enemy.health_component.max_health * 0.01, false, null, false)


# places decoys at random points in the room
func _spawn_decoys(decoy_data: EnemyData, count: int) -> void:
	var bounds := enemy.player.arena_bounds.grow(-EnemyConstants.tiles_to_pixels(2.0))
	var parent := enemy.get_parent() as Node2D
	for i in range(count):
		var point := Vector2(randf_range(bounds.position.x, bounds.end.x), randf_range(bounds.position.y, bounds.end.y))
		_decoys.append_array(spawn_minions(decoy_data, 1, parent.to_global(point), 0.0))
	_decoy_timer = DECOY_SWAP_INTERVAL


# swaps places with a random surviving decoy
func _swap_with_decoy() -> void:
	var living: Array[EnemyActor] = []
	for decoy in _decoys:
		if is_instance_valid(decoy) and not decoy.is_queued_for_deletion():
			living.append(decoy)
	if living.is_empty():
		return
	var decoy: EnemyActor = living.pick_random()
	var here := enemy.global_position
	enemy.global_position = decoy.global_position
	decoy.global_position = here


# every decoy has been destroyed
func _all_decoys_gone() -> bool:
	for decoy in _decoys:
		if is_instance_valid(decoy) and not decoy.is_queued_for_deletion():
			return false
	return true

# remove remaining decoys without rewards
func _clear_decoys() -> void:
	for decoy in _decoys:
		if is_instance_valid(decoy) and not decoy.is_queued_for_deletion():
			decoy.despawn()
	_decoys.clear()


# visuals
# hides enemy from targeting collision and contact damage
func _set_hidden(value: bool) -> void:
	if enemy.sprite != null:
		enemy.sprite.visible = not value
	if _hidden == value:
		return
	_hidden = value
	enemy.collision_layer = 0 if value else 2
	if value:
		enemy.remove_from_group("enemies")
	else:
		enemy.add_to_group("enemies")
	enemy.queue_redraw()


# blinks the enemy at about 10 Hz during windup
func _flash() -> void:
	var bright := int(state_time * 20.0) % 2 == 0
	enemy.modulate = Color(1.8, 1.8, 1.8) if bright else Color.WHITE


# draws the burrow mound and attack telegraphs; call from inside EnemyActor._draw()
func draw_overlay(canvas: EnemyActor) -> void:
	if _hidden:
		canvas.draw_circle(Vector2(0.0, 4.0), canvas.body_radius * 0.7, Color(0.36, 0.25, 0.15, 0.85))
	if state != State.WINDUP or current == null:
		return
	if current.kind == AttackData.Kind.ERUPT:
		var progress := clampf(state_time / maxf(current.windup, 0.01), 0.0, 1.0)
		canvas.draw_circle(canvas.to_local(_target_point), EnemyConstants.tiles_to_pixels(current.radius_tiles),
			Color(0.1, 0.05, 0.02, 0.2 + 0.4 * progress))
	elif current.kind == AttackData.Kind.SWEEP:
		var half := deg_to_rad(current.cone_deg) * 0.5
		var angle := locked_dir.angle()
		canvas.draw_arc(Vector2.ZERO, EnemyConstants.tiles_to_pixels(current.radius_tiles),
			angle - half, angle + half, 16, Color(1.0, 0.3, 0.2, 0.6), 3.0)