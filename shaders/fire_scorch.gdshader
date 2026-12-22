shader_type spatial;
// Sooty ground round a fire (FireLook.scorch, a mesh laid on the land): brown
// soot the ground shows through, a fleck of ash here and there, its ragged
// edge dithered (fixed to the world: PX_ANCHOR). `shape` 2 round, higher
// squarer; nothing inside `hole` (a ruin's own ash lies there); solid out to
// `solid` of the way, gone at its rim.
render_mode blend_mix, depth_draw_never;
#include "res://shaders/pixel.gdshaderinc"

uniform float opacity = 0.68;
uniform vec3 soot : source_color = vec3(0.075, 0.055, 0.042);
uniform vec3 ash : source_color = vec3(0.2, 0.19, 0.18);
uniform float shape = 2.0;
uniform float hole = 0.0;
uniform float solid = 0.5;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = pow(pow(abs(c.x), shape) + pow(abs(c.y), shape), 1.0 / shape);
	if (r < hole || opacity <= 0.01) {
		discard;
	}
	vec2 g = (floor(wp.xz / PIXEL) + 0.5) * PIXEL;
	float n = vnoise(g * 0.8) * 0.6 + vnoise(g * 2.3) * 0.4;
	float m = 1.0 - smoothstep(solid, 1.0, r + (n - 0.5) * 0.45);
	if (m <= bayer4(PX_ANCHOR)) {
		discard;
	}
	float f = px_hash(vec3(floor(wp.x / PIXEL), 3.0, floor(wp.z / PIXEL)));
	ALBEDO = mix(soot, ash, step(0.88, f) * 0.7 + smoothstep(0.55, 1.0, r) * 0.3);
	ALPHA = opacity;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
