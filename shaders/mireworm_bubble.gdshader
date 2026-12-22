shader_type spatial;
// A bubble of bog gas (mireworm.gd): a skin of mud, lit on top; by night it
// glows faintly, so the sign can be read in the dark.
render_mode specular_disabled, shadows_disabled;
uniform vec3 skin : source_color = vec3(0.46, 0.47, 0.27);
uniform vec3 shine : source_color = vec3(0.86, 0.88, 0.62);
uniform vec3 gas : source_color = vec3(0.55, 0.75, 0.3);
uniform float night = 0.0;

void fragment() {
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float f = dot(NORMAL, VIEW);
	vec3 col = skin * (up.y > 0.55 ? 1.25 : 0.8);
	if (f < 0.45) col *= 0.55; // its dark rim
	float glint = step(0.93, dot(NORMAL, normalize(vec3(-0.45, 0.5, 0.75))));
	col = mix(col, shine, glint);
	ALBEDO = col;
	EMISSION = (gas * (f < 0.45 ? 0.14 : 0.42) + shine * glint * 0.5) * night;
	ROUGHNESS = 1.0;
}
