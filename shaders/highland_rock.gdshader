shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/highland_stone.gdshaderinc"

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	ALBEDO = cliff_texture == 5 ? slate_boulder(world_pos, n, UV.x) : highland_stone(world_pos, n, 0.06);
	ALBEDO *= 1.0 - 0.3 * weather_now.x;
	ALBEDO *= UV.x > 0.0 ? 1.18 : 1.0; // (the huge ones turn whole walls from the sun)
	// In the swamp its foot stands dark and wet.
	if (UV.y > 0.5) {
		float above = world_pos.y - cliff_reach(world_pos.xz).r + (fbm(world_pos.xz * 1.3) - 0.5) * 0.7;
		ALBEDO *= mix(0.68, 1.0, px_band(smoothstep(0.15, 1.3, above), 4.0));
	}
	ALBEDO = mix(ALBEDO, snow_tone(0.8, px_noise(world_pos, n)), step(1.25 - season.y * 0.6 + (px_noise(world_pos, n) - 0.5) * 0.12, n.y));
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;
}
