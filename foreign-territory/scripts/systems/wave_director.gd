extends Node
class_name WaveDirector

signal room_started(floor_number: int, room_number: int)
signal room_cleared
signal room_change_requested(next_floor: int, next_room: int)
signal enemy_defeated(enemy: EnemyActor, experience: int, tier: String)
signal run_won

@export_range(1, 20) var rooms_per_floor: int = 3
@export_range(0, 999) var max_floors: int = 5
@export var normal_enemies_per_room: int = 6
@export var enemies_added_per_floor: int = 8
@export var enemies_added_per_room: int = 3
@export var maximum_enemies_per_room: int = 120
@export var spawn_interval: float = 0.55
@export_range(1.0, 4.0, 0.1) var spawn_pacing_multiplier: float = 1.5
@export_range(1, 32) var maximum_spawn_batch: int = 8
@export var elite_chance: float = 0.1
@export var armored_enemy_chance: float = 0.25
@export var endless_waves: bool = false
@export var endless_wave_delay: float = 3.0
@export var maximum_alive_enemies: int = 8

var floor_number: int = 1
var room_number: int = 0
var wave_number: int = 0
var room_is_cleared: bool = false
var player: PlayerController
var world: Node2D
var _custom_queue: Array[String] = []
var _enemies_to_spawn: int = 0
var _alive_enemies: int = 0
var _spawn_timer: float = 0.0
var _wave_room: int = 1
var _difficulty_stage: int = 0
var _running: bool = false
var _between_waves: bool = false
var _wave_delay_left: float = 0.0


# binds the wave system to the level and current player
func setup(level_root: Node2D, target: PlayerController) -> void:
	world = level_root
	player = target


# starts a campaign entry room or the first endless testing wave
func start_run() -> void:
	floor_number = 1
	wave_number = 0
	_between_waves = false
	if endless_waves:
		_start_endless_wave()
		return
	room_number = 0
	_running = false
	room_is_cleared = true
	room_started.emit(floor_number, room_number)


# starts the next room or floor after its layout has been loaded
func begin_room(next_floor: int, next_room: int) -> void:
	floor_number = next_floor
	room_number = next_room
	_running = true
	room_is_cleared = false
	_start_room()


# spawns combat waves and handles the endless mode's time between waves
func _process(delta: float) -> void:
	if not _running:
		return
	if _between_waves:
		_wave_delay_left -= delta
		if _wave_delay_left <= 0.0:
			_start_endless_wave()
		return
	if _enemies_to_spawn > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var batch := get_spawn_batch_size()
			while batch > 0 and _enemies_to_spawn > 0:
				if _alive_enemies >= maximum_alive_enemies:
					break
				_spawn_enemy()
				_enemies_to_spawn -= 1
				batch -= 1
			_spawn_timer = get_spawn_delay()
	elif _alive_enemies == 0:
		room_is_cleared = true
		if endless_waves:
			_between_waves = true
			_wave_delay_left = endless_wave_delay
		else:
			_running = false
		room_cleared.emit()


# returns how many enemies are spawned together at the current depth
func get_spawn_batch_size() -> int:
	return mini(maximum_spawn_batch, 1 + int(floor(float(_difficulty_stage) / 2.0)))


# slows the existing spawn pacing while retaining depth-based acceleration
func get_spawn_delay() -> float:
	return maxf(0.14, spawn_interval * pow(0.90, float(_difficulty_stage))) * spawn_pacing_multiplier


# prepares one wave per room or a recurring wave in endless mode
func _start_room(preserve_enemies: bool = false) -> void:
	var wave_room := room_number
	if endless_waves:
		wave_room = ((wave_number - 1) % rooms_per_floor) + 1
	_wave_room = wave_room
	_difficulty_stage = (floor_number - 1) * rooms_per_floor + wave_room - 1
	var count := normal_enemies_per_room + (wave_room - 1) * enemies_added_per_room
	count += (floor_number - 1) * enemies_added_per_floor
	_enemies_to_spawn = mini(maximum_enemies_per_room, count)
	if wave_room == rooms_per_floor:
		_enemies_to_spawn += 1
	if GameData.custom_mode:
		_custom_queue.clear()
		for key in ["melee", "ranged", "charger_count", "sniper_count", "boss"]:
			for i in range(int(GameData.custom_settings[key])):
				_custom_queue.append(str(key).trim_suffix("_count"))
		_custom_queue.shuffle()
		_enemies_to_spawn = _custom_queue.size()
	_spawn_timer = 0.4 * spawn_pacing_multiplier
	if not preserve_enemies:
		_alive_enemies = 0
		EnemyBrain.reset_tokens()
	room_started.emit(floor_number, room_number)


