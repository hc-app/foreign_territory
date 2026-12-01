extends Node
class_name RunProgression

signal experience_changed
signal reward_applied(message: String)

const RELIC_LEVEL_UP_CHANCE = 0.4

var player: PlayerController
var level: int = 1
var experience: int = 0
var taken_relics: Array[String] = []
var upgrade_levels: Dictionary = {}
var archetype_ranks: Dictionary = {}
var rerolls: int = 1


# connects run progression to the current player
func setup(target: PlayerController) -> void:
	player = target
	rerolls = 1 + GameData.get_level("reroll")
	experience_changed.emit()


# calculates the experience needed to reach the next level
# will need tweaking
func experience_required() -> int:
	return int(ceil(12.0 * pow(float(level), 1.35)))


# adds experience and processes multiple level-ups if necessary
func add_experience(amount: int) -> void:
	experience += maxi(0, amount)
	while experience >= experience_required():
		experience -= experience_required()
		level += 1
		player.apply_stat_upgrade("damage", 1.0) # might change
		var missing_health := player.health_component.max_health - player.health_component.health
		player.health_component.heal(missing_health * 0.2) # might change
		reward_applied.emit("Level %d: +1 damage and restored 20%% missing health" % level) # might change
	experience_changed.emit()


# rolls reward choices first, then rolls a separate rarity for every option
func get_reward_options(kind: String) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if kind == "relic":
		var pool: Array[Dictionary] = []
		var upgradable: Array[Dictionary] = []
		for entry in GameCatalog.RELICS:
			var relic_id := str(entry["id"])
			if not taken_relics.has(relic_id):
				if GameCatalog.relic_eligible(entry, archetype_ranks, player.relic_controller.relic_levels):
					pool.append(entry)
			elif player.relic_controller.get_level(relic_id) < int(entry.get("max_level", GameCatalog.MAX_RELIC_LEVEL)):
				upgradable.append(entry)
		for index in range(3 + mini(1, GameData.get_level("relic_choice"))):
			var use_level := not upgradable.is_empty() and (pool.is_empty() or (index == 1 and randf() < RELIC_LEVEL_UP_CHANCE))
			var selected := GameCatalog.pick_relic_option(upgradable if use_level else pool, archetype_ranks, index != 2)
			if not selected.is_empty():
				options.append(_make_relic_option(str(selected["id"]), use_level))
		if not options.is_empty():
			return options

	var excluded: Array[String] = []
	if player.crit_chance >= 1.0 - 0.00001:
		excluded.append("crit_chance")
	for entry in GameCatalog.pick_options(GameCatalog.UPGRADES, 3 + mini(1, GameData.get_level("upgrade_choice")), excluded):
		var option: Dictionary = entry.duplicate()
		var rarity := GameCatalog.roll_rarity(player.luck)
		option["rarity"] = rarity
		option["option_type"] = "upgrade"
		option["value"] = float(entry["value"]) * GameCatalog.rarity_scale(rarity)
		option["description"] = "+%s %s" % [_format_value(float(option["value"]), str(entry["stat"])), entry["description"]]
		if entry["stat"] == "crit_chance":
			var offered := float(option["value"])
			var available := maxf(0.0, 1.0 - player.crit_chance)
			var converted := maxf(0.0, offered - available) * 1.5
			if converted > 0.0:
				option["description"] = "+%.1f%% crit chance, +%.1f%% crit damage" % [
					minf(offered, available) * 100.0, converted * 100.0
				]
		options.append(option)
	return options


# creates a new relic or relic-level option with an independent rarity roll
func _make_relic_option(relic_id: String, level_up: bool) -> Dictionary:
	var option := GameCatalog.find_entry(GameCatalog.RELICS, relic_id).duplicate()
	var next_level := 1
	option["option_type"] = "relic_level" if level_up else "relic_new"
	if level_up:
		next_level = player.relic_controller.get_level(relic_id) + 1
		option["rarity"] = player.relic_controller.get_rarity(relic_id)
	else:
		option["rarity"] = GameCatalog.roll_rarity(player.luck)
	option["level"] = next_level
	option["name"] = "%s (Lv. %d)" % [option["name"], next_level]
	option["description"] = player.relic_controller.describe_effect(relic_id, next_level, str(option["rarity"]))
	return option


# formats percentages and numerical amounts for upgrade descriptions
func _format_value(value: float, stat: String) -> String:
	if stat in ["attack_speed", "crit_chance", "crit_damage", "dash_recharge", "area_radius", "status_potency"]:
		return "%.1f%%" % (value * 100.0)
	return "%.1f" % value


# applies rarity-scaled stats or increases relic level and archetype rank
func apply_reward(kind: String, entry: Dictionary) -> bool:
	var entry_id := str(entry.get("id", ""))
	var rarity := str(entry.get("rarity", "common"))
	if GameCatalog.find_entry(GameCatalog.RARITIES, rarity).is_empty():
		return false
	if kind == "relic" and str(entry.get("option_type", "")) != "upgrade":
		var relic := GameCatalog.find_entry(GameCatalog.RELICS, entry_id)
		if relic.is_empty():
			return false
		var is_level_up := str(entry.get("option_type", "")) == "relic_level"
		if is_level_up != taken_relics.has(entry_id):
			return false
		if is_level_up and (rarity != player.relic_controller.get_rarity(entry_id) or player.relic_controller.get_level(entry_id) >= int(relic.get("max_level", GameCatalog.MAX_RELIC_LEVEL))):
			return false
		if not is_level_up and not GameCatalog.relic_eligible(relic, archetype_ranks, player.relic_controller.relic_levels):
			return false
		if not player.relic_controller.add_relic(entry_id, rarity):
			return false
		if not is_level_up:
			taken_relics.append(entry_id)
		var archetype := str(relic["archetype"])
		archetype_ranks[archetype] = int(archetype_ranks.get(archetype, 0)) + 1
	else:
		var base := GameCatalog.find_entry(GameCatalog.UPGRADES, entry_id)
		if base.is_empty():
			return false
		player.apply_stat_upgrade(str(base["stat"]), float(base["value"]) * GameCatalog.rarity_scale(rarity))
		upgrade_levels[entry_id] = int(upgrade_levels.get(entry_id, 0)) + 1
	reward_applied.emit("Obtained: " + str(entry.get("name", entry_id)))
	return true


# summarizes archetype ranks without requiring any particular investment path
func get_rank_summary() -> String:
	var parts: Array[String] = []
	for archetype in GameCatalog.ARCHETYPES:
		parts.append("%s %d" % [archetype, int(archetype_ranks.get(archetype, 0))])
	return "  |  ".join(parts)


# spends one run-wide reroll without changing the current reward type
func spend_reroll() -> bool:
	if rerolls <= 0:
		return false
	rerolls -= 1
	return true
