shader_type canvas_item;
// Used by every enemy (enemies/enemy.gd).
// - Lights it like the level, if the level has a LevelLight.
// - Paints it with a solid color when a spell hits, keeping its shape and
//   transparency. `modulate` can't do this: it multiplies, so a dark slime
//   would turn black instead of red.
// - The eye of the slime shines by itself: the light of the level doesn't change it, so it is
//   seen in the dark.

#include "res://components/level_light.gdshaderinc"

uniform vec4 flash_color : source_color = vec4(1.0, 0.15, 0.15, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;

// EYE and EYE_CORE in tools/spell_fx/slime_body.mjs.
const vec3 EYE = vec3(224.0, 138.0, 30.0) / 255.0;
const vec3 EYE_CORE = vec3(255.0, 226.0, 122.0) / 255.0;

varying vec2 place;

bool shines(vec3 color) {
	return distance(color, EYE) < 0.02 || distance(color, EYE_CORE) < 0.02;
}

void vertex() {
	place = VERTEX;
}

void fragment() {
	if (has_light && !shines(COLOR.rgb)) {
		float bright = luminance_of(COLOR.rgb);
		COLOR.rgb = in_level_light(COLOR.rgb, NEIGHBORS(sign(dFdx(UV.x))))
			+ from_source(floor(place) + 0.5, vec2(0.0), lamp_place, lamp_glow, lamp_reach) * takes_light(bright);
	}
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, amount);
}
