shader_type spatial;
// Procedural clan buildings (BuildingGen): materials painted at the world's
// texel size from the surface coordinates (UV, y = 0 at a roof's eave) and
// surface size (UV2). Rough, hand-built and readable: round logs, reed
// thatch with ragged eaves, wattle weave, daub, turf, split shingles, hide.
// Both faces drawn: back faces stand for the dark inside of walls cut open
// while a building goes up (build_progress); finished, they are dropped (as
// if culled).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/build_progress.gdshaderinc"

uniform vec3 daub : source_color = vec3(0.60, 0.50, 0.38);
uniform vec3 planks : source_color = vec3(0.46, 0.35, 0.25);
uniform vec3 logs : source_color = vec3(0.44, 0.32, 0.22);
uniform vec3 thatch : source_color = vec3(0.68, 0.57, 0.35);
uniform vec3 shingles : source_color = vec3(0.52, 0.43, 0.33);
uniform vec3 turf : source_color = vec3(0.36, 0.40, 0.20);
uniform vec3 stone : source_color = vec3(0.52, 0.51, 0.47);
// Dressed stone (mat 22: the stone tower): pale, big blocks, bed joints.
uniform vec3 ashlar : source_color = vec3(0.6, 0.58, 0.53);
// Living rock freshly cut, and what is squared out of it (mat 23, the quarry);
// the dust on the ground there (24). The goods' own palette (icon_stone).
uniform vec3 rock : source_color = vec3(0.40, 0.405, 0.375);
uniform vec3 dust : source_color = vec3(0.375, 0.355, 0.30);
uniform vec3 timber : source_color = vec3(0.32, 0.23, 0.16);
uniform vec3 dark : source_color = vec3(0.10, 0.08, 0.07);
uniform vec3 glass : source_color = vec3(0.14, 0.12, 0.10);
uniform vec3 wattle : source_color = vec3(0.56, 0.44, 0.29);
uniform vec3 hide : source_color = vec3(0.47, 0.21, 0.19);
uniform vec3 log_end : source_color = vec3(0.70, 0.56, 0.38);
uniform vec3 cloth : source_color = vec3(0.78, 0.71, 0.56);
uniform vec3 soil : source_color = vec3(0.42, 0.31, 0.21);
uniform vec3 water : source_color = vec3(0.15, 0.2, 0.22);
uniform vec3 rope : source_color = vec3(0.3, 0.24, 0.16);
uniform vec3 metal : source_color = vec3(0.4, 0.36, 0.32);
// 0..1: windows glow warm (set with the firelight, evening / night).
uniform float glow = 0.0;
// How dark the foot of a wall or post gets (1: not at all - RoadBoards).
uniform float foot_shade = 0.62;
// Wrap lighting: walls turned away from the sun stay readable.
uniform float wrap = 0.65;
// The lake town's look (TownLook's own copy of the material; off on every
// other map): big rows of shingles and thatch, boards with gaps.
uniform bool town = false;
// How much lighter slate-tinted (bluish) shingles get there.
uniform vec2 town_shingle = vec2(0.36, 0.36); // row height, width
uniform vec2 town_thatch = vec2(0.45, 0.27);
uniform float town_moss = 0.5;
uniform float town_shaggy = 0.0; // 1: thatch hangs in strands, rows broken
// How strong the pattern within a roof is (1: full, 0: one plain colour).
// The plain colour it fades to: thatch / shingles times these.
uniform float town_contrast = 1.0;
uniform float town_brown = 1.0; // how saturated wood and shingles are (thatch: half as much off)
uniform float town_edge = 1.26;  // how bright the loose ends and ridge caps are
uniform float town_wave = 0.0;   // rows sag and climb
uniform float town_patch = 0.0;  // mended places, newer or older
uniform float town_slope = 0.0;  // bleached at the ridge, dark at the eaves
uniform float town_bands = 0.0;  // rods tied across, a ridge roll
uniform float town_thatch_mean = 0.72;
uniform float town_shingle_mean = 0.8;
uniform vec3 town_slate = vec3(1.1, 1.3, 1.28);
// Deck boards and ropes there (vertex tints stop at 1: no lightening timber).
uniform vec2 town_gap = vec2(0.06, 0.55); // between deck boards: width, brightness
// Plank walls, decks and doors, and round logs: calm (the user, 2026-12-31: "too
// much inner contrast"). Width of a plank (world units), brightness of the joint
// between two, how unlike each other they are; how strong a log's rounding is.
uniform vec3 town_plank = vec3(0.36, 0.82, 0.1);
uniform float town_log = 0.45;
uniform vec3 town_board : source_color = vec3(0.58, 0.435, 0.32);

