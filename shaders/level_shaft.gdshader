shader_type spatial;
// The evening light breaking in through a window (PrologueMood): rays from
// the glass along the light to where they land, each a strip turned about
// its own line to face the camera (wider as it travels), added on
// top in fine steps - brightest at the window, fading as they travel and
// softly where they meet floors and walls, each brightening and dimming in
// its own slow time (clouds passing the low sun).
// UV: x along the ray (0 at the glass, 1 where it lands), y across (0..1);
// UV2: x its width at the glass (m), y its own random; COLOR.r its share,
// g how far along it fades in (0: at once, at the glass; a hand-placed
// shaft's rays come from high up), b how much it keeps its strength along.
// The mesh is in world space (at the origin).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.74, 0.42);
// The mood fades it in and out (0: off).
uniform float strength = 0.0;
// The way the light travels (world).
uniform vec3 travel = vec3(-0.35, -0.5, 0.79);
// Steps of brightness.
uniform float steps = 32.0;
// It fades out over this distance (m) in front of what it meets.
uniform float soft_distance = 1.4;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	vec3 axis = normalize(travel);
	// Orthographic camera: the same view direction everywhere.
	vec3 view = normalize(INV_VIEW_MATRIX[2].xyz);
	vec3 side = cross(axis, view);
	side = length(side) < 1e-3 ? vec3(1.0, 0.0, 0.0) : normalize(side);
	VERTEX += side * (UV.y - 0.5) * UV2.x * mix(1.0, 1.7, UV.x);
}

void fragment() {
	float across = 1.0 - abs(UV.y - 0.5) * 2.0;
	// Soft both sides: light thinning into the dusty air.
	float core = pow(across * across * (3.0 - 2.0 * across), 1.4);
	float along = smoothstep(0.0, max(COLOR.g, 0.04), UV.x) * mix(1.0, 0.4, UV.x * (1.0 - COLOR.b));
	float r = UV2.y;
	float flick = 0.5 + 0.5 * sin(TIME * (0.1 + r * 0.18) + r * 40.0);
	float wave = 0.85 + 0.15 * sin(UV.x * 14.0 - TIME * 0.5 + r * 9.0);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	float soft = clamp((VERTEX.z - vp.z / vp.w) / soft_distance, 0.0, 1.0);
	float a = strength * COLOR.r * core * along * mix(0.35, 1.0, flick) * wave * soft;
	a = floor(a * steps + 0.5) / steps;
	ALBEDO = color;
	ALPHA = clamp(a, 0.0, 1.0);
}
