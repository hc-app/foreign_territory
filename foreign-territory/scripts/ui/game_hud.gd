extends CanvasLayer
class_name GameHUD

signal reward_chosen(entry: Dictionary)
signal reroll_requested
signal pause_requested
signal restart_requested
signal menu_requested

const HEART_TEXTURE := preload("res://assets/UI/receptable/Heart.png")  
const HEALTH_PER_HEART := 1
const UI_PIXEL_SCALE := 4
const OVERLAY_ZOOM := 0.5
const HUD_ZOOM := 1.5  

var player: PlayerController
var progression: RunProgression
var director: WaveDirector
var run_controller: Node2D
var _status: Label
var _health_bar: ProgressBar
var _health_text: Label
var _combat_stats: Label
var _dash_bar: ProgressBar
var _wave_status: Label
var _resource_stats: Label
var _archetype_stats: Label
var _message: Label
var _help: Label
var _overlay: Control
var _reward_options: Array[Dictionary] = []
var pause_menu_open: bool = false
var _message_time: float = 0.0
var _hearts: HBoxContainer  
var _xp_bar: TextureProgressBar  


# builds the gameplay HUD and controls that still work while paused
func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var canvas := Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)

	var left := VBoxContainer.new()
	left.offset_left = 20
	left.offset_top = 16
	left.offset_right = 325
	left.offset_bottom = 140
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(left)
	left.scale = Vector2(HUD_ZOOM, HUD_ZOOM)
	
	_hearts = HBoxContainer.new() 
	_hearts.add_theme_constant_override("separation", 2)
	_hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_hearts)

	_xp_bar = TextureProgressBar.new()
	_xp_bar.texture_under = preload("res://assets/UI/receptable/LifeBarMiniUnder.png")
	_xp_bar.texture_progress = preload("res://assets/UI/receptable/LifeBarMiniProgress.png")
	_xp_bar.nine_patch_stretch = true
	_xp_bar.stretch_margin_left = 1
	_xp_bar.stretch_margin_right = 1
	_xp_bar.stretch_margin_top = 1
	_xp_bar.stretch_margin_bottom = 1
	_xp_bar.custom_minimum_size = Vector2(300.0, 1.0 * UI_PIXEL_SCALE)
	_xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_xp_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_xp_bar)


	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 9)
	left.add_child(_status)
	_combat_stats = Label.new()
	_combat_stats.add_theme_font_size_override("font_size", 9)
	left.add_child(_combat_stats)
	_wave_status = Label.new()
	_wave_status.add_theme_font_size_override("font_size", 9)
	left.add_child(_wave_status)
	_resource_stats = Label.new()
	_resource_stats.add_theme_font_size_override("font_size",  9)
	left.add_child(_resource_stats)
	_archetype_stats = Label.new()
	_archetype_stats.add_theme_font_size_override("font_size", 9)
	left.add_child(_archetype_stats)
	_dash_bar = ProgressBar.new()
	_dash_bar.custom_minimum_size = Vector2(240.0, 4.0)
	_dash_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_dash_bar.max_value = 100.0
	_dash_bar.show_percentage = false
	left.add_child(_dash_bar)
	_message = Label.new()
	_message.add_theme_font_size_override("font_size", 9)
	_message.modulate = Color(1.0, 0.92, 0.62)
	left.add_child(_message)

	var help := Label.new()
	help.text = "WASD / Arrows: move  •  Space: dash  •  T: toggle aim  •  E: door  •  Esc: pause"
	help.add_theme_font_size_override("font_size", 18)
	canvas.add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)  
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN 
	help.offset_left = 20 
	help.offset_bottom = -16  
	_help = help


# handles pause controls and numbered reward selections
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and (pause_menu_open or _overlay == null):
		pause_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if _reward_options.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var keycode: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	var index := -1
	if keycode >= KEY_1 and keycode <= KEY_9:
		index = keycode - KEY_1
	elif keycode >= KEY_KP_1 and keycode <= KEY_KP_9:
		index = keycode - KEY_KP_1
	if index < 0 or index >= _reward_options.size():
		return
	get_viewport().set_input_as_handled()
	_select_reward(_reward_options[index])


