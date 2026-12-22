shader_type spatial;
// The Watchtower's old tower (old_tower_look.gd): big dressed stones in
// calm courses, painted per world texel. UV: metres round the wall and up
// it. UV2: metres under the ledge its moss and damp hang from, and over the
// ground. COLOR.r a number of its own, .g the shade laid on it (0.5 none),
// .a which kind of face.
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform vec3 stone_dark : source_color = vec3(0.34, 0.35, 0.35);
uniform vec3 stone : source_color = vec3(0.52, 0.53, 0.50);
uniform vec3 moss : source_color = vec3(0.335, 0.345, 0.195);
uniform vec3 soil : source_color = vec3(0.25, 0.215, 0.165);
uniform vec3 hollow : source_color = vec3(0.075, 0.070, 0.095);
// The cells stones are cut from and the courses' height, in texels.
uniform vec2 course = vec2(18.0, 6.0);
// How dark the joints are, how many stones are left plain (0: every stone
// drawn, 1: a smooth wall with a stone showing here and there).
uniform float joint = 0.70;
uniform float plain = 0.0;
uniform float mossy = 0.35;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h21(vec2 p) {
	return px_hash(vec3(p, 29.0));
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

vec3 wall(vec2 T) {
	float row = floor(T.y / course.y);
	float x = T.x + floor(h21(vec2(row, 9.0)) * course.x);
	float cell = floor(x / course.x);
	float cx = x - cell * course.x;
	float sp = floor(course.x * (0.36 + 0.28 * h21(vec2(cell, row + 40.0))));
	vec2 id = vec2(cell * 2.0, row);
	float lx = cx;
	if (cx >= sp) {
		id.x += 1.0;
		lx -= sp;
	}
	float ly = T.y - row * course.y;
	float tone = h21(id);
	float shown = step(plain, h21(id + 70.0));
	vec3 base = mix(stone_dark, stone, 0.72);
	vec3 c = mix(base, mix(stone_dark, stone, 0.40 + 0.60 * px_band(tone, 4.0)), mix(0.35, 1.0, shown));
	if (ly < 1.0) c *= mix(1.0, joint, shown);
	else if (lx < 1.0) c *= mix(1.0, mix(joint, 1.0, 0.45), shown);
	else if (ly > course.y - 2.0) c *= mix(1.0, 1.08, shown);
	// Broad weathering, softly in steps.
	c *= 0.93 + 0.12 * px_band(vn(T * vec2(0.07, 0.045)), 4.0);
	return c;
}

void fragment() {
	int kind = int(COLOR.a * 8.0);
	vec2 T = floor(UV / PIXEL);
	vec2 G = floor(wp.xz / PIXEL);
	float seed = COLOR.r;
	vec3 c;
	if (kind == 0) {
		c = wall(T);
	} else if (kind == 1) {
		// Dressed stone in one piece: ledges, posts, corbels.
		c = mix(stone_dark, stone, 0.70 + 0.35 * seed) * (0.97 + 0.06 * h21(T));
	} else if (kind == 2) {
		c = hollow;
	} else {
		// Flags and the tops of ledges: lighter, moss in the corners.
		float n = vn(G * 0.2 + seed * 13.0);
		c = stone * (1.04 + 0.10 * px_band(n, 3.0));
		if (vn(G * 0.25 + 90.0) + h21(G) * 0.25 > 1.02 - mossy * 0.45) c = mix(c, moss, 0.85);
	}
	if (kind < 2) {
		float ragged = vn(vec2(T.x * 0.30, T.y * 0.10) + seed * 5.0) + h21(vec2(T.x, 2.0)) * 0.25;
		float m = mossy * 1.2 - UV2.x * 0.5 + (ragged - 0.62) * 1.3;
		if (m > 0.42) c = mix(c, moss * (0.88 + 0.24 * h21(T + 1.0)), 0.85);
		float foot = UV2.y + (ragged - 0.6) * 0.5;
		if (foot < 0.15) c = mix(c, soil, 0.7);
		else if (foot < 0.7) c = mix(c * 0.84, moss, 0.3);
	}
	ALBEDO = c * (kind == 2 ? 1.0 : 2.0 * COLOR.g);
	ROUGHNESS = 1.0;
}
