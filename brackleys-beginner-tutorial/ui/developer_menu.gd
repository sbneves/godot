extends VBoxContainer
## Pause > Developer: a slider for every movement value of the knight
## (PlayerStats, tab Movement; his health is in the tab Combat) and for the main values of each spell (Spell, tab
## Combat) and of each kind of enemy (Enemy, tab Enemies), applied at once. The tab Upgrades
## switches on the upgrades of the roguelite, one by one. Changes live in `Settings.tuning` on top of
## player/knight.tres and of the scenes of the spells and enemies, and are saved with the other
## settings; those files never change. A changed value is shown in yellow and listed at the bottom,
## so one screenshot is enough to pass the numbers on.
## The FPS button switches the counter of the HUD (fps_counter.gd) on and off.
## To expose another PlayerStats number, add a line to ROWS; for a number of a
## spell, add one to COMBAT_ROWS, as "<tuning_name of the spell>/<property>".

signal play_pressed
signal back_pressed

const CHANGED_COLOR := Color(1, 0.85, 0.2)
const WARNING_COLOR := Color(1, 0.45, 0.4)
## The levels need a full jump of 3 tiles.
const NEEDED_HEIGHT := 48.0

## A String starts a section. The rest: property, label, hint, min, max, step,
## unit. With ON_OFF as the unit, a checkbox: 0 is off and 1 is on.
const ON_OFF := "on/off"
const ROWS := [
	"Jump",
	["jump_velocity", "Jump strength", "Speed when leaving the floor", 200.0, 450.0, 1.0, "px/s"],
	["jump_cut", "Short hop", "Speed kept when jump is let go", 0.0, 1.0, 0.05, "x"],
	["min_jump_time", "Shortest jump", "A tap rises at least this long", 0.0, 0.2, 0.01, "s"],
	["coyote_time", "Coyote time", "Can still jump after a ledge", 0.0, 0.4, 0.01, "s"],
	["jump_buffer_time", "Jump buffer", "Jump pressed before landing", 0.0, 0.4, 0.01, "s"],
	["corner_correction", "Corner slide", "Slips around ceiling corners", 0.0, 8.0, 1.0, "px"],
	["drop_delay", "Drop delay", "Holding down on a thin platform", 0.0, 1.0, 0.05, "s"],
	"Air",
	["apex_gravity", "Apex gravity", "Lower = floats more at the top", 0.05, 1.0, 0.05, "x"],
	["apex_speed", "Apex range", "Higher = the float lasts longer", 0.0, 150.0, 5.0, "px/s"],
	["fall_gravity", "Fall gravity", "Higher = falls faster", 0.5, 3.0, 0.05, "x"],
	["max_fall_speed", "Top fall speed", "Limit while falling", 150.0, 800.0, 10.0, "px/s"],
	["air_acceleration", "Air control", "Speeding up in the air", 100.0, 4000.0, 50.0, "px/s2"],
	["air_friction", "Air brake", "Slowing down in the air", 0.0, 4000.0, 50.0, "px/s2"],
	"Wall slide",
	["wall_slide_speed", "Slide speed", "Going down a wall", 10.0, 350.0, 5.0, "px/s"],
	["wall_slide_acceleration", "Slide speeding up", "0 = always the same speed", 0.0, 1000.0, 10.0, "px/s2"],
	["wall_slide_max_speed", "Top slide speed", "Limit when it speeds up", 10.0, 800.0, 10.0, "px/s"],
	["wall_slide_hold_speed", "Held slide speed", "Steering at the wall, 0 = stays", 0.0, 350.0, 5.0, "px/s"],
	["wall_slide_distance", "Slide distance", "Max gap to the wall, 0 = no slide", 0.0, 16.0, 1.0, "px"],
	"Run",
	["speed", "Top speed", "Running speed", 50.0, 300.0, 5.0, "px/s"],
	["ground_acceleration", "Acceleration", "Speeding up on the floor", 100.0, 4000.0, 50.0, "px/s2"],
	["ground_friction", "Brake", "Lower = slides more", 100.0, 4000.0, 50.0, "px/s2"],
	["turn_acceleration", "Turn", "Changing direction", 100.0, 6000.0, 100.0, "px/s2"],
	"Camera",
	["camera/look_ahead", "Look ahead", "Towards the side he faces, 0 = none", 0.0, 100.0, 2.0, "px"],
	["camera/look_ahead_speed", "Camera speed", "Higher = gets there sooner", 0.5, 12.0, 0.5, "x"],
	["camera/turn_delay", "Turn delay", "Before it follows a turn, on the floor", 0.0, 1.0, 0.05, "s"],
	["camera/turn_distance", "Turn distance", "Before it follows a turn, in the air", 0.0, 150.0, 2.0, "px"],
	["camera/look_up_down", "Look up and down", "Stick held up or down, 0 = none", 0.0, 80.0, 2.0, "px"],
	["camera/look_delay", "Look delay", "Hold the stick this long first", 0.0, 1.5, 0.05, "s"],
	"Look",
	["squash", "Squash", "Stretch on jump and landing", 0.0, 2.0, 0.1, "x"],
]

