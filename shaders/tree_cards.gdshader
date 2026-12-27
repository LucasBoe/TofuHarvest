shader_type spatial;
// Leaf-cluster card trees (TreeCards): cut-out pixel leaf clusters from the
// atlas, tinted per tree (instance color), lit as one volume through their
// spherical normals in flat toon bands. Bark for the trunk / branches.
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D atlas : filter_nearest;
uniform vec3 bark : source_color = vec3(0.30, 0.22, 0.16);
// Cut faces of felled wood (stumps, logs).
uniform vec3 cut_wood : source_color = vec3(0.7, 0.55, 0.36);
// Wrap lighting: the shaded side of a crown stays readable, not black.
uniform float wrap = 0.5;
// Leaf color, matched 1:1 to the reference art: saturation (1 = as painted,
// lower = greyer greens) and a lift of the darkest tones (linear, added in
// "screen" fashion), so shade reads as deep green instead of black.
uniform float leaf_saturation = 0.65;
// Brightness of the leaves before the lift (mids and highlights).
uniform float leaf_gain = 0.62;
// Tone curve on the leaf color (1 = as painted, lower = darker tones lifted
// more, highlights kept): pow(leaf / 0.3, gamma) * 0.3.
uniform float leaf_gamma = 1.0;
uniform vec3 leaf_lift = vec3(0.06, 0.066, 0.032);
// Light bands: the shaded side, the lit side, and the floor in cast shadows.
uniform float shade_band = 0.62;
uniform float lit_band = 1.4;
uniform float shadow_floor = 0.8;
// Debug: leaves in flat magenta (for measuring leaf pixels separately).
uniform bool debug_leaf_mask = false;
// Debug: every leaf card (plane) in its own flat color, to see the card structure.
uniform bool debug_planes = false;
// Fine yellow highlights: leaf texels from the mid tone up (texture tone range
// hl_tone) become crisp warm-yellow dabs where the crown faces the sun
// (hl_facing range of dot(normal, sun_dir)), by day only. sun_dir / sun_amount
// come from the day / night cycle.
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float sun_amount = 1.0;
uniform vec3 hl_color = vec3(0.27, 0.255, 0.085);
uniform float hl_strength = 1.0;
uniform vec2 hl_tone = vec2(0.5, 0.6);
uniform vec2 hl_facing = vec2(0.45, 0.85);
// Crisp sparse dabs: chance per 2x2 world-texel block = highlight amount x density.
uniform float hl_density = 0.4;
// Pulls the texture's light leaves (above the mid tone) toward the mid tone, so
// the light-driven dabs are the brightest accents (0 = as painted).
uniform float tex_light_compress = 0.9;
// Leaves painted on top of the clusters (texture alpha 0.9; their lit top
// edges 0.8): no random dabs on them - they show by their dark lines, and their
// lit edges turn hl_color (x top_leaf_hl) where the crown faces the sun
// (top_leaf_facing range of dot(normal, sun_dir)).
uniform float top_leaf_hl = 1.0;
uniform vec2 top_leaf_facing = vec2(0.0, 0.4);
// Highlights take each tree's hue: hl_color x (tint / this reference tint).
uniform vec3 leaf_ref = vec3(0.27, 0.28, 0.135);

// Forest roads in sight (FogOfWarShade): the crowns that hang between the
// eye and such a road open up, most of their texels gone (way_open: how many).
uniform sampler2D way_mask : filter_linear, repeat_disable;
uniform sampler2D way_seen_prev : filter_linear, repeat_disable;
uniform sampler2D way_seen : filter_linear, repeat_disable;
uniform vec2 way_origin = vec2(0.0);
uniform vec2 way_size = vec2(1.0);
uniform float way_blend = 1.0;
uniform float way_open = 0.0;

