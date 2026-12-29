extends Node
## Session state and scene flow (autoload `GameState`).
## - Which level is being played, out of `LEVELS` and `SANDBOXES`, and how to move between
##   levels and menus. Scenes call these functions instead of using scene paths.
## - The last checkpoint touched (objects/checkpoint.tscn) and what was already
##   done in the level by then, so that a death only undoes what came after it.
## - The run's score (coins). Objects add to it with `add_coins()`, and anything
##   that shows it listens to `score_changed`; nobody needs a path to a node.
## To add a level: create a scene in levels/ (see ARCHITECTURE.md) and append
## its path and title to LEVELS. The main menu makes a button for each one.

signal score_changed(score: int)
## The knight reached the goal of the current level (game.gd reacts to it).
signal level_completed

const MAIN_MENU := "res://ui/main_menu.tscn"
const GAME := "res://game/game.tscn"
## The levels of the game, in order: path -> title in the menu.
const LEVELS: Dictionary[String, String] = {
	"res://levels/tutorial.tscn": "Tutorial",
	"res://levels/level_01.tscn": "Level 1",
	"res://levels/level_02.tscn": "Level 2",
	"res://levels/level_03.tscn": "Level 3",
	"res://levels/level_04.tscn": "Level 4",
	"res://levels/level_05.tscn": "Level 5",
}
## Test levels: path -> title in the menu. They are not part of the game, so
## they never come up as the "next level".
const SANDBOXES: Dictionary[String, String] = {
	"res://levels/sandbox_combat.tscn": "Combat",
	"res://levels/sandbox_movement.tscn": "Movement",
}

## Path of the level being played, chosen in the main menu.
var _level_path: String = LEVELS.keys()[0]
var score := 0
## Score when the current level started; a restart goes back to it, so coins
## picked up before dying don't count twice.
var _score_at_level_start := 0
## The last checkpoint touched in this level; empty = none.
var _checkpoint := NodePath()
## Coins picked up, enemies killed and gates opened in this try: scene tree path -> true.
var _done: Dictionary[NodePath, bool] = {}
## The same and the score, as they were at the checkpoint: a restart begins with these.
var _done_at_checkpoint: Dictionary[NodePath, bool] = {}
var _score_at_checkpoint := 0


func current_level_path() -> String:
	return _level_path


func has_next_level() -> bool:
	return LEVELS.has(_level_path) and _level_path != LEVELS.keys()[-1]


## New run from the level picked in the main menu.
func start_level(path: String) -> void:
	_level_path = path
	Run.leave()
	score = 0
	_score_at_level_start = 0
	forget_checkpoint()
	Debug.event("scene", "start %s" % _level_name())
	get_tree().change_scene_to_file(GAME)


## A room of a run (autoload Run), which is a stretch of that level: he comes in with `coins`.
func start_room(path: String, coins: int, fade: bool) -> void:
	_level_path = path
	score = coins
	_score_at_level_start = coins
	forget_checkpoint()
	if fade:
		Transition.change_scene(GAME)
	else:
		get_tree().change_scene_to_file(GAME)


## Called by game.gd when a level begins (also after a restart).
func begin_level() -> void:
	score = _score_at_checkpoint if has_checkpoint() else _score_at_level_start
	_done = _done_at_checkpoint.duplicate()
	score_changed.emit(score)


## After a death: fade out and play the same level again, from the last checkpoint.
func restart_level() -> void:
	Debug.event("scene", "restart %s" % _level_name())
	Transition.reload_scene()


## The whole level again, from its beginning ("Play Again").
func play_again() -> void:
	forget_checkpoint()
	restart_level()


## The knight touched a checkpoint: from now on he comes back here.
func reach_checkpoint(checkpoint: Node) -> void:
	mark_done(checkpoint.get_path())
	_checkpoint = checkpoint.get_path()
	_done_at_checkpoint = _done.duplicate()
	_score_at_checkpoint = score


func has_checkpoint() -> bool:
	return not _checkpoint.is_empty()


## The scene tree path of the last checkpoint touched.
func checkpoint_path() -> NodePath:
	return _checkpoint


## The next restart begins at the start of the level, with everything back.
func forget_checkpoint() -> void:
	_checkpoint = NodePath()
	_done_at_checkpoint.clear()


## Called by whatever must stay as it is after a checkpoint: a coin picked up,
## an enemy killed, a gate opened. `path` is the node's get_path().
func mark_done(path: NodePath) -> void:
	_done[path] = true


## Asked by the same objects in their _ready(): was it done before the checkpoint?
func was_done(path: NodePath) -> bool:
	return _done_at_checkpoint.has(path)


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
	var paths := LEVELS.keys()
	_level_path = paths[paths.find(_level_path) + 1]
	_score_at_level_start = score
	forget_checkpoint()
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
