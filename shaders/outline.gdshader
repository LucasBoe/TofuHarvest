shader_type canvas_item;
// 1 px outline around the silhouettes of the hovered / selected buildings.
// `mask` is PixelView's outline mask after outline_close.gdshader (same
// low-res size and camera; narrow gaps already filled in): a pixel is
// outline when it is outside the silhouette but touches it (4-neighborhood).
// Channels: red = hovered, green = selected; transparent = outside. Blue on
// a silhouette: it stands in the ground (a spot peg) - no line under it.
// Holes inside a silhouette (ground seen through it, like between a dig pit
// and its rim, or a pocket closed off by filled gaps) get no line - only the
// outer edge is traced.

uniform sampler2D mask : filter_nearest, repeat_disable;
uniform vec2 texel = vec2(0.001);
uniform vec4 hover_color : source_color = vec4(1.0, 0.94, 0.80, 1.0);
uniform vec4 select_color : source_color = vec4(1.0, 0.62, 0.12, 1.0);

// How far (low-res pixels) a hole may reach to still count as one.
const int HOLE_REACH = 64;

float inside(vec4 m) {
	return max(m.r, m.g);
}

// Silhouette somewhere along `step` from uv, within HOLE_REACH?
bool hits(vec2 uv, vec2 step) {
	for (int i = 1; i <= HOLE_REACH; i++) {
		vec2 p = uv + step * float(i);
		if (p.x < 0.0 || p.y < 0.0 || p.x > 1.0 || p.y > 1.0) {
			return false;
		}
		if (inside(texture(mask, p)) > 0.5) {
			return true;
		}
	}
	return false;
}

void fragment() {
	if (inside(texture(mask, UV)) > 0.5) {
		discard;
	}
	vec2 h = vec2(texel.x, 0.0);
	vec2 v = vec2(0.0, texel.y);
	vec4 n = max(max(texture(mask, UV + h), texture(mask, UV - h)),
		max(texture(mask, UV + v), texture(mask, UV - v)));
	if (inside(n) < 0.5) {
		discard;
	}
	// Right under a silhouette that stands in the ground: no line.
	vec4 above = texture(mask, UV - v);
	if (inside(above) > 0.5 && above.b > 0.5) {
		discard;
	}
	// Enclosed on all four sides: a hole, not the outside.
	if (hits(UV, h) && hits(UV, -h) && hits(UV, v) && hits(UV, -v)) {
		discard;
	}
	COLOR = n.g > n.r ? select_color : hover_color;
}
