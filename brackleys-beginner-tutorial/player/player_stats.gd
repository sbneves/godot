class_name PlayerStats
extends Resource
## Everything that makes one knight different from another: movement, health,
## how he reacts to hits, and how he looks. The player scene uses
## player/knight.tres; a new character or upgrade is another .tres with this
## script (copy knight.tres and change the values), set on the Player's
## `stats`. Values that are only game "feel" (blink, shake, hit stop) stay as
## constants in player.gd.

@export_group("Movement")
@export var speed := 130.0
## Negative = up.
@export var jump_velocity := -300.0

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