# updates player and wave values without coupling other scripts to UI nodes
func _process(delta: float) -> void:
	if player != null and progression != null and director != null and is_instance_valid(player):
		var health := player.health_component
		_update_hearts(health.health, health.max_health)  # NEW
		_xp_bar.max_value = progression.experience_required()  # NEW
		_xp_bar.value = progression.experience  # NEW

		_status.text = "Shield %.1f  Damage %.1f" % [
			health.total_shield(), player.attack_damage
		]
		_combat_stats.text = "Crit %.1f%% (+%.0f%% damage)  Luck %.1f  Aim: %s" % [
			player.crit_chance * 100.0, player.crit_damage * 100.0, player.luck,
			"Cursor" if player.basic_attack.aimed_mode else "Auto"
		]
		var part_count := 0
		var part_goal := 5
		if run_controller != null:
			part_count = int(run_controller.get("ship_parts"))
			part_goal = maxi(1, int(run_controller.get("max_floors")))
		if director.endless_waves:
			_wave_status.text = "Endless wave %d  Depth %d  Lv %d  XP %d/%d  Dashes %d/%d" % [
				director.wave_number, director.floor_number, progression.level,
				progression.experience, progression.experience_required(), player.dash_charges,
				player.max_dash_charges
			]
		else:
			_wave_status.text = "Floor %d  Room %d/%d  Parts %d/%d  Lv %d  XP %d/%d  Dashes %d/%d" % [
				director.floor_number, director.room_number, director.rooms_per_floor, part_count,
				part_goal, progression.level, progression.experience, progression.experience_required(),
				player.dash_charges, player.max_dash_charges
			]
		_resource_stats.text = "Augments %d  Meta %d  Dash %.2fs  Area %.0f%%  Status %.0f%%" % [
			progression.taken_relics.size(), GameData.currency, player.dash_cooldown,
			player.area_radius * 100.0, player.status_potency * 100.0
		]
		_archetype_stats.text = progression.get_rank_summary()
		if player.relic_controller.armor_capacity > 0.0:
			_archetype_stats.text += "  |  Armor %.1f/%.1f" % [player.relic_controller.armor_durability, player.relic_controller.armor_capacity]
		_dash_bar.value = player.get_dash_recharge_ratio() * 100.0

	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			_message.text = ""

func _update_hearts(current: float, maximum: float) -> void:
	var heart_count := ceili(maximum / HEALTH_PER_HEART)
	while _hearts.get_child_count() < heart_count:
		var heart := TextureRect.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = HEART_TEXTURE
		heart.texture = atlas
		heart.custom_minimum_size = Vector2(9, 9) * UI_PIXEL_SCALE
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hearts.add_child(heart)
	while _hearts.get_child_count() > heart_count:
		var extra := _hearts.get_child(_hearts.get_child_count() - 1)
		_hearts.remove_child(extra)
		extra.queue_free()
	for index in range(heart_count):
		var fill := clampf((current - index * HEALTH_PER_HEART) / HEALTH_PER_HEART, 0.0, 1.0)
		var quarters := ceili(fill * 4.0 - 0.001)
		var atlas := (_hearts.get_child(index) as TextureRect).texture as AtlasTexture
		atlas.region = Rect2(quarters * 16, 0, 16, 16)

# attaches HUD readouts to this run's gameplay systems
func setup(target: PlayerController, run_progression: RunProgression, wave_director: WaveDirector) -> void:
	player = target
	progression = run_progression
	director = wave_director
	run_controller = wave_director.get_parent() as Node2D
	if _help != null and wave_director.endless_waves:
		_help.text = "WASD / Arrows: move  •  Space: dash  •  T: toggle aim  •  Esc: pause  •  Survive waves"


# displays a short message for leveling, drops, and wave changes
func show_message(value: String) -> void:
	_message.text = value
	_message_time = 3.0


# shows selectable upgrades or relics and pauses gameplay behind them
func show_reward(kind: String, options: Array[Dictionary]) -> void:
	_create_overlay()
	_reward_options.assign(options)
	var layout := _make_overlay_panel()
	_add_overlay_label(layout, "CHOOSE AN AUGMENTATION" if kind == "relic" else "CHOOSE AN UPGRADE", 25)
	_add_overlay_label(layout, progression.get_rank_summary(), 16)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	layout.add_child(cards)
	for index in range(options.size()):
		var entry := options[index]
		var button := Button.new()
		var rarity := str(entry.get("rarity", "common"))
		var rarity_entry := GameCatalog.find_entry(GameCatalog.RARITIES, rarity)
		var color := GameCatalog.rarity_color(rarity)
		var archetype := str(entry.get("archetype", ""))
		var secondary := str(entry.get("secondary", ""))
		var heading := archetype if secondary.is_empty() else archetype + " + " + secondary
		var card_width := 360.0 if options.size() <= 3 else 270.0
		button.custom_minimum_size = Vector2(card_width, 480.0)
		button.pressed.connect(_select_reward.bind(entry))
		cards.add_child(button)
		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 12.0
		content.offset_right = -12.0
		content.offset_top = 12.0
		content.offset_bottom = -12.0
		content.add_theme_constant_override("separation", 8)
		var card_heading := heading if not heading.is_empty() else "STAT UPGRADE"
		if index < 9:
			card_heading = "[%d] %s" % [index + 1, card_heading]
		_add_card_label(content, card_heading, GameCatalog.archetype_color(archetype), 27)
		var icon_placeholder := ColorRect.new()
		icon_placeholder.color = Color(0.23, 0.28, 0.35, 0.7)
		icon_placeholder.custom_minimum_size = Vector2(76.0, 76.0)
		icon_placeholder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(icon_placeholder)
		_add_card_label(content, str(rarity_entry.get("name", "Common")), color, 27)
		_add_card_label(content, str(entry["name"]), color, 19)
		_add_card_label(content, str(entry["description"]), Color(0.9, 0.92, 0.96), 27)
		if not archetype.is_empty():
			_add_card_label(content, "%s +1 rank" % archetype, GameCatalog.archetype_color(archetype), 15)
	var reroll := Button.new()
	reroll.text = "Reroll (%d remaining)" % progression.rerolls
	reroll.disabled = progression.rerolls <= 0
	reroll.pressed.connect(func() -> void: reroll_requested.emit())
	layout.add_child(reroll)


