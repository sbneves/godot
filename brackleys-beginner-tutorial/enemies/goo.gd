class_name Goo
extends RefCounted
## The images of the goo of each enemy: what bursts and flies when it dies (see GooEnemy).
## They are made by tools/spell_fx/render.mjs, all with the same cells, from GOOS in
## tools/spell_fx/slime_death.mjs.

const SHEETS := {
	&"slime": {
		burst = preload("res://assets/sprites/slime_burst.png"),
		melt = preload("res://assets/sprites/slime_melt.png"),
		drop = preload("res://assets/sprites/slime_drop.png"),
		splat = preload("res://assets/sprites/slime_splat.png"),
		drip = preload("res://assets/sprites/slime_drip.png"),
	},
	&"maw": {
		burst = preload("res://assets/sprites/maw_burst.png"),
		melt = preload("res://assets/sprites/maw_melt.png"),
		drop = preload("res://assets/sprites/maw_drop.png"),
		splat = preload("res://assets/sprites/maw_splat.png"),
		drip = preload("res://assets/sprites/maw_drip.png"),
	},
	&"bones": {
		burst = preload("res://assets/sprites/bones_burst.png"),
		melt = preload("res://assets/sprites/bones_melt.png"),
		drop = preload("res://assets/sprites/bones_drop.png"),
		splat = preload("res://assets/sprites/bones_splat.png"),
		drip = preload("res://assets/sprites/bones_drip.png"),
	},
	&"tar": {
		burst = preload("res://assets/sprites/tar_burst.png"),
		melt = preload("res://assets/sprites/tar_melt.png"),
		drop = preload("res://assets/sprites/tar_drop.png"),
		splat = preload("res://assets/sprites/tar_splat.png"),
		drip = preload("res://assets/sprites/tar_drip.png"),
	},
}


static func textures() -> Array[Texture2D]:
	var all: Array[Texture2D] = []
	for sheets: Dictionary in SHEETS.values():
		all.append_array(sheets.values())
	return all
