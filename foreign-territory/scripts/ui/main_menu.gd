extends Control
class_name MainMenu

signal start_requested(endless_mode: bool)

const MENU_ZOOM := 1.25

var _custom_open: bool = false
var _custom_hard: bool = false
var _shop_open: bool = false


# creates the title screen and keeps purchased upgrades up to date
func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	scale = Vector2(MENU_ZOOM, MENU_ZOOM)
	_fit_to_screen()  
	get_viewport().size_changed.connect(_fit_to_screen)  
	GameData.changed.connect(_render)
	_render()

func _fit_to_screen() -> void:
	size = get_viewport_rect().size / MENU_ZOOM

# rebuilds the main menu or meta-upgrade shop after a purchase
func _render() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var background := ColorRect.new()
	background.color = Color("#6da98d")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(940, 380)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(edge, 24)
	panel.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)

	_add_label(layout, "FOREIGN TERRITORY", 54)
	_add_label(layout, "META CURRENCY: %d" % GameData.currency, 36)
	if _custom_open:
		_build_custom(layout)
	elif _shop_open:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(620, 520)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		layout.add_child(scroll)
		var shop := VBoxContainer.new()
		shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shop.add_theme_constant_override("separation", 8)
		scroll.add_child(shop)
		_build_shop(shop)
	else:
		_add_label(layout, "ALIEN SURVIVAL | TOP-DOWN ROGUELITE", 36)
		_add_button(layout, "EASY MODE", func() -> void:
			GameData.custom_mode = false
			GameData.difficulty = GameData.Difficulty.EASY
			start_requested.emit(false))
		_add_button(layout, "HARD MODE", func() -> void:
			GameData.custom_mode = false
			GameData.difficulty = GameData.Difficulty.HARD
			start_requested.emit(false))
		_add_button(layout, "ENDLESS WAVES (TESTING)", func() -> void:
			GameData.custom_mode = false
			GameData.difficulty = GameData.Difficulty.EASY
			start_requested.emit(true))
		_add_button(layout, "ENDLESS WAVES (HARD TESTING)", func() -> void:
			GameData.custom_mode = false
			GameData.difficulty = GameData.Difficulty.HARD
			start_requested.emit(true))
		_add_button(layout, "CUSTOM TESTING MODE", _open_custom)
		_add_button(layout, "PERMANENT UPGRADES", _open_shop)
		_add_button(layout, "QUIT", func() -> void: get_tree().quit())
		_add_label(layout, "WASD / ARROW KEYS : MOVE   |   SPACE : DASH", 32)


# displays purchase choices using the shared upgrade catalog
func _build_shop(layout: VBoxContainer) -> void:
	_add_label(layout, "PERMANENT UPGRADES", 22)
	for entry in GameCatalog.META_UPGRADES:
		var current_level := GameData.get_level(entry["id"])
		var max_level: int = entry["max_level"]
		var label_text := "%s  (%d/%d)  —  %s" % [entry["name"], current_level, max_level, entry["description"]]
		_add_label(layout, label_text, 27)
		var button_text := "MAXED" if current_level >= max_level else "Buy for %d currency" % GameData.get_cost(entry)
		var button := _add_button(layout, button_text, _buy_upgrade.bind(entry["id"]))
		button.disabled = current_level >= max_level or GameData.currency < GameData.get_cost(entry)
	_add_button(layout, "Reset Save Data", _confirm_reset)
	_add_button(layout, "Back", _close_shop)


# opens the meta-upgrade shop without leaving the main menu
func _open_shop() -> void:
	_shop_open = true
	_render()


# returns to the start screen from the meta-upgrade shop
func _close_shop() -> void:
	_shop_open = false
	_render()


# requests confirmation before resetting permanent progression
func _confirm_reset() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Reset Saved Progress"
	dialog.dialog_text = "Delete all meta currency and permanent upgrades? This cannot be undone."
	dialog.ok_button_text = "Reset Progress"
	add_child(dialog)
	dialog.confirmed.connect(GameData.reset_progress)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


# purchases a permanent upgrade and refreshes the shop
func _buy_upgrade(upgrade_id: String) -> void:
	GameData.purchase_upgrade(upgrade_id)


# creates a consistently sized label for the menu
func _add_label(parent: Node, value: String, size: int) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)


# creates a button and connects its requested action
func _add_button(parent: Node, value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 36
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _open_custom() -> void:
	_custom_open = true
	GameData.custom_settings = GameData.custom_defaults(_custom_hard)
	_render()

func _build_custom(layout: VBoxContainer) -> void:
	_add_label(layout, "CUSTOM TESTING MODE", 22)
	var presets := HBoxContainer.new()
	layout.add_child(presets)
	_add_button(presets, "Easy preset", _custom_preset.bind(false))
	_add_button(presets, "Hard preset", _custom_preset.bind(true))
	_add_label(layout, "Base: " + ("Hard" if _custom_hard else "Easy"), 16)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 350)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var options := VBoxContainer.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(options)
	_custom_toggle(options, "Player attacks", "attacks")
	_custom_toggle(options, "Player invincibility", "invincible")
	_custom_toggle(options, "Predictive shooting", "predict")
	_custom_toggle(options, "Ranged stop-and-shoot (>10 melee)", "stop")
	_custom_toggle(options, "Charger special attack", "charger")
	_custom_number(options, "Charge speed", "charge_speed", 50, 2000, 25)
	_custom_number(options, "Charge preparation (s)", "prepare", 0.1, 5, 0.1)
	_custom_toggle(options, "Sniper special attack", "sniper")
	_custom_toggle(options, "Sniper tracks player while aiming", "tracking")
	_custom_number(options, "Sniper bullet speed", "bullet_speed", 50, 2500, 25)
	_custom_number(options, "Sniper aim time (s)", "aim", 0.1, 5, 0.1)
	for key in ["melee", "ranged", "charger_count", "sniper_count", "boss"]:
		_custom_number(options, str(key).capitalize() + " count", key, 0, 50, 1)
	_custom_number(options, "Starting floor", "floor", 1, 10, 1)
	_add_button(layout, "Start Test", _start_custom)
	_add_button(layout, "Back", func() -> void:
		_custom_open = false
		_render())

func _custom_preset(hard: bool) -> void:
	_custom_hard = hard
	GameData.custom_settings = GameData.custom_defaults(hard)
	_render()

func _custom_toggle(parent: Node, title: String, key: String) -> void:
	var check := CheckBox.new()
	check.text = title
	check.button_pressed = bool(GameData.custom_settings[key])
	check.toggled.connect(func(value: bool) -> void: GameData.custom_settings[key] = value)
	parent.add_child(check)

func _custom_number(parent: Node, title: String, key: String, low: float, high: float, step: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = float(GameData.custom_settings[key])
	spin.value_changed.connect(func(value: float) -> void: GameData.custom_settings[key] = value)
	row.add_child(spin)

func _start_custom() -> void:
	var total := 0
	for key in ["melee", "ranged", "charger_count", "sniper_count", "boss"]:
		total += int(GameData.custom_settings[key])
	if total == 0:
		return
	GameData.difficulty = GameData.Difficulty.HARD if _custom_hard else GameData.Difficulty.EASY
	GameData.custom_mode = true
	start_requested.emit(true)
