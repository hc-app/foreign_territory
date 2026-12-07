extends RefCounted
class_name GameCatalog

const MAX_RELIC_LEVEL = 5
const ARCHETYPES = ["Scrap", "Engineering", "Bio", "Energy"]

# placeholder enemy profiles use the existing melee and ranged behaviors until their AI is implemented
const ENEMY_POOLS = [
	{
		"normal": [
			{"id": "feral_dog", "name": "Feral Dog", "kind": "melee"},
			{"id": "archer", "name": "Archer", "kind": "ranged"},
		],
		"boss": {"id": "groundskeeper", "name": "Groundskeeper", "kind": "ranged"},
	},
	{
		"normal": [
			{"id": "raccoon", "name": "Raccoon", "kind": "melee"},
			{"id": "downtown_thief", "name": "Downtown Thief", "kind": "ranged"},
		],
		"boss": {"id": "rat_king", "name": "Rat King", "kind": "ranged"},
	},
	{
		"normal": [
			{"id": "crow_murder", "name": "Crow Murder", "kind": "melee"},
			{"id": "mole", "name": "Mole", "kind": "melee"},
		],
		"boss": {"id": "scarecrow", "name": "Scarecrow", "kind": "ranged"},
	},
	{
		"normal": [
			{"id": "patrol_drone", "name": "Patrol Drone", "kind": "ranged"},
			{"id": "repair_bot", "name": "Repair Bot", "kind": "ranged"},
			{"id": "riot_bot", "name": "Riot Bot", "kind": "melee"},
		],
		"boss": {"id": "warden", "name": "The Warden", "kind": "ranged"},
	},
	{
		"normal": [
			{"id": "irradiated_roach", "name": "Irradiated Roach", "kind": "melee"},
			{"id": "security_turret", "name": "Security Turret", "kind": "ranged"},
			{"id": "irradiated_dog", "name": "Irradiated Dog", "kind": "melee"},
			{"id": "irradiated_archer", "name": "Irradiated Archer", "kind": "ranged"},
			{"id": "irradiated_mole", "name": "Irradiated Mole", "kind": "melee"},
		],
		"boss": {"id": "atlas", "name": "ATLAS", "kind": "ranged"},
	},
]

# all upgrades names and values are tentative/temporary for now. will require balancing, additions, and possible new names/descriptions
const UPGRADES = [
	{"id": "damage", "name": "Plasma Amplifier", "description": "attack damage", "stat": "damage", "value": 2.0},
	{"id": "speed", "name": "Thrusters", "description": "movement speed", "stat": "move_speed", "value": 25.0},
	{"id": "health", "name": "Reinforced Hull", "description": "maximum health and healing", "stat": "max_health", "value": 2.0},
	{"id": "attack_speed", "name": "Rapid Capacitor", "description": "faster automatic attacks", "stat": "attack_speed", "value": 0.1},
	{"id": "shield", "name": "Shield Battery", "description": "regenerating shield capacity", "stat": "shield", "value": 2.0},
	{"id": "crit_chance", "name": "Targeting Matrix", "description": "critical hit chance", "stat": "crit_chance", "value": 0.05},
	{"id": "crit_damage", "name": "Overcharged Core", "description": "bonus critical hit damage", "stat": "crit_damage", "value": 0.15},
	{"id": "luck", "name": "Lucky Circuit", "description": "luck for drops and rarity", "stat": "luck", "value": 1.0},
	{"id": "dash_recharge", "name": "Quick Capacitor", "description": "faster dash recharge", "stat": "dash_recharge", "value": 0.1},
	{"id": "area_radius", "name": "Field Expander", "description": "area effect radius", "stat": "area_radius", "value": 0.12},
	{"id": "status_potency", "name": "Reactive Chemistry", "description": "status effect potency", "stat": "status_potency", "value": 0.15},
]

