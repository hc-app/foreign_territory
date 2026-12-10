extends Resource
class_name EnemyData

enum MoveStyle { CHASE, KEEP_DISTANCE, REPOSITION, SNATCH, ORBIT, BURROW, STATIONARY }

@export_group("Identity")
# must match the id
@export var id: StringName = &""
@export var display_name: String = ""
@export var color: Color = Color.WHITE
@export_range(4.0, 64.0, 1.0) var radius_px: float = 14.0
# decoys show boss label 
@export var shows_boss_label: bool = false
@export_group("Health")
# health player base dmg
@export_range(0.5, 200.0, 0.5, "or_greater") var base_hits: float = 1.0
# fraction of max health for armor
@export_range(0.0, 2.0, 0.05) var armor_fraction: float = 0.0

@export_group("Movement")
@export var move_style: MoveStyle = MoveStyle.CHASE
@export_range(0.0, 400.0, 1.0, "or_greater") var move_speed: float = 110.0
# distance where IDLE hands to MOVE
@export_range(0.0, 60.0, 0.5) var aggro_tiles: float = 14.0
@export var use_flank: bool = true
# KEEP_DISTANCE band
@export_range(0.0, 20.0, 0.5) var band_min_tiles: float = 3.0
@export_range(0.0, 20.0, 0.5) var band_max_tiles: float = 5.0
# ORBIT radius
@export_range(0.0, 20.0, 0.5) var orbit_tiles: float = 3.0
# BURROW time underground
@export_range(0.0, 10.0, 0.1) var burrow_time: float = 2.5

@export_group("Combat")
@export var contact_damage_hearts: float = 0.0
@export var attacks: Array[AttackData] = []
@export var boss_phases: Array[BossPhase] = []

@export var boss_phases: Array[BossPhase] = []

@export_group("Splitting")
# HP fractions in descending order
@export var split_at: Array[float] = []
@export var split_into: EnemyData
@export var split_count: int = 0
@export var speed_gain_per_split: float = 0.0
# Crow Murder, flock is gone once it has split
@export var dies_after_last_split: bool = false

@export_group("Horde")
@export_range(0.0, 6.0, 0.1) var separation_radius_tiles: float = 1.0
@export var pack_size: Vector2i = Vector2i.ONE

@export_group("Rewards")
@export var xp_reward: int = 5

# starting health in HealthComponent units
func resolve_health(floor_number: int, room_number: int, tier_multiplier: float = 1.0) -> float:
	var scalar := EnemyConstants.get_level_scalar(floor_number, room_number)
	return maxf(1.0, base_hits * EnemyConstants.hit() * scalar * tier_multiplier)


# move speed (capped depth bonus so late enemies stay dodgeable)
func resolve_move_speed(floor_number: int, room_number: int, tier_multiplier: float = 1.0) -> float:
	var scalar := minf(1.65, EnemyConstants.get_level_scalar(floor_number, room_number))
	return move_speed * scalar * tier_multiplier

# experience on death
func resolve_xp(floor_number: int, tier_multiplier: float = 1.0) -> int:
	return int(round(float(xp_reward + floor_number * 2) * tier_multiplier))

# flocking separation radius
func get_separation_radius() -> float:
	return EnemyConstants.tiles_to_pixels(separation_radius_tiles)

# how many instances a spawn draw creates
func roll_pack_size() -> int:
	var low := maxi(1, pack_size.x)
	return randi_range(low, maxi(low, pack_size.y))

# list of authoring mistakes
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if String(id).is_empty():
		problems.append("id is empty")
	if base_hits <= 0.0:
		problems.append("base_hits must be greater than zero")
	if not split_at.is_empty() and (split_into == null or split_count <= 0):
		problems.append("split_at is set but split_into/split_count are not")
	if pack_size.y < pack_size.x:
		problems.append("pack_size.y is smaller than pack_size.x")
	return problems
