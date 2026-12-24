shader_type canvas_item;
// The scenery of a dark level: it only shows its colors near a light (levels/darkness.gd).
// Its pictures don't hold colors, but, for each pixel (see tools/scenery/crypt.py):
// - red: how pale it is, from 0 (the void, which no light reaches) to 1;
// - blue: above 0, it shines by itself (a flame).

const int COLORS = 10;
const int LIGHTS = 12;

// From dark to bright: with no light, by the fire, and by the wind.
uniform vec3 cold[COLORS];
uniform vec3 warm[COLORS];
uniform vec3 magic[COLORS];
// How much of the scenery shows with no light at all.
uniform float ambient = 1.0;
// Place in the level, reach, and strength: negative for the wind's.
uniform vec4 lights[LIGHTS];
uniform int light_count = 0;

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Ordered dithering, 4 x 4, stuck to the pixels of the picture.
float threshold(vec2 texel) {
	ivec2 p = ivec2(mod(texel, 4.0));
	ivec2 half_p = p / 2;
	ivec2 odd = p % 2;
	int fine = odd.y == 0 ? odd.x * 2 : 3 - odd.x * 2;
	int coarse = half_p.y == 0 ? half_p.x * 2 : 3 - half_p.x * 2;
	return (float(fine * 4 + coarse) + 0.5) / 16.0;
}

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	vec2 texel = UV / TEXTURE_PIXEL_SIZE;
	vec2 at = place - fract(texel) + 0.5;
	float dither = threshold(texel);
	float pale = picture.r * ambient;
	float fire = 0.0;
	float wind = 0.0;
	// Empty pixels and the void skip the lights: they are most of the closer pictures.
	int count = picture.a > 0.5 && picture.r > 0.004 ? light_count : 0;
	for (int i = 0; i < LIGHTS; i++) {
		if (i >= count) {
			break;
		}
		float near = 1.0 - length((at - lights[i].xy) * vec2(1.0, 1.1)) / lights[i].z;
		if (near > 0.0) {
			float light = near * sqrt(near) * abs(lights[i].w);
			if (lights[i].w > 0.0) {
				fire = max(fire, light);
			} else {
				wind = max(wind, light);
			}
		}
	}
	float light = max(fire, wind);
	// It shows the texture of the stone, instead of washing it out.
	pale = max(pale, min(pale + light * (0.28 + 1.5 * picture.r), 0.74 + 0.12 * picture.r));
	float last = float(COLORS - 1);
	int color = int(clamp(floor(pale * last + (dither - 0.5) * 0.45 + 0.5), 0.0, last));
	COLOR.rgb = cold[color];
	if (light * 2.2 > dither) {
		COLOR.rgb = fire + (dither - 0.5) * 0.2 >= wind ? warm[color] : magic[color];
	}
	if (picture.b > 0.004) {
		COLOR.rgb = warm[int(picture.b * last + 0.5)];
	}
	COLOR.a = picture.a;
}