# adds a centered non-interactive label inside a reward card
func _add_card_label(parent: Node, value: String, color: Color, font_size: int) -> void:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)


# pauses gameplay and presents resume, options, and menu controls
func show_pause_menu() -> void:
	_create_overlay()
	pause_menu_open = true
	var layout := _make_overlay_panel()
	_add_overlay_label(layout, "PAUSED", 28)
	var resume := Button.new()
	resume.text = "Resume"
	resume.pressed.connect(func() -> void: pause_requested.emit())
	layout.add_child(resume)
	var inventory := Button.new()
	inventory.text = "Augmentation Inventory"
	inventory.pressed.connect(show_inventory)
	layout.add_child(inventory)
	var options := Button.new()
	options.text = "Options (Coming Soon)"
	options.disabled = true
	layout.add_child(options)
	var menu := Button.new()
	menu.text = "Return to Main Menu"
	menu.pressed.connect(func() -> void: menu_requested.emit())
	layout.add_child(menu)


# shows win or loss controls when the current run ends
func show_run_end(won: bool) -> void:
	_create_overlay()
	var layout := _make_overlay_panel()
	_add_overlay_label(layout, "ESCAPED EARTH!" if won else "RUN OVER", 28)
	_add_overlay_label(layout, "Meta currency earned is saved for future runs.", 17)
	var again := Button.new()
	again.text = "Play Again"
	again.pressed.connect(func() -> void: restart_requested.emit())
	layout.add_child(again)
	var menu := Button.new()
	menu.text = "Main Menu / Permanent Upgrades"
	menu.pressed.connect(func() -> void: menu_requested.emit())
	layout.add_child(menu)


# clears the active reward, pause, or end-of-run overlay
func hide_overlay() -> void:
	_reward_options.clear()
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.hide()
		_overlay.queue_free()
	_overlay = null
	pause_menu_open = false


# adds a darkened background that blocks gameplay clicks
func _create_overlay() -> void:
	hide_overlay()
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_TOP_LEFT)  
	_overlay.scale = Vector2(OVERLAY_ZOOM, OVERLAY_ZOOM)  
	_overlay.size = get_viewport().get_visible_rect().size / OVERLAY_ZOOM  
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	get_child(0).add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)


# creates a centered panel shared by reward and end screens
func _make_overlay_panel() -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(480, 220)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(edge, 20)
	panel.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)
	return layout


# creates a heading or explanation inside an overlay
func _add_overlay_label(parent: Node, value: String, size: int) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)


# sends the chosen upgrade back to the run progression system
func _select_reward(entry: Dictionary) -> void:
	reward_chosen.emit(entry)


# displays the current run's augmentations by archetype while gameplay stays paused
func show_inventory() -> void:
	_create_overlay()
	pause_menu_open = true
	var layout := _make_overlay_panel()
	_add_overlay_label(layout, "AUGMENTATION INVENTORY", 25)
	_add_overlay_label(layout, progression.get_rank_summary(), 16)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(790, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var items := VBoxContainer.new()
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("separation", 8)
	scroll.add_child(items)
	for archetype in GameCatalog.ARCHETYPES:
		_add_overlay_label(items, "%s — Rank %d" % [archetype, int(progression.archetype_ranks.get(archetype, 0))], 20)
		for relic_id in progression.taken_relics:
			var entry := GameCatalog.find_entry(GameCatalog.RELICS, relic_id)
			if entry["archetype"] != archetype:
				continue
			var controller := player.relic_controller
			var rarity := controller.get_rarity(relic_id)
			var rarity_name := str(GameCatalog.find_entry(GameCatalog.RARITIES, rarity).get("name", rarity))
			var title := Label.new()
			title.text = "%s — Lv. %d — %s%s" % [entry["name"], controller.get_level(relic_id), rarity_name, (" + " + str(entry["secondary"])) if entry.has("secondary") else ""]
			title.add_theme_color_override("font_color", GameCatalog.rarity_color(rarity))
			items.add_child(title)
			_add_overlay_label(items, controller.describe_effect(relic_id, controller.get_level(relic_id), rarity), 15)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(show_pause_menu)
	layout.add_child(back)
