shader_type spatial;
// The Miregrubs' bodies (miregrub.gd): every segment of every grub is one
// instance of one MultiMesh, a billboard showing its cell of the sheet. Lit
// like the other characters (sprite_lit.gdshader).
// INSTANCE_CUSTOM: cell column, cell row, flash (hit), fade (dying).
render_mode cull_disabled, skip_vertex_transform;

uniform sampler2D sheet : source_color, filter_nearest;
uniform vec2 cells = vec2(8.0, 9.0);
// The spots on its back, at night (0..1).
uniform float glow = 0.0;

varying flat vec2 state;

void vertex() {
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = (mv * vec4(VERTEX, 1.0)).xyz;
	UV = (UV + floor(INSTANCE_CUSTOM.xy + 0.5)) / cells;
	state = INSTANCE_CUSTOM.zw;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.5) {
		discard;
	}
	vec2 px = floor(UV * vec2(textureSize(sheet, 0)));
	if (fract(sin(dot(px, vec2(12.9898, 78.233))) * 43758.5453) < state.y) {
		discard;
	}
	// (The glowing spots: the sheet's one yellow green.)
	float spot = step(0.7, c.g) * step(c.b, 0.25) * step(c.r, c.g);
	ALBEDO = mix(c.rgb * COLOR.rgb, vec3(1.0, 0.96, 0.88), state.x);
	EMISSION = vec3(1.0, 0.94, 0.82) * state.x * 0.5 + vec3(0.9, 1.5, 0.4) * spot * glow;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI;
}
