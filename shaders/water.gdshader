shader_type spatial;
// Rivers and ponds in one surface. Vertex alpha = water depth.
render_mode blend_mix, cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pixel.gdshaderinc"

// Dark peat with short, level ripples, on every map (the user's pick,
// 2026-12-19). Round the lake town (TownLook.dress_water) also broken warm
// reflections of what stands on town_map (R height / 8, G how warm).
uniform sampler2D town_map : filter_nearest, repeat_disable, hint_default_black;
uniform vec2 town_origin;
uniform vec2 town_size = vec2(1.0);
uniform vec3 town_warm : source_color = vec3(0.62, 0.40, 0.20);
uniform float town_mirror = 0.0;   // reflections (0 none)
// Per map (TownLook.dress_water): the same slate on screen under the open
// sun as under the Bog's overcast sky.
uniform vec3 tint = vec3(1.0);
uniform float sheen = 0.25;
// The way the ripples lie: toward the camera as the view opens (30 deg).
const vec2 TOWN_DOWN = vec2(0.5, 0.8660254);
const float RIPPLE = 1.6; // > 1 shorter dashes, < 1 longer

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

// Two sets of short dashes drifting past each other, in patches: 0 or 1.
// tu, tv: along and down the screen as the view opens; len > 1 shorter.
float level_dashes(float tu, float tv, float len) {
	float row = floor(tv / (PIXEL * 1.5));
	float run = (tu + h2(vec2(row, 3.0)) * 40.0) * len;
	float dash = vn(vec2(run * 1.1 + TIME * 0.10, row * 7.0)) * 0.6
		+ vn(vec2(run * 2.3 - TIME * 0.16, row * 7.0 + 3.0)) * 0.4;
	float patch_ = vn(vec2(tu * 0.16 + TIME * 0.015, tv * 0.3));
	return step(0.83 - patch_ * 0.18, dash);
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
	vec2 q = floor(world_pos.xz / PIXEL) * PIXEL;
	vec3 peat = mix(vec3(0.072, 0.086, 0.078), vec3(0.096, 0.128, 0.14), d);
	float cloud = px_band(vn(q * vec2(0.09, 0.23) + vec2(TIME * 0.02, 0.0)), 4.0);
	float tv = dot(q, TOWN_DOWN);
	float tu = dot(q, vec2(TOWN_DOWN.y, -TOWN_DOWN.x));
	float crest = level_dashes(tu, tv, RIPPLE) * 0.75 * smoothstep(0.10, 0.38, depth);
	vec3 col = mix(peat, vec3(0.21, 0.25, 0.255), cloud * 0.13 + crest * 0.37);
	// Only scattered ripple crests catch the bright sky between the banks.
	float open_sky = vn(q * vec2(0.24, 0.17) + vec2(TIME * 0.028, 0.0));
	float broken_crest = smoothstep(0.33, 0.63, vn(q * vec2(2.6, 1.6) + vec2(TIME * 0.16, 0.0)));
	float gleam = px_band(smoothstep(0.44, 0.76, open_sky) * broken_crest * crest, 5.0);
	col = mix(col, vec3(0.36, 0.4, 0.4), gleam * 0.42);
	float mats = step(0.68, vn(q * 0.72)) * step(0.4, vn(q * 7.0))
		* smoothstep(0.07, 0.18, depth) * (1.0 - smoothstep(0.27, 0.55, depth));
	col = mix(col, vec3(0.24, 0.25, 0.13), mats * 0.68);
	if (town_mirror > 0.0) {
		float row = floor(tv / (PIXEL * 1.5));
		float run = (tu + h2(vec2(row, 3.0)) * 40.0) * RIPPLE;
		// What the still water would mirror here: up and away from the eye.
		vec3 eye = INV_VIEW_MATRIX[2].xyz;
		vec2 away = -eye.xz / max(eye.y, 0.2);
		float warm = 0.0;
		float high = 0.0;
		for (int i = 1; i <= 9; i++) {
			float hh = float(i) * 0.45;
			vec2 at = (q + away * hh - town_origin) / town_size;
			vec4 t = texture(town_map, at);
			if (t.r * 8.0 > hh) {
				warm = t.g;
				high = hh;
				break;
			}
		}
		if (high > 0.0) {
			// Dark under the decks, warm broken strokes from the roofs above.
			col *= 0.8;
			// Upright streaks, cut across by the ripples, fading with height.
			float streak = vn(vec2(tu * 2.4, tv * 0.12 + 9.0));
			float broken = step(0.62 - warm * 0.1, streak) * step(0.36, vn(vec2(run * 1.4, row * 5.0)));
			col = mix(col, town_warm * (0.5 + warm * 0.5), broken * town_mirror * smoothstep(0.5, 1.6, high) * (1.0 - 0.35 * smoothstep(2.0, 4.0, high)));
		}
	}
	ROUGHNESS = 0.45;
	ALBEDO = col * tint;
	ALPHA = step(0.04 + (r - 0.5) * 0.04, depth) * mix(0.85, 0.97, d);
	SPECULAR = sheen;
}
