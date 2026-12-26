# What is drawn in the world (looks)
Runs: 12 windowed picture runs of my own (Splintered Bog 1, Aremol 1, Chapter I 3, Prologue 1, Sandbox seed 4 five times, seed 9 once), plus the pictures other testers had taken. Every run: `python3 LAB/lab.py --who looks --windowed --probe LAB/probes/looks/cam.gd ...` with LOOKS_PLAN / LOOKS_OUT set; one line per run in LAB/probes/looks/r.sh.

## Findings (worst first, at most 10)

### 1. Chapter I: the smoke over the outlaws' camp is drawn as bare grey squares, and at night a glowing orange square lies over their fire   [serious]
Where: Chapter I on the map every player gets (seed 60094), the camp at (89.6, 38.5), the goal of the first task. Seen: 2 of 2 sessions in which the land behind the camp was in sight (my run ch1_c: all 8 such pictures, day and night, single squares clearest in 007, 012, 013 and 015, close to the camp they merge into a blocky column; the ch1-road tester on another map: 4 of 4). Confidence: high.
To see it: Chapter I, bring the lord to about (75.6, 16.5) behind the camp and look along the smoke; for the orange square stand in front of the camp, about (95.6, 54.5), at midnight. Or: `LOOKS_PLAN=camp LOOKS_OUT=<folder> python3 LAB/lab.py --who looks --windowed --scene chapter_1 --time 120 --probe LAB/probes/looks/cam.gd`
What happens: see-through squares of 2.2 m, all the same size, drift over grass and trees. At night a flat orange square of about 3 m with hard edges covers the middle fire (7 of 7 night pictures). Should be: soft puffs that grow as they rise, and a soft glow.
Second fault: the trail is meant as a landmark ("it shows above land nobody has seen yet"), but over unseen land it is hidden, cut off sharply at the fog's edge by day; by night a faint rest shows near the camp. With the camera right on it and the camp not yet seen: nothing in 8 of 8 pictures (LAB/pics/looks/ch1_a/000-007).
Cause (from the code): smoke_plume.gd `_mat` still takes the old bare square (CentralFire._particle_mat: no picture, no `billboard_keep_scale`, so the scale curve does nothing; vegetation.gd:1229 sets that flag). The fires got round puffs on 21 Dec (fire_look.gd, smoke_puff.gdshader), the trail was left behind. Hidden: fog_of_war_shade.gd draws with the same top priority and wins in spite of the plume's sorting_offset. Cure: use smoke_puff.gdshader for trail, wisp and glow, and draw them after the fog of war.
Evidence: LAB/pics/looks/F_smoke_squares.png (four views enlarged), LAB/pics/looks/ch1_c/, LAB/pics/ch1-road/squares.png

### 2. At nightfall and at dawn it gets darker than at midnight, then lighter again   [minor]
Where: every map with a day. Seen: 3 of 3 maps, dusk and dawn. Confidence: high.
To see it: away from any fire, watch the clock pass 0.74 to 0.79 (dusk) or 0.22 to 0.25 (dawn). Console: set the time to 0.76, then to 0.0.
What happens: the picture's brightness (0 to 1) on open land: Aremol 0.19 at noon, 0.006 at dusk, 0.045 at midnight; Splintered Bog 0.19 / 0.013 / 0.062; Sandbox 0.24 / 0.025 / 0.053. In the bog and on the lake that is a black screen with a few mushrooms. On the game's own clock it lasts about 8 s at dusk and 6 s at dawn (1x). In Chapter I the first night attack comes at 0.76 (docs/chapter_1_transcript.md:759), in the darkest moment. Should be: light falling evenly into the night.
Cause: day_night_cycle.gd:118-131. At sun height 0 the sun has 20 % of its strength and shines flat along the ground, the moon only 6 %. Cure: let the moon come up earlier (night from h = 0.15 instead of 0.05), or a little more ambient light between -0.2 and 0.1.
Evidence: LAB/pics/looks/F_dusk.png (left Aremol, right the Bog; noon, 0.76, midnight); numbers: LAB/probes/looks/sb_sweep.txt

### 3. Candle stands lose their pole: three candles hang in the air   [minor]
Where: Prologue, library dais and terrace (left edge). Seen: every picture of both places, 2 sessions. Confidence: high.
To see it: walk into the library, look at the two stands by the rune circle: the right one has a pole, the left one has none. On the terrace two bunches float at the left edge, one over the burning city.
What happens: only the candles and the black foot are drawn. It depends on where the stand falls on the pixel grid, so while the camera turns or zooms, poles come and go.
Cause: scripts/level/props/reading_desks.gd:85, the pole is 0.035 m in radius = 7 cm wide, one drawn pixel is 9 cm. Cure: radius 0.05 or more. Other parts as thin, not looked at: bookcases.gd:90, gothic_portal.gd:186 and 198, bench.gd:39, lamp_posts.gd:50, brazier.gd:78, notice_board.gd:50.
Evidence: LAB/pics/looks/F_candles.png

