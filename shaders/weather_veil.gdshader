shader_type spatial;
// Haze over the whole view (Weather): calm banks lying in the hollows, or
// snow and rain driven past in torn streaks; and cloud shadows passing over
// the land. Read per world texel from the depth, in flat bands like the
// ground fog. Thinner round the fires and who the player leads.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/weather_common.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D fbm_tex : filter_linear, repeat_enable;
uniform float haze = 0.0;
uniform float haze_wild = 0.0; // in marsh and forest
uniform float haze_town = 0.0; // among the houses
uniform float low = 0.0;
uniform float torn = 0.0;
uniform float shade = 0.0;
uniform vec2 drift;
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform vec4 keep_clear; // xyz, w 1 if any

float cloud(vec2 p) {
	return texture(fbm_tex, p / 64.0).r;
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec3 at = (floor(world / PIXEL) + 0.5) * PIXEL;
	// The banks hang in the air: read them where the look passes a few metres
	// up, so they glide over trees and roofs instead of being painted on them.
	vec3 up = INV_VIEW_MATRIX[2].xyz;
	vec2 q = at.xz + up.xz / max(up.y, 0.2) * (3.0 - at.y);
	q = (floor(q / PIXEL) + 0.5) * PIXEL;
	float r = px_hash(vec3(floor(q / PIXEL), 5.0).xzy) - 0.5;

	vec2 f = q - drift;
	float banks = cloud(f * 0.17) * 0.70 + cloud(q * 0.42 - drift * 0.75 + 17.0) * 0.25 + cloud(q * 1.1 - drift * 1.6) * 0.05;
	// Driven: stretched along the wind.
	vec2 across = vec2(-wind_dir.y, wind_dir.x);
	vec2 g = vec2(dot(f, wind_dir) * 0.28, dot(f, across) * 1.5);
	float rush = cloud(g) * 0.6 + cloud(g * vec2(1.6, 2.3) + 31.0) * 0.4;
	float n = mix(banks, rush, torn);
	float thick = mix(mix(0.42, 0.50, torn), 1.0, smoothstep(0.32, 0.68, n));
	// Lying low: treetops and towers stand out of it.
	thick *= mix(1.0, 1.0 - 0.74 * smoothstep(2.0, 9.0, at.y), low);
	float open = 0.0;
	for (int i = 0; i < 6; i++) {
		open = max(open, 1.0 - smoothstep(1.5, max(fires[i].w * 0.75, 2.0), distance(at.xz, fires[i].xz)));
	}
	open = max(open, keep_clear.w * (1.0 - smoothstep(1.5, 7.0, distance(at.xz, keep_clear.xz))));
	thick *= 1.0 - 0.62 * open;
	vec3 land = weather_ground(at.xz);
	float a = mix(mix(haze, haze_wild, land.r), haze_town, land.g) * thick;
	a = floor(clamp(a, 0.0, 1.0) * 14.0 + 0.5 + r * 0.55) / 14.0;

	vec3 col = mix(vec3(0.42, 0.47, 0.52), mix(vec3(0.62, 0.67, 0.71), vec3(0.78, 0.82, 0.86), torn), smoothstep(0.3, 0.7, n));
	col = col * tint * light * 0.80 + weather_glow(at) * 0.30;

	float over = shade * (floor(smoothstep(0.38, 0.66, cloud((q - drift * 0.9) * 0.13 + 50.0)) * 12.0 + 0.5 + r) / 12.0);
	// Both in one blend: the shadow darkens what the haze leaves.
	float both = 1.0 - (1.0 - a) * (1.0 - over);
	if (both < 0.004) {
		discard;
	}
	ALBEDO = mix(vec3(0.02, 0.025, 0.04), col, a / both);
	ALPHA = both;
}
