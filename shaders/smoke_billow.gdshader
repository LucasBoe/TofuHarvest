shader_type spatial;
// A burning building's smoke (FireLook.blaze_smoke): smoke_puff's puffs, all
// solid texels, which write their depth. Drawn before any flames, so a fire
// behind the smoke is hidden by it and one in front burns over it - texel by
// texel, however the fires stand. `push` keeps its own flames in front.
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/smoke_puff.gdshaderinc"
