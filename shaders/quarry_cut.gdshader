shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;
// The Quarry's cut (scripts/levels/splintered_bog/place_things.gd `cut`): the
// cliffs' own stone, freshly opened: paler than the weathered wall, calm, the
// rows of wedge holes along the top edge of each block.
// COLOR.rgb: the block's shade; UV: metres along and down the face.

#include "res://shaders/pixel.gdshaderinc"

uniform vec3 fresh : source_color = vec3(0.37, 0.42, 0.47);

void fragment() {
	vec3 col = fresh * COLOR.rgb;
	// Broad, barely darker flakes, a few light chips.
	vec2 t = floor(UV / PIXEL);
	vec2 flake = floor((t + vec2(floor(t.y / 3.0) * 4.0, 0.0)) / vec2(11.0, 3.0));
	col *= px_hash(vec3(flake, COLOR.r * 91.0)) < 0.3 ? 0.9 : 1.0;
	col *= px_hash(vec3(t, COLOR.r * 37.0)) < 0.035 ? 1.18 : 1.0;
	if (COLOR.a > 0.5) {
		// A face: wedge grooves from its top edge, the foot in its own dust.
		if (mod(UV.x, 0.42) < 0.085 && UV.y < 0.38) col *= 0.62;
		col *= UV.y < 0.085 ? 1.2 : 1.0;
	}
	ALBEDO = col;
	ROUGHNESS = 0.96;
	SPECULAR = 0.1;
}
