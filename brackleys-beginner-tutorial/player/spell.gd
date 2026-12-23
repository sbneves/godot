class_name Spell
extends Area2D
## Base for every projectile the knight casts (see spell_caster.gd). It flies
## straight and bursts on the first thing it touches: an enemy (any node whose
## area it enters and whose parent has take_hit()), a wall, the ground or a
## platform. The burst affects everything around the point of impact, the
## knight included. Out of range it fizzles without a burst.
## Holding the button charges the spell (`charge`, 0 to 1): the projectile, the
## area and the effect grow.
## A new spell extends this script and overrides the functions at the end, with
## a scene that has a CollisionShape2D and the Trail and Burst particles (see
## fire_spell.gd/.tscn and wind_spell.gd/.tscn).

const WORLD_MASK := 1
## From an enemy's origin (its feet) to its middle.
const ENEMY_MIDDLE := Vector2(0.0, -6.0)
## How far back and ahead to look for the surface that was hit, and how far in
## front of it the burst is.
const SURFACE_REACH := 8.0
const SURFACE_GAP := 1.5
## Size of the projectile without charge and fully charged.
const SMALL_SCALE := 0.8
const CHARGED_SCALE := 1.6

@export var speed := 220.0
@export var lifetime := 0.9
## Radius of the burst: a quick cast gets one or two enemies, a charged one a
## whole group.
@export var radius := 18.0
@export var charged_radius := 52.0
## The script (a SpellBlast) that draws the burst.
@export var blast_script: Script

var direction := Vector2.RIGHT
var charge := 0.0
var _age := 0.0
var _done := false

@onready var trail: CPUParticles2D = $Trail
@onready var burst: CPUParticles2D = $Burst


func _ready() -> void:
	scale = Vector2.ONE * lerpf(SMALL_SCALE, CHARGED_SCALE, charge)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if _done:
		return
	position += direction * speed * delta
	_age += delta
	if _age >= lifetime:
		_fizzle("out of range")


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _done:
		return
	# Drawn as if flying to the right.
	draw_set_transform(Vector2.ZERO, direction.angle())
	_draw_bolt()


## Radius of the burst for a given charge.
func blast_radius(at_charge: float) -> float:
	return lerpf(radius, charged_radius, at_charge)


func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if _done or not target.has_method("take_hit"):
		return  # coins, killzone and other areas let the bolt through
	Debug.event("spell", "hit %s at %s" % [target.name, global_position.round()])
	_burst_at(global_position, target)
	_fizzle("")


func _on_body_entered(body: Node2D) -> void:
	if _done or body is CharacterBody2D:
		return  # never the knight himself
	_burst_at(_surface_point(), null)
	_fizzle("hit %s" % body.name)


## The bolt sinks a little into what it hits; this is the point just outside.
func _surface_point() -> Vector2:
	var reach := direction * SURFACE_REACH
	var hit := _ray(global_position - reach, global_position + reach)
	var surface: Vector2 = hit.position if hit else global_position
	return surface - direction * SURFACE_GAP


## `direct`: the enemy that was hit, if any. It is always affected in full, and
## thrown the way the spell was flying.
func _burst_at(center: Vector2, direct: Node) -> void:
	var size := blast_radius(charge)
	var blast: SpellBlast = blast_script.new()
	blast.radius = size
	blast.position = center
	blast.z_index = z_index
	get_parent().add_child(blast)

	var hits := 0
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_dead:
			continue
		var offset := enemy.global_position + ENEMY_MIDDLE - center
		if enemy == direct:
			hits += 1
			_affect_enemy(enemy, signf(direction.x), 0.0)
		elif _reaches(center, offset, size):
			hits += 1
			_affect_enemy(enemy, signf(offset.x), offset.length() / size)
	Debug.event("spell", "burst at %s radius %.0f charge %.2f hit %d" % [
		center.round(), size, charge, hits])

	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		# Measured from where he casts, so shooting straight down throws him
		# straight up.
		var offset := player.cast_origin() - center
		if _reaches(center, offset, size):
			_affect_player(player, offset.normalized() if offset.length() > 1.0 else -direction)


## Near enough, and with no wall in between.
func _reaches(center: Vector2, offset: Vector2, size: float) -> bool:
	return offset.length() <= size and _ray(center, center + offset).is_empty()


func _ray(from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query)


func _fizzle(reason: String) -> void:
	if _done:
		return
	_done = true
	if reason:
		Debug.event("spell", "fizzled (%s) at %s" % [reason, global_position.round()])
	set_deferred("monitoring", false)
	queue_redraw()
	trail.emitting = false
	burst.emitting = true
	# Let the sparks finish before freeing the node.
	get_tree().create_timer(burst.lifetime, false).timeout.connect(queue_free)


# --- for subclasses ----------------------------------------------------------

## Draws the projectile around the origin, pointing right. Called every frame.
func _draw_bolt() -> void:
	pass


## An enemy caught in the burst. `side`: -1/1, the way it is thrown (0 =
## straight up). `distance`: 0 at the center of the burst, 1 at its edge.
func _affect_enemy(_enemy: Enemy, _side: float, _distance: float) -> void:
	pass


## The knight caught in his own burst. `away`: direction from it to him.
func _affect_player(_player: Player, _away: Vector2) -> void:
	pass
