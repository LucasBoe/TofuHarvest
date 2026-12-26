shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// Occluder in PixelView's outline mask: the ground drawn in black, so the
// parts of an outlined building hidden in it (a dig pit's walls, posts sunk
// into a slope) drop out of the silhouette. Black counts as "outside" in
// outline.gdshader. Cuts the same round holes as terrain.gdshader.

uniform vec3 holes[12];

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	for (int i = 0; i < 12; i++) {
		if (holes[i].z <= 0.0) {
			break; // (they fill up from the first)
		}
		if (distance(world_pos.xz, holes[i].xy) < holes[i].z) {
			discard;
		}
	}
	ALBEDO = vec3(0.0);
}
