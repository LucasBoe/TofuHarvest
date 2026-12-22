shader_type spatial;
// The Mireworm (scripts/core/units/mireworm.gd): a tube bent along `spine`,
// with a head of jaw petals and teeth at its end and spikes down its back.
// One mesh, one draw. Painted at the world's texel size from the body's own
// surface (not from the world: the pattern must move with it).
render_mode cull_disabled, specular_disabled;
#include "res://shaders/pixel.gdshaderinc"

const int POINTS = 12;
// Along the body, tail to head: xyz (world), w its thickness (radius).
uniform vec4 spine[POINTS];
// Across its bend (horizontal): what keeps the rings from twisting.
uniform vec3 side = vec3(1.0, 0.0, 0.0);
// Jaws: 0 shut .. 1 wide open.
uniform float mouth = 0.0;
// The body's length (map units, for the texels).
uniform float body_len = 6.0;
// The mud's height where it comes out: coated up to a ragged line over it.
uniform float mud_y = -100.0;
uniform float flash = 0.0;
uniform float night = 0.0;
// 0 slick (blotches), 1 plates, 2 soft rings with veins.
uniform int look = 0;
uniform vec3 back_color : source_color = vec3(0.2, 0.2, 0.15);
uniform vec3 belly_color : source_color = vec3(0.5, 0.44, 0.32);
uniform vec3 mark_color : source_color = vec3(0.35, 0.36, 0.16);
// The Stinger's coral, its wings' cream, its eyes' yellow, its darkest blue.
uniform vec3 flesh_color : source_color = vec3(0.851, 0.341, 0.388);
uniform vec3 maw_color : source_color = vec3(0.6, 0.12, 0.15);
uniform vec3 horn_color : source_color = vec3(0.933, 0.765, 0.604);
uniform vec3 spot_color : source_color = vec3(0.984, 0.949, 0.212);
uniform vec3 joint_color : source_color = vec3(0.133, 0.125, 0.204);
uniform vec3 tooth_color : source_color = vec3(0.95, 0.95, 0.95);
uniform vec3 mud : source_color = vec3(0.17, 0.135, 0.09);
uniform float ring_len = 0.45;
uniform float ring_relief = 0.08;

varying vec2 surf; // along, around (map units)
varying float belly; // -1 back .. 1 belly
varying vec3 wpos;
varying float neck; // along the tube, 0 .. 1
varying flat int kind; // 0 hide, 1 flesh, 2 tooth, 3 spike

vec4 at_spine(float t, out vec3 dir) {
	float f = clamp(t, 0.0, 1.0) * float(POINTS - 1);
	int i = int(min(floor(f), float(POINTS - 2)));
	float u = f - float(i);
	vec4 b = spine[i];
	vec4 c = spine[i + 1];
	vec4 a = i > 0 ? spine[i - 1] : b * 2.0 - c;
	vec4 d = i < POINTS - 2 ? spine[i + 2] : c * 2.0 - b;
	vec4 p = 0.5 * (2.0 * b + (c - a) * u + (2.0 * a - 5.0 * b + 4.0 * c - d) * u * u
		+ (3.0 * b - a - 3.0 * c + d) * u * u * u);
	dir = normalize(0.5 * ((c - a) + 2.0 * (2.0 * a - 5.0 * b + 4.0 * c - d) * u
		+ 3.0 * (3.0 * b - a - 3.0 * c + d) * u * u).xyz + vec3(0.0, 1e-4, 0.0));
	return p;
}

void vertex() {
	int part = int(UV2.x + 0.5); // 0 tube, 1 jaw petal, 2 spike
	kind = int(COLOR.r * 4.0 + 0.5);
	if (part == 2) kind = 3;
	neck = part == 0 ? UV.x : 0.0;
	float ang = UV2.y * TAU;
	vec3 T;
	vec4 p = at_spine(part == 1 ? 1.0 : UV.x, T);
	vec3 N = normalize(cross(side, T));
	vec3 B = cross(T, N);
	vec3 out_dir = N * cos(ang) + B * sin(ang);
	vec3 along_ring = -N * sin(ang) + B * cos(ang);
	belly = cos(ang);
	if (part == 0) {
		float along = UV.x * body_len;
		float bulge = abs(sin(along / ring_len * PI));
		float r = p.w * (1.0 + ring_relief * (bulge - 0.5) * 2.0);
		VERTEX = p.xyz + out_dir * r;
		NORMAL = normalize(out_dir - T * cos(along / ring_len * PI) * sign(sin(along / ring_len * PI)) * ring_relief * 2.0);
		surf = vec2(along, ang * p.w);
	} else if (part == 1) {
		// Hinged at the rim of the neck, turning out as it opens.
		float th = mix(-0.5, 0.95, mouth);
		float c = cos(th);
		float s = sin(th);
		vec2 q = vec2(VERTEX.x * c + VERTEX.y * s, -VERTEX.x * s + VERTEX.y * c);
		vec2 n = vec2(NORMAL.x * c + NORMAL.y * s, -NORMAL.x * s + NORMAL.y * c);
		VERTEX = p.xyz + (out_dir * (0.86 + q.x) + T * (q.y - 0.05) + along_ring * VERTEX.z) * p.w;
		NORMAL = normalize(out_dir * n.x + T * n.y + along_ring * NORMAL.z);
		surf = UV * p.w;
	} else {
		VERTEX = p.xyz + (out_dir * (0.92 + VERTEX.x) + T * VERTEX.y + along_ring * VERTEX.z) * p.w;
		NORMAL = normalize(out_dir * NORMAL.x + T * NORMAL.y + along_ring * NORMAL.z);
		surf = vec2(UV.x * body_len, VERTEX.x);
	}
	wpos = VERTEX;
}

