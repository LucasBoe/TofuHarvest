// Shared by exposed bedrock and the boulders weathered out of it.
// Coarser, world-aligned texels give the exposed stone a chipped pixel edge.

uniform sampler2D fbm_tex : filter_linear, repeat_enable;
uniform int cliff_texture : hint_enum("Classic", "Fissured", "Layered", "Weathered", "Layered Weathered", "Mossy Slate") = 0;
uniform float cliff_brightness : hint_range(0.7, 1.3) = 1.0;
uniform float cliff_contrast : hint_range(0.65, 1.4) = 1.0;
const float STONE_TEXEL = PIXEL * 1.8;
// Lowest (r) and highest (g) ground around each point of the terrain raster.
uniform sampler2D cliff_span : filter_linear, repeat_disable, hint_default_black;
uniform vec2 span_origin;
uniform float span_step = 1.0;
uniform float span_side = 1.0;

float fbm(vec2 p) {
	return texture(fbm_tex, p / 64.0).r;
}

vec3 highland_stone(vec3 p, vec3 normal, float moss_bias) {
	vec3 cell = floor(p / STONE_TEXEL);
	vec3 q = (cell + 0.5) * STONE_TEXEL;
	float up = clamp(normal.y, 0.0, 1.0);
	float grain = px_hash(cell);
	vec2 xz = q.xz;
	vec2 face = vec2(dot(xz, vec2(0.83, 0.56)), q.y + dot(xz, vec2(0.030, -0.042)));
	float weather = fbm(face * vec2(0.61, 0.80) + 32.0);
	float texture_grain = fbm(face * vec2(2.6, 3.3) + 7.0);

	// Thick beds with uneven thickness and a few oblique breaks. Each
	// fracture fades where it runs into dirt or crosses an intact bed.
	float ledge = face.y * 0.66 + (fbm(xz * 0.28 + 9.0) - 0.5) * 0.79;
	float lip = fract(ledge);
	float fault = (face.x + q.y * 0.46) * 0.37 + (fbm(xz * 0.45 + q.y * vec2(0.14, 0.23) + 52.0) - 0.5) * 0.80;
	float joint = smoothstep(0.44, 0.495, abs(fract(fault) - 0.5)) * smoothstep(0.32, 0.60, weather);
	float seam = fbm(face * vec2(0.48, 0.35) + 19.0);
	float cleft = (1.0 - smoothstep(0.016, 0.095, lip)) * smoothstep(0.29, 0.64, seam);
	float rim = smoothstep(0.85, 0.95, lip) * (1.0 - smoothstep(0.974, 1.0, lip));
	float tone = px_band(weather * 0.57 + seam * 0.22 + texture_grain * 0.16 + grain * 0.05, 5.0);
	vec3 stone = mix(vec3(0.24, 0.25, 0.22), vec3(0.50, 0.49, 0.45), tone);
	stone *= 1.0 - max(joint * 0.36, cleft * 0.42) * (1.0 - up * 0.7) + rim * 0.18;

	// Lichen is patchy and low contrast. Moss gathers on ledges and caps
	// and creeps a little down sheltered faces.
	float lichen = smoothstep(0.59, 0.73, weather) * smoothstep(0.43, 0.64, texture_grain);
	float flakes = step(0.64, texture_grain) * step(0.77, grain);
	stone = mix(stone, vec3(0.61, 0.59, 0.48), max(px_band(lichen, 4.0) * 0.47, flakes * 0.39));
	float damp = fbm(xz * 0.57 + q.y * vec2(0.13, -0.25) + 24.0);
	float moss = damp + smoothstep(0.38, 0.90, up) * 0.24 + moss_bias;
	float cover = smoothstep(0.62, 0.79, moss + texture_grain * 0.10);
	vec3 moss_color = mix(vec3(0.21, 0.24, 0.13), vec3(0.40, 0.39, 0.23), px_band(damp, 4.0));
	return mix(stone, moss_color, px_band(cover, 4.0) * 0.87);
}

