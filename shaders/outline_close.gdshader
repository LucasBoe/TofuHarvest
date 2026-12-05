shader_type canvas_item;
// First pass of the building outline (PixelView): the outline mask with its
// narrow gaps closed. A pixel is inside when the mask has a silhouette there,
// or silhouette on both sides along a row, a column or a diagonal within GAP
// pixels - gaps up to 2 * GAP - 1 px wide (between posts, stilts, a pole and
// a wall) fill in, straight edges and right-angle corners stay as they are.
// Keeps the mask's channels (red = hovered, green = selected, blue = no line
// along its foot); outside is left transparent. outline.gdshader traces the
// result.

uniform sampler2D mask : filter_nearest, repeat_disable;
uniform vec2 texel = vec2(0.001);

const int GAP = 3;

float inside(vec4 m) {
	return max(m.r, m.g);
}

// Silhouette within GAP steps of `step` from uv; `col` collects its value.
bool hits(vec2 uv, vec2 step, inout vec4 col) {
	for (int i = 1; i <= GAP; i++) {
		vec2 p = uv + step * float(i);
		if (p.x < 0.0 || p.y < 0.0 || p.x > 1.0 || p.y > 1.0) {
			return false;
		}
		vec4 m = texture(mask, p);
		if (inside(m) > 0.5) {
			col = max(col, m);
			return true;
		}
	}
	return false;
}

void fragment() {
	vec4 m = texture(mask, UV);
	if (inside(m) > 0.5) {
		COLOR = vec4(m.rgb, 1.0);
	} else {
		vec2 h = vec2(texel.x, 0.0);
		vec2 v = vec2(0.0, texel.y);
		vec2 dirs[4] = vec2[](h, v, h + v, h - v);
		vec4 col = vec4(0.0);
		bool filled = false;
		for (int k = 0; k < 4; k++) {
			vec4 c = vec4(0.0);
			if (hits(UV, dirs[k], c) && hits(UV, -dirs[k], c)) {
				col = max(col, c);
				filled = true;
			}
		}
		if (!filled) {
			discard;
		}
		COLOR = vec4(col.rgb, 1.0);
	}
}
