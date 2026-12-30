class_name RunPanel
extends CanvasLayer
## The screens of a run, over the paused game: the choice of an upgrade, the shop, and how the run ended.

signal closed

const BOLD := preload("res://assets/fonts/PixelOperator8-Bold.ttf")
const FONT := preload("res://assets/fonts/PixelOperator8.ttf")
const GOLD := Color(1.0, 0.85, 0.35)
const SOFT := Color(0.75, 0.8, 0.88)
const CARD := Vector2(320.0, 210.0)
const BUTTON := Vector2(320.0, 64.0)
## As in ui/level_complete.gd: someone still holding a magic button must not choose.
const INPUT_DELAY := 0.5

var _box: VBoxContainer
var _offers: Array[String] = []
var _is_shop := false
var _sold_health := false  # once in each shop


func _ready() -> void:
	add_to_group("run_panel")
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 20)
	center.add_child(_box)


## The pause menu doesn't open on top (this node comes after it, so it gets the input first).
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action("pause"):
		get_viewport().set_input_as_handled()


# --- an upgrade, and the shop --------------------------------------------------

func open_upgrades() -> void:
	_is_shop = false
	_offers = Run.pick_upgrades(Run.CHOICES)
	if _offers.is_empty():  # he has them all
		Run.earn(Run.COINS_PRIZE)
		_close.call_deferred()
		return
	_open()
	_show_offers()
	_wait_input()


func open_shop() -> void:
	_is_shop = true
	_sold_health = false
	_offers = Run.pick_upgrades(Run.CHOICES - 1)
	_open()
	_show_offers()
	_wait_input()


func _show_offers() -> void:
	_clear()
	_add_label("Loja" if _is_shop else "Escolha um upgrade", BOLD, 40, GOLD)
	_add_label("Você tem %d de éter" % GameState.score, FONT, 24, SOFT)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	for id in _offers:
		var price := Run.PRICE_UPGRADE if _is_shop else 0
		_add_card(row, id, Upgrades.ALL[id].name, Upgrades.ALL[id].text, price, _take_upgrade.bind(id, price))
	if _is_shop and not _sold_health:
		var player := _player()
		var card := _add_card(row, "heal", "Vida", "Recupera %d de vida (%d/%d)" % [Run.HEART_PRIZE, player.health, player.stats.max_health],
			Run.PRICE_HEAL, _buy_health)
		card.disabled = card.disabled or player.health >= player.stats.max_health
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 16)
	_box.add_child(bottom)
	if _offers:
		var reroll := _add_button(bottom, "Trocar: %d de éter" % Run.PRICE_REROLL, _reroll)
		reroll.disabled = GameState.score < Run.PRICE_REROLL
	if _is_shop:
		_add_button(bottom, "Sair", _close)
	_focus_first()


func _take_upgrade(id: String, price: int) -> void:
	if price and not Run.spend(price):
		return
	Run.add_upgrade(id)
	if _is_shop:
		_offers.erase(id)
		_show_offers()
	else:
		_close()


func _buy_health() -> void:
	if Run.spend(Run.PRICE_HEAL):
		_sold_health = true
		_player().heal(Run.HEART_PRIZE)
		_show_offers()


## Others than these, as long as there are.
func _reroll() -> void:
	if not Run.spend(Run.PRICE_REROLL):
		return
	var others := Run.pick_upgrades(99).filter(func(id): return not id in _offers)
	var count := _offers.size()
	others.append_array(_offers)
	_offers.assign(others.slice(0, count))
	Debug.event("run", "reroll")
	_show_offers()


# --- the end -------------------------------------------------------------------

func open_end(won: bool) -> void:
	var is_best := Run.finish(won)
	var run: Dictionary = Run.state
	_open()
	_clear()
	_add_label("Você venceu o Luar!" if won else "Fim da partida", BOLD, 48, GOLD)
	var cleared: int = run.number if won else run.number - 1
	_add_label("Salas vencidas: %d de %d%s" % [cleared, Biomes.total_rooms(), "  (recorde!)" if is_best else ""], FONT, 24, Color.WHITE)
	_add_label("Inimigos: %d     Éter: %d     Tempo: %d:%02d" % [run.kills, run.coins, int(run.time) / 60, int(run.time) % 60], FONT, 24, Color.WHITE)
	if run.upgrades:
		var label := _add_label(", ".join(run.upgrades.map(func(id): return Upgrades.ALL[id].name)), FONT, 24, SOFT)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 900.0
	_add_label("Partida %d     Vitórias: %d     Recorde: %d salas" % [Run.history.runs, Run.history.wins, Run.history.best], FONT, 24, SOFT)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_box.add_child(row)
	_add_button(row, "Nova partida", func():
		get_tree().paused = false
		Run.start())
	_add_button(row, "Menu", func():
		get_tree().paused = false
		GameState.go_to_main_menu())
	_focus_first()
	_wait_input()


# --- internals -----------------------------------------------------------------

func _open() -> void:
	get_tree().paused = true
	show()


func _close() -> void:
	hide()
	get_tree().paused = false
	closed.emit()


func _wait_input() -> void:
	_box.process_mode = Node.PROCESS_MODE_DISABLED
	_box.modulate.a = 0.6
	await get_tree().create_timer(INPUT_DELAY).timeout
	_box.process_mode = Node.PROCESS_MODE_INHERIT
	_box.modulate.a = 1.0


func _is_ready() -> bool:
	return visible and _box.process_mode != Node.PROCESS_MODE_DISABLED


func _clear() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()


func _add_label(text: String, font: Font, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(label)
	return label


func _add_button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(func():
		if _is_ready():
			action.call())
	parent.add_child(button)
	return button


## A big button: the name, what it does and what it costs.
func _add_card(parent: Node, id: String, title: String, text: String, price: int, action: Callable) -> Button:
	var card := _add_button(parent, "", action)
	card.name = id
	card.custom_minimum_size = CARD
	card.disabled = GameState.score < price
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var lines := [[title, BOLD, 24, GOLD], [text, FONT, 16, Color.WHITE]]
	if price:
		lines.append(["%d de éter" % price, FONT, 24, GOLD])
	for line: Array in lines:
		var label := _add_label(line[0], line[1], line[2], line[3])
		label.reparent(column, false)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if card.disabled:
		column.modulate.a = 0.45
	return card


func _focus_first() -> void:
	for button: Button in _box.find_children("*", "Button", true, false):
		if not button.disabled:
			button.grab_focus()
			return


func _player() -> Player:
	return get_tree().get_first_node_in_group("player")
