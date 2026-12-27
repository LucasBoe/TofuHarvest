// Landscape ground color, shared by the terrain and everything that has to
// blend into it seamlessly (grass fades to exactly this color at its base).
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/highland_stone.gdshaderinc"

// --- Landscape palette ---
uniform vec3 grass_low : source_color = vec3(0.29, 0.27, 0.16);
uniform vec3 grass_high : source_color = vec3(0.49, 0.46, 0.28);
uniform vec3 forest_floor : source_color = vec3(0.15, 0.17, 0.09);
uniform vec3 field_color : source_color = vec3(0.42, 0.37, 0.25);
uniform vec3 rock_color : source_color = vec3(0.42, 0.40, 0.34);
uniform vec3 dirt_color : source_color = vec3(0.47, 0.33, 0.18);
uniform vec3 mud_color : source_color = vec3(0.29, 0.23, 0.14);
uniform vec3 lush_floor : source_color = vec3(0.31, 0.38, 0.16);
uniform vec3 swamp_mud : source_color = vec3(0.17, 0.2, 0.11);
uniform vec3 swamp_water : source_color = vec3(0.17, 0.2, 0.2);
uniform float water_level = -1.7;
uniform float height_lo = -2.0;
uniform float height_hi = 6.0;
uniform bool highland = false;

// --- Vegetation masks (baked by VegetationMasks) ---
uniform sampler2D biome : filter_linear, repeat_disable;
uniform vec2 biome_origin = vec2(0.0);
uniform float biome_size = 1.0;
// Second mask: r = lush forest, g = swamp.
uniform sampler2D biome2 : filter_linear, repeat_disable;
// Cleared forests' old dark floor, fading out (r; LandGenerator.scar_at);
// g: how red the bogs and waters are with iron (VegetationMasks.paint_iron);
// b: how settled the ground is round the player's buildings (SettledGround).
uniform sampler2D scar : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D cliff_apron : filter_linear, repeat_disable, hint_default_black;
// How far toward the forest floor a scar darkens the meadow.
const float SCAR_SHADE = 0.5;

// --- Built roads (TerrainBuilder.build_road_mask) ---
// Distance to the nearest road center line / road_range, over the biome area.
uniform sampler2D road_mask : filter_linear, repeat_disable, hint_default_white;
uniform float road_range = 1.25;
uniform float road_half = 0.45;

// --- Ways worn by walking (WornGround) ---
// How worn the ground is, 0 .. 1, over its own square.
uniform sampler2D worn_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec2 worn_origin = vec2(0.0);
uniform float worn_size = 1.0;
// A road many feet have packed, and how dark the rim beside a way is.
uniform vec3 worn_packed : source_color = vec3(0.47, 0.385, 0.262);
uniform float worn_rim = 0.12;

float worn_at(vec2 xz) {
	return textureLod(worn_tex, (xz - worn_origin) / worn_size, 0.0).r;
}

// --- Tracks in the snow (SnowTracks) ---
// Per world texel, in tiles of 128: r = prints, g = how trodden.
uniform sampler2DArray tracks : filter_nearest;
uniform ivec2 tracks_first;
uniform int tracks_side = 0; // tiles a side; 0: none
uniform float tracks_old = 1.0; // ways worn before the snow, still seen

