shader_type spatial;
// Stylized pixel-art trees (WorldProps stylized mode): solid crowns broken up
// into leaf clumps of a few texels - each clump with its own brightness and
// facing, dark gaps between clumps - lit in flat toon bands.
// Vertex color: rgb = tint (trunk brown / crown white),
//               a = 1 broadleaf crown, 0.75 fir crown, 0 trunk.
// Instance color (MultiMesh): the tree's crown color.
render_mode cull_back;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D leaf_tex : filter_nearest, repeat_enable;
uniform sampler2D needle_tex : filter_nearest, repeat_enable;
uniform float leaf_tile = 64.0;      // texels per tile (1 texel = PIXEL)
uniform float clump_size = 1.1;      // world units: big light / dark lumps
uniform float clump_variation = 0.14;
uniform float gap_darkness = 0.0;
uniform float crown_brightness = 1.1;
uniform float facet = 0.55;          // how far clumps tilt their own normal

varying vec3 world_pos;
varying vec3 world_nrm;
varying float crown;

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	crown = COLOR.a;
}

void fragment() {
	// Evaluate on the texel grid so clumps have crisp pixel edges.
	vec3 p = (floor(world_pos / PIXEL) + 0.5) * PIXEL;
	vec3 base_col = COLOR.rgb;
	if (crown > 0.5) {
		base_col *= crown_brightness;
		// 3D cellular noise: nearest (F1) and second nearest (F2) clump centers.
		vec3 g = p / clump_size;
		vec3 ip = floor(g);
		float f1 = 8.0;
		float f2 = 8.0;
		vec3 id = vec3(0.0);
		for (int z = -1; z <= 1; z++)
		for (int y = -1; y <= 1; y++)
		for (int x = -1; x <= 1; x++) {
			vec3 c = ip + vec3(float(x), float(y), float(z));
			vec3 o = c + hash33(c);
			float d = length(g - o);
			if (d < f1) { f2 = f1; f1 = d; id = c; }
			else if (d < f2) { f2 = d; }
		}
		vec3 rnd = hash33(id + 17.0);
		// Each clump: own brightness, and a tilted facing (leafy facets).
		base_col *= 1.0 - clump_variation + rnd.x * clump_variation * 2.0;
		vec3 tilt = (rnd - 0.5) * 2.0 * facet;
		vec3 n = normalize(world_nrm + tilt);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		// Dark gaps between clumps.
		base_col *= mix(1.0 - gap_darkness, 1.0, step(0.12, f2 - f1));
		// Foliage texture, projected along the dominant axis of the surface.
		vec3 an = abs(world_nrm);
		vec2 uv = an.y > max(an.x, an.z) ? p.xz : (an.x > an.z ? vec2(p.z, -p.y) : vec2(p.x, -p.y));
		uv /= PIXEL * leaf_tile;
		float leaf = (crown > 0.9 ? texture(leaf_tex, uv).r : texture(needle_tex, uv).r) * 1.25;
		base_col *= leaf;
		// Sky catches the top of the crown.
		base_col *= 1.0 + step(0.55, n.y) * 0.12;
	}
	ALBEDO = base_col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}

void light() {
	// Flat toon bands (light already includes shadows via ATTENUATION).
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float band = ndl < 0.08 ? 0.45 : (ndl < 0.45 ? 0.65 : (ndl < 0.8 ? 0.85 : 1.0));
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
}