varying vec3 world_pos;
varying flat float base_y;
varying vec3 world_nrm;
// Bark color per tree (MultiMesh custom data; alpha 0 = use `bark`).
varying vec3 bark_col;
varying flat float needles;
varying flat float own;
varying flat vec3 leaf_tint;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	base_y = MODEL_MATRIX[3].y;
	needles = INSTANCE_CUSTOM.a > 0.5 && INSTANCE_CUSTOM.a < 0.9 ? 1.0 : 0.0;
	own = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 43758.5);
	leaf_tint = COLOR.rgb;
	if (needles < 0.5) {
		// Each tree turns in its own time and to its own colour.
		float turned = smoothstep(own * 0.55, own * 0.55 + 0.45, season.x);
		float hue = fract(own * 7.31);
		vec3 to = hue < 0.45 ? vec3(0.48, 0.38, 0.11) : (hue < 0.86 ? vec3(0.48, 0.27, 0.10) : vec3(0.38, 0.16, 0.09));
		leaf_tint = mix(leaf_tint, to * (0.85 + 0.3 * fract(own * 3.7)), turned * 0.9);
		leaf_tint = mix(leaf_tint, vec3(0.34, 0.42, 0.12), season.z * 0.55);
	}
	// The bare crown: folded away while the tree is in leaf.
	if (UV.x > 1.2 && UV.x < 1.8 && season.w < 0.35 + own * 0.25) {
		VERTEX = vec3(0.0);
	}
	if (weather_now.z > 0.0) {
		// The crown gives way to the wind, most at its top.
		float high = clamp((world_pos.y - MODEL_MATRIX[3].y) * 0.16, 0.0, 1.0);
		float push = 0.5 + 0.5 * sin(dot(MODEL_MATRIX[3].xz, vec2(0.30, 0.11)) - TIME * 1.9 + own * 1.5);
		vec3 lean = vec3(0.8, 0.0, 0.3) * (0.10 + 0.34 * push + 0.05 * sin(TIME * 6.0 + world_pos.x * 1.3)) * weather_now.z * high * high;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * lean;
	}
	bark_col = INSTANCE_CUSTOM.a > 0.5 ? INSTANCE_CUSTOM.rgb : bark;
}

