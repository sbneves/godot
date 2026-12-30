extends Node
## The roguelite run (autoload `Run`), a prototype beside the levels: rooms cut out of them (run/rooms.gd) in a
## random order, a choice between two doors, upgrades that last for the run, and coins to spend.
## - start() or resume() → game.gd loads the level of the room and run/room.gd cuts it out.
## - The room gives its prize and opens two doors; enter() goes through one of them.
## - He dies, or gets to the flag of the last room: finish(), and run_panel.gd shows how it went.
## The run is saved on arriving at each room, so closing the game loses at most that room.
## The coins are the score of GameState. Outside a run, `active` is false and nothing of this has any effect,
## but for the upgrades switched on in the Developer menu.

signal upgrades_changed
## The knight gets health back.
signal healed(amount: int)

const PATH := "user://run.cfg"
## Settings.tuning[TEST_KEY + id]: an upgrade switched on in the Developer menu.
const TEST_KEY := "upgrade/"
const GAME := "res://game/game.tscn"
## With the last one, which is always Rooms.FINAL.
const ROOMS := 9
## The number of the first room of each stage: later stages have harder groups of enemies.
const STAGES: Array[int] = [1, 4, 7]
const COINS_PER_KILL := 1
const COINS_PRIZE := 12
const HEART_PRIZE := 40
const CHOICES := 3
const PRICE_HEAL := 8
const PRICE_UPGRADE := 15
const PRICE_REROLL := 4
const PRIZES := {upgrade = "Upgrade", coins = "Moedas", heart = "Vida", shop = "Loja"}
## How often each prize comes.
const PRIZE_ODDS := {upgrade = 5.0, coins = 2.0, heart = 2.0, shop = 1.5}
## On the way to these rooms, one of the doors has a shop.
const SHOP_ROOMS: Array[int] = [4, 7]
const KIND_ODDS := {Rooms.Kind.COMBAT: 5.0, Rooms.Kind.MIXED: 3.0, Rooms.Kind.MOVEMENT: 2.0}

var active := false
## What is saved on arriving at a room: `number` (from 1), `id`, `foes` (index of the group), `prize`, `doors`
## ({id, prize} each: two, one on the way to the last room and none there), `used` (rooms), `upgrades`,
## `health` (0 = full), `kills`, `time`, `coins`.
var state := {}
var health := 0
## The same, of the run left halfway (empty = none), and what the finished ones left.
var saved := {}
var history := {runs = 0, wins = 0, best = 0}


func _ready() -> void:
	load_file()


func _process(delta: float) -> void:
	if active and not get_tree().paused:
		state.time += delta


func start() -> void:
	state = {number = 0, used = [], upgrades = [], kills = 0, time = 0.0, coins = 0, health = 0}
	health = 0  # as many as he has
	history.runs += 1
	Debug.event("run", "start %d" % history.runs)
	var first := _pick_rooms(1)[0]
	_arrive(first, "upgrade")
	_go(false)


func can_resume() -> bool:
	return not saved.is_empty()


## The run that was left halfway, from the beginning of its room.
func resume() -> void:
	state = saved.duplicate(true)
	health = state.health
	Debug.event("run", "resume at room %d" % state.number)
	_go(false)


## Through a door, with what he has now.
func enter(door: Dictionary, knight_health: int) -> void:
	health = knight_health
	state.coins = GameState.score
	_arrive(door.id, door.prize)
	_go(true)


## A level, not a run, starts now. What was saved stays.
func leave() -> void:
	active = false


## The run is over. Returns whether it is the best so far.
func finish(won: bool) -> bool:
	var cleared: int = state.number if won else state.number - 1
	var is_best: bool = cleared > history.best
	history.best = maxi(history.best, cleared)
	history.wins += int(won)
	state.coins = GameState.score
	saved = {}
	active = false
	Debug.event("run", "%s after %d rooms, %d kills, %.0f s" % ["won" if won else "lost", cleared, state.kills, state.time])
	save_file()
	return is_best


# --- the way through ---------------------------------------------------------

func _arrive(id: String, prize: String) -> void:
	state.number += 1
	state.id = id
	state.prize = prize
	state.used.append(id)
	state.foes = _pick_foes(id)
	state.doors = _pick_doors()
	state.health = health
	saved = state.duplicate(true)
	save_file()
	Debug.event("run", "room %d: %s, group %d, prize %s" % [state.number, id, state.foes, prize])


func _go(fade: bool) -> void:
	active = true
	GameState.start_room(Rooms.level_path(state.id), state.coins, fade)


func room() -> Dictionary:
	return Rooms.ALL[state.id]


func is_last_room() -> bool:
	return state.id == Rooms.FINAL


func stage(number: int) -> int:
	var found := 0
	for i in STAGES.size():
		if number >= STAGES[i]:
			found = i
	return found


## One of the two hardest groups that already come.
func _pick_foes(id: String) -> int:
	var groups: Array = Rooms.ALL[id].get("foes", [])
	var now := stage(state.number)
	var fitting := range(groups.size()).filter(func(i: int): return groups[i][0] <= now)
	return fitting.slice(-2).pick_random() if fitting else -1


