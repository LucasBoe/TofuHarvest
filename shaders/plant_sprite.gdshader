shader_type spatial;
// Garden plants (PlantPatch): pixel-art sprites from a strip atlas, one per
// MultiMesh instance, standing up to the camera like the unit sprites and
// lit the same way (as if facing up, light wrapped half way round).
// INSTANCE_CUSTOM: r = atlas cell, g = shade (0..1), b = sway phase,
// a > 0.5: mirrored (crows turning round).
// The tops lean one texel in the wind now and then.
render_mode cull_disabled, skip_vertex_transform;

#include "res://shaders/upright.gdshaderinc"

uniform sampler2D atlas : source_color, filter_nearest;
uniform float cells = 6.0;
uniform float cell_px = 16.0;
uniform float texel = 0.09;
uniform float wind = 1.0;

varying flat float cell;
varying float shade;
varying flat float flip;

void vertex() {
	cell = INSTANCE_CUSTOM.r;
	shade = INSTANCE_CUSTOM.g;
	flip = INSTANCE_CUSTOM.a;
	vec3 v = VERTEX;
	// Upper half sways a whole texel at a time.
	float top = step(0.5, v.y / (cell_px * texel));
	float s = sin(TIME * 0.9 + INSTANCE_CUSTOM.b * 6.28) + sin(TIME * 2.1 + INSTANCE_CUSTOM.b * 11.0) * 0.4;
	v.x += round(s * 0.7) * texel * top * wind;
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = (mv * vec4(v, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX + vec3(0.0, 0.0, IN_SHADOW_PASS ? 0.0 : upright(v.y, INV_VIEW_MATRIX)), 1.0);
}

void fragment() {
	float u = clamp(flip > 0.5 ? 1.0 - UV.x : UV.x, 0.5 / cell_px, 1.0 - 0.5 / cell_px);
	vec4 c = texture(atlas, vec2((cell + u) / cells, UV.y));
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb * (0.86 + shade * 0.24);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI;
}
