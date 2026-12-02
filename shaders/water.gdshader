shader_type spatial;
// Rivers and ponds in one surface. Vertex alpha = water depth.
render_mode blend_mix, cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pixel.gdshaderinc"

// Seen from above: dark bed at the edges, the open middle reflects the sky.
uniform vec3 shallow : source_color = vec3(0.14, 0.16, 0.15);
uniform vec3 deep : source_color = vec3(0.19, 0.24, 0.26);
uniform vec3 foam : source_color = vec3(0.42, 0.45, 0.42);
uniform vec3 ripple : source_color = vec3(0.6, 0.66, 0.66);

varying vec3 world_pos;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = vec3(0.0, 1.0, 0.0);
	float r = px_noise(world_pos, n);
	float depth = COLOR.a;
	// Flat bands of depth, dithered per texel.
	float d = px_band(depth + (r - 0.5) * 0.12, 4.0);
	vec3 col = mix(shallow, deep, d);
	// Shore line: a thin ring of dull foam.
	float shore = step(depth, 0.12 + r * 0.05) * step(0.04, depth);
	col = mix(col, foam * 0.7, shore * 0.35);
	// Ripples: thin, slowly drifting streaks of reflected sky, per texel.
	vec2 cell = floor(world_pos.xz / PIXEL);
	vec2 q = cell * PIXEL;
	// Long, thin streaks (stretched noise), drifting slowly.
	float w = vn(vec2(q.x * 0.35 + TIME * 0.12, q.y * 4.2)) * 0.75 + vn(vec2(q.x * 0.9, q.y * 7.0 - TIME * 0.2)) * 0.25;
	float rip = step(0.7, w) * smoothstep(0.15, 0.45, depth);
	col = mix(col, ripple, rip * 0.4);
	float glint = step(0.993, px_hash(vec3(cell, floor(TIME * 1.5))));
	col += glint * 0.12;
	ALBEDO = col;
	ALPHA = step(0.04 + (r - 0.5) * 0.04, depth) * mix(0.85, 0.97, d);
	ROUGHNESS = 0.45;
	SPECULAR = 0.25;
}