void fragment() {
	vec2 C = floor(surf / PIXEL);
	float r = px_hash(vec3(C, 5.0));
	float r2 = px_hash(vec3(floor(C / 2.0), 9.0));
	vec3 col;
	float spot = 0.0;
	if (kind == 3) {
		col = horn_color * (0.84 + r * 0.2);
	} else if (kind == 2) {
		col = tooth_color * (0.82 + r * 0.22);
	} else if (kind == 1) {
		// The maw: deep red, purple folds, darker down the throat.
		col = maw_color * (0.7 + floor(r2 * 3.0) * 0.15);
		if (mod(C.y, 4.0) < 1.0) col = mix(col, joint_color, 0.5);
	} else {
		float ring = surf.x / ring_len;
		float f = fract(ring);
		float id = floor(ring);
		// Back to belly in dithered steps.
		float b = px_band(smoothstep(0.05, 0.85, belly + (r - 0.5) * 0.35), 4.0);
		col = mix(back_color, belly_color, b);
		col *= 0.9 + floor(r2 * 3.0) * 0.08;
		if (look == 0) {
			// Blotches down the flanks, slick skin between fine rings.
			float blot = px_hash(vec3(floor(C / vec2(3.0, 4.0)), 3.0));
			if (blot > 0.6 && b < 0.6) col = mix(col, mark_color, 0.75);
			if (f < 0.16) col = mix(col, joint_color, 0.55);
		} else if (look == 1) {
			// Plates over each other: a lit lip, a dark joint under it.
			float nick = px_hash(vec3(floor(C.y / 2.0), id, 4.0)) * 0.12;
			if (f < 0.2 + nick) col = mix(col, b < 0.7 ? mark_color : joint_color, 0.85);
			else if (f > 0.8 - nick && b < 0.7) col = flesh_color * (0.8 + r * 0.12);
			float patchy = px_hash(vec3(floor(C / 3.0), 21.0)) * 0.6 + r * 0.4;
			if (patchy > 0.5 + (belly + 1.0) * 0.5) col = mark_color * (0.8 + r * 0.4);
		} else {
			// Soft rings, darker folds, veins.
			float fold = px_band(sin(f * PI), 4.0);
			col = mix(mark_color, col, 0.25 + 0.75 * fold);
			if (fold > 0.9 && b < 0.6 && r2 > 0.35) col = flesh_color * (0.78 + r * 0.12);
			float vein = abs(sin(surf.y * 5.0 + sin(surf.x * 3.1) * 1.4));
			if (vein < 0.14 && f > 0.15) col = mix(col, mark_color, 0.6);
		}
	}
	if (kind == 0 && neck > 0.86 && neck < 0.93) {
		// A ring of yellow spots behind the jaws, as bright as Stinger eyes.
		float turn = acos(clamp(belly, -1.0, 1.0)) / PI;
		if (abs(turn - 0.45) < 0.055 || abs(turn - 0.72) < 0.055) spot = 1.0;
		if (spot > 0.5) col = spot_color;
	}
	// Mud off the bog, running down it.
	float wet = wpos.y - mud_y - px_hash(vec3(C.y, 1.0, 2.0)) * 0.55 - 0.15;
	if (wet < 0.0) col = mix(col, mud * (0.85 + r * 0.25), 0.85);
	else if (wet < 0.4 && r2 > 0.6) col = mix(col, mud, 0.7);
	ALBEDO = mix(col, vec3(1.0, 0.97, 0.9), flash);
	EMISSION = vec3(1.0, 0.95, 0.85) * flash * 0.5;
	if (kind == 1) EMISSION += maw_color * 0.12 * night;
	EMISSION += spot_color * spot * 0.7 * night;
	if (kind == 2) EMISSION += tooth_color * 0.10 * night;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 1.0;
}

void light() {
	// Half-lambert in flat bands, and a hard wet glint.
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float d = mix(ndl, px_band(ndl, 5.0), 0.7);
	DIFFUSE_LIGHT += d * d * 0.88 * ATTENUATION * LIGHT_COLOR / PI;
	float g = dot(NORMAL, normalize(LIGHT + VIEW));
	if (kind != 2) DIFFUSE_LIGHT += step(0.965, g) * 0.55 * ATTENUATION * LIGHT_COLOR / PI;
}
