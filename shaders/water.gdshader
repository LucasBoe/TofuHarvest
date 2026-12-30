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
// Red with iron (g; VegetationMasks.paint_iron), over its own square.
uniform sampler2D iron_map : filter_linear, repeat_disable, hint_default_black;
uniform vec2 iron_origin;
uniform float iron_size = 1.0;
// Round the lake town at night (TownLife): its lanterns' and windows' light,
// broken warm strokes mirrored on the ripples and a soft spill. lamp_map:
// R lanterns, G windows (points), B and A their spill.
uniform sampler2D lamp_map : filter_linear, repeat_disable, hint_default_black;
uniform vec2 lamp_origin;
uniform vec2 lamp_size = vec2(1.0);
uniform float lamp_night = 0.0;    // 0 day .. 1 lit
uniform float lamp_windows = 1.0;  // the share of windows lit
uniform float lamp_strength = 1.0;
uniform vec3 lamp_warm : source_color = vec3(1.0, 0.6, 0.27);
// The way the ripples lie: toward the camera as the view opens (30 deg).
const vec2 TOWN_DOWN = vec2(0.5, 0.8660254);
const float RIPPLE = 1.6; // > 1 shorter dashes, < 1 longer
// The surface moves (the user, 2026-12-23): the ripples run before a light
// wind, DRIFT m/s down the screen, gusts of them GUST m/s, and a low swell
// passes under them, a wave every SWELL m, SWELL_SPEED m/s.
const float DRIFT = 0.35;
const float GUST = 0.9;
const float SWELL = 3.2;
const float SWELL_SPEED = 0.7;

// The current of a river (UV2: the way it runs, TerrainBuilder._river_flow):
// streaks drawn along it, FLOW m/s as the logs drift (LogDrive.SPEED).
const float FLOW = 0.6;

varying vec3 world_pos;
varying vec2 flow;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The swell's height, -1 .. 1: long, bent, uneven waves.
float swell(float tu, float tv) {
	float bend = vn(vec2(tu * 0.22, tv * 0.12)) * 5.0;
	float tall = vn(vec2(tu * 0.13 - TIME * 0.05, (tv - TIME * SWELL_SPEED) * 0.2 + 5.0));
	return sin((tv - TIME * SWELL_SPEED) * TAU / SWELL + bend) * smoothstep(0.2, 0.7, tall);
}

// Two sets of short dashes drifting past each other, in patches: 0 or 1.
// tu, tv: along and down the screen as the view opens; len > 1 shorter.
float level_dashes(float tu, float tv, float len) {
	float row = floor(tv / (PIXEL * 1.5));
	float run = (tu + h2(vec2(row, 3.0)) * 40.0) * len;
	float dash = vn(vec2(run * 1.1 + TIME * 0.35, row * 7.0)) * 0.6
		+ vn(vec2(run * 2.3 - TIME * 0.55, row * 7.0 + 3.0)) * 0.4;
	float patch_ = vn(vec2(tu * 0.16 + TIME * 0.05, (tv - TIME * (GUST - DRIFT)) * 0.3));
	return step(0.83 - patch_ * 0.18 , dash);
}

