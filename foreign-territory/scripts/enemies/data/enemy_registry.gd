extends RefCounted
class_name EnemyRegistry

# ids must match GameCatalog.ENEMY_POOLS; ids missing here use the old melee/ranged AI
const PATHS := {
    # PLACEHOLDER FILES, make .tres loc
	"feral_dog": "res://resources/characters/",
	"archer": "res://resources/characters/",
	"executioner": "res://resources/characters/level_1/executioner.tres/",
}

static var _cache: Dictionary = {}

# returns data for an enemy id, or null when that id has not been ported yet
static func get_data(enemy_id: String) -> EnemyData:
	if not PATHS.has(enemy_id):
		return null
	if not _cache.has(enemy_id):
		_cache[enemy_id] = load(PATHS[enemy_id]) as EnemyData
	return _cache[enemy_id]