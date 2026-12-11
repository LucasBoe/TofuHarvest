shader_type spatial;
// A hand-placed light shaft's light where it lands (PrologueMood,
// LightShaft): a soft pool, long along the light, in streaks along it (the
// rays it is made of, each its own strength), added on top in a few flat
// steps, slowly breathing like the rays above it.
// UV: x across the light (-1..1), y along it (-1..1); UV2: x its own random;
// COLOR.r its strength.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.6, 0.3);
// The mood fades it in and out (0: off).
uniform float strength = 0.0;
uniform float gain = 1.2;
uniform float steps = 12.0;
// Streaks across its width.
uniform float streaks = 6.0;

float h11(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

void fragment() {
	vec2 p = UV;
	// Softer toward its far end (the light thins out as it goes).
	float pool = 1.0 - smoothstep(0.55, 1.0, length(vec2(p.x, p.y * mix(1.0, 0.8, step(0.0, p.y)))));
	float u = (p.x * 0.5 + 0.5) * streaks + UV2.x * 7.0;
	float i = floor(u);
	float f = smoothstep(0.15, 0.85, fract(u));
	float band = mix(h11(i + UV2.x * 13.0), h11(i + 1.0 + UV2.x * 13.0), f);
	band = mix(0.15, 1.0, band * band);
	float breathe = 0.85 + 0.15 * sin(TIME * 0.12 + UV2.x * 40.0 + p.x * 2.0);
	float a = strength * COLOR.r * pool * band * breathe;
	a = floor(a * steps + 0.5) / steps;
	ALBEDO = color * gain;
	ALPHA = clamp(a, 0.0, 1.0);
}
