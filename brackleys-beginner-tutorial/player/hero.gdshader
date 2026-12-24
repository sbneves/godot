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

// In steps, as pixel art; stronger on the side turned to the hand.
vec3 from_hand(vec2 pixel, vec2 hand, vec3 glow, float reach) {
	vec2 towards = normalize(hand - MIDDLE + vec2(0.001));
	float light = clamp(1.0 - distance(pixel, hand) / reach, 0.0, 1.0);
	light *= clamp(0.55 + dot(pixel - MIDDLE, towards) / 14.0, 0.1, 1.2);
	return glow * floor(light * 6.0 + 0.5) / 6.0;
}

void fragment() {
	if (has_light && distance(1.0 / TEXTURE_PIXEL_SIZE, body_size) < 1.0) {
		float bright = luminance_of(COLOR.rgb);
		vec2 pixel = floor(place) + 0.5;
		vec3 magic = max(from_hand(pixel, near_hand, near_glow, hand_reach * 0.7), from_hand(pixel, far_hand, far_glow, hand_reach));
		COLOR.rgb = in_level_light(COLOR.rgb, NEIGHBORS(sign(dFdx(UV.x))))
			+ magic * (bright < 0.05 ? 0.03 : 0.14 + 1.1 * bright);
	}
}