## The tab Combat. "Min" is a quick tap and "max" a full charge.
const COMBAT_ROWS := [
	"Swapped hands",
	["hands/swapped", "Swap fire and wind", "Test: wind slashes, fire makes him fly", 0.0, 1.0, 1.0, ON_OFF],
	["slash/length", "Min slash reach", "Quick tap", 12.0, 120.0, 1.0, "px"],
	["slash/charged_length", "Max slash reach", "Full charge", 12.0, 120.0, 1.0, "px"],
	["slash/damage", "Min slash damage", "Quick tap", 1.0, 300.0, 1.0, "hp"],
	["slash/charged_damage", "Max slash damage", "Full charge", 1.0, 300.0, 1.0, "hp"],
	["slash/enemy_push", "Min slash push", "Quick tap, throws enemies", 5.0, 600.0, 5.0, "px/s"],
	["slash/charged_enemy_push", "Max slash push", "Full charge, throws enemies", 5.0, 600.0, 5.0, "px/s"],
	["slash/charge_time", "Slash charge time", "To full power, after 0.25 s held", 0.1, 3.0, 0.05, "s"],
	["slash/cooldown", "Slash cooldown", "From one slash to the next", 0.0, 3.0, 0.05, "s"],
	["slash/breaks_attacks", "Slash breaks attacks", "Off: an enemy that attacks goes on", 0.0, 1.0, 1.0, ON_OFF],
	["slash/dash_speed", "Critical dash speed", "To the enemy he parried", 100.0, 2000.0, 50.0, "px/s"],
	["slash/critical_radius", "Critical push radius", "Others this near to him are pushed, 0 = none", 0.0, 150.0, 1.0, "px"],
	["slash/critical_push", "Critical push", "Away from him, doesn't hurt", 5.0, 600.0, 5.0, "px/s"],
	["flight/speed", "Flight speed", "In flames", 50.0, 800.0, 10.0, "px/s"],
	["flight/flight_time", "Min flight time", "Quick tap", 0.05, 2.0, 0.01, "s"],
	["flight/charged_flight_time", "Max flight time", "Full charge", 0.05, 3.0, 0.01, "s"],
	["flight/damage", "Min flight damage", "To each enemy he goes through, 0 = none", 0.0, 300.0, 1.0, "hp"],
	["flight/charged_damage", "Max flight damage", "Full charge", 0.0, 300.0, 1.0, "hp"],
	["flight/untouchable", "Flight protects him", "On: nothing hurts him in flight", 0.0, 1.0, 1.0, ON_OFF],
	["flight/charge_time", "Flight charge time", "To full power, after 0.25 s held", 0.1, 3.0, 0.05, "s"],
	["flight/cooldown", "Flight cooldown", "From one flight to the next", 0.0, 3.0, 0.05, "s"],
	"Knight",
	["max_health", "Health", "The whole bar", 20.0, 300.0, 5.0, "hp"],
	["last_stand_health", "Last stand", "A fatal blow leaves this, 0 = off", 0.0, 50.0, 1.0, "hp"],
	["last_stand_from", "Last stand from", "Only if he had at least this", 1.0, 100.0, 1.0, "hp"],
	"Fire",
	["fire/radius", "Min blast radius", "Quick tap", 4.0, 120.0, 1.0, "px"],
	["fire/charged_radius", "Max blast radius", "Full charge", 4.0, 120.0, 1.0, "px"],
	["fire/max_distance", "Max distance", "How far the shot goes", 60.0, 500.0, 5.0, "px"],
	["fire/charge_time", "Charge time", "To full power, after 0.25 s held", 0.1, 3.0, 0.05, "s"],
	["fire/cooldown", "Cooldown", "From one shot to the next", 0.0, 3.0, 0.05, "s"],
	["fire/damage", "Min damage", "Quick tap", 1.0, 300.0, 1.0, "hp"],
	["fire/charged_damage", "Max damage", "Full charge", 1.0, 300.0, 1.0, "hp"],
	["fire/breaks_attacks", "Breaks attacks", "Off: only the wind does", 0.0, 1.0, 1.0, ON_OFF],
	["fire/uses_charges", "Charges", "Test: a charged cast uses one", 0.0, 1.0, 1.0, ON_OFF],
	["fire/max_charges", "How many charges", "Only with Charges on", 1.0, 6.0, 1.0, ""],
	["fire/hits_per_charge", "Hits per charge", "Quick fire hits or wind slams", 1.0, 12.0, 1.0, ""],
	"Wind",
	["wind/length", "Min cone length", "Quick tap", 12.0, 200.0, 1.0, "px"],
	["wind/charged_length", "Max cone length", "Full charge", 12.0, 200.0, 1.0, "px"],
	["wind/half_angle", "Min cone angle", "Quick tap, middle to side", 5.0, 80.0, 1.0, "deg"],
	["wind/charged_half_angle", "Max cone angle", "Full charge, middle to side", 5.0, 80.0, 1.0, "deg"],
	["wind/charge_time", "Charge time", "To full power, after 0.25 s held", 0.1, 3.0, 0.05, "s"],
	["wind/spread_reach", "Min ground spread", "Quick tap, each side, walls too", 0.0, 150.0, 1.0, "px"],
	["wind/charged_spread_reach", "Max ground spread", "Full charge, each side, walls too", 0.0, 150.0, 1.0, "px"],
	["wind/show_spread", "Show ground spread", "Debug: outline when aiming", 0.0, 1.0, 1.0, ON_OFF],
	["wind/enemy_push", "Min enemy push", "Quick tap, throws slimes", 10.0, 1000.0, 10.0, "px/s"],
	["wind/charged_enemy_push", "Max enemy push", "Full charge, throws slimes", 10.0, 1000.0, 10.0, "px/s"],
	["wind/bump_transfer", "Bump strength", "Speed passed on to the other enemy", 0.0, 1.5, 0.05, "x"],
	["wind/slam_min_speed", "Slam speed", "Slower than this doesn't hurt", 0.0, 500.0, 10.0, "px/s"],
	["wind/player_push", "Min knight push", "Quick tap, throws the knight", 0.0, 800.0, 5.0, "px/s"],
	["wind/charged_player_push", "Max knight push", "Full charge, throws the knight", 0.0, 800.0, 5.0, "px/s"],
	["wind/push_distance", "Knight push distance", "Max gap to the ground or wall", 0.0, 100.0, 1.0, "px"],
	["wind/coyote_time", "Knight coyote time", "Can still be thrown after a ledge", 0.0, 0.4, 0.01, "s"],
	["wind/wall_aim", "Aims at walls", "Not aimed, in the air by a wall", 0.0, 1.0, 1.0, ON_OFF],
	["wind/wall_aim_angle", "Wall aim angle", "How far down it goes", 0.0, 65.0, 1.0, "deg"],
	["wind/air_recoil", "Knight push in the air", "Once until he lands: 0 = none", 0.0, 1.0, 0.05, "x"],
	"Parry",
	["wind/parry", "Parry", "Moving hand, just before the blow", 0.0, 1.0, 1.0, ON_OFF],
	["wind/parry_window", "Parry window", "How long before the blow", 0.05, 1.0, 0.01, "s"],
	["wind/slow_time", "Slow motion time", "To attack, in real seconds", 0.2, 5.0, 0.1, "s"],
	["wind/slow_speed", "Slow motion speed", "1 = normal speed", 0.05, 1.0, 0.05, "x"],
]

