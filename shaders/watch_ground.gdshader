shader_type spatial;
// The Last Watch's old paving (last_watch_signs.gd): flagstones let in flush,
// sunk, mossy, some gone, and more lying about than the great sign needs that
// is cut in them. By day that is all there is to see; the sign's glow is laid
// over it (watch_glow.gdshader). Painted per world texel.
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
#include "res://shaders/pixel.gdshaderinc"

// Where its stones lie, a texel every laid_step world texels.
uniform sampler2D laid : filter_nearest, repeat_disable;
uniform float laid_step = 5.0;
// The sign's middle, in world texels, and how far it reaches (texels).
uniform vec2 middle;
uniform float reach = 26.0;
uniform float stone_size = 11.0;
uniform vec3 slate_dark : source_color = vec3(0.27, 0.29, 0.295);
uniform vec3 slate : source_color = vec3(0.40, 0.42, 0.41);
uniform vec3 moss : source_color = vec3(0.335, 0.345, 0.215);
uniform vec3 soil : source_color = vec3(0.27, 0.225, 0.165);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h21(vec2 p) {
	return px_hash(vec3(p, 41.0));
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 T = floor(wp.xz / PIXEL);
	// The stone this texel is on: the nearest middle, and the next nearest.
	vec2 g = (T + 0.5) / stone_size;
	vec2 c0 = floor(g);
	float d1 = 1e9;
	float d2 = 1e9;
	vec2 id = vec2(0.0);
	vec2 at = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = c0 + vec2(float(x), float(y));
			vec2 m = c + 0.5 + (vec2(h21(c), h21(c + 71.0)) - 0.5) * 0.72;
			float d = max(abs(g.x - m.x), abs(g.y - m.y)) * 0.45 + distance(g, m) * 0.55;
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = c;
				at = m;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float own = h21(id + 13.0);
	// Those the sign is cut in, but a few; others strewn about, in patches.
	vec2 m = at * stone_size - middle;
	float far = length(m) / reach;
	float cut = texture(laid, m / laid_step / vec2(textureSize(laid, 0)) + 0.5).r;
	float strewn = smoothstep(0.5, 0.75, vn(id * 0.16 + 60.0)) * 0.55 + 0.05;
	if (own > (cut > 0.5 ? 0.96 : strewn)) discard;
	float edge = (d2 - d1) * stone_size;
	if (edge < 0.7 + 0.5 * vn(T * 0.2)) discard;
	// Earth and grass have crept over them.
	float over = vn(T * 0.13 + 7.0) * 0.75 + h21(T) * 0.25;
	if (over > 0.80) discard;
	float n = vn(T * 0.16 + own * 30.0);
	vec3 c = mix(slate_dark, slate, 0.25 + 0.5 * px_band(n, 4.0) + 0.25 * own);
	if (edge < 2.3) c *= 0.88;
	if (vn(T * 0.22 + 90.0) + h21(T + 5.0) * 0.2 > 0.78) c = mix(c, moss, 0.75);
	if (over > 0.68) c = mix(c, soil, 0.65);
	if (season.y > 0.0) {
		// Swept thin by the wind: snow in drifts, the stones between.
		float sn = vn(T * 0.055 + 33.0) * 0.75 + vn(T * 0.2 + 8.0) * 0.2 + h21(T + 6.0) * 0.06;
		c = mix(c, snow_tone(0.6, h21(T)), step(sn, season.y * 0.52));
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
