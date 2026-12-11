# Editing ground mist and fog

Edit `mist_animation_simplified.png` directly. This is the texture used by the water,
swamp, and forest fog materials in `scenes/levels/chapter_1.tscn`.

The image is 1152 × 128 pixels: nine square 128 × 128 frames in one horizontal
row, played left to right once over each particle’s lifetime. Adjacent frames
blend smoothly; particles have staggered ages so the fog does not animate in
unison. Change each GroundFog emitter’s Lifetime in the inspector to adjust
playback duration.

Save as RGBA PNG, keeping the canvas size and frame positions. Brightness
multiplied by alpha controls fog density: black or transparent pixels disappear.
The shader applies the game’s tint and lighting, with six clean opacity levels (no dithering). Leave padding
inside every frame to avoid clipped edges. Animated procedural erosion is
set to zero so the supplied artwork drives the shape.

Godot reimports the PNG when saved. Restart the game to preview your edits.

`mist_atlas.png` is the previous four-wisp texture, retained as a backup.
`tools/build_mist_texture.gd` generates that old atlas and does not overwrite
the new animation strip.

`mist_animation.png` is preserved as the original detailed nine-frame strip.
`mist_animation_simplified.png` uses broader fog masses with smoother interiors.

# Sword hits

`hit_burst.png` is the burst where a blow lands in the prologue fight. It is
a row of square frames (9 × 9 now), played left to right at 18 fps in game
time, so the hit-stop holds the first frame. It is drawn unlit and without an
outline, and it may be see-through. When the assassin stabs the player, it is
tinted red. The swing's trail is `../characters/player_swing.png`.
