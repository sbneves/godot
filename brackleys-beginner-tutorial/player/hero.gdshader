shader_type canvas_item;
// Lights the hero like the level (levels/level_light.gd), and with the magic in his hands.
// Only his body: the hands and the effects shine by themselves and keep their colors.

#include "res://components/level_light.gdshaderinc"

const vec2 MIDDLE = vec2(0.0, -12.0);

// Size of hero_body.png, which tells it from the other sheets.
uniform vec2 body_size;
uniform vec2 near_hand;
uniform vec2 far_hand;
// Color and strength.
uniform vec3 near_glow = vec3(0.0);
uniform vec3 far_glow = vec3(0.0);
uniform float hand_reach = 13.0;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	if (has_light && distance(1.0 / TEXTURE_PIXEL_SIZE, body_size) < 1.0) {
		float bright = luminance_of(COLOR.rgb);
		vec2 pixel = floor(place) + 0.5;
		vec3 magic = max(from_source(pixel, MIDDLE, near_hand, near_glow, hand_reach * 0.7), from_source(pixel, MIDDLE, far_hand, far_glow, hand_reach));
		magic = max(magic, from_source(pixel, MIDDLE, lamp_place, lamp_glow, lamp_reach));
		COLOR.rgb = in_level_light(COLOR.rgb, NEIGHBORS(sign(dFdx(UV.x))))
			+ magic * takes_light(bright);
	}
}
