// Mood for hand-built levels' surfaces (level_stone, level_floor), set by
// the level each frame (the prologue: PrologueMood). Off by default.
//
// Glow: candles and fires lighting what is round them, without real lights
// (no draws): up to MOOD_GLOWS points, in flat steps like painted pools.
// Murk: below murk_top (world y) things sink into murk_color, the deeper
// the more (murk_depth to the full murk_max) - floors far below the one
// the player is on fall away into the dark. In flat steps (a floor is one).
// Pools: real omni lights fall off in a few flat rings too (mood_pool).
// Lift: above lift_from (world y) things are lit up by lift_color, the
// higher the more (all of it lift_span higher) - upper floors in the light -
// and less again from lift_top up (the walls' tops, roofs stay dark);
// only inside lift_area (world x, z min; x, z max).

#define MOOD_GLOWS 48
// xyz: the flame, w: its reach (world units).
uniform vec4 glow_pos[MOOD_GLOWS];
// rgb: color * strength, a: a phase (its flicker).
uniform vec4 glow_col[MOOD_GLOWS];
uniform int glow_count = 0;
uniform float glow_steps = 4.0;
// All the glows' strength, and how much they gutter (0: a steady flicker,
// 1: deep sudden dips - an ominous draught).
uniform float glow_gain = 1.0;
uniform float glow_gutter = 0.0;
uniform float murk_top = 0.0;
uniform float murk_depth = 12.0;
uniform float murk_max = 0.0;
uniform vec3 murk_color : source_color = vec3(0.05, 0.03, 0.025);
uniform float lift_from = 0.0;
uniform float lift_span = 3.0;
uniform float lift_top = 1000.0;
uniform vec4 lift_area = vec4(-10000.0, -10000.0, 10000.0, 10000.0);
uniform vec3 lift_color = vec3(0.0);
// Omni lights' falloff in this many rings (0: smooth).
uniform float pool_steps = 4.0;

float mood_bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

// v in flat steps of 1 / n, dithered just across each step's edge.
float mood_step(float v, float n, vec2 fc) {
	return floor(v * n + (mood_bayer(fc) - 0.5) * 0.3 + 0.5) / n;
}

// The candles' and fires' light falling on a point (normal n).
vec3 mood_glow(vec3 wp, vec3 n, vec2 fc) {
	vec3 g = vec3(0.0);
	for (int i = 0; i < glow_count; i++) {
		vec3 d = glow_pos[i].xyz - wp;
		float r = glow_pos[i].w;
		float dist = length(d);
		// Not through the floors above and below (stacked levels).
		if (dist < r && d.y > -2.2 && d.y < 2.6) {
			float f = 1.0 - dist / r;
			float face = clamp(dot(n, d / max(dist, 0.001)) * 0.7 + 0.3, 0.0, 1.0);
			// A flame's flicker: a step up or down a few times a second.
			float ph = floor(TIME * 7.0 + glow_col[i].a * 13.0);
			float r = fract(sin(ph * 12.9898 + glow_col[i].a * 78.233) * 43758.5453);
			float fl = 0.9 + 0.2 * r;
			float ph2 = floor(TIME * 11.0 + glow_col[i].a * 29.0);
			float r2 = fract(sin(ph2 * 7.13 + glow_col[i].a * 31.7) * 43758.5453);
			fl = mix(fl, r2 < 0.3 ? 0.3 + r2 : 0.75 + 0.45 * r, glow_gutter);
			g += glow_col[i].rgb * (f * f * face * fl);
		}
	}
	g *= glow_gain;
	float l = max(g.r, max(g.g, g.b));
	if (l <= 0.0) {
		return vec3(0.0);
	}
	return g * (max(mood_step(l, glow_steps, fc), 0.0) / l);
}

// The light lifting a point up high (added to the glow), in flat steps.
vec3 mood_lift(vec3 wp) {
	float k = clamp((wp.y - lift_from) / lift_span, 0.0, 1.0)
		* clamp(1.0 - (wp.y - lift_top) / lift_span, 0.0, 1.0);
	k *= step(lift_area.x, wp.x) * step(wp.x, lift_area.z) * step(lift_area.y, wp.z) * step(wp.z, lift_area.w);
	return lift_color * (floor(k * 6.0 + 0.5) / 6.0);
}

// How far a point has sunk into the murk (0..murk_max), in flat steps.
float mood_murk(vec3 wp, vec2 fc) {
	if (murk_max <= 0.0) {
		return 0.0;
	}
	float m = clamp((murk_top - wp.y) / murk_depth, 0.0, 1.0) * murk_max;
	return floor(m * 10.0 + 0.5) / 10.0;
}

// An omni light's attenuation in flat rings.
float mood_pool(float att, bool directional, vec2 fc) {
	if (directional || pool_steps <= 0.0) {
		return att;
	}
	return max(mood_step(att, pool_steps, fc), 0.0);
}