varying float scale;
varying float up_y;
varying float model_y;
varying float build_clip;
varying float build_at;
varying float under_construction;

void vertex() {
	scale = length(MODEL_MATRIX[0].xyz);
	model_y = VERTEX.y;
	up_y = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	build_at = build_coord(VERTEX, CUSTOM1.x);
	float clip;
	VERTEX = build_vertex(VERTEX, CUSTOM0, scale, clip);
	build_clip = clip;
	under_construction = build_progress < 1.0 ? 1.0 : 0.0;
}

float h21(vec2 p) {
	return px_hash(vec3(p, 11.0));
}

// The lake town's roofs: staggered rows `rh` high of pieces about `cw` wide,
// ragged at the foot; shade only under each row, the joints barely there.
// Returns the brightness.
float town_rows(vec2 U, float rh, float cw, float vary, out vec2 piece) {
	float row = floor(U.y / rh);
	float x = U.x + (mod(row, 2.0) * 0.5 + h21(vec2(row, 9.0)) * 0.35) * cw;
	piece = vec2(floor(x / cw), row);
	float r = h21(piece);
	float f = U.y - row * rh;
	float drop = r > 0.55 ? PIXEL : 0.0;
	float k = 1.0 - vary * 0.5 + r * vary;
	if (f < drop || f > rh - PIXEL) return k * 0.56;
	if (f < drop + PIXEL) k *= 1.14;
	if (mod(x, cw) < PIXEL) k *= 0.77;
	return k;
}