### 4. The high banks on Aremol turn solid black in full daylight   [minor]
Where: Aremol (its own seed 4417), all islands and shores with a high bank, on the side away from the sun; noon. Seen: every island in 2 of 2 views, also in the aremol tester's pictures. Confidence: high.
To see it: Aremol, noon, look at the islands round the pirate yard.
What happens: the slope runs from brown into a smooth black patch without any texture (two thirds to nearly all of its pixels under 12 of 255). The Bog's cliffs in the same light keep their stone (mean 53). 
Cause (guess): the steep land gets only the ambient light and no rock pattern as the Bog's cliffs do. Cure: use the cliff or a clay pattern on steep land there, or lift its shade.
Evidence: LAB/pics/looks/F_aremol_banks.png

### 5. In the snow seasons the ice on lakes ends in a regular saw   [minor, it is a promo feature]
Where: any map with open water, from "First snow" to "Thaw". Seen: 3 of 3 seasons in the Sandbox (the lake right behind the clan hall), softer in the Bog. Confidence: high.
To see it: Sandbox seed 4, season slider to "Deep winter", look at the lake behind the hall.
What happens: teeth of about 1 m along the ice, and straight-cut pale blocks on it. Should be: a soft, uneven edge.
Cause: water.gdshader:164 `step(depth, reach)`: `depth` is a vertex colour, so the edge follows the water mesh's triangles. Cure: smooth or finer depth, or more noise in `reach` than the mesh step.
Evidence: LAB/pics/looks/F_ice_saw.png

### 6. In the Bog's deep winter the whole swamp floor stays bare and brown   [polish, promo feature]
Where: Splintered Bog, swamp basin (42, 61). Seen: 3 of 3 views. Confidence: high that it is so, unsure whether it is wanted.
What happens: boards, stones and ice carry snow, the ground between them has none and ends in a hard edge against the white land. The Sandbox's swamp does get snow.
Cause: terrain_color.gdshaderinc:223, snow is multiplied by (1 - in_pool), and in the Bog nearly the whole basin counts as pool. Line 247 should lay ice there, but reaches only the pools' rims.
Evidence: LAB/pics/looks/F_winter_bog.png

### 7. Turn the camera on the terrace and the burning city is gone: flat dark blue   [minor]
Where: Prologue, terrace, camera turned to the left by 90 degrees (Q / E or right-drag, both are free there). Seen: 1 of 1. Confidence: medium.
What happens: nothing is painted on that side, the terrace stands before an even blue-violet with sparks.
Cause: vista.gd: the city is one picture standing square to the default view. Cure: hold the turn on the terrace within some 40 degrees, or a red sky colour as background.
Evidence: LAB/pics/looks/F_terrace_void.png

### 8. The forge can end up tight against the clan's open stock heaps   [polish]
Where: Sandbox seed 4, forge in the clan hall's neighbourhood. Seen: 1 of 2 maps (seed 9: stands free). Confidence: low (my script ordered it at the game's default spot in the cell; I did not measure whether they really overlap).
What happens: logs, sacks and stones stand against chimney and roof, the forge can hardly be made out.
Evidence: LAB/pics/looks/F_forge_in_heaps.png

## For the user to decide
- Trees on unseen ground stand pitch black in front of seen, sunlit land, at every edge of the fog of war. In the Sandbox (seed 4) such black trees cover half of the clan hall on the very first screen. LAB/pics/looks/F_fog_black_trees.png
- The back wall of a half-built farm is pitch black inside at noon. A darker inside is intended (building.gdshader:302), it just comes out black. LAB/pics/looks/F_farm_black_wall.png

## What held up
- Flickering: I froze time, moved the camera by 1 and 3 pixels and compared: Bog 18 places, Aremol 16, Prologue 16, 12 kinds of building. Nothing in the world changes (what differs is only the lord's marker on the screen's edge). No seams, no fighting faces.
- All 14 zoom steps and 8 camera turns at home on the Bog and on Aremol: clean.
- Seasons and weathers in the Sandbox (all season steps by day and night; all weathers by day in summer and winter, near and far; by night all in summer, most in winter) and four seasons over the whole Bog: apart from 5 and 6 fine.
- Hut, farm, storage, carpenter, forge, quarry, boatyard, training camp, food storage, reed camp, woodcutters' camp, gatherers: going up, finished from four sides, half and badly damaged: whole, nothing floats.
- Sandbox seed 4: 14 zoom steps, 8 turns, noon and night over the whole map; Badgehorn, Miregrub and Stingers by day and night: clean (small pictures only).
- Spearmen, archers, shield-bearers, axemen, the lord on his horse: whole sprites, facing where they walk.
- No shader error in any log. At the end of a run 2 to 9 "Texture leaked" lines, harmless.

## Not tested
- The lord turning black in thick forest by day: seen once by the ch1-road tester (LAB/pics/ch1-road/h1/P_f3.png). I tried twice, but the story held the camera elsewhere, so both measurements are worthless. Open.
- Chapter I as a whole (tour, burning village, fires).
- Palisades, towers, houses of the town: going up and damaged. Burnt-out buildings anywhere.
- Fog and wind on winter nights; seasons on Aremol; the fog of war's edge anywhere but in the Sandbox.
- Shadows jumping while the clock runs (I froze time for the flicker test). Moving water and fire were only seen in stills.
- The ox cart, the battering ram, boats under sail.