// Continuous dipping beds, broken into irregular blocks by staggered joints.
float classic_cliff_texture(vec3 p, float exposed) {
	vec3 q = (floor(p / STONE_TEXEL) + 0.5) * STONE_TEXEL;
	float along = dot(q.xz, vec2(0.80, 0.60));
	float across = dot(q.xz, vec2(-0.60, 0.80));
	vec2 face = vec2(along + 0.42 * across, q.y);
	float bedding = (q.y + dot(q.xz, vec2(0.28, -0.17))) * 0.74
		+ (fbm(q.xz * 0.65 + 31.0) - 0.5) * 1.08;
	float bed = floor(bedding);
	float bed_edge = fract(bedding);
	float stagger = px_hash(vec3(bed, 17.0, 8.0));
	float jointing = (face.x + q.y * 0.31) * 0.66 + stagger * 0.20
		+ (fbm(face * vec2(0.95, 0.78) + 23.0) - 0.5) * 0.93;
	float joint_edge = fract(jointing);
	float block = px_hash(vec3(floor(jointing), bed, 16.0));
	float grain = fbm(face * vec2(3.2, 4.0) + 14.0);
	float broken_bed = smoothstep(0.38, 0.68, fbm(face * vec2(0.72, 0.45) + 57.0));
	float bedding_cut = (1.0 - smoothstep(0.035, 0.122, min(bed_edge, 1.0 - bed_edge))) * broken_bed;
	float joint_cut = 1.0 - smoothstep(0.026, mix(0.072, 0.152, grain), min(joint_edge, 1.0 - joint_edge));
	float cleft = max(bedding_cut * 0.60, joint_cut * mix(0.65, 1.0, broken_bed));
	float lip = smoothstep(0.74, 0.91, bed_edge) * (1.0 - smoothstep(0.94, 0.984, bed_edge)) * broken_bed;
	float bevel = smoothstep(0.07, 0.15, joint_edge) * (1.0 - smoothstep(0.17, 0.29, joint_edge));
	float relief = px_band(max(lip * 0.64, bevel), 5.0) * 0.24 - px_band(cleft, 5.0) * 0.48;
	float tone = 0.92 + (px_band(block * 0.65 + grain * 0.35, 7.0) - 0.5) * 0.27;
	return tone + relief * exposed;
}

float fissured_cliff_texture(vec3 q, vec2 face) {
	float warp = fbm(face * vec2(0.82, 0.76) + 71.0);
	float split = (face.x + q.y * 0.19) * 0.86 + (warp - 0.5) * 1.48;
	float edge = fract(split + 0.5) - 0.5;
	float nearby = px_hash(vec3(floor(split + 0.5), 27.0, 12.0));
	float cut = (1.0 - smoothstep(0.035, mix(0.095, 0.18, nearby), abs(edge))) * mix(0.49, 1.0, warp);
	float bevel = smoothstep(0.045, 0.10, edge) * (1.0 - smoothstep(0.13, 0.25, edge));
	float crosscut = fract((q.y + face.x * 0.28) * 0.87 + warp * 1.15);
	float spall = (1.0 - smoothstep(0.025, 0.105, abs(crosscut - 0.5))) * smoothstep(0.32, 0.67, warp);
	float facet = px_hash(vec3(floor(split), 9.0, 22.0));
	return 0.95 + (px_band(facet, 6.0) - 0.5) * 0.26
		+ px_band(bevel, 5.0) * 0.32 - px_band(max(cut, spall * 0.58), 6.0) * 0.57;
}

float layered_cliff_texture(vec3 q, vec2 face) {
	float seam = fbm(face * vec2(0.73, 1.32) + 56.0);
	float bedding = (q.y + dot(q.xz, vec2(0.19, -0.084))) * 1.83
		+ (fbm(q.xz * 0.43 + 22.0) - 0.5) * 1.30 + (seam - 0.5) * 0.50;
	float lip = fract(bedding);
	float gap = smoothstep(0.28, 0.62, seam);
	float cut = (1.0 - smoothstep(0.035, 0.16, min(lip, 1.0 - lip))) * gap;
	float rim = smoothstep(0.64, 0.83, lip) * (1.0 - smoothstep(0.90, 0.994, lip)) * gap;
	float layers = px_hash(vec3(floor(bedding), 27.0, 35.0));
	float cleave = fract((face.x + q.y * 0.43) * 0.56 + seam * 1.23);
	float split = (1.0 - smoothstep(0.025, 0.10, abs(cleave - 0.5))) * gap;
	return 0.98 + (px_band(layers, 5.0) - 0.5) * 0.21
		+ px_band(rim, 5.0) * 0.35 - px_band(max(cut, split * 0.60), 5.0) * 0.52;
}

vec3 weathered_cliff_texture(vec3 stone, vec2 face) {
	vec2 warp = vec2(fbm(face * 2.1 + 29.0), fbm(face * 2.3 + 61.0)) - 0.5;
	float rind = fbm(face * vec2(1.47, 1.95) + warp * 1.28 + 17.0);
	float fleck = fbm(face * vec2(5.1, 5.8) + 53.0);
	float broken = smoothstep(0.31, 0.63, fbm(face * 0.59 + 94.0));
	float scar = (1.0 - smoothstep(0.018, 0.078, abs(rind - 0.51))) * broken;
	float edge = smoothstep(0.52, 0.57, rind) * (1.0 - smoothstep(0.63, 0.71, rind)) * broken;
	float relief = 0.96 + (px_band(rind, 6.0) - 0.5) * 0.34
		- px_band(scar, 5.0) * 0.40 + px_band(edge, 5.0) * 0.28;
	float pitting = smoothstep(0.62, 0.82, fleck) * broken;
	float lichen = smoothstep(0.52, 0.69, rind) * smoothstep(0.56, 0.72, fleck);
	return mix(stone * (relief - 0.16 * px_band(pitting, 4.0)), vec3(0.54, 0.53, 0.43), 0.30 * px_band(lichen, 5.0));
}

