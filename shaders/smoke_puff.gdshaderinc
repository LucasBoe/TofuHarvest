// A smoke puff's look, shared by smoke_puff (a campfire's haze) and
// smoke_billow (a burning building's).

uniform vec3 lit : source_color = vec3(0.68, 0.66, 0.64);
uniform vec3 mid : source_color = vec3(0.54, 0.52, 0.51);
uniform vec3 shade : source_color = vec3(0.4, 0.38, 0.38);
uniform vec3 glow_color : source_color = vec3(0.78, 0.32, 0.1);
uniform float glow = 0.0;
// Young puffs are lit from below up to this share of their life.
uniform float glow_age = 0.3;
uniform float opacity = 0.7;
uniform float steps = 3.0;
uniform bool dither = false;
// Dithered: young puffs this much denser (solid, fog-like: only their rims
// dither), down to 1 by `solid_age` of their life.
uniform float solid_young = 1.0;
uniform float solid_age = 0.4;
uniform float texel = 0.09;
// The column wavers: puffs pushed sideways (m) by a wave going up it, more
// as they age.
uniform float sway = 0.0;
uniform float sway_speed = 1.6;
uniform float sway_freq = 1.4;

// Drawn this much farther from the eye (m) than it stands.
uniform float push = 0.0;

varying float v_size;
varying float v_alpha;
varying vec3 v_tint;
varying float v_age;
varying float v_pick;

void vertex() {
	// Billboard: keep the particle's position and scale, face the camera.
	float s = length(MODEL_MATRIX[0].xyz);
	float sw = sway * smoothstep(0.0, 0.6, INSTANCE_CUSTOM.y)
		* sin(TIME * sway_speed - MODEL_MATRIX[3].y * sway_freq + 1.3);
	vec3 at = MODEL_MATRIX[3].xyz + normalize(INV_VIEW_MATRIX[0].xyz) * sw
		- normalize(INV_VIEW_MATRIX[2].xyz) * push;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * s,
		INV_VIEW_MATRIX[1] * s,
		INV_VIEW_MATRIX[2],
		vec4(at, 1.0));
	v_size = 2.0 * abs(VERTEX.x) * s;
	v_alpha = COLOR.a;
	v_tint = COLOR.rgb;
	v_age = INSTANCE_CUSTOM.y;
	v_pick = INSTANCE_CUSTOM.z;
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float n = max(floor(v_size / texel + 0.5), 3.0);
	vec2 cell = floor(UV * n);
	vec2 c = (cell + 0.5) / n * 2.0 - 1.0;
	c.y = -c.y;
	float age = clamp(v_age, 0.0, 1.0);
	// Lumpy round: its radius wobbles round it, a little differently each puff.
	float ang = atan(c.y, c.x);
	float wob = 0.1 * sin(ang * 3.0 + v_pick * 40.0) + 0.07 * sin(ang * 5.0 + v_pick * 17.0);
	float r = length(c) / (0.9 + wob);
	if (r >= 1.0) {
		discard;
	}
	// Thicker in the middle; eaten away from the edge as it ages.
	float e = vnoise(cell * 0.45 + v_pick * 31.0);
	float dens = smoothstep(1.0, 0.45, r) * v_alpha - e * 0.45 * age;
	// A ball lit from above, in three flat tones.
	vec3 nrm = normalize(vec3(c, sqrt(max(1.0 - r * r, 0.0)) + 0.2));
	float l = dot(nrm, normalize(vec3(-0.3, 0.85, 0.45)));
	vec3 col = l > 0.45 ? lit : (l > 0.0 ? mid : shade);
	col *= v_tint;
	// By night the fire lights the young puffs' undersides.
	float young = 1.0 - smoothstep(0.0, glow_age, age);
	float under = dot(nrm, normalize(vec3(0.0, -0.9, 0.45)));
	float g = glow * step(0.3, under) * (young > 0.55 ? 1.0 : (young > 0.15 ? 0.5 : 0.0));
	col = mix(col, glow_color, g * 0.5);
	if (dither) {
		float solid = mix(solid_young, 1.0, smoothstep(0.0, solid_age, age)) * 1.3;
		if (clamp(dens, 0.0, 1.0) * opacity * solid <= bayer4(cell + floor(v_pick * 16.0))) {
			discard;
		}
		ALBEDO = col;
		ALPHA = 1.0;
	} else {
		float d = floor(clamp(dens, 0.0, 1.0) * steps + 0.5) / steps;
		if (d <= 0.0) {
			discard;
		}
		ALBEDO = col;
		ALPHA = d * opacity;
	}
}