## The tab Enemies: the same rows for every kind, as "<debug_category>/<property>" (Enemy.TUNABLE).
const ENEMIES := {
	Slime = "res://enemies/slime/slime.tscn",
	Maw = "res://enemies/maw/maw.tscn",
	Bones = "res://enemies/bones/bones.tscn",
	Tar = "res://enemies/tar/tar.tscn",
	Wraith = "res://enemies/wraith/wraith.tscn",
}
const ENEMY_ROWS := [
	["max_health", "Health", "The whole bar", 5.0, 500.0, 5.0, "hp"],
	["attack_damage", "Damage", "What a touch or an attack takes", 0.0, 100.0, 1.0, "hp"],
	["wind_push", "Wind push", "How far the wind throws it", 0.0, 3.0, 0.05, "x"],
	["slam_damage", "Min wall damage", "Thrown at a wall, quick tap", 0.0, 300.0, 1.0, "hp"],
	["charged_slam_damage", "Max wall damage", "Thrown at a wall, full charge", 0.0, 300.0, 1.0, "hp"],
	["bump_damage", "Bump damage", "Bumping into another enemy", 0.0, 300.0, 1.0, "hp"],
	["fire_nudge", "Fire push", "Slides back, never off a ledge", 0.0, 40.0, 1.0, "px"],
	["fire_stagger", "Fire delay", "Stops before coming again", 0.0, 1.0, 0.01, "s"],
	["parry_kills", "Dies after a parry", "Off: takes a critical hit", 0.0, 1.0, 1.0, ON_OFF],
	["parry_critical", "Critical hit", "Times the damage of the spell", 1.0, 10.0, 0.5, "x"],
]