vec2 cliff_reach(vec2 xz) {
	return texture(cliff_span, ((xz - span_origin) / span_step + 0.5) / span_side).rg;
}

// Blue slate in quiet faces: broad soft tones and a few long leaning cracks.
// along: metres along the face.
vec3 quiet_slate(float along, float y, float mid) {
	float tone = px_band(fbm(vec2(along * 0.28, y * 0.34) + 23.0) * 1.5 - 0.25, 4.0);
	vec3 c = mix(vec3(0.205, 0.235, 0.260), vec3(0.290, 0.330, 0.355), tone);
	c *= 0.96 + px_band(mid, 3.0) * 0.08;
	float leaf = (y + along * 0.42) * 0.55 + (fbm(vec2(along * 0.20, 3.0)) - 0.5) * 1.5 + (mid - 0.5) * 0.35;
	float broken = step(0.47, fbm(vec2(along * 0.33 + 50.0, y * 0.40 + 9.0)));
	return c * (1.0 - 0.26 * (1.0 - step(0.06, fract(leaf))) * broken);
}

// The slate under moss that hangs down from the rim.
vec3 mossy_slate(vec3 p, vec3 normal) {
	const float TEXEL = PIXEL * 1.26;
	const float TURN = 0.785398;
	vec3 q = (floor(p / TEXEL) + 0.5) * TEXEL;
	// (Nudged: a level facet has no azimuth.)
	float az = round(atan(normal.z + 0.0001, normal.x + 0.0002) / TURN) * TURN;
	float along = dot(q.xz, vec2(-sin(az), cos(az)));
	float mid = fbm(vec2(along * 0.75, q.y * 0.95) + 37.0);
	float fine = fbm(vec2(along * 2.4, q.y * 2.8) + 5.0);
	float patches = fbm(vec2(along * 0.55, q.y * 0.40) + 81.0);
	vec2 reach = cliff_reach(q.xz);
	float down = (reach.g - q.y) / max(reach.g - reach.r, 1.0);
	vec3 green = mix(vec3(0.158, 0.168, 0.110), vec3(0.297, 0.301, 0.195), px_band(fine * 0.6 + mid * 0.4, 4.0));
	float moss = step(0.36, patches * 1.15 + fine * 0.22 - down * 0.75);
	return mix(quiet_slate(along, q.y, mid), green, moss * 0.85);
}

// Loose boulders of the same slate: mossy caps, quiet flanks.
// mossy: how much more moss than the loose ones.
vec3 slate_boulder(vec3 p, vec3 normal, float mossy) {
	vec3 q = (floor(p / STONE_TEXEL) + 0.5) * STONE_TEXEL;
	float along = dot(q.xz, vec2(0.83, 0.56));
	float mid = fbm(vec2(along * 0.75, q.y * 0.95) + 37.0);
	float fine = fbm(q.xz * 1.9 + q.y * 0.7 + 5.0);
	vec3 c = quiet_slate(along, q.y, mid) * 1.22;
	float up = clamp(normal.y, 0.0, 1.0);
	c = mix(c, vec3(0.375, 0.405, 0.410) * (0.92 + px_band(mid, 4.0) * 0.16), smoothstep(0.45, 0.80, up));
	vec3 green = mix(vec3(0.186, 0.191, 0.128), vec3(0.327, 0.326, 0.217), px_band(fine, 4.0));
	return mix(c, green, step(0.80, up * 0.55 + fine * 0.75 + mossy) * 0.88);
}

