shader_type spatial;
// Sun shafts slanting through the trees. Each shaft is a fan of soft rays
// (built by WorldMap._shaft_mesh): VERTEX.x = position across the fan,
// VERTEX.y = distance up along the ray toward the sun. The fan turns around
// the sun direction to face the camera, so it always shows its full width.
// Soft, added on top; `amount` comes from the day cycle
// (morning / evening light).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform float seed = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.88, 0.66);
uniform float amount = 0.0;
// Direction toward the sun (world space), set by the day cycle.
uniform vec3 sun_dir = vec3(0.6, 0.5, 0.6);
uniform float brightness = 0.45;
// Fade out over this distance (world units) in front of terrain and trees,
// so the flat rays never cut through geometry with a hard edge.
uniform float soft_distance = 4.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// Zoom (set by WorldMap.set_shaft_zoom): 0 fully zoomed in .. 1 overview.
uniform float zoom = 1.0;
// Zoom fade: gone at zoom `zoom_fade.x` and below, full from `zoom_fade.y`.
uniform vec2 zoom_fade = vec2(0.1, 0.8);
// Opacity when looking straight down; full again at a pitch of 50 degrees.
uniform float top_opacity = 0.5;

varying float ray_rnd;
varying vec3 v_view;
varying float v_top;

void vertex() {
	vec3 axis = normalize(sun_dir);
	// Orthographic camera: same view direction everywhere.
	vec3 view = normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 side = cross(axis, view);
	side = length(side) < 1e-3 ? vec3(1.0, 0.0, 0.0) : normalize(side);
	vec3 wp = MODEL_MATRIX[3].xyz + (side * VERTEX.x + axis * VERTEX.y);
	v_view = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(v_view, 1.0);
	ray_rnd = COLOR.r;
	// view.y = sine of the camera pitch (1 = straight down).
	v_top = mix(1.0, top_opacity, smoothstep(0.77, 1.0, view.y));
}

void fragment() {
	// UV.x: 0 at the ground .. 1 at the ray's top; UV.y across the ray.
	float across = 1.0 - abs(UV.y - 0.5) * 2.0;
	float core = across * across * (3.0 - 2.0 * across);
	// Fades in above the ground, long soft fade toward the sky.
	float along = smoothstep(0.0, 0.1, UV.x) * pow(1.0 - UV.x, 1.6);
	// Slow flicker per ray (leaves moving in front of the sun).
	float flick = 0.7 + 0.3 * sin(TIME * (0.25 + ray_rnd * 0.35) + ray_rnd * 40.0 + seed);
	float strength = (0.5 + 0.5 * ray_rnd) * flick;
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	float soft = clamp((v_view.z - vp.z / vp.w) / soft_distance, 0.0, 1.0);
	ALBEDO = color * core * along * strength * amount * brightness * soft
			* smoothstep(zoom_fade.x, zoom_fade.y, zoom) * v_top;
}