# starts another wave without unloading the testing arena
func _start_endless_wave(preserve_enemies: bool = false) -> void:
	wave_number += 1
	floor_number = 1 + int(floor(float(wave_number - 1) / float(rooms_per_floor)))
	if GameData.custom_mode:
		floor_number = int(GameData.custom_settings["floor"])
	room_number = 1
	_running = true
	_between_waves = false
	room_is_cleared = false
	_start_room(preserve_enemies)


# starts the next testing wave without removing enemies or pending spawns
func debug_advance_wave() -> void:
	if not OS.is_debug_build() or not endless_waves or not _running or get_tree().paused:
		return
	while _enemies_to_spawn > 0:
		_spawn_enemy()
		_enemies_to_spawn -= 1
	_start_endless_wave(true)
	_spawn_timer = 0.0

# spawns one enemy or pack of a data type
func _spawn_enemy() -> void:
	var index := _enemies_to_spawn
	var rank := "normal"
	var boss_wave := _wave_room == rooms_per_floor
	if boss_wave and index == 1:
		rank = "boss"
	elif randf() < elite_chance:
		rank = "elite"

	var profile := GameCatalog.pick_enemy(floor_number, rank)
	if GameData.custom_mode:
		var kind: String = _custom_queue.pop_back()
		rank = "boss" if kind == "boss" else "normal"
		profile = GameCatalog.pick_enemy(floor_number, "boss") if kind == "boss" else {"id": kind, "name": kind.capitalize(), "kind": kind}

	var data := EnemyRegistry.get_data(str(profile["id"]))
	var spawn_position := player.global_position + Vector2.RIGHT.rotated(randf_range(0.0, TAU)) * 300.0
	if world.has_method("get_enemy_spawn_position"):
		spawn_position = world.call("get_enemy_spawn_position", player.global_position)
	var pack := 1
	if data != null and rank == "normal" and not GameData.custom_mode:
		# leave the last spawn of a boss wave for the boss
		var extra := mini(data.roll_pack_size() - 1, maxi(0, _enemies_to_spawn - (2 if boss_wave else 1)))
		pack += extra
		_enemies_to_spawn -= extra
	for member in range(pack):
		var enemy := EnemyActor.new()
		enemy.data = data
		enemy.configure(str(profile["kind"]), rank, floor_number, player, _wave_room, str(profile["id"]), str(profile["name"]))
		enemy.starts_armored = rank == "boss" or (not GameData.custom_mode and ((rank == "elite" and randf() < 0.7) or randf() < armored_enemy_chance))
		var offset := Vector2.ZERO
		if member > 0:
			offset = Vector2.RIGHT.rotated(randf_range(0.0, TAU)) * EnemyConstants.tiles_to_pixels(randf_range(0.6, 1.4))
		enemy.position = world.to_local(spawn_position + offset)
		_register_enemy(enemy)
		world.add_child(enemy)

# counts an enemy toward room clear, including minions it spawns later
func _register_enemy(enemy: EnemyActor) -> void:
	enemy.defeated.connect(_on_enemy_defeated)
	enemy.spawned_minion.connect(_register_enemy)
	_alive_enemies += 1


# forwards enemy rewards and reduces the current wave's enemy count
func _on_enemy_defeated(enemy: EnemyActor, experience: int, rank: String) -> void:
	_alive_enemies = maxi(0, _alive_enemies - 1)
	enemy_defeated.emit(enemy, experience, rank)


# advances after an unlocked doorway is used instead of automatically clearing rooms
func advance_room() -> void:
	if endless_waves or not room_is_cleared:
		return
	var next_floor := floor_number
	var next_room := room_number + 1
	if next_room > rooms_per_floor:
		if max_floors > 0 and floor_number >= max_floors:
			run_won.emit()
			return
		next_floor += 1
		next_room = 1
	room_change_requested.emit(next_floor, next_room)


# prevents additional spawning and transitions after player death
func stop_run() -> void:
	_running = false
	_between_waves = false
