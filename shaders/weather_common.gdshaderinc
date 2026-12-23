// What the unshaded weather passes share: the day's brightness and the glow
// of the fires near the view (Weather._near_lights).
uniform float light = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec4 fires[6];
uniform vec3 fire_colors[6];

// Where it gathers: marsh and forest, houses, leafy trees (weather_ground.gd).
uniform bool ground_on = false;
uniform sampler2D ground_tex : filter_linear, repeat_disable; // r houses, g leafy trees
uniform sampler2D forest_tex : filter_linear_mipmap, repeat_disable; // r
uniform sampler2D marsh_tex : filter_linear_mipmap, repeat_disable; // g
uniform vec3 ground_area = vec3(0.0, 0.0, 1.0); // origin, size

vec3 weather_ground(vec2 xz) {
	if (!ground_on) {
		return vec3(0.0, 0.0, 1.0);
	}
	vec2 uv = (xz - ground_area.xy) / ground_area.z;
	float wild = max(textureLod(forest_tex, uv, 2.5).r, textureLod(marsh_tex, uv, 2.5).g);
	return vec3(wild, textureLod(ground_tex, uv, 0.0).rg);
}

vec3 weather_glow(vec3 at) {
	vec3 g = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		float d = clamp(1.0 - distance(at, fires[i].xyz) / max(fires[i].w, 0.01), 0.0, 1.0);
		g += fire_colors[i] * d * d;
	}
	return g;
}
