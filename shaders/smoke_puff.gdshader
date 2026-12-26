shader_type spatial;
// The fires' smoke (FireLook.smoke, FireLook.blaze_smoke; picked 2026-12-21
// from rendered trials): a smoke particle as a round, lumpy puff, worked
// out per texel of the puff (the grid fixed to the quad, so it never
// crawls), shaded as a ball lit from above in flat tones, thinning from its
// edge as it ages, the column wavering (`sway`). `dither` off: it fades in
// flat see-through bands (a campfire's haze); on: solid texels thinned by
// an ordered dither, young puffs solid (`solid_young`: a burning building's
// billows). By night (`glow`) the fire lights the young puffs from below.
// The color ramp's rgb tints it, its alpha fades it; the particles' color
// (the night tint) tints it too.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/smoke_puff.gdshaderinc"