enum Tab { MOVEMENT, COMBAT, ENEMIES, UPGRADES }

const UPGRADE_HINT_SIZE := 16
const UPGRADE_TEXT_WIDTH := 740.0

## Survives reloading the level, like the open page in pause_menu.gd.
static var _tab := Tab.MOVEMENT

## Property -> its row controls.
var _sliders := {}
var _values := {}
var _resets := {}
## Rows and section titles of each tab.
var _nodes := {Tab.MOVEMENT: [], Tab.COMBAT: [], Tab.ENEMIES: [], Tab.UPGRADES: []}
var _rows_of := {Tab.MOVEMENT: ROWS, Tab.COMBAT: COMBAT_ROWS, Tab.ENEMIES: _enemy_rows(), Tab.UPGRADES: _upgrade_rows()}
## "slime/wind_push" -> the value in its scene.
var _enemy_defaults := {}

@onready var play_button: Button = %PlayButton
@onready var _rows: Control = %Rows
@onready var _row_template: Control = %RowTemplate
@onready var _section_template: Label = %SectionTemplate
@onready var _movement_tab: Button = %MovementTab
@onready var _combat_tab: Button = %CombatTab
@onready var _enemies_tab: Button = %EnemiesTab
@onready var _upgrades_tab: Button = %UpgradesTab
@onready var _fps_button: Button = %FpsButton
@onready var _scroll: ScrollContainer = $Scroll
@onready var _jump_info: Label = %JumpInfo
@onready var _changed_info: Label = %ChangedInfo


func _ready() -> void:
	_read_enemy_defaults()
	for tab: Tab in _rows_of:
		_add_rows(_rows_of[tab], _nodes[tab])
	_show_tab(_tab)
	_movement_tab.pressed.connect(_show_tab.bind(Tab.MOVEMENT))
	_combat_tab.pressed.connect(_show_tab.bind(Tab.COMBAT))
	_enemies_tab.pressed.connect(_show_tab.bind(Tab.ENEMIES))
	_upgrades_tab.pressed.connect(_show_tab.bind(Tab.UPGRADES))
	play_button.pressed.connect(play_pressed.emit)
	%BackButton.pressed.connect(back_pressed.emit)
	%ResetButton.pressed.connect(_reset_tab)
	Settings.tuning_changed.connect(refresh)
	_fps_button.toggled.connect(Settings.set_show_fps)
	Settings.show_fps_changed.connect(_show_fps_state)
	_show_fps_state()


