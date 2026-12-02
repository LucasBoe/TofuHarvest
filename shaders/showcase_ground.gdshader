shader_type spatial;
// Plain ground for building previews and showcase scenes, with round holes
// (dig pits: x, z, radius in world units; radius 0 = unused) cut out like the
// terrain shader does in the game.
render_mode cull_back, diffuse_burley;

uniform vec3 color : source_color = vec3(0.36, 0.37, 0.2);
uniform vec3 holes[4];

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	for (int i = 0; i < 4; i++) {
		if (holes[i].z > 0.0 && distance(wp.xz, holes[i].xy) < holes[i].z) {
			discard;
		}
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