const RELICS = [
	{"id": "meteor", "archetype": "Engineering", "rank": 0, "name": "Orbital Meteor", "description": "Call down an area attack periodically"},
	{"id": "extra_shot", "archetype": "Energy", "rank": 0, "name": "Twin Plasma", "description": "Fire additional plasma shots at nearby enemies or side by side when aiming"},
	{"id": "aura", "archetype": "Energy", "rank": 0, "name": "Plasma Field", "description": "Periodically damage nearby enemies"},
	{"id": "dash_shield", "archetype": "Energy", "rank": 0, "name": "Reactive Barrier", "description": "Gain temporary shield when dashing"},
	{"id": "extra_dash", "archetype": "Scrap", "rank": 0, "name": "Reserve Thruster", "description": "Increase the number of dash charges"},
	{"id": "piercing_shot", "archetype": "Energy", "rank": 2, "name": "Railgun", "description": "Pierce enemies, prioritize high-health targets, and gain +50% crit chance"},
	{"id": "burn", "archetype": "Energy", "rank": 0, "name": "Incendiary Core", "description": "Apply burning damage over time with attacks"},
	{"id": "porcupine", "archetype": "Scrap", "rank": 2, "name": "Reactive Plating", "description": "Release radial shrapnel after taking damage (5s cooldown)"},
	{"id": "metallokinesis", "archetype": "Scrap", "rank": 5, "name": "Scrap Storm", "description": "Orbit scrap metal; kills temporarily add orbiting fragments"},
	{"id": "chain_lightning", "archetype": "Energy", "rank": 0, "name": "Arc Discharge", "description": "Hits can chain lightning to nearby enemies"},
	{"id": "armor_breaker", "archetype": "Scrap", "rank": 0, "name": "Armor Breaker", "description": "Attacks damage enemy armor much faster"},
	{"id": "gravity_well", "archetype": "Energy", "rank": 2, "name": "Gravity Well", "description": "Periodically pull enemies into a localized field"},
	{"id": "emergency_repairs", "archetype": "Bio", "rank": 0, "name": "Emergency Repairs", "description": "Recover health after clearing a combat room"},
	{"id": "scrap_collector", "archetype": "Scrap", "rank": 0, "name": "Scrap Collector", "description": "Collect nearby pickups from farther away"},
	{"id": "reinforced_plating", "archetype": "Scrap", "rank": 0, "name": "Reinforced Plating", "description": "Adds armor durability; absorbs up to 35% of incoming damage"},
	{"id": "fragmentation", "archetype": "Scrap", "rank": 0, "name": "Fragmentation", "description": "Primary projectile kills release fragments at 30% of the triggering projectile damage"},
	{"id": "rebound", "archetype": "Scrap", "rank": 0, "name": "Rebound Chamber", "description": "Primary projectiles ricochet once toward another nearby enemy at reduced damage"},
	{"id": "salvage_recovery", "archetype": "Scrap", "rank": 2, "name": "Salvage Recovery", "description": "Kills restore armor durability", "requires": ["reinforced_plating"]},
	{"id": "splinter", "archetype": "Scrap", "rank": 2, "name": "Splinter Rounds", "description": "Primary projectile impacts split into fragments, each dealing 30% of the original damage"},
	{"id": "adaptive_arsenal", "archetype": "Scrap", "rank": 5, "name": "Adaptive Arsenal", "description": "Every fourth basic attack fires additional scrap rounds"},
	{"id": "walking_fortress", "archetype": "Scrap", "rank": 8, "name": "Walking Fortress", "description": "Armor capacity increases attack damage", "requires": ["reinforced_plating"], "max_level": 1},
	{"id": "combat_drone", "archetype": "Engineering", "rank": 0, "name": "Combat Drone", "description": "A drone fires at the nearest enemy every 2s"},
	{"id": "target_scanner", "archetype": "Engineering", "rank": 0, "name": "Target Scanner", "description": "Every 4s marks a target; its next direct hit deals bonus damage"},
	{"id": "sniper", "archetype": "Engineering", "rank": 0, "name": "High-Caliber Shot", "description": "Every 3s fires a piercing physical round at the highest-health enemy"},
	{"id": "execution", "archetype": "Engineering", "rank": 2, "name": "Execution Protocol", "description": "Every 5s fires a finishing shot at a low-health enemy"},
	{"id": "parallel_processing", "archetype": "Engineering", "rank": 2, "name": "Parallel Processing", "description": "Every 6s activates a 3s Engineering cooldown acceleration"},
	{"id": "twin_drones", "archetype": "Engineering", "rank": 2, "name": "Twin Drones", "description": "A second drone fires every 2.5s", "requires": ["combat_drone"]},
	{"id": "autonomous_network", "archetype": "Engineering", "rank": 5, "name": "Autonomous Network", "description": "Every 4s coordinates a volley at up to 3 enemies", "requires": ["combat_drone"]},
	{"id": "recursive_targeting", "archetype": "Engineering", "rank": 5, "name": "Recursive Targeting", "description": "Every 4s fires a precision shot with bonus critical chance"},
	{"id": "singularity_core", "archetype": "Engineering", "rank": 8, "name": "Singularity Core", "description": "Every 5s reduces all other Engineering cooldowns", "max_level": 1},
	{"id": "parasitic_seed", "archetype": "Bio", "rank": 0, "name": "Parasitic Seed", "description": "Direct hits infect enemies with damage over time"},
	{"id": "regenerative_tissue", "archetype": "Bio", "rank": 0, "name": "Regenerative Tissue", "description": "Restores health every 4s"},
	{"id": "spore_release", "archetype": "Bio", "rank": 0, "name": "Spore Release", "description": "Taking damage releases an infectious spore burst (4s cooldown)"},
	{"id": "contagion", "archetype": "Bio", "rank": 2, "name": "Contagion", "description": "Infected enemies spread infection on death", "requires": ["parasitic_seed"]},
	{"id": "adaptive_membrane", "archetype": "Bio", "rank": 2, "name": "Adaptive Membrane", "description": "Recent damage temporarily reduces subsequent damage"},
	{"id": "predatory_response", "archetype": "Bio", "rank": 2, "name": "Predatory Response", "description": "Missing health accelerates basic attacks"},
	{"id": "symbiotic_organism", "archetype": "Bio", "rank": 5, "name": "Symbiotic Organism", "description": "Every 4s converts potential overhealing into biological projectiles", "requires": ["regenerative_tissue"]},
	{"id": "rapid_evolution", "archetype": "Bio", "rank": 5, "name": "Rapid Evolution", "description": "Kills build temporary stacking attack bonuses"},
	{"id": "apex_evolution", "archetype": "Bio", "rank": 8, "name": "Apex Evolution", "description": "Evolution stacks are stronger and last until the room is cleared", "requires": ["rapid_evolution"], "max_level": 1},
	{"id": "capacitor", "archetype": "Energy", "rank": 0, "name": "Capacitor", "description": "Every 3s releases a damaging energy pulse"},
	{"id": "volatile_shield", "archetype": "Energy", "rank": 2, "name": "Volatile Shield", "description": "Depleting a shield releases an energy explosion (3s cooldown)"},
	{"id": "kinetic_charging", "archetype": "Energy", "rank": 2, "name": "Kinetic Charging", "description": "Moving builds charge for an automatic energy pulse"},
	{"id": "shield_conversion", "archetype": "Energy", "rank": 2, "name": "Shield Conversion", "description": "Grants shield capacity; regenerated shield energy charges damaging pulses"},
	{"id": "plasma_cascade", "archetype": "Energy", "rank": 5, "name": "Plasma Cascade", "description": "Energy kills trigger a plasma explosion (0.6s cooldown)"},
	{"id": "reactor_overload", "archetype": "Energy", "rank": 5, "name": "Reactor Overload", "description": "Every 8s amplifies Energy effects for 3s"},
	{"id": "perpetual_reactor", "archetype": "Energy", "rank": 8, "name": "Perpetual Reactor", "description": "Energy activations restore shield and accelerate other Energy effects (1s cooldown)", "max_level": 1},
	{"id": "salvage_drone", "archetype": "Scrap", "rank": 3, "name": "Salvage Drone", "description": "Every 4s launches scrap fragments at nearby enemies", "secondary": "Engineering"},
	{"id": "bio_armor", "archetype": "Scrap", "rank": 3, "name": "Bio-Armor", "description": "Kills restore armor and a small amount of health", "requires": ["reinforced_plating"], "secondary": "Bio"},
	{"id": "charged_rounds", "archetype": "Scrap", "rank": 3, "name": "Charged Rounds", "description": "Primary projectile impacts produce an energy burst (1s cooldown)", "secondary": "Energy"},
	{"id": "cybernetics", "archetype": "Engineering", "rank": 3, "name": "Cybernetic Repair", "description": "Every 5s heals the player and restores armor if equipped", "secondary": "Bio"},
	{"id": "overclock", "archetype": "Engineering", "rank": 3, "name": "Overclock", "description": "Every 6s full shields trigger a 3s Engineering cooldown boost", "secondary": "Energy"},
	{"id": "metabolism", "archetype": "Bio", "rank": 3, "name": "Metabolic Reactor", "description": "Every 5s healing also produces an energy pulse", "secondary": "Energy"},
]