// Streaks along `dir`, carried on with it: two sets, each let go of before it
// is pulled out of shape in a bend.
float current(vec2 p, vec2 dir) {
	float sum = 0.0;
	for (int k = 0; k < 2; k++) {
		float ph = fract(TIME * 0.4 + float(k) * 0.5);
		vec2 o = p - dir * FLOW * (ph - 0.5) / 0.4 + float(k) * 13.7;
		float s = 0.0;
		for (int i = -2; i <= 2; i++) {
			s += vn((o + dir * float(i) * 0.24) * 4.2);
		}
		sum = max(sum, step(0.66 + abs(ph - 0.5) * 0.36, s * 0.2));
	}
	return sum;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flow = UV2;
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
	// (Ripples in texels of their own, level on screen as the view opens: on
	// the land's turned ones they would shimmer as they run.)
	float ran_v = dot(world_pos.xz, TOWN_DOWN) - TIME * DRIFT;
	float ran_u = floor(dot(world_pos.xz, vec2(TOWN_DOWN.y, -TOWN_DOWN.x)) / PIXEL) * PIXEL;
	float crest = level_dashes(ran_u, ran_v, RIPPLE) * 0.75 * smoothstep(0.10, 0.38, depth);
	float runs = length(flow);
	if (runs > 0.05) {
		// (Its own streaks in place of the wind's ripples, which ran any way.)
		crest = mix(crest, current(q, flow / runs) * 0.8 * smoothstep(0.08, 0.3, depth), smoothstep(0.1, 0.5, runs));
	}
	float iron = px_band(texture(iron_map, (q - iron_origin) / iron_size).g, 6.0);
	peat = mix(peat, mix(vec3(0.27, 0.095, 0.040), vec3(0.20, 0.070, 0.035), d), iron * 0.9);
	vec3 col = mix(peat, mix(vec3(0.21, 0.25, 0.255), vec3(0.40, 0.23, 0.15), iron), cloud * 0.13 + crest * 0.37);
	// The swell's near sides lighter, its troughs darker, in flat steps.
	col *= 1.0 + 0.16 * (px_band(swell(tu, tv) * 0.5 + 0.5 + (r - 0.5) * 0.2, 3.0) - 0.5)
		* smoothstep(0.15, 0.5, depth);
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
	vec3 lamp = vec3(0.0);
	if (lamp_night > 0.0) {
		vec3 eye = INV_VIEW_MATRIX[2].xyz;
		vec2 away = -eye.xz / max(eye.y, 0.2);
		vec4 sp = texture(lamp_map, (q - lamp_origin) / lamp_size);
		float row = floor(tv / (PIXEL * 1.5));
		float run = (tu + h2(vec2(row, 3.0)) * 40.0) * RIPPLE;
		// In flat steps whose edges ripple with the water (no hard rim).
		float sv = clamp(sp.b + sp.a * lamp_windows, 0.0, 1.0);
		// (Each step comes in as strokes along the ripples, more and more
		// of them, never at one line.)
		float b1 = smoothstep(0.01, 0.24, sv);
		float b2 = smoothstep(0.1, 0.42, sv);
		float b3 = smoothstep(0.3, 0.65, sv);
		float spill = 0.25 * b1 * step(1.0 - b1, vn(vec2(run * 1.7 - TIME * 0.18, row * 5.0 + 7.0)))
			+ 0.3 * step(1.0 - b2, vn(vec2(run * 1.3 + TIME * 0.22, row * 4.0 + 2.0)))
			+ 0.45 * step(1.0 - b3, vn(vec2(run * 0.9 - TIME * 0.15, row * 6.0 + 5.0)));
		// What hangs over the water mirrors down toward the eye, up to ~3 m.
		float refl = 0.0;
		for (int i = 1; i <= 9; i++) {
			float hh = float(i) * 0.35;
			vec4 t = texture(lamp_map, (q + away * hh - lamp_origin) / lamp_size);
			refl = max(refl, (t.r + t.g * lamp_windows * 0.75) * (1.0 - float(i) / 12.0));
		}
		float broken = step(0.45, vn(vec2(run * 1.7 + TIME * 0.25, row * 5.0)));
		float stroke = step(0.1, refl) * (0.55 + 0.45 * step(0.35, refl));
		lamp = lamp_warm * lamp_night * lamp_strength * (spill * 0.3 + stroke * broken * 0.85);
	}
	EMISSION = lamp;
	if (weather_now.y > 0.0) {
		col = mix(col, vec3(0.40, 0.46, 0.49), rain_rings(q, TIME, weather_now.y) * 0.42);
	}
	if (season.y > 0.0) {
		// Ice grows out from the banks; open water stays in the middle.
		float reach = season.y * 0.62 + ((vn(q * 0.35) - 0.5) * 0.35 + (vn(q * 1.7) - 0.5) * 0.1) * smoothstep(0.0, 0.3, season.y);
		float ice = step(depth, reach);
		vec3 ice_c = mix(vec3(0.34, 0.41, 0.46), vec3(0.52, 0.58, 0.63), px_band(vn(q * 0.5 + 30.0), 4.0));
		ice_c = mix(ice_c, vec3(0.66, 0.70, 0.74), step(0.62, vn(q * 0.3 + 70.0)));
		ice_c = mix(ice_c, vec3(0.70, 0.74, 0.77), step(reach - 0.025, depth));
		col = mix(col, ice_c, ice);
	}
	ROUGHNESS = 0.45;
	ALBEDO = col * tint;
	ALPHA = step(0.04 + (r - 0.5) * 0.04, depth) * mix(0.85, 0.97, d);
	SPECULAR = sheen;
}
