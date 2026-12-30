shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap;
// The bare ground of a stony spot (stone_ground.gd): pale grit in the middle,
// light dry earth round it, pebbles over both, grass running in from the edge.
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/highland_stone.gdshaderinc"

uniform vec2 mid;
uniform float wide = 2.7;
uniform float earthy = 0.5; // 0 .. 1: how far the earth comes in over the grit
uniform float shown = 1.0; // 0: gone (a building stands on it)
uniform vec3 pebble = vec3(0.52, 0.50, 0.45);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 hash2(vec2 p) {
	return vec2(px_hash(vec3(p, 3.0)), px_hash(vec3(p, 8.0)));
}

void fragment() {
	vec2 cell = floor(wp.xz / PIXEL);
	vec2 q = (cell + 0.5) * PIXEL;
	float d = length(q - mid) / wide;
	float n = fbm(q * 0.9 + 11.0) * 0.65 + fbm(q * 2.6 + 40.0) * 0.35;
	float edge = 0.88 - d * d * 0.75 + (n - 0.5) * 1.25 - (1.0 - shown) * 1.8;
	if (edge < 0.27 + px_hash(vec3(cell, 4.0)) * 0.2 || d > 1.18) discard;
	float t = px_band(fbm(q * 2.0 + 9.0), 4.0);
	vec3 earth = mix(vec3(0.30, 0.25, 0.165), vec3(0.36, 0.305, 0.205), t);
	vec3 grit = mix(vec3(0.42, 0.40, 0.335), vec3(0.48, 0.46, 0.39), t);
	float in_grit = 0.95 - d + (fbm(q * 1.1 + 25.0) - 0.5) * 1.1 - earthy * 0.35;
	vec3 c = mix(earth, grit, step(0.12 + (px_hash(vec3(cell, 5.0)) - 0.5) * 0.22, in_grit));
	bool grass = fbm(q * 1.5 + 60.0) > 0.60 + (px_hash(vec3(cell, 7.0)) - 0.5) * 0.08;
	// Pebbles of two to four texels.
	vec2 p = q / 0.42;
	vec2 g = floor(p);
	vec2 off = (fract(p) - 0.3 - hash2(g) * 0.4) / (0.2 + 0.25 * px_hash(vec3(g, 6.0)));
	if (length(off) < 1.0 && px_hash(vec3(g, 2.0)) < 0.6) {
		c = pebble * (off.y < 0.1 ? 1.0 : 0.66) * (0.85 + 0.3 * px_hash(vec3(g, 7.0)));
	} else if (grass) {
		discard;
	}
	c *= 1.0 - 0.3 * weather_now.x;
	float s = px_noise(wp, vec3(0.0, 1.0, 0.0));
	ALBEDO = mix(c, snow_tone(0.8, s), step(1.25 - season.y * 0.6 + (s - 0.5) * 0.12, 1.0));
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
