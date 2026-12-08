shader_type spatial;
// The top of a rune dais (RuneDais), painted per world texel from its UV
// (local x, z in world units, the middle at 0): pale worn stone with carved
// rings, spokes and a band of rune glyphs that glow, pulsing slowly, and
// brightest at the middle.
render_mode cull_back;
#include "res://shaders/pixel.gdshaderinc"

uniform float radius = 2.6;
uniform vec3 stone : source_color = vec3(0.46, 0.43, 0.36);
uniform vec3 groove : source_color = vec3(0.16, 0.13, 0.1);
uniform vec3 glow_color : source_color = vec3(1.0, 0.76, 0.38);
uniform float glow = 1.0;
uniform float pulse = 0.18;
uniform int spokes = 8;
uniform int glyphs = 20;

float h(vec2 p, float s) {
	return px_hash(vec3(p, s));
}

void fragment() {
	vec2 T = floor(UV / PIXEL);
	vec2 P = (T + 0.5) * PIXEL;
	float r = length(P) / radius;          // 0 middle .. 1 rim
	float a = atan(P.y, P.x);
	float px = PIXEL / radius;             // one texel in r units
	vec3 col = stone * (0.86 + h(floor(P / 0.36), 1.0) * 0.18);
	float g = 0.0;

	// Carved rings (each a texel wide), glowing.
	float rings[4] = float[](0.16, 0.42, 0.58, 0.9);
	for (int i = 0; i < 4; i++) {
		float rr = rings[i];
		if (abs(r - rr) < px * 0.75) {
			col = groove;
			g = 0.75;
		}
	}
	// Spokes between the inner rings.
	float sector = TAU / float(spokes);
	float k = round(a / sector);
	float across = abs(length(P) * sin(a - k * sector));
	if (r > 0.16 && r < 0.42 && across < PIXEL * 0.6) {
		col = groove;
		g = 0.6;
	}
	// Rune band: one glyph per cell, a 3x3 texel pattern.
	if (r > 0.62 && r < 0.86) {
		float n = float(glyphs);
		float cell = floor((a / TAU + 0.5) * n);
		float ca = (cell + 0.5) / n * TAU - PI;
		// Glyph space: texels along / across the band at the glyph's middle.
		vec2 dir = vec2(cos(ca), sin(ca));
		vec2 tang = vec2(-dir.y, dir.x);
		vec2 mid = dir * radius * 0.74;
		vec2 q = floor(vec2(dot(P - mid, tang), dot(P - mid, dir)) / PIXEL + 0.5);
		if (abs(q.x) <= 2.0 && abs(q.y) <= 2.0) {
			float bit = h(vec2(cell, q.x * 7.0 + q.y), 2.0);
			bool spine = q.x == 0.0 || (q.y == -2.0 && abs(q.x) <= 1.0);
			if (spine || bit > 0.55) {
				col = groove;
				g = 1.0;
			}
		}
	}
	// The middle: a bright seal.
	if (r < 0.1) {
		col = mix(stone, glow_color, 0.5);
		g = 1.0;
	}
	// Worn spots.
	if (h(T, 3.0) > 0.96) col *= 0.85;

	float beat = 1.0 - pulse + pulse * sin(TIME * 1.4);
	// Light pooling toward the middle (dithered steps).
	float pool = clamp(1.0 - r, 0.0, 1.0);
	float d = h(T, 4.0);
	vec3 emit = glow_color * g * glow * beat * 1.6;
	if (g == 0.0 && d < pool * pool * 0.6) emit += glow_color * 0.12 * glow * beat;
	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