// The same world coordinates shade the terrain and slabs across their join.
vec3 highland_cliff(vec3 p, vec3 normal, float wet) {
	float exposed = 1.0 - clamp(normal.y, 0.0, 1.0) * 0.74;
	vec3 base = highland_stone(p, normal, wet);
	vec3 stone = base * classic_cliff_texture(p, exposed);
	float wall = 1.0 - smoothstep(0.42, 0.86, normal.y);
	if (cliff_texture > 0 && cliff_texture < 5 && wall > 0.0) {
		const float TEXEL = PIXEL * 1.26;
		vec3 q = (floor(p / TEXEL) + 0.5) * TEXEL;
		vec2 face = vec2(dot(q.xz, vec2(0.73, 0.68)), q.y);
		vec3 variant = base;
		if (cliff_texture == 1) {
			variant *= fissured_cliff_texture(q, face);
		} else if (cliff_texture == 2) {
			variant *= layered_cliff_texture(q, face);
		} else {
			variant = weathered_cliff_texture(base, face);
			if (cliff_texture == 4) {
				// Wear interrupts the beds in patches while their direction
				// continues through the whole cliff face.
				float bed_weight = mix(0.32, 0.86, px_band(fbm(face * vec2(0.72, 0.93) + 43.0), 5.0));
				variant = mix(base, variant, 0.76) * mix(1.0, layered_cliff_texture(q, face), bed_weight);
			}
		}
		stone = mix(stone, variant, wall);
	}
	float crown = smoothstep(0.57, 0.88, normal.y);
	if (crown > 0.0) {
		// Finer weathering across upward faces, where the vertical beds
		// otherwise leave large, nearly solid patches of color.
		vec2 top = px_snap(p.xz);
		float grain_top = fbm(top * 5.2 + 28.0);
		float patina = fbm(top * 2.65 + 74.0);
		float peel = fract(dot(top, vec2(0.85, -0.49)) * 1.18 + (patina - 0.5) * 1.34);
		float broken = smoothstep(0.36, 0.70, fbm(top * 1.9 + 12.0));
		float hairline = (1.0 - smoothstep(0.028, 0.103, abs(peel - 0.5))) * broken;
		float flake = smoothstep(0.51, 0.56, peel) * (1.0 - smoothstep(0.60, 0.69, peel)) * broken;
		float wear = px_band(patina * 0.61 + grain_top * 0.39, 6.0) - 0.5;
		stone *= 1.0 + crown * (wear * 0.32 - px_band(hairline, 5.0) * 0.29 + px_band(flake, 5.0) * 0.23);
		float lichen = smoothstep(0.57, 0.76, patina) * smoothstep(0.49, 0.70, grain_top);
		stone = mix(stone, vec3(0.54, 0.53, 0.40), crown * px_band(lichen, 5.0) * 0.34);
	}
	// Grade the exposed stone midtones locally so vegetation and the
	// scene lighting retain their existing tonal range.
	float lightness = dot(stone, vec3(0.2126, 0.7152, 0.0722));
	float contrast_offset = (lightness - 0.34) * (cliff_contrast - 1.0);
	vec3 graded = max((stone + contrast_offset) * cliff_brightness, vec3(0.0));
	vec3 result = mix(stone, graded, wall);
	if (cliff_texture == 5) {
		result = mix(result, mossy_slate(p, normal), wall);
	}
	vec3 dry = result;
	// Shade gathers at the foot, the rim catches the light, and water seeps down.
	vec3 q = (floor(p / STONE_TEXEL) + 0.5) * STONE_TEXEL;
	vec2 s = cliff_reach(q.xz);
	float high = s.g - s.r;
	float big = smoothstep(1.0, 2.2, high);
	float above = q.y - s.r;
	float along = dot(q.xz, normalize(vec2(-normal.z, normal.x) + vec2(0.0001)));
	float rough = fbm(vec2(along, q.y) * 0.9 + 12.0) - 0.5;
	float rel = above / max(high, 0.5) + rough * 0.30;
	float foot_dark = 1.0 - px_band(smoothstep(-0.05, 0.62, rel), 7.0);
	result *= mix(1.0, 0.84, foot_dark * big);
	result = mix(result, result * 1.16 + vec3(0.020, 0.019, 0.014), px_band(smoothstep(0.74, 1.0, rel), 5.0) * big);
	// Broad damp patches seeping from the rim, ragged at their edges.
	float damp = smoothstep(0.42, 0.66, fbm(vec2(along * 0.42 + 8.0, q.y * 0.16 + 3.0)) + rough * 0.22);
	float run = smoothstep(0.46, 0.68, fbm(vec2(along * 1.15 + rough * 0.9, q.y * 0.20 + 3.0)));
	result = mix(result, result * vec3(0.46, 0.53, 0.53), px_band(damp * 0.75 + run * damp * 0.45, 6.0) * 0.24 * wall * big);
	float trickle = fbm(vec2(along * 1.5, q.y * 0.10 + 3.0));
	result += vec3(0.011, 0.015, 0.015) * smoothstep(0.47, 0.49, trickle) * (1.0 - smoothstep(0.49, 0.52, trickle)) * damp * wall * big;
	float rust = smoothstep(0.60, 0.75, fbm(vec2(along * 0.8 + rough * 0.8 + 40.0, q.y * 0.24 + 60.0)));
	result = mix(result, vec3(0.43, 0.20, 0.07) * (0.6 + dot(dry, vec3(0.2126, 0.7152, 0.0722)) * 1.4), px_band(rust, 6.0) * 0.15 * wall * big);
	float tide = 1.0 - smoothstep(0.75, 1.15, above + rough * 1.1);
	return mix(result, vec3(0.088, 0.094, 0.066), px_band(tide, 5.0) * 0.88 * big);
}