void fragment() {
	if (way_open > 0.0 && !IN_SHADOW_PASS && world_pos.y > base_y + 0.6) {
		// The ground this texel hides.
		vec3 eye = INV_VIEW_MATRIX[2].xyz;
		vec2 uv = (world_pos.xz - eye.xz * (world_pos.y - base_y) / max(eye.y, 0.1) - way_origin) / way_size;
		float over = texture(way_mask, uv).r * smoothstep(0.3, 0.7, mix(texture(way_seen_prev, uv).g, texture(way_seen, uv).g, way_blend));
		if (px_hash(vec3(PX_ANCHOR, 5.0)) < smoothstep(0.15, 0.6, over) * way_open) {
			discard;
		}
	}
	if (COLOR.a > 0.5) {
		vec4 t = texture(atlas, UV);
		if (t.a < 0.5) {
			discard;
		}
		// Leaves fall in clumps of texels till the crown is bare.
		if (needles < 0.5 && season.w > 0.0) {
			float keep = px_hash(vec3(floor(UV * 256.0 / 3.0), floor(own * 97.0)));
			if (keep < season.w * (0.85 + own * 0.3)) {
				discard;
			}
		}
		// Full in-texture contrast: the painted leaves carry their own light.
		vec3 tc = t.rgb * 1.6;
		float tl = dot(tc, vec3(0.2126, 0.7152, 0.0722));
		bool top_leaf = t.a < 0.95;
		bool lit_edge = t.a < 0.85;
		if (tl > 0.66) {
			tc = mix(tc, tc * (0.66 / tl), tex_light_compress);
		}
		vec3 leaf = leaf_tint * tc * leaf_gain;
		leaf = mix(vec3(dot(leaf, vec3(0.2126, 0.7152, 0.0722))), leaf, leaf_saturation);
		leaf = pow(max(leaf, vec3(0.0)) / 0.3, vec3(leaf_gamma)) * 0.3;
		ALBEDO = leaf + leaf_lift * (1.0 - leaf);
		float tex_l = dot(t.rgb * 1.6, vec3(0.2126, 0.7152, 0.0722));
		float facing = dot(normalize(world_nrm), sun_dir);
		float hl = smoothstep(hl_tone.x, hl_tone.y, tex_l) * smoothstep(hl_facing.x, hl_facing.y, facing) * sun_amount;
		float rnd = px_hash(floor(world_pos / (PIXEL * 2.0)) + vec3(19.0));
		float dab = top_leaf ? 0.0 : step(rnd, hl * hl_density) * hl_strength;
		if (lit_edge) {
			dab = step(0.5, smoothstep(top_leaf_facing.x, top_leaf_facing.y, facing) * sun_amount) * top_leaf_hl;
		}
		vec3 tint_ratio = clamp(leaf_tint / leaf_ref, vec3(0.5), vec3(2.2));
		ALBEDO = mix(ALBEDO, hl_color * tint_ratio, dab);
		if (season.y > 0.0) {
			// Snow lies on the tops of the boughs.
			float lies = smoothstep(0.0, 0.9, normalize(world_nrm).y) * 0.5 + smoothstep(0.2, 0.8, tex_l) * 0.5;
			float clump = px_hash(floor(world_pos / (PIXEL * 4.0)) + vec3(41.0));
			float need = 1.0 + 0.3 * (1.0 - smoothstep(0.0, 0.3, season.y)) - season.y * 0.36 + (clump - 0.5) * 0.30;
			vec3 frosted = mix(ALBEDO, vec3(0.17, 0.215, 0.215), 0.55 * season.y);
			vec3 low_snow = vec3(0.33, 0.39, 0.45);
			ALBEDO = lies > need + 0.09 ? snow_tone(clamp(lies * 1.1 - 0.15, 0.0, 1.0), rnd) * 0.86
				: (lies > need - 0.05 ? low_snow : frosted);
		}
		if (debug_leaf_mask) {
			ALBEDO = vec3(1.0, 0.0, 1.0);
		}
		if (debug_planes) {
			vec3 gn = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
			gn *= sign(gn.y + 1e-3);
			float h = fract(sin(dot(floor(gn * 6.0 + 0.5), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
			ALBEDO = vec3(0.25) + 0.75 * vec3(fract(h * 3.1), fract(h * 7.3), fract(h * 13.7));
		}
	} else if (UV.x > 2.0) {
		// Cut face (stumps, logs of felled trees; TreeCards.CUT_UV): fresh
		// pale wood, a ring of bark round the edge (UV - CUT_UV runs -1..1
		// across the face).
		float r = length(UV - vec2(4.0, 0.0));
		ALBEDO = r > 0.78 ? bark_col * 0.8 : cut_wood * (r < 0.3 ? 0.86 : 1.0);
	} else {
		float r = px_noise(world_pos, world_nrm);
		ALBEDO = bark_col * (0.85 + floor(r * 3.0) * 0.08);
		// Young wood is darker than the trunk, on a birch too.
		if (UV.x > 1.2) {
			ALBEDO = mix(ALBEDO, vec3(0.17, 0.125, 0.10), 0.25 + UV.y * 0.6);
		}
		// Light bark (birch): dark marks.
		float light_bark = smoothstep(0.45, 0.6, dot(bark_col, vec3(0.2126, 0.7152, 0.0722)));
		ALBEDO = mix(ALBEDO, vec3(0.09, 0.08, 0.07), step(0.78, fract(r * 7.3)) * light_bark);
	}
	if (COLOR.a <= 0.5 && season.y > 0.0) {
		// A line of snow along the upper side of boughs, broken on the twigs.
		float broken = px_hash(floor(world_pos / (PIXEL * 3.0)) + vec3(7.0));
		ALBEDO = mix(ALBEDO, snow_tone(0.55, 0.5) * 0.9, step(1.25 - season.y * 0.55 + broken * 0.35, normalize(world_nrm).y));
	}
	// Both card sides share the crown's outward normal.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float d = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	// Moderate bands, so the leaf texture's own light carries the form.
	float band = d < 0.3 ? shade_band : (d < 0.6 ? mix(shade_band, lit_band, 0.42) : (d < 0.85 ? mix(shade_band, lit_band, 0.75) : lit_band));
	// Sun: shadows only soften (never black). Point lights (fire, torches):
	// full distance falloff.
	float att = LIGHT_IS_DIRECTIONAL ? mix(shadow_floor, 1.0, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += band * att * LIGHT_COLOR / PI;
}
