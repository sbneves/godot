extends CharacterBody2D

const SPEED = 130.0
const JUMP_VELOCITY = -300.0
const MAX_HEALTH = 2
const DEATH_TIME = 2.0  # Time before scene reload
const DAMAGE_TIME = 1.0
var health

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
# Animation state enum for type safety
const AnimationState := {
	"IDLE": "idle", 	
	"RUN": "run", 
	"JUMP": "jump", 
	"DEATH": "death", 
	"DAMAGE": "damage"
	}
	
enum PlayerState {
	NORMAL,
	DEATH,
	DAMAGE
}
var player_state := PlayerState.NORMAL
var _was_on_floor := true

func _ready() -> void:
	health = MAX_HEALTH
	Debug.event("player", "ready at %s hp %d" % [position, health])

func _physics_process(delta: float) -> void:
	if player_state != PlayerState.NORMAL:
		# No control while hurt or dead, but gravity still pulls and the knight
		# stops sliding sideways (before, he kept his last velocity: a hit in
		# the middle of a jump made him float up for the whole second).
		apply_gravity(delta)
		velocity.x = move_toward(velocity.x, 0, SPEED)
		move_and_slide()
		return
		
	apply_gravity(delta)
	handle_input()
	play_animation()
	move_and_slide()
	if is_on_floor() != _was_on_floor:
		_was_on_floor = is_on_floor()
		Debug.event("player", "%s at %s" % ["landed" if _was_on_floor else "left floor", position.round()])

func set_state(new_state: PlayerState) -> void:
	if new_state == player_state:
		return
	Debug.event("player", "state %s -> %s hp %d" % [
		PlayerState.keys()[player_state], PlayerState.keys()[new_state], health])
	player_state = new_state

func play(anim: String) -> void:
	if animated_sprite.animation != anim:
		Debug.event("player", "anim %s -> %s" % [animated_sprite.animation, anim])
	animated_sprite.play(anim)

func apply_gravity(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

func handle_input() -> void:
	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		Debug.event("player", "jump at %s" % position.round())

	# Get the input direction: -1, 0, 1
	var direction := Input.get_axis("move_left", "move_right")
	
	# Flip the Sprite
	if direction > 0:
		animated_sprite.flip_h = false
	elif direction < 0:
		animated_sprite.flip_h = true
	
	# Horizontal movement
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

func play_animation() -> void:
	var new_state: String
	
	# Play animations
	if not is_on_floor():
		new_state = AnimationState.JUMP
	elif velocity.x == 0:
		new_state = AnimationState.IDLE
	else:
		new_state = AnimationState.RUN
	
	play(new_state)

func take_damage(dmg: int, source: Node = null) -> void:
	# A dead knight stays dead: no damage animation over the death one.
	if player_state == PlayerState.DEATH:
		return
	var new_health: int = max(health - dmg, 0)
	Debug.event("player", "took %d damage from %s hp %d -> %d" % [
		dmg, source.name if source else "?", health, new_health])
	health = new_health
	if health <= 0:
		die()
	else:
		set_state(PlayerState.DAMAGE)
		play(AnimationState.DAMAGE)
		get_tree().create_timer(DAMAGE_TIME, false).timeout.connect(_on_damage_timer_timeout)
		

func _on_damage_timer_timeout() -> void:
	if player_state == PlayerState.DAMAGE:
		set_state(PlayerState.NORMAL)
	
func die() -> void:
	if player_state == PlayerState.DEATH:
		return
	
	set_state(PlayerState.DEATH)
	velocity.x = 0
	play(AnimationState.DEATH)

	get_tree().create_timer(DEATH_TIME, false).timeout.connect(_on_death_timer_timeout)


func _on_death_timer_timeout() -> void:
	Debug.event("player", "death timer done, reloading level")
	get_tree().reload_current_scene()
