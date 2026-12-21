// Prowler's active camo: shows what's behind it, warped.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 1.0;

void fragment() {
	vec2 wobble = vec2(
		sin(SCREEN_UV.y * 120.0 + TIME * 7.0),
		cos(SCREEN_UV.x * 90.0 + TIME * 5.0)
	) * 0.006 * strength;
	vec3 behind = textureLod(screen_tex, SCREEN_UV + wobble, 0.0).rgb;
	// A faint cool tint so the outline of the shimmer catches your eye.
	COLOR = vec4(behind * 1.08 + vec3(0.01, 0.02, 0.05) * strength, strength);
}
