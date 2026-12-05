extends Node
class_name EnemyBrain

# drives a data-driven EnemyActor: idle -> move -> windup -> attack -> recover -> move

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


# clears the shared attacker count when a fresh room starts
static func reset_tokens() -> void:
	active_attackers = 0


# binds the brain to its enemy and rolls per-instance variety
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


# reports whether the enemy is underground or mid-swap
func is_hidden() -> bool:
	return _hidden


