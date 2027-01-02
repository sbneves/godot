extends Node
## Prepares, while the menu opens, what the browser would otherwise prepare in
## the middle of the action, freezing the game for a moment: the first time a
## shader is drawn it is compiled, and the first time a sound plays it is
## decoded. Web only. Everything is drawn once, hidden behind the menu.
## A new shader, kind of particles or sound effect should be added here.

const FLASH_SHADER := preload("res://components/flash.gdshader")
## The bodies and what they throw; their goo is in Goo.
const FOES: Array[Texture2D] = [
	preload("res://assets/sprites/maw_body.png"),
	preload("res://assets/sprites/bones_body.png"),
	preload("res://assets/sprites/tar_body.png"),
	preload("res://assets/sprites/wraith_body.png"),
	preload("res://assets/sprites/bone_shot.png"),
	preload("res://assets/sprites/bone_shatter.png"),
	preload("res://assets/sprites/maw_bite.png"),
	preload("res://assets/sprites/wraith_fade.png"),
]
const DARKNESS_SHADER := preload("res://levels/darkness.gdshader")
const SLIME := preload("res://assets/sprites/slime_body.png")
## The projectiles: their Trail and Burst particles are drawn, and the frames of their bursts.
const SPELLS: Array[PackedScene] = [
	preload("res://player/fire_spell.tscn"),
]
const WIND_SPELL := preload("res://player/wind_spell.tscn")
const WIND_SLASH_SHEET := preload("res://assets/sprites/wind_slash.png")
const WallDust := preload("res://player/wall_dust.gd")
const WIND_GUST := preload("res://player/wind_gust.tscn")
## Kept here, they stay loaded and so stay decoded. Music does not
## belong here: it starts with the menu.
const SOUNDS: Array[AudioStream] = [
	preload("res://assets/sounds/coin.wav"),
	preload("res://assets/sounds/checkpoint.wav"),
	preload("res://assets/sounds/explosion.wav"),
	preload("res://assets/sounds/hurt.wav"),
	preload("res://assets/sounds/power_up.wav"),
	preload("res://assets/sounds/fire_cast.wav"),
	preload("res://assets/sounds/fire_burst.wav"),
	preload("res://assets/sounds/fire_charge.wav"),
	preload("res://assets/sounds/wind_cast.wav"),
	preload("res://assets/sounds/wind_burst.wav"),
	preload("res://assets/sounds/wind_charge.wav"),
	preload("res://assets/sounds/wind_slam.wav"),
	preload("res://assets/sounds/parry.wav"),
	preload("res://assets/sounds/parry_critical.wav"),
	preload("res://assets/sounds/maw_attack.wav"),
	preload("res://assets/sounds/bones_attack.wav"),
	preload("res://assets/sounds/bone_break.wav"),
	preload("res://assets/sounds/tar_attack.wav"),
	preload("res://assets/sounds/wraith_attack.wav"),
]
const TIME := 0.5


func _ready() -> void:
	if OS.has_feature("web"):
		run()


func run() -> void:
	for sound in SOUNDS:
		if not AudioServer.is_stream_registered_as_sample(sound):
			AudioServer.register_stream_as_sample(sound)
	var layer := draw_effects()
	Debug.event("warmup", "%d sounds, %d effects" % [SOUNDS.size(), layer.get_child_count()])
	await get_tree().create_timer(TIME).timeout
	layer.queue_free()


## Everything in one layer behind the scene, which covers it.
func draw_effects() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = -1
	layer.offset = Vector2(200, 200)
	add_child(layer)
	for scene in SPELLS:
		var spell := scene.instantiate()
		for part: String in ["Trail", "Burst"]:
			var particles: CPUParticles2D = spell.get_node(part).duplicate()
			particles.emitting = true
			layer.add_child(particles)
		var blast := SpellBlast.new()
		blast.sheet = spell.blast_sheet
		layer.add_child(blast)
		spell.free()
	var wind: WindSpell = WIND_SPELL.instantiate()
	var cone := WindCone.new()
	cone.sheet = wind.cone_sheet
	cone.setup([Vector2.ZERO, Vector2(36, -15), Vector2(36, 15)], Vector2.RIGHT, 36.0, deg_to_rad(24.0))
	layer.add_child(cone)
	var splash := WindSplash.new()
	splash.sheet = wind.splash_sheet
	layer.add_child(splash)
	wind.free()
	layer.add_child(WIND_GUST.instantiate())
	for collectible: Collectible in [Aether.new(), SoulEmber.new(), Rune.new()]:
		var glow := Sprite2D.new()
		glow.texture = Collectible.LIGHT
		glow.material = CanvasItemMaterial.new()
		glow.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		layer.add_child(glow)
		for texture: Texture2D in [collectible.look.sheet, collectible.TAKE.sheet]:
			var part := Sprite2D.new()
			part.texture = texture
			layer.add_child(part)
		collectible.free()
	# The images of the hero and of the enemies, so that the first use doesn't have to send them to the GPU.
	for texture: Texture2D in Hero.TEXTURES + Goo.textures() + FOES + [WallDust.SHEET, WindSlam.SHEET,
			Parry.BURST.sheet, Parry.BOLT.sheet, Parry.CRITICAL.sheet, Parry.FIRE_BURST.sheet, Parry.WIND_CRITICAL.sheet, WindSlash.DASH.sheet, WIND_SLASH_SHEET, FireFlight.SHEET, FireFlight.PUFF.sheet,
			Aether.MOTE.sheet, StillCollectible.HOLD, Chest.SHEET, Collectible.ICONS]:
		var part := Sprite2D.new()
		part.texture = texture
		layer.add_child(part)
	# The hero in the light of a level.
	var hero := Sprite2D.new()
	hero.texture = Hero.BODY
	hero.material = ShaderMaterial.new()
	hero.material.shader = Hero.LIGHT_SHADER
	hero.material.set_shader_parameter("has_light", true)
	layer.add_child(hero)
	# The scenery of a dark level.
	var stone := Sprite2D.new()
	stone.texture = SLIME
	stone.material = ShaderMaterial.new()
	stone.material.shader = DARKNESS_SHADER
	layer.add_child(stone)
	# An enemy, whose flash shader is its own from the start.
	var enemy := Sprite2D.new()
	enemy.texture = SLIME
	enemy.material = ShaderMaterial.new()
	enemy.material.shader = FLASH_SHADER
	layer.add_child(enemy)
	return layer