const RARITIES = [
	{"id": "common", "name": "Common", "weight": 60.0, "upgrade_scale": 1.0},
	{"id": "uncommon", "name": "Uncommon", "weight": 26.0, "upgrade_scale": 1.5},
	{"id": "rare", "name": "Rare", "weight": 11.0, "upgrade_scale": 2.0},
	{"id": "legendary", "name": "Legendary", "weight": 3.0, "upgrade_scale": 3.0},
]

# future fusion recipes can specify two relic ids and a resulting effect
const RELIC_FUSIONS = []

const META_UPGRADES = [
	{"id": "damage", "name": "Weapon Calibration", "description": "+1 starting damage", "stat": "damage", "value": 1.0, "cost": 3, "max_level": 5},
	{"id": "health", "name": "Hull Reinforcement", "description": "+1 starting health", "stat": "max_health", "value": 1.0, "cost": 3, "max_level": 6},
	{"id": "speed", "name": "Engine Tuning", "description": "+5 starting move speed", "stat": "move_speed", "value": 5.0, "cost": 2, "max_level": 5},
	{"id": "attack_speed", "name": "Fire Control", "description": "2% faster starting attacks", "stat": "attack_speed", "value": 0.02, "cost": 3, "max_level": 5},
	{"id": "luck", "name": "Fortune Sensor", "description": "+0.25 starting luck", "stat": "luck", "value": 0.25, "cost": 4, "max_level": 5},
	{"id": "upgrade_choice", "name": "Upgrade Analysis", "description": "+1 stat upgrade option", "stat": "reward_option", "value": 1.0, "cost": 12, "max_level": 1},
	{"id": "relic_choice", "name": "Augmentation Analysis", "description": "+1 augmentation option", "stat": "reward_option", "value": 1.0, "cost": 12, "max_level": 1},
	{"id": "reroll", "name": "Research Reserve", "description": "+1 starting reroll", "stat": "reward_option", "value": 1.0, "cost": 6, "max_level": 3},
]