vec2 tracks_at(ivec2 t) {
	t -= tracks_first;
	if (t.x < 0 || t.y < 0 || t.x >= tracks_side * 128 || t.y >= tracks_side * 128) {
		return vec2(0.0);
	}
	ivec2 tile = t / 128;
	return texelFetch(tracks, ivec3(t - tile * 128, tile.y * tracks_side + tile.x), 0).rg;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

// 1 on the upper side of a tall cliff: the stone and shade at its foot stay below.
float cliff_upper(vec3 p) {
	vec2 s = texture(cliff_span, ((p.xz - span_origin) / span_step + 0.5) / span_side).rg;
	return smoothstep(1.0, 1.8, s.g - s.r) * smoothstep(0.50, 0.80, (p.y - s.r) / max(s.g - s.r, 0.5));
}

// Ground color and exposed bedrock coverage at a world position.
// foot: how much of the cliff's stone apron shows.
vec4 terrain_ground(vec3 world_pos, vec3 world_nrm, float foot) {
	// Everything is evaluated per texel: snapped position, flat bands, dithered
	// mask edges - no filtering, same texel size as every other object.
	vec2 xz = px_snap(world_pos.xz);
	float r = px_hash(vec3(floor(world_pos.xz / PIXEL), 7.0).xzy);
	float r2 = px_hash(vec3(floor(world_pos.xz / PIXEL), 13.0).xzy);
	float up = clamp(world_nrm.y, 0.0, 1.0);
	float n = fbm(xz * 0.12);
	float rock = 0.0;

	// --- Grass: lush in hollows, sunlit on the crests, in flat bands. ---
	float hgt = clamp((world_pos.y - height_lo) / (height_hi - height_lo), 0.0, 1.0);
	float g = px_band(hgt * 0.8 + (n - 0.5) * 0.5 + (r - 0.5) * 0.12, 5.0);
	vec3 col = mix(grass_low, grass_high, g);
	if (highland) {
		col = mix(vec3(0.26, 0.26, 0.17), vec3(0.42, 0.37, 0.25), g);
	}
	col *= 0.97 + floor(r2 * 3.0) * 0.02;
	// Layers in the meadow: moss in the damp hollows, bare soil showing
	// through in thin patches, dry grass on exposed spots - each a clump of
	// many texels, never single-pixel noise.
	float m1 = fbm(xz * 0.22 + 5.0);
	float m2 = fbm(xz * 0.45 + 71.0);
	col = mix(col, vec3(0.24, 0.31, 0.15), px_mask(m1 * (1.2 - hgt), 0.62, r) * 0.6);
	col = mix(col, vec3(0.42, 0.36, 0.22), px_mask(m2, 0.72, r) * 0.45);
	col = mix(col, grass_high * vec3(1.08, 1.0, 0.82), px_mask(m1 + hgt * 0.4, 0.95, r2) * 0.35);

	// Worn patches of bare ochre earth on the open ground.
	float worn = fbm(xz * 0.05 + 31.0) + fbm(xz * 0.3) * 0.25;
	col = mix(col, mix(dirt_color, mud_color, 0.5) * (0.9 + floor(r2 * 3.0) * 0.06), px_mask(worn, 0.88, r) * 0.5);
	col = mix(col, mix(col, mud_color, 0.3), px_mask(worn, 0.8, r2));

	vec4 b = texture(biome, (xz - biome_origin) / biome_size);
	vec3 scar_iron = texture(scar, (xz - biome_origin) / biome_size).rgb;
	float scar_v = scar_iron.r;
	float iron = scar_iron.g;
	// (Each kind of ground's own patterns are worked out only where it shows:
	// this runs for every pixel of the map.)
	// Forest floor (mostly hidden under the trees).
	// Forest floor: dark soil with leaf litter and needle-brown patches.
	float on_floor = px_mask(b.r, 0.45, r);
	float on_scar = px_mask(scar_v, 0.4, r);
	if (on_floor + on_scar > 0.0) {
		float lit = fbm(xz * 0.6 + 13.0);
		vec3 floor_col = mix(forest_floor, vec3(0.34, 0.25, 0.15), px_mask(lit, 0.6, r) * 0.6);
		floor_col = mix(floor_col, vec3(0.2, 0.26, 0.13), px_mask(fbm(xz * 0.3 + 3.0), 0.66, r2) * 0.5);
		col = mix(col, floor_col, on_floor);
		// A forest felled to its last tree, meadow now: still a shade of its
		// dark floor, in dithered patches that shrink as it fades.
		col = mix(col, floor_col, on_scar * SCAR_SHADE);
	}
	vec4 b2 = texture(biome2, (xz - biome_origin) / biome_size);
	// Lush forest floor: mossy, brighter green with leaf litter.
	col = mix(col, lush_floor * (0.92 + floor(r2 * 3.0) * 0.05), px_mask(b2.r, 0.4, r));
	// Swampland: the ground darkens toward the bog in dithered steps (a wide,
	// soft edge); pools of standing water only in the swamp's core.
	float sw = px_band(smoothstep(0.05, 0.9, b2.g + (r - 0.5) * 0.3), 4.0);
	vec3 bog_base = highland ? mix(vec3(0.21, 0.17, 0.13), vec3(0.29, 0.27, 0.17), px_band(m1, 4.0)) : swamp_mud;
	vec3 bog = bog_base * (0.9 + floor(r2 * 3.0) * 0.06);
	// Iron in the bog: rust in the mud, in patches (pools below run red).
	vec3 rust = vec3(0.235, 0.145, 0.085) * (0.88 + floor(r2 * 3.0) * 0.08);
	bog = mix(bog, rust, px_mask(iron + (m2 - 0.5) * 0.9, 0.62, r) * 0.5);
	col = mix(col, bog, sw);
	// Trampled footpaths: worn earth with tufts left at the edges.
	// Trampled yards and footpaths: bare brown earth, tufts at the edges.
	col = mix(col, vec3(0.36, 0.3, 0.22) * (0.93 + floor(r2 * 3.0) * 0.05), px_mask(b2.b, 0.5, r) * 0.85);
	// Settled ground round the player's buildings: the grass trodden short and
	// pale, then earth showing through in patches that grow together. The
	// edge wanders far in and out, so no yard is a circle.
	float home = scar_iron.b;
	if (home > 0.02) {
		float lobes = fbm(xz * 0.26 + 53.0) - 0.5;
		float bits = fbm(xz * 1.3 + 87.0) - 0.5;
		float s = home + (lobes * 1.15 + bits * 0.5) * smoothstep(0.0, 0.3, home);
		col = mix(col, mix(col, vec3(0.43, 0.375, 0.235), 0.45), px_mask(s, 0.26, r) * (1.0 - sw * 0.5));
		vec3 soil = mix(vec3(0.365, 0.29, 0.195), mud_color * 0.85, sw) * (0.93 + floor(r2 * 3.0) * 0.045);
		soil = mix(soil, soil * vec3(0.84, 0.83, 0.82), px_mask(fbm(xz * 0.7 + 19.0), 0.58, r2));
		float bare_soil = px_mask(s, 0.52, r);
		col = mix(col, soil, bare_soil * 0.85);
		// (Heather, turf and flowers below keep off it too.)
		b2.b = max(b2.b, bare_soil * 0.85);
		b.b *= 1.0 - bare_soil;
	}
	// Many small pools between the hummocks: dark water, a lighter rim.
	// Larger, calm pools with clean edges (light dither only).
	float pools = 0.0;
	float pool_edge = 0.68 - sw * 0.05 - iron * 0.04;
	float in_pool = 0.0;
	if (sw >= 0.33) {
		pools = fbm(xz * 0.5 + 17.0) + fbm(xz * 1.4) * 0.12;
		in_pool = step(pool_edge + (r - 0.5) * 0.08, pools);
		float rim = step(pool_edge - 0.03 + (r - 0.5) * 0.04, pools) * (1.0 - in_pool);
		col = mix(col, mix(mud_color * 0.75, rust * 1.25, iron), rim * 0.8);
	}
	// Still water: calm slate with a soft band of reflected sky (no speckle).
	// Reflected sky in soft bands, brighter toward the far (upper) side.
	if (in_pool > 0.0) {
		float sky = px_band(fbm(xz * 1.4 + 51.0), 3.0);
		vec3 pw = swamp_water * (0.92 + sky * 0.3);
		// Red with iron, a dull skin like oil on it here and there.
		vec3 red_water = vec3(0.245, 0.128, 0.088) * (0.82 + sky * 0.36);
		red_water = mix(red_water, vec3(0.30, 0.215, 0.175), step(0.60, fbm(xz * vec2(0.8, 1.9) + 77.0)) * 0.45);
		pw = mix(pw, red_water, px_band(iron, 6.0));
		col = mix(col, pw, in_pool);
	}
	// Golden fields: irregular clumps of stubble and soil, no straight rows.
	if (px_mask(b.g, 0.45, r) > 0.0) {
		float st = fbm(xz * 0.9 + 41.0) + fbm(xz * 2.3) * 0.3;
		vec3 fc = field_color * (0.9 + px_band(st, 3.0) * 0.14);
		fc = mix(fc, dirt_color * 0.9, px_mask(fbm(xz * 0.35 + 9.0), 0.72, r) * 0.5);
		// Weedy green creeping into the stubble.
		col = mix(fc, grass_low, px_mask(fbm(xz * 0.7 + 23.0), 0.62, r2) * 0.55);
	}
	// Wildflower speckles: one texel each - white, pink, yellow.
	float speck = step(0.88, r2) * step(0.45, n + 0.15);
	vec3 flower = r < 0.4 ? vec3(0.80, 0.78, 0.68) : (r < 0.75 ? vec3(0.62, 0.42, 0.52) : vec3(0.80, 0.66, 0.30));
	col = mix(col, flower, speck * px_mask(b.b, 0.4, r));
	// Rock outcrops and pebbly river banks.
	col = mix(col, rock_color * (0.9 + floor(r2 * 3.0) * 0.07), px_mask(b.a, 0.45, r) * 0.45);
	// Bare earth on steep slopes - dark and mossy on the river banks.
	vec3 slope_col = mix(dirt_color, mix(mud_color, forest_floor, 0.5), px_mask(b2.a, 0.3, r));
	col = mix(col, slope_col, px_mask(1.0 - up, 0.26, r) * 0.85);
	// River banks / shores: dark, damp mud-green instead of pale pebbles.
	vec3 bank = mix(swamp_mud, forest_floor, 0.5) * (0.92 + floor(r2 * 3.0) * 0.05);
	bank = mix(bank, rust, iron * 0.7);
	col = mix(col, bank, px_mask(b2.a, 0.5, r) * 0.8);
	if (highland) {
		float heather = smoothstep(0.46, 0.69, fbm(xz * 0.62 + 22.0));
		col = mix(col, vec3(0.34, 0.23, 0.17), heather * (1.0 - sw * 0.55) * (1.0 - b2.b) * 0.65);
		float dry = smoothstep(water_level + 0.35, water_level + 1.55, world_pos.y);
		float lap = fbm(xz * 1.15 + 44.0);
		float exposed = (1.0 - up) + (lap - 0.5) * 0.18;
		float face = smoothstep(0.145, 0.275, exposed) * dry;
		float slabs = b.a * smoothstep(0.54, 0.73, m2) * smoothstep(0.018, 0.15, exposed) * 0.53;
		vec2 stone_xz = (floor(xz / STONE_TEXEL) + 0.5) * STONE_TEXEL;
		float apron = texture(cliff_apron, (stone_xz - biome_origin) / biome_size).r * foot;
		float scree = px_band(smoothstep(0.24, 0.91, apron + (lap - 0.5) * 0.47), 5.0) * dry;
		scree *= mix(0.43, 0.74, smoothstep(0.04, 0.24, exposed));
		col *= 1.0 - 0.58 * px_band(smoothstep(0.25, 0.95, apron + (lap - 0.5) * 0.3), 5.0);
		rock = max(max(face, slabs), scree) * (1.0 - b2.a * 0.7) * (1.0 - b2.b);
		// Soil and heather stay on the benches, with a warmer moss edge
		// where grass gives way to exposed stone.
		float turf = b.a * smoothstep(0.29, 0.68, lap) * (1.0 - face);
		float lip = smoothstep(0.065, 0.15, exposed) * (1.0 - smoothstep(0.15, 0.255, exposed));
		float moss = lip * dry * smoothstep(0.28, 0.64, lap);
		vec3 turf_color = mix(vec3(0.21, 0.24, 0.13), vec3(0.39, 0.37, 0.20), px_band(lap, 4.0));
		col = mix(col, turf_color, max(turf * 0.59, moss * 0.85) * (1.0 - b2.b) * (1.0 - sw * 0.5));
		if (rock > 0.01) {
			col = mix(col, highland_cliff(world_pos, world_nrm, 0.025 + b2.g * 0.10), rock);
		}
	}
	// --- Seasons ---
	float shade_l = dot(col, vec3(0.3, 0.59, 0.11));
	float ways = 1.0; // how much of the worn ways shows (under snow: trodden ones)
	float land_part = 1.0 - max(in_pool, rock);
	if (season.x > 0.0) {
		vec3 dry_c = mix(vec3(1.18, 0.98, 0.52), vec3(1.33, 0.88, 0.50), px_band(m1, 4.0));
		col = mix(col, dry_c * shade_l * 1.04, season.x * land_part * 0.50);
		// Fallen leaves under the trees and spilling out of the forest.
		float litter = max(b.r, b2.r * 0.9) * 0.75 + (fbm(xz * 0.8 + 90.0) - 0.5) * 0.9;
		vec3 leaf = r2 < 0.45 ? vec3(0.39, 0.25, 0.12) : (r2 < 0.8 ? vec3(0.34, 0.18, 0.10) : vec3(0.43, 0.33, 0.16));
		col = mix(col, leaf, px_mask(litter, 0.36, r) * step(r2 * 0.8, season.x) * land_part * 0.5);
	}
	if (season.z > 0.0) {
		vec3 fresh = mix(vec3(0.92, 1.12, 0.45), vec3(0.80, 1.15, 0.50), px_band(m1, 4.0));
		col = mix(col, fresh * shade_l * 1.06, season.z * land_part * (1.0 - px_mask(b.g, 0.45, r)) * 0.68);
		float bloom = px_mask(fbm(xz * 0.33 + 140.0), 0.60, r) * step(0.86, px_hash(vec3(floor(xz / PIXEL), 29.0)));
		vec3 petal = m2 > 0.5 ? vec3(0.84, 0.82, 0.74) : vec3(0.80, 0.68, 0.26);
		col = mix(col, petal, bloom * season.z * land_part * (1.0 - sw) * step(b.r, 0.4));
	}
	if (season.y > 0.0) {
		float hold = fbm(xz * 0.33 + 200.0) * 0.6 + fbm(xz * 1.1 + 60.0) * 0.4;
		float need = hold + (r - 0.5) * 0.10 + smoothstep(0.12, 0.5, 1.0 - up) * 0.9 + b.r * 0.12 + sw * 0.10;
		float snow = step(need, 0.26 * smoothstep(0.0, 0.2, season.y) + season.y * 0.62) * (1.0 - in_pool);
		col = mix(col, snow_tone(clamp((fbm(xz * 0.25 + 9.0) - 0.5) * 1.6 + 0.72 - b.r * 0.35, 0.0, 1.0), r2), snow);
		rock *= 1.0 - snow;
		if (tracks_side > 0) {
			ivec2 tt = ivec2(floor(xz / PIXEL));
			vec2 tr = tracks_at(tt);
			float trod = max(tr.g, smoothstep(0.12, 0.6, worn_at(xz)) * tracks_old * 0.95);
			// Trodden: packed and grey, then dirty, then down to the earth.
			float g = trod + (fbm(xz * 2.4 + 19.0) - 0.5) * 0.5 * smoothstep(0.04, 0.3, trod);
			ways = 1.0 - snow * (1.0 - px_mask(g, 0.62, r));
			vec3 packed_snow = col * vec3(0.68, 0.71, 0.75);
			vec3 slush = mix(packed_snow, vec3(0.33, 0.28, 0.22), 0.6) * (0.95 + floor(r2 * 3.0) * 0.04);
			vec3 bare_earth = mix(vec3(0.30, 0.235, 0.155), mud_color * 0.9, sw) * (0.94 + floor(r2 * 3.0) * 0.05);
			vec3 way = mix(col, packed_snow, px_mask(g, 0.20, r));
			way = mix(way, slush, px_mask(g, 0.46, r));
			way = mix(way, bare_earth, px_mask(g, 0.62, r));
			// Prints: in blue shade, breaking up as they fill in; a lit rim below.
			float deep = step(0.10 + r * 0.42, tr.r);
			float over = step(0.45, tracks_at(tt - ivec2(0, 1)).r) * (1.0 - deep) * step(tr.r, 0.1);
			way *= mix(vec3(1.0), mix(vec3(0.72, 0.78, 0.86), vec3(0.38, 0.45, 0.58), tr.r), deep * (1.0 - 0.6 * px_mask(g, 0.46, r)));
			way *= 1.0 + 0.10 * over * (1.0 - px_mask(g, 0.24, r));
			col = mix(col, way, snow);
		}
		// Ice on the still pools, from their rims inward.
		float ice = in_pool * step(pools - pool_edge, season.y * 0.22);
		col = mix(col, vec3(0.40, 0.47, 0.52) * (0.9 + px_band(fbm(xz * 1.4 + 51.0), 3.0) * 0.25), ice);
	}
	// Ways people walk a lot, in stages: the grass trodden flat, a bare earth
	// path with tufts left in it, a packed village road. Each edge wanders in
	// broad lobes and frays in small ones.
	float wv = worn_at(xz) * ways;
	if (wv > 0.02) {
		float broad = fbm(xz * 0.55 + 7.0) - 0.5;
		float fray = fbm(xz * 2.4 + 19.0) - 0.5;
		float w = wv + (broad * 0.45 + fray * 0.40) * smoothstep(0.02, 0.35, wv) * (1.0 - 0.5 * wv);
		float wet = sw;
		float open = 1.0 - in_pool;
		// Trodden flat: paler, a little yellow.
		col = mix(col, mix(col, vec3(0.46, 0.41, 0.25), 0.40), px_mask(w, 0.15, r) * open * (1.0 - wet * 0.6));
		// The way lies a little deeper than the grass: a dark, ragged rim.
		float bare = px_mask(w, 0.32, r) * open;
		col *= 1.0 - worn_rim * px_mask(w, 0.25, r2) * (1.0 - bare) * open;
		// Bare earth, darker where it is damp.
		vec3 earth = mix(vec3(0.385, 0.30, 0.195), mud_color * 0.95, wet) * (0.94 + floor(r2 * 3.0) * 0.04);
		col = mix(col, earth, bare);
		// Packed by many feet: lighter, with darker hollows and pebbles.
		vec3 packed = mix(worn_packed, mud_color * 1.25, wet) * (0.92 + px_band(fbm(xz * 0.8 + 61.0), 3.0) * 0.12);
		packed = mix(packed, earth * 1.05, px_mask(fbm(xz * 0.5 + 83.0), 0.66, r2) * 0.6);
		packed = mix(packed, rock_color * 1.2, step(0.965, r2) * 0.6);
		col = mix(col, packed, px_mask(w, 0.52, r) * open);
		rock *= 1.0 - bare;
	}
	// Old roads: one slim footpath worn into the ground, its edge wandering
	// in and out, the grass beside it trampled thin in patches.
	float rd = texture(road_mask, (xz - biome_origin) / biome_size).r * road_range;
	if (rd < road_range * 0.98) {
		float edge = road_half * (1.0 + (fbm(xz * 0.9 + 3.0) - 0.5) * 0.5);
		float ragged = (fbm(xz * 2.6 + 11.0) - 0.5) * 0.5;
		float verge = 1.0 - rd / (edge * 3.0) + (fbm(xz * 1.8 + 29.0) - 0.5) * 0.7;
		col = mix(col, mix(col, vec3(0.36, 0.3, 0.22), 0.45), px_mask(verge, 0.45, r));
		vec3 road = vec3(0.44, 0.36, 0.25) * (0.94 + px_band(fbm(xz * 0.8 + 61.0), 3.0) * 0.1);
		road = mix(road, mud_color * 1.1, px_mask(fbm(xz * 0.45 + 17.0), 0.68, r2) * 0.5); // darker damp stretches
		road = mix(road, rock_color * 1.15, step(0.95, r2) * 0.6); // pebbles
		float track = px_mask(1.0 - rd / edge + ragged * 0.4, 0.0, r);
		col = mix(col, road, track);
		rock *= 1.0 - track;
	}
	// --- Rain: the ground soaks dark, puddles stand in flat places. ---
	if (weather_now.x > 0.0) {
		float pud = fbm(xz * 0.62 + 310.0) + (fbm(xz * 2.1 + 40.0) - 0.5) * 0.18 + max(worn_at(xz), b2.b) * 0.08;
		float puddle = step(0.745 - weather_now.x * 0.10 + (r - 0.5) * 0.02, pud) * step(0.985, up) * step(0.5, weather_now.x) * (1.0 - in_pool) * (1.0 - step(0.3, rock));
		col *= mix(vec3(1.0), vec3(0.68, 0.70, 0.73), weather_now.x);
		vec3 stand = vec3(0.17, 0.20, 0.225) * (0.92 + px_band(fbm(xz * 1.4 + 51.0), 3.0) * 0.3);
		col = mix(col, stand, puddle * 0.85);
		float hit = rain_rings(xz, TIME, weather_now.y) * max(puddle, in_pool);
		// On bare ground only a fleck where a drop bursts.
		float burst = step(0.9975, px_hash(vec3(floor(xz / PIXEL), floor(TIME * 9.0)))) * weather_now.y * 0.35;
		col = mix(col, vec3(0.46, 0.52, 0.56), max(hit * 0.55, burst));
	}
	// Mud band at the water line.
	float above_mud = step(water_level + 0.25 + r * 0.15, world_pos.y);
	col = mix(col, mix(mud_color * 0.8, rust, iron * 0.7), 1.0 - above_mud);

	return vec4(col, rock * above_mud);
}

vec4 terrain_surface(vec3 world_pos, vec3 world_nrm) {
	return terrain_ground(world_pos, world_nrm, 1.0 - cliff_upper(world_pos));
}
