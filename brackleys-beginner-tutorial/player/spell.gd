class_name Spell
extends Area2D
## Base for every projectile the knight casts (see spell_caster.gd). It flies
## straight, hits the first enemy it touches (an Enemy whose HitBox it enters;
## any node whose parent has take_hit() works) and fizzles on walls, on the
## ground or when it runs out of range.
## A new spell extends this script and draws itself in `_draw_bolt()`, with a
## scene that has a CollisionShape2D and the Trail and Burst particles (see
## fire_spell.gd/.tscn and wind_spell.gd/.tscn).

@export var speed := 220.0
@export var lifetime := 0.9
@export var damage := 1

var direction := Vector2.RIGHT
var _age := 0.0
var _done := false

@onready var trail: CPUParticles2D = $Trail
@onready var burst: CPUParticles2D = $Burst


func _ready() -> void:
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


func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if _done or not target.has_method("take_hit"):
		return  # coins, killzone and other areas let the bolt through
	Debug.event("spell", "hit %s at %s" % [target.name, global_position.round()])
	_hit_enemy(target)
	_fizzle("")


func _on_body_entered(body: Node2D) -> void:
	if _done or body is CharacterBody2D:
		return  # never the knight himself
	_hit_world()
	_fizzle("hit %s" % body.name)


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


## What touching an enemy does, right before the spell fizzles.
func _hit_enemy(enemy: Node) -> void:
	enemy.take_hit(damage, self)


## What touching a wall, the ground or a platform does.
func _hit_world() -> void:
	pass