# selects a named enemy from the current floor while retaining the existing melee/ranged weighting
static func pick_enemy(floor_number: int, rank: String) -> Dictionary:
	var pool: Dictionary = ENEMY_POOLS[posmod(floor_number - 1, ENEMY_POOLS.size())]
	if rank == "boss":
		return pool["boss"].duplicate()
	# Special enemies supplement the existing named floor pools.
	var special_roll := randf()
	if floor_number >= 3 and special_roll < 0.15:
		return {"id": "sniper", "name": "Sniper", "kind": "sniper"}
	if floor_number >= 2 and special_roll < (0.35 if floor_number >= 3 else 0.20):
		return {"id": "charger", "name": "Charger", "kind": "charger"}
	var normal_pool: Array = pool["normal"]
	var kind := "ranged" if randf() < 0.35 else "melee"
	var choices: Array[Dictionary] = []
	for entry in normal_pool:
		if entry["kind"] == kind:
			choices.append(entry)
	if choices.is_empty():
		return normal_pool.pick_random().duplicate()
	return choices.pick_random().duplicate()


# finds an entry in a catalog by its id
static func find_entry(entries: Array, entry_id: String) -> Dictionary:
	for entry in entries:
		if entry["id"] == entry_id:
			return entry
	return {}


# returns a shuffled set of entries without repeating the same option
static func pick_options(entries: Array, count: int, excluded: Array[String] = []) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for entry in entries:
		if not excluded.has(str(entry["id"])):
			pool.append(entry)
	pool.shuffle()
	var chosen: Array[Dictionary] = []
	for index in range(mini(count, pool.size())):
		chosen.append(pool[index])
	return chosen