func _pick_doors() -> Array:
	var next: int = state.number + 1
	if next > ROOMS:
		return []
	if next == ROOMS:
		return [{id = Rooms.FINAL, prize = ""}]
	var ids := _pick_rooms(next)
	var prizes := _pick_prizes(next)
	return [{id = ids[0], prize = prizes[0]}, {id = ids[1], prize = prizes[1]}]


## Two rooms that he hasn't been to, of different kinds, for that place in the run.
func _pick_rooms(number: int) -> Array[String]:
	var odds := {}
	for id: String in Rooms.ALL:
		var kind: Rooms.Kind = Rooms.ALL[id].kind
		if id in state.used or Rooms.stage(id) > stage(number):
			continue
		# He begins with something to fight, and two rooms without a fight don't come in a row.
		if kind == Rooms.Kind.MOVEMENT and (number == 1 or room().kind == kind):
			continue
		if not kind in odds:
			odds[kind] = []
		odds[kind].append(id)
	var picked: Array[String] = []
	while picked.size() < 2:
		var kinds := {}
		for kind: Rooms.Kind in odds:
			if odds[kind]:
				kinds[kind] = KIND_ODDS[kind]
		var kind: Rooms.Kind = _pick(kinds)
		picked.append(odds[kind].pick_random())
		odds[kind].erase(picked[0])
		if odds.keys().any(func(other): return other != kind and odds[other]):
			odds.erase(kind)
	return picked


func _pick_prizes(number: int) -> Array:
	var odds := PRIZE_ODDS.duplicate()
	var first: String = "shop" if number in SHOP_ROOMS else _pick(odds)
	odds.erase(first)
	odds.erase("shop")
	var both := [first, _pick(odds)]
	both.shuffle()
	return both


## A key, by its share of the total.
func _pick(odds: Dictionary) -> Variant:
	var total := 0.0
	for key in odds:
		total += odds[key]
	var left := randf() * total
	for key in odds:
		left -= odds[key]
		if left <= 0.0:
			return key
	return odds.keys()[-1]


# --- what he has -------------------------------------------------------------

## In this run, or switched on in the Developer menu, which counts in the levels and sandboxes too.
func has(upgrade: StringName) -> bool:
	return Settings.tuning.has(TEST_KEY + upgrade) or active and String(upgrade) in state.upgrades


## The ones switched on in the Developer menu (tab Upgrades).
func tested() -> Array:
	return Upgrades.ALL.keys().filter(func(id: String): return Settings.tuning.has(TEST_KEY + id))


func add_upgrade(id: String) -> void:
	state.upgrades.append(id)
	Debug.event("run", "upgrade %s" % id)
	upgrades_changed.emit()


## Up to `count` upgrades that he doesn't have.
func pick_upgrades(count: int) -> Array[String]:
	var left: Array[String] = []
	for id: String in Upgrades.ALL:
		if not id in state.upgrades:
			left.append(id)
	left.shuffle()
	return left.slice(0, count)


func earn(coins: int) -> void:
	GameState.add_coins(coins)


## False if he doesn't have that many.
func spend(coins: int) -> bool:
	if GameState.score < coins:
		return false
	GameState.add_coins(-coins)
	return true


func count_kill() -> void:
	state.kills += 1
	earn(COINS_PER_KILL)
	if has(&"harvest") and state.kills % Upgrades.HARVEST_KILLS == 0:
		healed.emit(Upgrades.HARVEST_HEALTH)


## The upgrades that are only numbers. Called by Spell.apply_tuning(), over the Developer menu's changes.
func improve_spell(spell: Spell) -> void:
	if has(&"short_fuse"):
		spell.charge_time *= Upgrades.CHARGE_TIME
	if has(&"big_blast") and spell is FireSpell:
		spell.radius *= Upgrades.BLAST_RADIUS
		spell.charged_radius *= Upgrades.BLAST_RADIUS
	if has(&"gale") and spell is WindSpell:
		spell.length *= Upgrades.WIND_LENGTH
		spell.charged_length *= Upgrades.WIND_LENGTH


# --- the file ----------------------------------------------------------------

func save_file() -> void:
	if not Settings.persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("run", "health_scale", 100)
	cfg.set_value("run", "saved", saved)
	cfg.set_value("run", "history", history)
	cfg.save(PATH)


func load_file() -> void:
	var cfg := ConfigFile.new()
	if not Settings.persist or cfg.load(PATH) != OK:
		return
	history.merge(cfg.get_value("run", "history", {}), true)
	var run: Dictionary = cfg.get_value("run", "saved", {})
	if run.has("health") and not cfg.has_section_key("run", "health_scale"):
		run.health *= 20  # from when he had 5 hearts
	# A room that isn't there anymore, after an update: the run is lost.
	var rooms: Array = [run.get("id", "")] + run.get("doors", []).map(func(door): return door.id)
	saved = run if rooms.all(func(id): return id in Rooms.ALL) else {}