func _show_fps_state() -> void:
	_fps_button.set_pressed_no_signal(Settings.show_fps)
	_fps_button.text = "FPS: On" if Settings.show_fps else "FPS: Off"


func _add_rows(rows: Array, nodes: Array) -> void:
	for row in rows:
		if row is String:
			var section := _section_template.duplicate() as Label
			section.text = row
			_rows.add_child(section)
			nodes.append(section)
		else:
			nodes.append(_add_row.callv(row))


## ENEMY_ROWS once for each enemy.
static func _enemy_rows() -> Array:
	var rows := []
	for enemy: String in ENEMIES:
		rows.append(enemy)
		for row: Array in ENEMY_ROWS:
			rows.append(["%s/%s" % [enemy.to_lower(), row[0]]] + row.slice(1))
	return rows


## A switch for each upgrade of the roguelite, to try it anywhere, without a run (Run.has()).
static func _upgrade_rows() -> Array:
	var rows := ["Upgrades"]
	for id: String in Upgrades.ALL:
		if not id in Upgrades.LIFE:
			rows.append([Run.TEST_KEY + id, Upgrades.ALL[id].name, Upgrades.ALL[id].text, 0.0, 1.0, 1.0, ON_OFF])
	return rows


func _read_enemy_defaults() -> void:
	for enemy: String in ENEMIES:
		var node: Node = load(ENEMIES[enemy]).instantiate()
		for row: Array in ENEMY_ROWS:
			_enemy_defaults["%s/%s" % [enemy.to_lower(), row[0]]] = float(node.get(row[0]))
		node.free()


func _show_tab(tab: Tab) -> void:
	_tab = tab
	_movement_tab.set_pressed_no_signal(tab == Tab.MOVEMENT)
	_combat_tab.set_pressed_no_signal(tab == Tab.COMBAT)
	_enemies_tab.set_pressed_no_signal(tab == Tab.ENEMIES)
	_upgrades_tab.set_pressed_no_signal(tab == Tab.UPGRADES)
	for other: Tab in _nodes:
		for node: Control in _nodes[other]:
			node.visible = other == tab
	_scroll.scroll_vertical = 0
	refresh()


## Only the open tab goes back to the defaults.
func _reset_tab() -> void:
	var properties: Array[String] = []
	for row in _rows_of[_tab]:
		if row is Array:
			properties.append(row[0])
	Settings.reset_tuning(properties)


func _add_row(property: String, label: String, hint: String, low: float, high: float, step: float, unit: String) -> Control:
	var row := _row_template.duplicate()
	row.name = property.validate_node_name()  # "fire/radius" -> "fire_radius"
	row.get_node("Text/Name").text = label
	row.get_node("Text/Hint").text = hint
	var slider: HSlider = row.get_node("Slider")
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value_changed.connect(_on_slider_changed.bind(property))
	row.get_node("Less").pressed.connect(func(): slider.value -= step)
	row.get_node("More").pressed.connect(func(): slider.value += step)
	if property.begins_with(Run.TEST_KEY):
		row.get_node("Text").custom_minimum_size.x = UPGRADE_TEXT_WIDTH  # the boxes in one column
		row.get_node("Text/Hint").add_theme_font_size_override("font_size", UPGRADE_HINT_SIZE)
	if unit == ON_OFF:
		# In the place of the slider, which keeps the value.
		for part: Control in [slider, row.get_node("Less"), row.get_node("More")]:
			part.hide()
		var check: CheckBox = row.get_node("Check")
		check.show()
		check.toggled.connect(func(on: bool): slider.value = float(on))
	var reset: Button = row.get_node("Reset")
	reset.pressed.connect(Settings.clear_tuning.bind(property))
	_resets[property] = reset
	_sliders[property] = slider
	_values[property] = row.get_node("Value")
	_rows.add_child(row)
	return row


