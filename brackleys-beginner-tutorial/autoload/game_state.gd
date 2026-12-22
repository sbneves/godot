extends Node
## Session state and scene flow (autoload `GameState`).
## - Which level is being played, out of `LEVELS` and `SANDBOXES`, and how to move between
##   levels and menus. Scenes call these functions instead of using scene paths.
## - The run's score (coins). Objects add to it with `add_coins()`, and anything
##   that shows it listens to `score_changed`; nobody needs a path to a node.
## To add a level: create a scene in levels/ (see ARCHITECTURE.md) and append
## its path to LEVELS. The main menu makes a button for each one.

signal score_changed(score: int)
## The knight reached the goal of the current level (game.gd reacts to it).
signal level_completed

const MAIN_MENU := "res://ui/main_menu.tscn"
const GAME := "res://game/game.tscn"
const LEVELS: Array[String] = [
	"res://levels/level_01.tscn",
]
## Test levels: path -> title in the menu. They are not part of the game, so
## they never come up as the "next level".
const SANDBOXES: Dictionary[String, String] = {
	"res://levels/sandbox_combat.tscn": "Combat",
	"res://levels/sandbox_movement.tscn": "Movement",
}

## Path of the level being played, chosen in the main menu.
var _level_path := LEVELS[0]
var score := 0
## Score when the current level started; a restart goes back to it, so coins
## picked up before dying don't count twice.
var _score_at_level_start := 0


func current_level_path() -> String:
	return _level_path


func has_next_level() -> bool:
	return not SANDBOXES.has(_level_path) and LEVELS.find(_level_path) + 1 < LEVELS.size()


## New run from the level picked in the main menu.
func start_level(path: String) -> void:
	_level_path = path
	score = 0
	_score_at_level_start = 0
	Debug.event("scene", "start %s" % _level_name())
	get_tree().change_scene_to_file(GAME)


## Called by game.gd when a level begins (also after a restart).
func begin_level() -> void:
	score = _score_at_level_start
	score_changed.emit(score)


## After a death: fade out and play the same level again.
func restart_level() -> void:
	Debug.event("scene", "restart %s" % _level_name())
	Transition.reload_scene()


## Called by the goal (objects/goal.tscn) when the knight touches it.
func complete_level() -> void:
	Debug.event("scene", "%s complete, coins %d" % [_level_name(), level_score()])
	level_completed.emit()


## Coins collected since the current level started.
func level_score() -> int:
	return score - _score_at_level_start


## Called by the "Level complete" screen when there are more levels.
func next_level() -> void:
	if not has_next_level():
		Debug.event("scene", "last level done")
		go_to_main_menu()
		return
	_level_path = LEVELS[LEVELS.find(_level_path) + 1]
	_score_at_level_start = score
	Debug.event("scene", "next level: %s" % _level_name())
	Transition.change_scene(GAME)


func go_to_main_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)


func add_coins(amount: int = 1) -> void:
	score += amount
	Debug.event("score", "%d -> %d" % [score - amount, score])
	score_changed.emit(score)


## Browsers can't close the tab, and Apple rejects iOS apps with a Quit
## button (users leave with the home gesture instead).
func can_quit() -> bool:
	return not (OS.has_feature("web") or OS.has_feature("mobile"))


## Short name for the log, e.g. "level_01".
func _level_name() -> String:
	return _level_path.get_file().get_basename()
