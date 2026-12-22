shader_type canvas_item;
// Paints the sprite with a solid color, keeping its shape and transparency.
// `modulate` can't do this: it multiplies, so a green slime would turn black
// instead of red. Used by enemies/enemy.gd when a spell hits.

uniform vec4 flash_color : source_color = vec4(1.0, 0.15, 0.15, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, amount);
}
