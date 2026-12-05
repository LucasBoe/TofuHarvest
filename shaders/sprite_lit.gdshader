shader_type spatial;
// Unit sprites (the player, villagers, spearmen, hamlet folk) lit the same
// from every side. A billboard's own normal points at the camera, so with the
// low sun circling the map a sprite went dark whenever the camera looked
// toward the sun. Lit here as if it faced up (like the grass), with the
// light wrapped half way round (half-Lambert): sun, moon, torches and the
// fire still light it and shadows still fall on it, whatever the view.
// The sprite's texture comes in as `sheet` (WorldVillagers.lit keeps it in
// step); frames and flips are in the sprite's UVs, modulate in COLOR.
render_mode cull_disabled, skip_vertex_transform;

uniform sampler2D sheet : source_color, filter_nearest;

void vertex() {
	// Billboard (as SpriteBase3D's own material), keeping the node's scale.
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	mv = mv * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	VERTEX = (mv * vec4(VERTEX, 1.0)).xyz;
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a * COLOR.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb * to_linear(COLOR.rgb);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI;
}
