shader_type spatial;
// The Last Watch's old stonework (last_watch_walls.gd): the bog's own blue
// slate, cut or rough, painted per world texel from the surface coordinates
// (UV: metres along the face and up it; the kind of face in COLOR.a * 8, a
// tint in COLOR.rgb). Cut walls have big stones with smooth margins, only the
// beds between the courses drawn, as the prologue's.
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform vec3 slate_dark : source_color = vec3(0.27, 0.30, 0.32);
uniform vec3 slate : source_color = vec3(0.415, 0.45, 0.46);
uniform vec3 pale_dark : source_color = vec3(0.42, 0.455, 0.47);
uniform vec3 pale : source_color = vec3(0.64, 0.675, 0.67);
uniform vec3 ivy_dark : source_color = vec3(0.115, 0.165, 0.115);
uniform vec3 ivy : source_color = vec3(0.235, 0.30, 0.155);
uniform vec3 moss : source_color = vec3(0.335, 0.345, 0.215);
uniform vec3 turf : source_color = vec3(0.40, 0.385, 0.235);
uniform vec3 soil : source_color = vec3(0.25, 0.215, 0.165);
// Course height and the cells stones are cut from, in texels.
uniform vec2 course = vec2(40.0, 11.0);
uniform float mossy = 0.5;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float h21(vec2 p) {
	return px_hash(vec3(p, 23.0));
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

vec3 cut(vec2 T) {
	float row = floor(T.y / course.y);
	float x = T.x + floor(h21(vec2(row, 9.0)) * course.x);
	float cell = floor(x / course.x);
	float cx = x - cell * course.x;
	float sp = floor(course.x * (0.32 + 0.36 * h21(vec2(cell, row + 40.0))));
	vec2 id = vec2(cell * 2.0, row);
	vec2 l = vec2(cx, T.y - row * course.y);
	float w = sp;
	if (cx >= sp) {
		id.x += 1.0;
		l.x -= sp;
		w = course.x - sp;
	}
	float tone = h21(id);
	vec3 c = mix(slate_dark, slate, 0.45 + 0.4 * tone);
	if (tone > 0.9) c = mix(c, vec3(0.47, 0.45, 0.40), 0.5);
	if (l.y < 1.0) return c * 0.62;
	float top = course.y - 1.0 - l.y;
	float right = w - 1.0 - l.x;
	if (top < 1.0) c *= 1.13;
	else if (right < 1.0) c *= 0.83;
	else if (l.x < 1.0) c *= 1.06;
	else if (min(min(l.x, right), min(l.y - 1.0, top)) >= 2.0) {
		float n = vn((T + id * 5.1) * 0.4);
		c *= n < 0.32 ? 0.9 : (n > 0.7 ? 1.07 : 0.99);
	}
	return c;
}

// A face as it split: broad soft tones, a few long leaning cracks.
vec3 rough(vec2 T, float seed) {
	float n = vn(T * vec2(0.11, 0.08) + seed * 17.0);
	vec3 c = mix(slate_dark, slate, px_band(n * 1.3 - 0.1, 4.0));
	float leaf = (T.y + T.x * 0.45) * 0.085 + (vn(T * 0.07 + seed * 9.0) - 0.5) * 1.1;
	c *= 1.0 - 0.24 * step(fract(leaf), 0.075) * step(0.45, vn(T * 0.09 + 50.0 + seed));
	return c * (0.97 + 0.06 * h21(T));
}

void fragment() {
	int kind = int(COLOR.a * 8.0);
	vec2 T = floor(UV / PIXEL);
	vec2 G = floor(wp.xz / PIXEL);
	float seed = COLOR.r;
	vec3 c;
	if (kind == 0) {
		c = cut(T);
	} else if (kind == 1) {
		c = rough(T, seed);
	} else if (kind == 2) {
		// Grown over: turf on a wall's top, stone showing through it.
		float n = vn(G * 0.22) * 0.7 + h21(G) * 0.3;
		c = mix(moss, turf, px_band(n, 4.0));
		c *= 0.9 + 0.2 * step(0.7, h21(G + 3.0));
		if (vn(G * 0.3 + 40.0) > 0.66) c = mix(slate_dark, slate, 0.8) * 1.05;
	} else if (kind == 4) {
		// The oldest of them: pale, worn smooth, blotched with lichen.
		float n = vn(T * vec2(0.16, 0.045) + seed * 17.0) * 0.6 + vn(T * vec2(0.05, 0.03) + 3.0) * 0.4;
		c = mix(pale_dark, pale, 0.35 + 0.5 * px_band(n * 1.2 - 0.05, 4.0));
		c *= 1.0 - 0.16 * step(0.78, vn(T * vec2(0.30, 0.07) + 31.0));
		float split = (T.y * 0.8 + T.x) * 0.032 + (vn(T * 0.06 + seed * 9.0) - 0.5) * 1.5;
		c *= 1.0 - 0.30 * step(fract(split), 0.035) * step(0.42, vn(T * 0.07 + 50.0 + seed));
		if (vn(T * 0.21 + 70.0 + seed) > 0.80) c = mix(c, vec3(0.56, 0.55, 0.43), 0.55);
		c *= 0.97 + 0.06 * h21(T);
	} else {
		// A flat stone in the ground or a wall's bare top.
		float n = vn(G * 0.16 + seed * 13.0);
		c = mix(slate_dark, slate, 0.55 + 0.35 * px_band(n, 4.0)) * 1.04;
		c *= h21(G + 9.0) > 0.95 ? 0.88 : 1.0;
	}
	if (kind < 2 || kind == 4) {
		// Moss where the wet sits: hanging from the top (UV2.x: how far under
		// it), and at the foot (UV2.y: over the ground) earth and damp.
		float ragged = vn(vec2(T.x * 0.35, T.y * 0.12) + seed * 5.0) + h21(vec2(T.x, 2.0)) * 0.25;
		float m = (kind == 4 ? 0.22 : mossy) * 1.25 - UV2.x * 0.55 + (ragged - 0.6) * 1.2;
		if (m > 0.42) c = mix(c, moss * (0.88 + 0.24 * h21(T + 1.0)), 0.85);
		float foot = UV2.y + (ragged - 0.6) * 0.35;
		if (foot < 0.16) c = mix(c, soil, 0.7);
		else if (foot < 0.5) c *= 0.84;
	} else if (kind == 3) {
		if (vn(G * 0.25 + 90.0) + h21(G) * 0.2 > 0.98 - mossy * 0.35) c = mix(c, moss, 0.8);
	}
	// Ivy (COLOR.b: how much): leaves in clumps, climbing from the foot in
	// strands, dark in their depths.
	if (COLOR.b > 0.0) {
		vec2 I = kind < 2 || kind == 4 ? T : G;
		float strand = vn(vec2(I.x * 0.13 + vn(I * 0.06) * 2.0, I.y * 0.035) + 11.0);
		float grown = strand * 0.75 + vn(I * 0.16 + 5.0) * 0.45 + (h21(I + 8.0) - 0.5) * 0.12;
		if (grown > 1.02 - COLOR.b * 0.95) {
			float l = vn(I * 0.55 + 21.0) * 0.6 + h21(floor(I * 0.5) + 4.0) * 0.5;
			c = mix(ivy_dark, ivy, px_band(l, 4.0));
			if (h21(I + 2.0) > 0.95) c *= 1.35;
		}
	}
	c *= 0.92 + 0.16 * COLOR.g;
	if (season.y > 0.0) {
		float sn = vn(G * 0.12 + 33.0) * 0.8 + h21(G + 6.0) * 0.12;
		c = mix(c, snow_tone(0.6, h21(G)), step(0.5, wn.y) * step(sn, season.y * 0.95));
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