## Shows the values in use now.
func refresh() -> void:
	var player := _player()
	if player == null:
		return
	var changed: Array[String] = []
	var section := ""
	for row in ROWS + COMBAT_ROWS + _rows_of[Tab.ENEMIES] + _rows_of[Tab.UPGRADES]:
		if row is String:
			section = row
			continue
		var property: String = row[0]
		# jump_velocity is negative (up); "strength" reads better positive.
		var value := absf(_value(property, false))
		var text := String.num(value, step_decimals(row[5]))
		var on_off: bool = row[6] == ON_OFF
		if on_off:
			text = "On" if value > 0.0 else "Off"
			_sliders[property].get_node("../Check").set_pressed_no_signal(value > 0.0)
		_sliders[property].set_value_no_signal(value)
		_values[property].text = text if on_off else "%s %s" % [text, row[6]]
		var is_changed: bool = Settings.tuning.has(property)
		_values[property].modulate = CHANGED_COLOR if is_changed else Color.WHITE
		_resets[property].disabled = not is_changed
		if is_changed:
			# Spells and enemies have rows with the same name.
			var label: String = "%s %s" % [section, row[1].to_lower()] if "/" in property else row[1]
			changed.append("%s %s" % [label, text])
	_changed_info.text = "Changed: " + ", ".join(changed) if changed else "All values are the default"
	match _tab:
		Tab.MOVEMENT:
			_show_jump_info(player)
		Tab.COMBAT:
			_show_combat_info()
		Tab.ENEMIES:
			_jump_info.text = "On top of the strength of each spell (tab Combat)"
			_jump_info.modulate = Color.WHITE
		Tab.UPGRADES:
			_jump_info.text = "On here = on in every level and sandbox, until you turn it off"
			if Run.active and Run.state.upgrades:
				_jump_info.text = "This run already has: " + Upgrades.names(Run.state.upgrades)
			_jump_info.modulate = Color.WHITE


func _show_jump_info(player: Player) -> void:
	var jump: Dictionary = player.stats.full_jump()
	_jump_info.text = "Full jump: %.0f px high, %.0f px far, %.2f s" % [jump.height, jump.distance, jump.time]
	var too_low: bool = jump.height < NEEDED_HEIGHT
	if too_low:
		_jump_info.text += "  -  too low for some steps"
	_jump_info.modulate = WARNING_COLOR if too_low else Color.WHITE


## How high wind shot at the ground throws the knight: on touch, it is the way
## up. The warning is about the full charge, the most he can get out of it: a low
## quick tap is fine.
func _show_combat_info() -> void:
	var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	var quick := pow(_value("wind/player_push", false), 2.0) / (2.0 * gravity)
	var charged := pow(_value("wind/charged_player_push", false), 2.0) / (2.0 * gravity)
	_jump_info.text = "Wind at the ground: %.0f px high, charged %.0f px" % [quick, charged]
	var too_low := charged < NEEDED_HEIGHT
	if too_low:
		_jump_info.text += "  -  too low for some steps"
	_jump_info.modulate = WARNING_COLOR if too_low else Color.WHITE


## The number of a row in use now or, with `default`, the one it has without
## changes. Of a Vector2 (a push), the sideways part.
func _value(property: String, default: bool) -> float:
	# Not from the spell in use: the upgrades are on top of it.
	if not default and Settings.tuning.has(property):
		return Settings.tuning[property]
	if property in _enemy_defaults:
		return _enemy_defaults[property]
	if property.begins_with(Run.TEST_KEY) or property == Settings.SWAP_KEY:
		return 0.0
	if property.begins_with(GameCamera.TUNING_PREFIX):
		return _player().get_node("Camera2D").default_value(property.trim_prefix(GameCamera.TUNING_PREFIX))
	var source: Object
	var parts := property.split("/")
	if parts.size() == 1:
		source = _player().base_stats
	else:
		for caster in get_tree().get_nodes_in_group("spell_caster"):
			for spell: Spell in [caster.base_spell, caster.base_swapped_spell]:
				if spell.tuning_name == parts[0]:
					source = spell
	var value = source.get(parts[-1])
	return value.x if value is Vector2 else float(value)


func _on_slider_changed(value: float, property: String) -> void:
	var default := _value(property, true)
	if default < 0.0:
		value = -value
	if is_equal_approx(value, default):
		Settings.clear_tuning(property)
	else:
		Settings.set_tuning(property, value)


func _player() -> Player:
	return get_tree().get_first_node_in_group("player")
