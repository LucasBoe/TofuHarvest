shader_type spatial;
// Sun shafts slanting through the trees: a long quad along the sun ray
// (UV.x: 0 at the ground .. 1 up toward the sun, UV.y across), soft warm
// streaks, added on top. `amount` is driven by the day cycle (morning and
// evening light, gone at noon and night).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform float seed = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.9, 0.7);
uniform float amount = 0.0;

float h11(float x) {
	return fract(sin(x * 127.1 + seed * 31.7) * 43758.5453);
}

void fragment() {
	// Soft, broad beams of varying strength across the shaft.
	float y = UV.y * 2.5 + seed;
	float a = fract(sin(floor(y) * 127.1 + seed) * 43758.5);
	float b = fract(sin((floor(y) + 1.0) * 127.1 + seed) * 43758.5);
	float t = fract(y);
	float streak = mix(a, b, t * t * (3.0 - 2.0 * t));
	streak = smoothstep(0.25, 0.9, streak);
	// Brightest mid-air, fading at the ground and toward the sky; soft sides.
	float along = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.45, UV.x);
	float side = smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.8, UV.y);
	float drift = 0.85 + 0.15 * sin(TIME * 0.4 + seed * 6.0 + UV.y * 3.0);
	ALBEDO = color * streak * along * side * drift * amount * 1.1;
}
