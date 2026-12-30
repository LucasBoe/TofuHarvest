shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;
// Loose stones to gather (Vegetation.STONE): the boulders' shapes and quiet
// faces (highland_stone.gdshaderinc: slate_boulder), in the warm colours of
// the stone good, a mossy cap, a dark foot.
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/highland_stone.gdshaderinc"

uniform vec3 low = vec3(0.29, 0.28, 0.255);
uniform vec3 high = vec3(0.41, 0.395, 0.36);
uniform vec3 top = vec3(0.54, 0.52, 0.465);
uniform float mossy = 0.17; // 0.4: nearly covered
uniform float sunk = 0.08; // how far its middle lies under the ground (Vegetation.STONE_SUNK)

varying vec3 wp;
varying vec3 wn;
varying float ground;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	ground = MODEL_MATRIX[3].y + sunk;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 q = (floor(wp / PIXEL) + 0.5) * PIXEL;
	float along = dot(q.xz, vec2(0.83, 0.56));
	float mid = fbm(vec2(along * 1.5, q.y * 1.9) + 37.0);
	float fine = fbm(q.xz * 3.6 + q.y * 1.4 + 5.0);
	float up = clamp(n.y, 0.0, 1.0);
	vec3 c = mix(low, high, px_band(clamp(fbm(vec2(along * 0.9, q.y) + 23.0) * 1.5 - 0.25, 0.0, 1.0), 4.0));
	c = mix(c, top * (0.92 + px_band(mid, 4.0) * 0.16), smoothstep(0.45, 0.80, up));
	vec3 green = mix(vec3(0.186, 0.191, 0.108), vec3(0.327, 0.326, 0.187), px_band(fine, 4.0));
	c = mix(c, green, step(0.98, up * 0.5 + fine * 0.6 + mossy) * 0.9);
	c *= mix(0.62, 1.0, px_band(smoothstep(0.0, 0.28, wp.y - ground + (mid - 0.5) * 0.12), 3.0));
	c *= 1.0 - 0.3 * weather_now.x;
	ALBEDO = mix(c, snow_tone(0.8, px_noise(wp, n)), step(1.25 - season.y * 0.6 + (px_noise(wp, n) - 0.5) * 0.12, n.y));
	ROUGHNESS = 0.96;
	SPECULAR = 0.1;
}
