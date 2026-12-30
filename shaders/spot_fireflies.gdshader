shader_type spatial;
// Fireflies over a free building spot (BuildSpots): one instance per spot, a
// soft pool of light on the ground (UV2.x < 0) and the flies drifting over it
// (UV2.x: which one). Everything that moves is worked out here from `clock`
// (real time: the same pace at 8x, and while paused).
// INSTANCE_CUSTOM: x how far they are out (0 down in the grass, 1 up),
// y seed 0..1, z the spot a click would take 0..1, w a shore spot (1).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://shaders/pixel.gdshaderinc"

uniform vec3 fly_color : source_color = vec3(1.0, 0.93, 0.55);
uniform vec3 glow_color : source_color = vec3(1.0, 0.76, 0.34);
uniform vec3 shore_fly_color : source_color = vec3(0.66, 0.95, 1.0);
uniform vec3 shore_glow_color : source_color = vec3(0.33, 0.72, 0.92);
uniform float clock = 0.0;
// Pulled toward the camera (m): the light lies over the grass, the flies
// over the blades' tips - trees and buildings still cover both.
uniform float glow_pull = 1.6;
uniform float fly_pull = 0.9;

// Half a fly's square (low-res pixels), its light round it included.
const float FLY_PX = 4.5;

varying vec3 wp;
varying flat vec3 mid; // the spot, and its radius in `rad`
varying flat float rad;
varying flat vec4 spot; // INSTANCE_CUSTOM
varying flat float fly; // -1: the pool of light
varying flat float lit; // this fly's pulse

float rnd1(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = rnd1(i.x + i.y * 57.0);
	float b = rnd1(i.x + 1.0 + i.y * 57.0);
	float c = rnd1(i.x + (i.y + 1.0) * 57.0);
	float d = rnd1(i.x + 1.0 + (i.y + 1.0) * 57.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	spot = INSTANCE_CUSTOM;
	fly = UV2.x;
	mid = MODEL_MATRIX[3].xyz;
	rad = length(MODEL_MATRIX[0].xyz);
	lit = 1.0;
	if (fly < 0.0) {
		wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
		VERTEX.z += glow_pull;
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	} else {
		float s = spot.y * 91.0 + fly * 7.3;
		float dir = rnd1(s + 4.0) < 0.5 ? -1.0 : 1.0;
		float a = rnd1(s) * TAU + dir * clock * mix(0.12, 0.34, rnd1(s + 1.0));
		float r = rad * mix(0.15, 0.72, sqrt(rnd1(s + 2.0))) * mix(1.0, 0.8, spot.z);
		vec3 at = mid;
		at.x += cos(a) * r + sin(clock * 0.9 + s * 3.1) * 0.18;
		at.z += sin(a) * r + sin(clock * 0.7 + s * 5.7) * 0.18;
		at.y += (mix(0.35, 1.25, rnd1(s + 3.0)) + sin(clock * 0.8 + s * 2.3) * 0.2) * spot.x;
		wp = at;
		// Each glows and dims in its own time, never quite out.
		lit = 0.45 + 0.55 * smoothstep(-0.5, 0.6, sin(clock * mix(1.1, 2.0, rnd1(s + 5.0)) + s * 4.0));
		lit = mix(lit, 1.0, spot.z * 0.6);
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		VERTEX.z += fly_pull;
		// On whole low-res pixels: a fly keeps its shape as it drifts.
		vec4 clip = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
		vec2 px = floor((clip.xy / clip.w * 0.5 + 0.5) * VIEWPORT_SIZE) + 0.5;
		clip.xy = ((px + UV * FLY_PX) / VIEWPORT_SIZE * 2.0 - 1.0) * clip.w;
		POSITION = clip;
	}
}

void fragment() {
	bool shore = spot.w > 0.5;
	vec3 glow = shore ? shore_glow_color : glow_color;
	if (fly < 0.0) {
		vec2 p = px_snap(wp.xz);
		float wob = (soft_noise(p * 0.9 + spot.y * 40.0) - 0.5) * 0.5;
		float d = distance(p, mid.xz) / rad + wob;
		float g = (1.0 - smoothstep(0.05, 1.15, d)) * (0.92 + 0.08 * sin(clock * 1.3 + spot.y * 30.0));
		g = floor(g * 6.0 + px_hash(vec3(floor(p / PIXEL), 1.0)) * 0.8) / 6.0;
		ALBEDO = glow;
		ALPHA = g * mix(0.36, 0.85, spot.z) * spot.x;
	} else {
		vec2 q = abs(UV * FLY_PX);
		float d = length(q);
		float body = spot.z > 0.5 && mod(fly, 4.0) < 0.5 ? 2.3 : 1.2; // (round: 3 px across; a few 5 where a click goes)
		if (d < body) {
			ALBEDO = (shore ? shore_fly_color : fly_color) * mix(0.9, mix(1.7, 1.15, spot.z), lit);
			ALPHA = mix(0.7, 1.0, lit) * smoothstep(0.0, 0.35, spot.x);
		} else {
			ALBEDO = glow * 1.2;
			ALPHA = floor(max(0.0, 1.0 - d / FLY_PX) * 4.0) / 4.0 * 0.6 * lit * spot.x;
		}
	}
	if (ALPHA < 0.02) {
		discard;
	}
}
