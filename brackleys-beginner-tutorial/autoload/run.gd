extends Node
## The roguelite run (autoload `Run`): the biomes (run/biomes.gd) in order, each with three rooms made of blocks dealt
## at random and a final challenge. Between rooms he chooses one of three doors, and one of them may lead to a risky room.
## Upgrades last for the run, and there is aether to spend: here and in GameState it is called coins.
## - start() or resume() → game.gd loads the scene of the biome and run/room.gd builds the room in it.
## - The room gives its prize and opens its doors; enter() goes through one of them.
## - He dies, or gets to the flag of the last challenge: finish(), and run_panel.gd shows how it went.
## The run is saved on arriving at each room, so closing the game loses at most that room.
## The coins are the score of GameState. Outside a run, `active` is false and nothing of this has any effect,
## but for the upgrades switched on in the Developer menu.

signal upgrades_changed
## The knight gets health back.
signal healed(amount: int)

const PATH := "user://biomes_run.cfg"
## Settings.tuning[TEST_KEY + id]: an upgrade switched on in the Developer menu.
const TEST_KEY := "upgrade/"
const GAME := "res://game/game.tscn"
## All the coins that a run can give before the shop of a biome (those of its 15 blocks, this prize, BONUS_COINS
## of the first room and RISKY_COINS)
## are just enough for everything in it: see _test_economy(). Enemies give none.
const COINS_PRIZE := 8
## The chest at the end of a room gives these besides a rune or an ember.
const BONUS_COINS := 2
const HEART_PRIZE := SoulEmber.BIG_HEALTH
const CHOICES := 3
const PRICE_HEAL := 8
const PRICE_UPGRADE := 15
const PRICE_REROLL := 4
const PRIZES := {upgrade = "Runa", coins = "Éter", heart = "Brasa", shop = "Loja"}
## How often one of the three doors has health. It is rare, so that every blow counts until the end.
const HEART_DOOR := 0.12
## On the way to this room of each biome (from 0), one of the doors has a shop.
const SHOP_ROOM := 2
const DOORS := 3
## How often one of the three doors leads to a risky room; the others are always normal.
const RISKY_DOOR := 0.65
## How often the last block locks him in until its enemies are dead.
const LOCKED := 0.45
const LOCKED_RISKY := 0.85
## A risky room gives these coins besides its prize.
const RISKY_COINS := 5
## How often a room has health or an upgrade on one of its hard optional ways, instead of a coin.
const TREASURE := 0.35
const TREASURE_RISKY := 0.7
const TREASURE_ODDS := {heart = 1.0, upgrade = 3.0}

var active := false
## What is saved on arriving at a room: `number` (from 1), `rooms` (the blocks of each room of this biome), `plan` (what
## Room.build() needs: `biome`, `blocks`, `is_finale`, `risky`, `locked`, `difficulty`, `treasure` {block, prize}),
## `prize`, `doors` ({prize, risky} each: three, one on the way to the final challenge and none there), `upgrades`,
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
	state = {number = 0, upgrades = [], kills = 0, time = 0.0, coins = 0, health = 0}
	health = 0  # as many as he has
	history.runs += 1
	Debug.event("run", "start %d" % history.runs)
	_arrive({prize = "upgrade", risky = false})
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
	_arrive(door)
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

func _arrive(door: Dictionary) -> void:
	state.number += 1
	if index() == 0:
		state.rooms = Biomes.deal(biome())
	state.prize = door.prize
	state.plan = _make_plan(door.risky)
	state.doors = _pick_doors()
	state.health = health
	saved = state.duplicate(true)
	save_file()
	Debug.event("run", "room %d: %s, prize %s, %s" % [state.number, state.plan.blocks, state.prize,
		"risky" if door.risky else "locked" if state.plan.locked else "open"])


func _go(fade: bool) -> void:
	active = true
	GameState.start_room(Biomes.ALL[biome()].scene, state.coins, fade)


func biome() -> int:
	return (state.number - 1) / Biomes.rooms_in_biome()


## Of the room in its biome, from 0.
func index() -> int:
	return (state.number - 1) % Biomes.rooms_in_biome()


func is_finale() -> bool:
	return index() == Biomes.ROOMS


## For the top of the screen.
func room_name() -> String:
	return "%s  %s" % [Biomes.ALL[biome()].name, "Desafio final" if is_finale() else "%d/%d" % [index() + 1, Biomes.rooms_in_biome()]]


func _make_plan(risky: bool) -> Dictionary:
	if is_finale():
		return {biome = biome(), is_finale = true, blocks = [], risky = false, locked = false, difficulty = 0, treasure = {}}
	var blocks: Array = state.rooms[index()]
	var hard := blocks.filter(func(id): return Biomes.ALL[biome()].blocks[id].has("treasure"))
	var treasure := {}
	if hard and randf() < (TREASURE_RISKY if risky else TREASURE):
		treasure = {block = hard.pick_random(), prize = _pick(TREASURE_ODDS)}
	return {biome = biome(), is_finale = false, blocks = blocks, risky = risky, treasure = treasure,
		locked = randf() < (LOCKED_RISKY if risky else LOCKED),
		difficulty = index() + int(risky)}


func _pick_doors() -> Array:
	if is_finale():
		return []
	if index() == Biomes.ROOMS - 1:
		return [{prize = "", risky = false}]
	# With so few kinds of prize, two of the doors may have the same one.
	var prizes := ["shop", "upgrade"] if index() + 1 == SHOP_ROOM else ["upgrade", "coins"]
	if randf() < HEART_DOOR:
		prizes.append("heart")
	else:  # after the shop, coins are of no use in this biome
		prizes.append("upgrade" if "shop" in prizes else ["upgrade", "coins"].pick_random())
	var doors := prizes.map(func(prize): return {prize = prize, risky = false})
	doors.shuffle()
	if randf() < RISKY_DOOR:
		# One of the two alike, so that they differ. A shop has nothing to double.
		var twins := doors.filter(func(door): return prizes.count(door.prize) > 1)
		(twins if twins else doors.filter(func(door): return door.prize != "shop")).pick_random().risky = true
	return doors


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


## What the chest of a prize (PRIZES, but for the shop) hides. `extra`: more aether, of a risky room.
static func chest_of(prize: String, extra := 0) -> Array[String]:
	if prize == "coins":
		return Chest.aether_pieces(COINS_PRIZE + extra)
	var contents: Array[String] = ["rune" if prize == "upgrade" else "big_ember"]
	contents.append_array(Chest.aether_pieces(BONUS_COINS + extra))
	return contents


## The chest of a hard optional way. The aether is the one that is loose there when there is no chest.
static func treasure_of(prize: String) -> Array[String]:
	var contents: Array[String] = ["rune", "aether"]
	if prize == "heart":
		contents = ["ember", "ember", "aether"]
	return contents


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
	saved = run if _fits(run) else {}


## False if an update took away something that the saved run needs: it is lost.
func _fits(run: Dictionary) -> bool:
	if not run.has_all(["number", "plan", "rooms", "doors", "prize"]) or run.number > Biomes.total_rooms():
		return false
	var blocks: Dictionary = Biomes.ALL[run.plan.biome].blocks
	return run.rooms.all(func(ids): return ids.all(func(id): return blocks.has(id)))
