shader_type canvas_item;
// Used by every enemy (enemies/enemy.gd).
// - Lights it like the level, if the level has a LevelLight.
// - Paints it with a solid color when a spell hits, keeping its shape and
//   transparency. `modulate` can't do this: it multiplies, so a green slime
//   would turn black instead of red.

#include "res://components/level_light.gdshaderinc"

uniform vec4 flash_color : source_color = vec4(1.0, 0.15, 0.15, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	if (has_light) {
		float bright = luminance_of(COLOR.rgb);
		COLOR.rgb = in_level_light(COLOR.rgb, NEIGHBORS(sign(dFdx(UV.x))))
			+ from_source(floor(place) + 0.5, vec2(0.0), lamp_place, lamp_glow, lamp_reach) * takes_light(bright);
	}
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, amount);
}
