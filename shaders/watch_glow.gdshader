shader_type spatial;
// The Last Watch's great sign at night (last_watch_signs.gd): its lines as
// light only, added to what lies there - stones, earth and grass show through.
// By day there is nothing of it. A second pass over the paving
// (watch_ground.gdshader); one texel of `drawn` per world texel.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D drawn : filter_nearest, repeat_disable;
// Its middle, in world texels, and how far it reaches (texels).
uniform vec2 middle;
uniform float reach = 26.0;
uniform vec3 light_color : source_color = vec3(0.46, 0.90, 0.80);
// How strong the light is.
uniform float shine = 0.4;
// 0 day .. 1 night.
uniform float dark = 0.0;
// 0: asleep, nothing shows at night either.
uniform float awake = 1.0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.015;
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

float line_at(vec2 q) {
	vec2 s = vec2(textureSize(drawn, 0));
	vec2 p = q + floor(s * 0.5);
	if (p.x < 0.0 || p.y < 0.0 || p.x >= s.x || p.y >= s.y) return 0.0;
	return texelFetch(drawn, ivec2(p), 0).r;
}

void fragment() {
	vec2 at = wp.xz / PIXEL;
	vec2 T = floor(at);
	vec2 q = T - middle;
	float far = length(q) / reach;
	// At nightfall it wakes from the walls inward, patch by patch; then a slow
	// swell runs in to the middle, again and again.
	float late = clamp(0.5 * (1.0 - far) + 0.2 * vn(T * 0.09 + 13.0), 0.0, 0.6);
	float up = smoothstep(late, late + 0.4, dark) * awake;
	if (up <= 0.001) discard;
	// (Seen from far a pixel covers more than a texel: it takes them all in, or
	// the thin lines would break up.)
	vec2 wide = fwidth(at);
	float l = line_at(q);
	if (max(wide.x, wide.y) > 1.05) {
		vec2 h = wide * 0.5;
		float sum = 0.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				sum += line_at(floor(at + h * vec2(float(x), float(y)) * 0.67) - middle);
			}
		}
		l = min(sum / 9.0 * 1.8, 1.0);
	}
	if (l <= 0.0) discard;
	float swell = 0.78 + 0.22 * sin(TIME * 0.6 + length(q) * 0.035);
	// Worn: fainter in places, all but gone in some.
	float worn = mix(0.25, 1.0, smoothstep(0.18, 0.45, vn(T * 0.11 + 70.0))) * mix(0.75, 1.0, h21(T + 31.0));
	ALBEDO = light_color * shine * up * swell * worn * l;
}
