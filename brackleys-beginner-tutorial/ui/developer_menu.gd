extends VBoxContainer
## Pause > Developer: a slider for every movement value of the knight
## (PlayerStats), applied at once. Changes live in `Settings.tuning` on top of
## player/knight.tres and are saved with the other settings; the .tres itself
## never changes. A changed value is shown in yellow and listed at the bottom,
## so one screenshot is enough to pass the numbers on.
## To expose another PlayerStats number, add a line to ROWS.

signal play_pressed
signal back_pressed

const CHANGED_COLOR := Color(1, 0.85, 0.2)
const WARNING_COLOR := Color(1, 0.45, 0.4)
## The levels need a full jump of 3 tiles.
const NEEDED_HEIGHT := 48.0

## A String starts a section. The rest: property, label, hint, min, max, step,
## unit.
const ROWS := [
	"Jump",
	["jump_velocity", "Jump strength", "Speed when leaving the floor", 200.0, 450.0, 1.0, "px/s"],
	["jump_cut", "Short hop", "Speed kept when jump is let go", 0.0, 1.0, 0.05, "x"],
	["min_jump_time", "Shortest jump", "A tap rises at least this long", 0.0, 0.2, 0.01, "s"],
	["coyote_time", "Coyote time", "Can still jump after a ledge", 0.0, 0.4, 0.01, "s"],
	["jump_buffer_time", "Jump buffer", "Jump pressed before landing", 0.0, 0.4, 0.01, "s"],
	["corner_correction", "Corner slide", "Slips around ceiling corners", 0.0, 8.0, 1.0, "px"],
	"Air",
	["apex_gravity", "Apex gravity", "Lower = floats more at the top", 0.05, 1.0, 0.05, "x"],
	["apex_speed", "Apex range", "Higher = the float lasts longer", 0.0, 150.0, 5.0, "px/s"],
	["fall_gravity", "Fall gravity", "Higher = falls faster", 0.5, 3.0, 0.05, "x"],
	["max_fall_speed", "Top fall speed", "Limit while falling", 150.0, 800.0, 10.0, "px/s"],
	["air_acceleration", "Air control", "Speeding up in the air", 100.0, 4000.0, 50.0, "px/s2"],
	["air_friction", "Air brake", "Slowing down in the air", 0.0, 4000.0, 50.0, "px/s2"],
	"Run",
	["speed", "Top speed", "Running speed", 50.0, 300.0, 5.0, "px/s"],
	["ground_acceleration", "Acceleration", "Speeding up on the floor", 100.0, 4000.0, 50.0, "px/s2"],
	["ground_friction", "Brake", "Lower = slides more", 100.0, 4000.0, 50.0, "px/s2"],
	["turn_acceleration", "Turn", "Changing direction", 100.0, 6000.0, 100.0, "px/s2"],
	"Look",
	["squash", "Squash", "Stretch on jump and landing", 0.0, 2.0, 0.1, "x"],
]

## Property -> its row controls.
var _sliders := {}
var _values := {}
var _resets := {}

@onready var play_button: Button = %PlayButton
@onready var _rows: Control = %Rows
@onready var _row_template: Control = %RowTemplate
@onready var _section_template: Label = %SectionTemplate
@onready var _jump_info: Label = %JumpInfo
@onready var _changed_info: Label = %ChangedInfo


func _ready() -> void:
	for row in ROWS:
		if row is String:
			var section := _section_template.duplicate() as Label
			section.text = row
			section.show()
			_rows.add_child(section)
		else:
			_add_row.callv(row)
	play_button.pressed.connect(play_pressed.emit)
	%BackButton.pressed.connect(back_pressed.emit)
	%ResetButton.pressed.connect(Settings.reset_tuning)
	Settings.tuning_changed.connect(refresh)


func _add_row(property: String, label: String, hint: String, low: float, high: float, step: float, _unit: String) -> void:
	var row := _row_template.duplicate()
	row.name = property
	row.get_node("Text/Name").text = label
	row.get_node("Text/Hint").text = hint
	var slider: HSlider = row.get_node("Slider")
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value_changed.connect(_on_slider_changed.bind(property))
	row.get_node("Less").pressed.connect(func(): slider.value -= step)
	row.get_node("More").pressed.connect(func(): slider.value += step)
	var reset: Button = row.get_node("Reset")
	reset.pressed.connect(Settings.clear_tuning.bind(property))
	_resets[property] = reset
	_sliders[property] = slider
	_values[property] = row.get_node("Value")
	row.show()
	_rows.add_child(row)


## Shows the values in use now.
func refresh() -> void:
	var player := _player()
	if player == null:
		return
	var changed: Array[String] = []
	for row in ROWS:
		if row is String:
			continue
		var property: String = row[0]
		# jump_velocity is negative (up); "strength" reads better positive.
		var value := absf(player.stats.get(property))
		var text := String.num(value, step_decimals(row[5]))
		_sliders[property].set_value_no_signal(value)
		_values[property].text = "%s %s" % [text, row[6]]
		var is_changed: bool = Settings.tuning.has(property)
		_values[property].modulate = CHANGED_COLOR if is_changed else Color.WHITE
		_resets[property].disabled = not is_changed
		if is_changed:
			changed.append("%s %s" % [row[1], text])
	var jump: Dictionary = player.stats.full_jump()
	_jump_info.text = "Full jump: %.0f px high, %.0f px far, %.2f s" % [jump.height, jump.distance, jump.time]
	var too_low: bool = jump.height < NEEDED_HEIGHT
	if too_low:
		_jump_info.text += "  -  too low for some steps"
	_jump_info.modulate = WARNING_COLOR if too_low else Color.WHITE
	_changed_info.text = "Changed: " + ", ".join(changed) if changed else "All values are the default"


func _on_slider_changed(value: float, property: String) -> void:
	var default: float = _player().base_stats.get(property)
	if default < 0.0:
		value = -value
	if is_equal_approx(value, default):
		Settings.clear_tuning(property)
	else:
		Settings.set_tuning(property, value)


func _player() -> Player:
	return get_tree().get_first_node_in_group("player")
