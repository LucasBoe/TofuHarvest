shader_type spatial;
// The churned mud over a Mireworm (mireworm.gd): drawn just over the ground
// on the terrain's own triangles, only where `churn` has it.
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
#include "res://shaders/pixel.gdshaderinc"

const int SPOTS = 16;
// x, z, radius, strength (0: none).
uniform vec4 churn[SPOTS];
// Rings running out from here (x, z), and how strongly (0..1).
uniform vec3 ripple = vec3(0.0);
uniform vec3 wet : source_color = vec3(0.13, 0.11, 0.08);
uniform vec3 lump : source_color = vec3(0.32, 0.27, 0.18);
uniform vec3 foam : source_color = vec3(0.45, 0.42, 0.3);
uniform float night = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.04;
}

void fragment() {
	vec2 p = px_snap(wpos.xz);
	vec2 cell = floor(p / PIXEL);
	float r = px_hash(vec3(cell, 1.0));
	float n = px_hash(vec3(floor(cell / 3.0), 7.0));
	float m = 0.0;
	for (int i = 0; i < SPOTS; i++) {
		if (churn[i].w > 0.0) {
			float d = distance(p, churn[i].xy) / max(churn[i].z * (0.5 + 0.5 * churn[i].w), 0.01);
			m = max(m, 1.0 - d);
		}
	}
	m += (n - 0.5) * 0.24 * step(0.001, m) + (r - 0.5) * 0.08;
	float d0 = distance(p, ripple.xy);
	float wave = fract(d0 / 1.1 - TIME * 0.7);
	float ring = step(wave, 0.1) * step(r, ripple.z * (1.0 - d0 / 3.4)) * step(d0, 3.4);
	vec3 col = wet * (0.9 + floor(n * 3.0) * 0.1);
	if (m < 0.06) {
		if (ring < 0.5) discard;
		col = mix(lump, foam, 0.4);
	} else if (m < 0.2) {
		col = lump * (0.85 + r * 0.3); // thrown-up edge
	} else if (n > 0.8) {
		col = lump * 0.8;
	} else if (ring > 0.5) {
		col = foam * 0.8;
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	EMISSION = foam * ring * 0.06 * night;
	ROUGHNESS = 1.0;
}
