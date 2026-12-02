shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/terrain_color.gdshaderinc"

// Round holes cut into the ground (dig pits, WorldVillage.holes): x, z and
// radius in world units (radius 0 = unused); the pit's own walls show below.
uniform vec3 holes[4];

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	for (int i = 0; i < 4; i++) {
		if (holes[i].z > 0.0 && distance(world_pos.xz, holes[i].xy) < holes[i].z) {
			discard;
		}
	}
	ALBEDO = terrain_albedo(world_pos, world_nrm);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
