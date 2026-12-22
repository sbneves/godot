class_name PlayerStats
extends Resource
## Everything that makes one knight different from another: movement, health,
## how he reacts to hits, and how he looks. The player scene uses
## player/knight.tres; a new character or upgrade is another .tres with this
## script (copy knight.tres and change the values), set on the Player's
## `stats`. Values that are only game "feel" (blink, shake, hit stop) stay as
## constants in player.gd.

@export_group("Movement")
## Top running speed, px/s.
@export var speed := 130.0
## How fast he gets up to speed and stops, px/s². `turn` is used while still
## sliding the other way, so changing direction feels immediate.
@export var ground_acceleration := 1100.0
@export var ground_friction := 1300.0
@export var air_acceleration := 900.0
@export var air_friction := 700.0
@export var turn_acceleration := 2200.0

@export_group("Jump")
## Negative = up.
@export var jump_velocity := -297.0
## Letting go of jump while rising keeps this fraction of the speed, so a tap
## is a short hop and holding is a full jump.
@export_range(0.0, 1.0) var jump_cut := 0.5
## A jump is never cut before this long, so the quickest tap still hops.
@export var min_jump_time := 0.06
## Around the top of the jump (vertical speed under `apex_speed`), gravity is
## multiplied by `apex_gravity` while jump is held: he hangs for a moment.
@export var apex_speed := 60.0
@export_range(0.0, 1.0) var apex_gravity := 0.45
## Falling is a little heavier than rising, up to `max_fall_speed`.
@export var fall_gravity := 1.2
@export var max_fall_speed := 350.0
## Still able to jump this long after walking off a ledge.
@export var coyote_time := 0.1
## Jump pressed this long before landing counts as soon as he lands.
@export var jump_buffer_time := 0.12
## Hitting a ceiling corner by this many px or less slides him around it.
@export var corner_correction := 4

@export_group("Health")
@export var max_health := 2
## Non-lethal hit: push away from the source (x) and up (y, negative).
@export var knockback := Vector2(120.0, -160.0)
## How fast the push loses speed, px/s².
@export var knockback_drag := 300.0
## No control after a hit (the "damage" animation, 4 frames at 10 fps).
@export var stun_time := 0.4
## Blinking and immune to hits (counted from the hit), except falls.
@export var invulnerable_time := 2.0

@export_group("Look")
## Animations idle, run, jump, damage and death. Empty = the ones in
## player.tscn (the default knight). A new skin is a SpriteFrames .tres with
## those five animation names.
@export var sprite_frames: SpriteFrames
## Tint over the sprite (white = no change). A cheap way to make variants.
@export var tint := Color.WHITE
