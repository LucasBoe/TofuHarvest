shader_type canvas_item;
// Dark, slightly warm vignette framing the view.
uniform float strength = 0.55;
uniform vec3 tint : source_color = vec3(0.04, 0.05, 0.06);

void fragment() {
	vec2 c = (UV - 0.5) * vec2(1.0, 0.8);
	float v = smoothstep(0.25, 0.78, length(c));
	COLOR = vec4(tint, v * strength);
}
