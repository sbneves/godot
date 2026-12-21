extends Area2D
## A magic bolt cast by the knight (see spell_caster.gd). It flies straight,
## hurts the first enemy it touches (any node whose parent has take_hit()) and
## fizzles on walls, on the ground or when it runs out of range.

const SPEED := 220.0
const LIFETIME := 0.9
const DAMAGE := 1
const CORE_COLOR := Color(1.0, 0.95, 1.0)
const GLOW_COLOR := Color(0.65, 0.4, 1.0)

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
	position += direction * SPEED * delta
	_age += delta
	if _age >= LIFETIME:
		_fizzle("out of range")


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _done:
		return
	# A soft glowing orb that pulses a little.
	var pulse := 1.0 + 0.15 * sin(_age * 40.0)
	draw_circle(Vector2.ZERO, 5.0 * pulse, Color(GLOW_COLOR, 0.25))
	draw_circle(Vector2.ZERO, 3.5 * pulse, Color(GLOW_COLOR, 0.6))
	draw_circle(Vector2.ZERO, 2.0, CORE_COLOR)


func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if _done or not target.has_method("take_hit"):
		return  # coins, killzone and other areas let the bolt through
	Debug.event("spell", "hit %s at %s" % [target.name, global_position.round()])
	target.take_hit(DAMAGE, self)
	_fizzle("")


func _on_body_entered(body: Node2D) -> void:
	if _done or body is CharacterBody2D:
		return  # never the knight himself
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