void fragment() {
	if (build_cut(build_at, build_clip) || (!FRONT_FACING && under_construction < 0.5)) {
		discard;
	}
	int mat = int(COLOR.a * 32.0); // BuildingGen.MAT_SLOTS
	vec2 S = UV2 * scale;
	vec2 T = floor(UV * scale / PIXEL);       // texel ids on the surface
	vec2 U = (T + 0.5) * PIXEL;               // texel centers (world units)
	float rag = h21(vec2(T.x, 3.0));          // per-column raggedness
	vec3 col = daub;
	vec3 emit = vec3(0.0);
	if (mat == 0) {
		// Daub: blotchy mud plaster, straw flecks, splash at the foot.
		float blot = h21(floor(U / 0.3)) * 0.5 + h21(floor(U / 0.13) + 7.0) * 0.5;
		col = daub * (0.86 + blot * 0.18);
		if (h21(T + 2.0) > 0.93) col *= 1.12;
		if (U.y < 0.08 + rag * 0.05) col *= 0.8;
	} else if (mat == 1 || mat == 10) {
		// Rough planks (vertical); door = darker planks in a frame.
		float pw = 0.17;
		float id = floor(U.x / pw);
		col = planks * (0.84 + h21(vec2(id, 1.0)) * 0.24);
		col *= 0.93 + h21(vec2(id, floor(U.y / 0.35))) * 0.08;
		if (mod(U.x, pw) < PIXEL) col *= 0.55;
		if (town) {
			// (As dark as those on the whole, where every other texel was a joint.)
			id = floor(U.x / town_plank.x);
			col = planks * 0.75 * (1.0 + (h21(vec2(id, 1.0)) - 0.5) * town_plank.z);
			if (mod(U.x, town_plank.x) < PIXEL) col *= town_plank.y;
		}
		if (mat == 10) {
			col *= 0.62;
			if (U.x < PIXEL * 1.5 || U.x > S.x - PIXEL * 1.5 || U.y > S.y - PIXEL * 1.5) col = timber * 0.8;
		}
	} else if (mat == 2 || mat == 13) {
		// Round logs: vertical (2) or horizontal (13), shaded across.
		float across = mat == 2 ? U.x : U.y;
		float along = mat == 2 ? U.y : U.x;
		float lw = 0.16;
		float id = floor(across / lw);
		float t = mod(across, lw) / lw;
		col = logs * (0.9 + h21(vec2(id, 4.0)) * 0.16) * (0.7 + 0.36 * sin(t * PI));
		if (h21(vec2(id, floor(along / 0.12))) > 0.88) col *= 0.84;
		if (town) {
			vec3 plain = logs * 0.9;
			col = plain * pow(col / plain, vec3(town_log));
		}
	} else if (town && (mat == 3 || mat == 4)) {
		vec2 piece;
		vec3 plain = mat == 3 ? thatch * town_thatch_mean : shingles * town_shingle_mean;
		if (mat == 4 && COLOR.b > COLOR.r) plain *= town_slate;
		vec2 W = U;
		W.y += floor((sin(U.x * 1.9 + COLOR.r * 40.0) + sin(U.x * 0.83 + 2.0)) * 0.24 * town_wave / PIXEL + 0.5) * PIXEL;
		if (mat == 3) {
			vec2 V = W;
			V.y += (h21(vec2(T.x, 6.0)) - 0.5) * 0.4 * town_shaggy;
			float k = town_rows(V, town_thatch.x, town_thatch.y, 0.3, piece);
			k *= 1.0 - town_shaggy * 0.3 * h21(vec2(T.x, floor(U.y / 0.36)));
			col = thatch * k * (0.94 + h21(T) * 0.12);
		} else {
			col = shingles * town_rows(W, town_shingle.x, town_shingle.y, 0.32, piece);
			if (COLOR.b > COLOR.r) col *= town_slate;
		}
		// Moss in patches, more of it on thatch.
		float moss = h21(floor(piece / vec2(4.0, 2.0)) + 31.0) * 0.6 + h21(piece + 17.0) * 0.4;
		if (moss > (mat == 3 ? 0.76 : 0.88) - town_moss * 0.2) col = mix(col, turf * 1.1, (mat == 3 ? 0.16 : 0.1) + town_moss * 0.22);
		plain = mix(plain, turf * 1.1, (mat == 3 ? 0.2 : 0.1) * town_moss);
		// By ratio, so darks and lights draw in evenly (and the tonemapper's
		// steep middle does not bring the lines back).
		col = plain * pow(max(col, vec3(0.001)) / plain, vec3(town_contrast));
		// The loose ends along eaves and ridge (TownHouses._ragged): lit.
		if (S.y < 0.31) {
			col *= town_edge * mix(vec3(1.0), vec3(1.06, 0.95, 0.74), clamp((town_edge - 1.26) * 4.0, 0.0, 1.0));
		} else {
			float mend = h21(floor((piece + vec2(1.0, 0.0)) / vec2(3.0, 2.0)) + 57.0 + floor(COLOR.r * 23.0));
			if (mend > 0.72) col *= 1.0 + (mend > 0.85 ? 0.3 : -0.26) * town_patch;
			col *= mix(1.0, mix(0.55, 1.5, U.y / S.y), town_slope);
			float down = S.y - U.y; // from the ridge
			if (down < 0.4) col *= 1.0 + 0.3 * town_bands;
			if (abs(down - 0.4) < PIXEL * 0.5 || (down > 0.5 && mod(down, 0.99) < PIXEL)) col *= 1.0 - 0.42 * town_bands;
		}
	} else if (mat == 3) {
		// Reed thatch: strands down the slope, courses, ragged eave.
		if (U.y < rag * 0.15) discard;
		col = thatch * (0.8 + h21(vec2(T.x, floor(U.y / 0.4))) * 0.28);
		if (mod(U.y, 0.28) < PIXEL * 1.5) col *= 0.72;
		if (U.y < 0.12) col *= 0.85;
	} else if (mat == 4) {
		// Split shingles: big uneven staggered rows (a few texels each), each
		// shingle lighter at its lower edge, the odd mossy one.
		float rh = 0.27;
		float row = floor(U.y / rh);
		float cw = 0.2 + h21(vec2(row, 5.0)) * 0.1;
		float x = U.x + h21(vec2(row, 9.0)) * cw;
		float id = floor(x / cw);
		col = shingles * (0.78 + h21(vec2(id, row)) * 0.34);
		if (mod(U.y, rh) < PIXEL * 1.5) col *= 1.18;
		if (h21(vec2(id, row) + 31.0) > 0.9) col = mix(col, turf, 0.5);
		if (mod(U.y, rh) > rh - PIXEL || mod(x, cw) < PIXEL) col *= 0.55;
		if (U.y < rag * 0.05) discard;
	} else if (mat == 5) {
		// Turf: grassy, soil at the ragged edge.
		if (U.y < rag * 0.12) discard;
		col = turf * (0.78 + h21(T) * 0.32);
		if (h21(T + 5.0) > 0.9) col *= 1.25;
		if (U.y < 0.08 + rag * 0.08) col = mix(col, logs * 0.7, 0.5);
	} else if (mat == 6) {
		// Fieldstone: irregular staggered blocks.
		float row = floor(U.y / 0.16);
		float bw = 0.2 + h21(vec2(row, 2.0)) * 0.14;
		float x = U.x + h21(vec2(row, 8.0)) * bw;
		col = stone * (0.78 + h21(vec2(floor(x / bw), row)) * 0.32);
		if (mod(U.y, 0.16) < PIXEL || mod(x, bw) < PIXEL) col *= 0.6;
	} else if (mat == 22) {
		// Dressed stone: big calm blocks in courses, the bed joints dark, the
		// head joints faint, a little lighter or darker block to block.
		float row = floor(U.y / 0.3);
		float bw = 0.42 + h21(vec2(row, 3.0)) * 0.2;
		float x = U.x + h21(vec2(row, 9.0)) * bw;
		col = ashlar * (0.9 + h21(vec2(floor(x / bw), row)) * 0.14);
		if (mod(U.y, 0.3) < PIXEL) col *= 0.7;
		else if (mod(x, bw) < PIXEL) col *= 0.86;
	} else if (mat == 23) {
		// Cut rock, calm planes: the tops pale, the faces darker (the steps
		// show by that alone), a few flakes. Big faces have the row of wedge
		// holes the blocks were split off by, small blocks a dark lower edge.
		vec2 flake = floor((T + vec2(floor(T.y / 3.0) * 4.0, 0.0)) / vec2(9.0, 3.0));
		if (up_y > 0.6) {
			col = rock * (h21(flake) < 0.2 ? 1.2 : 1.3);
		} else {
			col = rock * (h21(flake) < 0.25 ? 0.72 : 0.82);
			if (S.x > 0.6 && S.y - U.y < 0.2 && mod(U.x, 0.36) < PIXEL) col *= 0.62;
			if (S.x < 0.6 && U.y < PIXEL) col *= 0.62;
		}
	} else if (mat == 24) {
		// Stone dust, thinning out in tufts toward its rim, chips in it.
		vec2 r = (U / S - vec2(0.5) - vec2(scale) / S) * 2.0;
		float gone = h21(T + 5.0) * 0.6 + h21(floor(T / 3.0)) * 0.4;
		if (length(r) > 0.62 + gone * 0.42) discard;
		col = dust * (0.9 + h21(floor(T / vec2(4.0, 2.0))) * 0.16);
		if (h21(T + 21.0) > 0.955) col = rock;
	} else if (mat == 7) {
		// Rough timber: grain along the length.
		col = timber * (0.84 + h21(vec2(T.x, floor(U.y / 0.25))) * 0.26);
	} else if (mat == 8) {
		col = dark;
	} else if (mat == 9) {
		// Window / opening: timber frame, glows warm in the evening.
		bool frame = U.x < PIXEL * 1.5 || U.y < PIXEL * 1.5 || U.x > S.x - PIXEL * 1.5 || U.y > S.y - PIXEL * 1.5;
		if (town && S.x < 0.45) frame = false; // (small panes, framed by beams)
		col = frame ? timber : glass;
		if (!frame) emit = vec3(1.0, 0.6, 0.24) * glow * 1.6;
	} else if (mat == 11) {
		// Wattle: woven withies over stakes.
		float rh = 0.09;
		float cw = 0.15;
		float row = floor(U.y / rh);
		float cid = floor(U.x / cw);
		bool over = mod(row + cid, 2.0) < 1.0;
		col = wattle * (over ? 1.08 : 0.76) * (0.92 + h21(vec2(cid, row)) * 0.12);
		if (mod(U.y, rh) < PIXEL) col *= 0.55;
		if (mod(U.x, cw) < PIXEL) col = timber;
	} else if (mat == 12) {
		// Hide / cloth: soft folds, frayed lower edge.
		if (U.y < rag * 0.05) discard;
		col = hide * (mod(T.x, 4.0) < 1.0 ? 0.82 : 1.0) * (0.94 + h21(T) * 0.08);
	} else if (mat == 14) {
		// Sawn log end: rings, bark rim.
		float r = length(U - S * 0.5) / max(S.x * 0.5, 0.001);
		col = r > 0.78 ? logs * 0.6 : log_end * (0.9 + 0.12 * step(0.5, fract(r * 3.0)));
	} else if (mat == 15) {
		col = vec3(1.0, 0.62, 0.22);
		emit = vec3(1.0, 0.55, 0.18) * 2.0;
	} else if (mat == 16) {
		// Canvas cloth: soft vertical folds, a few patches, frayed lower edge.
		if (U.y < rag * 0.05) discard;
		col = cloth * (mod(T.x, 5.0) < 1.0 ? 0.84 : 1.0) * (0.94 + h21(T) * 0.08);
		if (h21(floor(U / 0.22) + 3.0) > 0.86) col *= 0.86;
	} else if (mat == 17) {
		// Dug soil: clods, the odd pebble.
		float clod = h21(floor(U / 0.12)) * 0.6 + h21(T + 9.0) * 0.4;
		col = soil * (0.76 + clod * 0.36);
		if (h21(T + 21.0) > 0.95) col = stone * 0.9;
	} else if (mat == 18) {
		// Open water: dark, slow light streaks drifting across.
		col = water;
		float streak = h21(vec2(floor((U.x + TIME * 0.04) / 0.3), T.y));
		if (streak > 0.92) col = mix(water, vec3(0.52, 0.57, 0.58), 0.55);
	} else if (mat == 19) {
		// Net: rope strands every third texel, open in between.
		if (mod(T.x, 3.0) > 0.5 && mod(T.y, 3.0) > 0.5) discard;
		col = rope;
	} else if (mat == 20) {
		// Metal (bell, hoops, blades): a bright streak across.
		col = metal * (0.78 + 0.42 * step(0.72, fract(U.x * 2.3 + U.y * 0.7)));
	} else if (mat == 25) {
		// Freshly sawn wood: pale and plain, a dark line along its edge.
		col = log_end * 1.12 * (0.95 + h21(vec2(floor(U.y / 0.4), 3.0)) * 0.08);
		if (min(S.x, S.y) > PIXEL * 3.0 && (S.x < S.y ? U.x : U.y) < PIXEL) col *= 0.62;
	} else if (mat == 21) {
		// Loose board (RoadBoards; timber's color): plain - a texel pattern
		// on a board lying at a slant breaks up into a checker - a little
		// lighter and darker along its length, its ends darker.
		col = timber * (0.93 + h21(vec2(floor(U.y / 0.7), 2.0)) * 0.1);
		if (!town && (U.y < PIXEL || U.y > S.y - PIXEL)) col *= 0.72;
		if (town) {
			col = town_board * (0.9 + h21(vec2(floor(S.y * 9.0), 7.0)) * 0.2);
			// A dark gap along one edge, butt joints: whole lines, off the
			// texel grid (boards lie at any slant).
			vec2 at = UV * scale;
			float joint = mod(at.y + h21(vec2(floor(S.y * 9.0), 4.0)) * 2.6, 2.6);
			if (S.x > 0.2 && (at.x < town_gap.x || (joint < town_gap.x * 0.75 && S.y > 1.6))) col *= town_gap.y;
		}
	}
	// Contact darkening at the foot of walls and posts (near model y = 0).
	// (Not down in the quarry's pit: its rock lies open to the sky.)
	float foot = mat == 23 && model_y < 0.0 ? 1.0 : smoothstep(0.0, 0.22, model_y);
	if (mat != 18 && mat != 24) {
		col *= mix(foot_shade, 1.0, foot);
	}
	ALBEDO = col * COLOR.rgb;
	if (town && (mat <= 4 || mat == 7 || mat == 10 || mat == 13 || mat == 14 || mat == 21)) {
		ALBEDO = mix(vec3(dot(ALBEDO, vec3(0.3, 0.59, 0.11))), ALBEDO, mat == 3 ? mix(1.0, town_brown, 0.5) : town_brown);
	}
	ALBEDO *= mix(1.0, 0.72, weather_now.x * smoothstep(-0.2, 0.6, up_y));
	// Snow on roofs and everything flat, thinning toward the eaves.
	if (season.y > 0.0 && up_y > 0.3 && mat != 18) {
		float lump = h21(floor(T / vec2(5.0, 3.0)) + 71.0) * 0.5 + h21(floor(T / vec2(11.0, 6.0)) + 13.0) * 0.5;
		float edge_y = smoothstep(0.0, 0.5, U.y) * 0.25;
		if (lump * 0.75 + h21(T) * 0.08 < season.y * (0.45 + edge_y) + (up_y - 0.6) * 0.15 * smoothstep(0.0, 0.2, season.y)) {
			ALBEDO = snow_tone(0.55 + lump * 0.5, h21(T)) * (0.94 + 0.06 * h21(vec2(T.x, 1.0)));
		}
	}
	EMISSION = emit;
	if (!FRONT_FACING) {
		ALBEDO *= 0.38; // the shaded inside of a half-built wall or roof
		EMISSION = vec3(0.0);
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float d = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	// Cast shadows still darken, but never to black.
	// Sun: shadows only soften. Point lights: full distance falloff.
	float att = LIGHT_IS_DIRECTIONAL ? mix(0.45, 1.0, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += d * att * LIGHT_COLOR / PI;
}
