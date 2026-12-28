shader_type canvas_item;
// Used by every enemy (enemies/enemy.gd).
// - Lights it like the level, if the level has a LevelLight.
// - Paints it with a solid color when a spell hits, keeping its shape and
//   transparency. `modulate` can't do this: it multiplies, so a dark slime
//   would turn black instead of red.
// - The eyes shine by themselves: the light of the level doesn't change them, so they are
//   seen in the dark.

#include "res://components/level_light.gdshaderinc"

uniform vec4 flash_color : source_color = vec4(1.0, 0.15, 0.15, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;

// EYE and EYE_CORE in tools/spell_fx/slime_body.mjs.
const vec3 EYE = vec3(224.0, 138.0, 30.0) / 255.0;
const vec3 EYE_CORE = vec3(255.0, 226.0, 122.0) / 255.0;
// EYE and EYE_CORE of each enemy in tools/spell_fx/foe_bodies.mjs.
const vec3 SHINING[8] = {
	vec3(143.0, 174.0, 44.0) / 255.0, vec3(232.0, 255.0, 106.0) / 255.0,  // maw
	vec3(255.0, 74.0, 42.0) / 255.0, vec3(255.0, 194.0, 122.0) / 255.0,  // bones
	vec3(255.0, 58.0, 36.0) / 255.0, vec3(255.0, 208.0, 138.0) / 255.0,  // tar
	vec3(255.0, 90.0, 110.0) / 255.0, vec3(255.0, 194.0, 200.0) / 255.0  // wraith
};

varying vec2 place;

bool shines(vec3 color) {
	bool found = distance(color, EYE) < 0.02 || distance(color, EYE_CORE) < 0.02;
	for (int i = 0; i < 8; i++) {
		found = found || distance(color, SHINING[i]) < 0.02;
	}
	return found;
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
