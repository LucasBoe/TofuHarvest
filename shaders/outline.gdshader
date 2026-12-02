shader_type canvas_item;
// 1 px outline around the silhouettes in the outline mask (rendered by
// PixelView at the same low-res size and camera): a pixel is outline when it
// is outside every silhouette but touches one (4-neighborhood).
// Mask channels: red = hovered, green = selected.

uniform sampler2D mask : filter_nearest, repeat_disable;
uniform vec2 texel = vec2(0.001);
uniform vec4 hover_color : source_color = vec4(1.0, 0.94, 0.80, 1.0);
uniform vec4 select_color : source_color = vec4(1.0, 0.62, 0.12, 1.0);

void fragment() {
	if (texture(mask, UV).a > 0.5) {
		discard;
	}
	vec4 n = max(
		max(texture(mask, UV + vec2(texel.x, 0.0)), texture(mask, UV - vec2(texel.x, 0.0))),
		max(texture(mask, UV + vec2(0.0, texel.y)), texture(mask, UV - vec2(0.0, texel.y))));
	if (n.a < 0.5) {
		discard;
	}
	COLOR = n.g > n.r ? select_color : hover_color;
}
