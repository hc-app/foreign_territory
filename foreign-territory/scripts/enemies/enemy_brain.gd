extends Node
class_name EnemyBrain

# idle -> move -> windup -> attack -> recover -> move

enum State { IDLE, MOVE, WINDUP, ATTACK, RECOVER, HIDDEN }

const MAX_ATTACKERS: int = 3                 # guess?
const FLANK_RELEASE_TILES: float = 4.0
const SEPARATION_MAX_SPEED: float = 60.0     # guess?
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


# binds brain to its enemy and rolls variety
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


# enters movement state that fits current move style
func _enter_move() -> void:
	if move_style == EnemyData.MoveStyle.BURROW:
		_set_hidden(true)
		_enter(State.HIDDEN)
		return
	if move_style == EnemyData.MoveStyle.REPOSITION:
		_target_point = _pick_launch_point()
	_enter(State.MOVE)


# returns first attack that is off cooldown, in range and allowed a token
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


# fires instant effects and begins active window
func _start_attack() -> void:
	_enter(State.ATTACK)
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
					_drop_hazard(current.hazard_hearts, 0.0, 4.0, 0.6, Color(0.45, 0.31, 0.16, 0.55))
				var traveled := enemy.global_position.distance_to(_attack_start)
				if traveled >= EnemyConstants.tiles_to_pixels(current.max_distance_tiles) or _at_arena_edge(locked_dir):
					done = true
	if done:
		_finish_attack(to_player)
	return move


# starts cooldown then repeats or recovers
func _finish_attack(to_player: Vector2) -> void:
	cooldowns[current] = current.cooldown * cooldown_mult
	if _repeats_left > 0:
		_repeats_left -= 1
		_begin_windup(current, to_player, false)
	else:
		_enter(State.RECOVER)