# checks archetype rank and mechanical dependencies before offering a relic
static func relic_eligible(entry: Dictionary, ranks: Dictionary, owned: Dictionary) -> bool:
	if int(ranks.get(entry["archetype"], 0)) < int(entry["rank"]):
		return false
	for required in entry.get("requires", []):
		if int(owned.get(required, 0)) == 0:
			return false
	var secondary := str(entry.get("secondary", ""))
	return secondary.is_empty() or int(ranks.get(secondary, 0)) >= 3


# picks a relic with a bias toward invested archetypes while retaining an unrestricted slot
static func pick_relic_option(pool: Array[Dictionary], ranks: Dictionary, focused: bool) -> Dictionary:
	if pool.is_empty():
		return {}
	var total := 0.0
	var weights: Array[float] = []
	for entry in pool:
		var weight := 1.0
		if focused:
			weight += minf(4.0, float(ranks.get(entry["archetype"], 0)) * 0.5)
		weights.append(weight)
		total += weight
	var roll := randf() * total
	for index in range(pool.size()):
		roll -= weights[index]
		if roll < 0.0:
			return pool.pop_at(index)
	return pool.pop_back()


# increases drop chances with luck while keeping the result below certainty
static func chance_with_luck(base_chance: float, luck: float) -> float:
	var attempts := 1.0 + maxf(0.0, luck) * 0.12
	return clampf(1.0 - pow(1.0 - clampf(base_chance, 0.0, 1.0), attempts), 0.0, 1.0)


# rolls rarity independently for each selected reward option
static func roll_rarity(luck: float) -> String:
	var weights: Array[float] = []
	var total := 0.0
	for index in range(RARITIES.size()):
		var entry: Dictionary = RARITIES[index]
		var modifier := 1.0 + maxf(0.0, luck) * 0.08 * float(index)
		var weight: float = float(entry["weight"]) * modifier
		weights.append(weight)
		total += weight
	var roll := randf() * total
	for index in range(RARITIES.size()):
		roll -= weights[index]
		if roll < 0.0:
			return str(RARITIES[index]["id"])
	return "legendary"


# returns the stat upgrade multiplier assigned to a rarity
static func rarity_scale(rarity_id: String) -> float:
	var entry := find_entry(RARITIES, rarity_id)
	if entry.is_empty():
		return 1.0
	return float(entry["upgrade_scale"])


# returns a readable color for each rarity in menus and pickups
static func rarity_color(rarity_id: String) -> Color:
	match rarity_id:
		"uncommon":
			return Color(0.44, 0.9, 0.55)
		"rare":
			return Color(0.44, 0.7, 1.0)
		"legendary":
			return Color(1.0, 0.75, 0.3)
	return Color(0.85, 0.88, 0.94)


# returns the display color for an archetype separately from rarity
static func archetype_color(archetype: String) -> Color:
	match archetype:
		"Scrap":
			return Color(0.85, 0.65, 0.43)
		"Engineering":
			return Color(0.55, 0.74, 0.96)
		"Bio":
			return Color(0.48, 0.88, 0.55)
		"Energy":
			return Color(0.76, 0.58, 1.0)
	return Color(0.85, 0.88, 0.94)
