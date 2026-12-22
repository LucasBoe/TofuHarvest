shader_type spatial;
// Autumn trees of hand-built levels (AutumnTree): leaf cards cut out of the
// world's leaf atlas (TreeCards) and recolored through an autumn ramp by the
// atlas' own tones, lit as one round volume (the cards carry the crown's
// spherical normals) in flat bands. Vertex color: r = the card's hue (0
// orange .. 1 red), g = how green it still is (shrubs), alpha = MeshKit
// material (MAT_BARK: bark, else leaves). On bark: r = shade, g = pale
// (0 brown .. 1 bone white), b > 0.75 = red sap (a carved face's tears),
// b 0.25 .. 0.75 = birch: dark marks across the bark.
// On leaves: b > 0.5 = crimson instead of the autumn ramp.
// X-ray as the stone (level_stone.gdshader): crowns between the camera and
// the player open up around him.
render_mode cull_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D atlas : filter_nearest;
uniform sampler2D painted_art : source_color, filter_nearest, repeat_disable;
uniform bool is_painted = false;
uniform vec3 deep : source_color = vec3(0.34, 0.09, 0.06);
uniform vec3 red : source_color = vec3(0.66, 0.18, 0.08);
uniform vec3 orange : source_color = vec3(0.85, 0.37, 0.11);
uniform vec3 gold : source_color = vec3(0.95, 0.58, 0.2);
uniform vec3 bark : source_color = vec3(0.17, 0.13, 0.11);
uniform vec3 pale_bark : source_color = vec3(0.74, 0.72, 0.66);
uniform vec3 sap : source_color = vec3(0.5, 0.05, 0.04);
// Crimson crowns (leaf color b > 0.5: an elder tree): deep .. blood .. bright.
uniform vec3 crimson_deep : source_color = vec3(0.3, 0.03, 0.04);
uniform vec3 crimson : source_color = vec3(0.62, 0.05, 0.06);
uniform vec3 crimson_light : source_color = vec3(0.86, 0.15, 0.1);
uniform vec3 green_deep : source_color = vec3(0.09, 0.15, 0.07);
uniform vec3 green : source_color = vec3(0.22, 0.33, 0.13);
uniform vec3 green_light : source_color = vec3(0.42, 0.5, 0.2);
uniform float wrap = 0.3;
uniform float sway = 0.035;

uniform vec3 focus = vec3(0.0, -1000.0, 0.0);
uniform vec3 view_back = vec3(0.0, 0.0, 1.0);
uniform float cut_radius = 2.4;
// Cutaway (per instance, CutawayZones): ivy on a hall the player is inside.
#ifdef LEVEL_FADE_CUTAWAY
instance uniform float cutaway = 0.0;
#else
const float cutaway = 0.0;
#endif

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!is_painted && int(COLOR.a * 16.0) != 6) {
		// Leaves stir: whole texels at a time, slowly.
		float s = sin(TIME * 0.9 + world_pos.x * 0.6 + world_pos.z * 0.4);
		VERTEX.x += round(s * sway / PIXEL) * PIXEL;
	}
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	bool is_bark = int(COLOR.a * 16.0) == 6; // MeshKit.MAT_BARK / MAT_SLOTS
	if (dot(INV_VIEW_MATRIX[2].xyz, view_back) > 0.999) {
		if (cutaway > 0.0 && bayer4(PX_ANCHOR) < cutaway) {
			discard;
		}
		vec3 fv = (VIEW_MATRIX * vec4(focus, 1.0)).xyz;
		if (VERTEX.z > fv.z + 0.8 && world_pos.y > focus.y - 0.45) {
			float d = length(VERTEX.xy - fv.xy) / cut_radius;
			if (d < 1.0 && (d < 0.55 || bayer4(PX_ANCHOR) > (d - 0.55) / 0.45)) {
				discard;
			}
		}
	}
	if (is_painted) {
		vec4 paint = texture(painted_art, UV);
		if (paint.a < 0.5) {
			discard;
		}
		ALBEDO = paint.rgb;
	} else if (is_bark) {
		vec2 T = floor(UV / PIXEL);
		float n = px_hash(vec3(T.x, floor(T.y / 3.0), 5.0));
		vec3 b = mix(bark, pale_bark, COLOR.g);
		ALBEDO = b * (0.75 + n * 0.4) * (mod(T.x, 3.0) < 1.0 ? 0.8 : 1.0) * COLOR.r;
		if (COLOR.b > 0.25 && COLOR.b < 0.75
				&& px_hash(vec3(floor(T.x / 3.0), T.y, 9.0)) > 0.8) ALBEDO = bark * 0.55;
		if (COLOR.b > 0.75) ALBEDO = sap;
	} else {
		vec4 t = texture(atlas, UV);
		if (t.a < 0.5) {
			discard;
		}
		// The atlas' tone (its greens) drives the ramp: dark -> deep red,
		// mid -> red / orange by the card's hue, light -> gold.
		float tone = clamp((dot(t.rgb, vec3(0.3, 0.59, 0.11)) - 0.08) / 0.42, 0.0, 1.0);
		vec3 mid = mix(orange, red, COLOR.r);
		vec3 c = tone < 0.38 ? deep : (tone < 0.8 ? mid : mix(gold, orange, COLOR.r * 0.6));
		if (t.a < 0.95) c = mix(c, gold, 0.25); // the atlas' painted top leaves
		vec3 g = tone < 0.38 ? green_deep : (tone < 0.8 ? green : green_light);
		if (COLOR.b > 0.5) c = tone < 0.38 ? crimson_deep : (tone < 0.8 ? crimson : crimson_light);
		ALBEDO = mix(c, g, COLOR.g);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT) * (1.0 - wrap) + wrap, 0.0, 1.0);
	float b = ndl > 0.7 ? 1.0 : (ndl > 0.42 ? 0.68 : 0.4);
	DIFFUSE_LIGHT += b * ATTENUATION * LIGHT_COLOR / PI;
}
