// The light of the level on a sprite: see levels/level_light.gd, which sets these.
uniform bool has_light = false;
uniform vec3 shades[6];
uniform float shade_amount = 0.0;
uniform float brightness = 1.0;
uniform vec3 moon_light = vec3(0.0);
uniform float moon_side = 1.0;

float luminance_of(vec3 color) {
	return dot(color, vec3(0.3, 0.59, 0.11));
}

// How solid the sprite is one and two texels above, and one and two to the side of the moon.
// A macro, because TEXTURE can't be handed from function to function.
// `flipped`: sign of dFdx(UV.x), -1 when the sprite is mirrored.
#define NEIGHBORS(flipped) vec4( \
	texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a, \
	texture(TEXTURE, UV - vec2(0.0, 2.0 * TEXTURE_PIXEL_SIZE.y)).a, \
	texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x * (flipped) * sign(moon_side), 0.0)).a, \
	texture(TEXTURE, UV + vec2(2.0 * TEXTURE_PIXEL_SIZE.x * (flipped) * sign(moon_side), 0.0)).a)

// The moon on an edge: faint on the outline, stronger on the pixel behind it.
float moon_edge(float next, float after_next, float bright) {
	if (next < 0.5) {
		return 0.16;
	}
	if (bright < 0.05 || bright > 0.7 || after_next >= 0.5) {
		return 0.0;
	}
	return 0.25 + 1.1 * min(bright, 0.5);
}

vec3 in_level_light(vec3 color, vec4 neighbors) {
	float bright = luminance_of(color);
	float at = clamp(bright * 1.25, 0.0, 1.0) * 5.0;
	int low = min(int(at), 4);
	vec3 air = mix(shades[low], shades[low + 1], at - float(low));
	float above = moon_edge(neighbors.x, neighbors.y, bright);
	float beside = moon_edge(neighbors.z, neighbors.w, bright) * 0.22 * abs(moon_side);
	return mix(color, air, shade_amount) * brightness + moon_light * max(above, beside);
}
