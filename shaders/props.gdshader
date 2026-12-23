shader_type spatial;
// Trees, bushes, rocks and roads: vertex / instance color with the shared
// pixel texture on top.
render_mode cull_back, diffuse_lambert_wrap;
#include "res://shaders/pixel.gdshaderinc"

uniform vec3 albedo : source_color = vec3(1.0);
uniform float variation = 0.1;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float r = px_noise(world_pos, world_nrm);
	float band = floor(r * 4.0) / 3.0;
	// Upward-facing texels catch skylight: keeps dense canopies readable.
	float top = step(0.35, world_nrm.y) * 0.07;
	ALBEDO = COLOR.rgb * albedo * (1.0 - variation * 0.5 + band * variation + top);
	ALBEDO = mix(ALBEDO, snow_tone(0.8, r), step(1.1 - season.y * 0.6 + r * 0.1, world_nrm.y));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
