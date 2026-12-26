# Speed
Runs: 5 plans, one at a time, 01:41–01:46 (Aremol; Sandbox seed 4, young and with 44 people; Splintered Bog in `--sandbox`; Chapter I; prologue). Window 1920x1080 on top, no frame limit, M1 Pro, 120 Hz.

**Read the numbers with care.** The Mac was not quiet: a Spotify helper took about 1.6 cores the whole time (the user's, left alone) and about 14 headless multiplayer games of another session took 10–17 % of a core each. Single numbers are probably too high; comparisons within one run are sound. Each map was measured in one run. "Scripts" = all `_process` together, "draw" = the drawing step on the processor. "Mean / p99" in ms a frame. Budget: 8.3 ms (120 Hz), 16.7 ms (60 Hz).

## Findings (worst first, at most 10)

### 1. Laying a road freezes the game for about 0.8 seconds   [serious]
Where: Sandbox seed 4, young village. Seen: 2 of 2 roads. Confidence: high
To see it: Sandbox, take the road tool, lay a short road (3–4 pieces) while the camera moves.
What happens / what should happen: the call itself took 747 and 785 ms (frames of 769 and 807 ms), for roads of 4 and 3 edges. It should not be felt (under 16 ms).
Cause (from the code; the parts were not timed one by one): `scripts/core/land/land.gd:1316 road_click` and `:1355 build_road` rebuild things for the WHOLE map on each road: road mesh, props, grass, villagers' paths, the lord's paths, palisade clearing.
Cure (idea): rebuild only the cells the new road touches, or spread grass and props over the next frames.
Evidence: `LAB/logs/speed-sandbox-sandbox-014157-14351.log`, lines "road 1 laid", "road 2 laid".

### 2. The first evening freezes the picture for 0.7–1.4 seconds   [serious]
Where: Chapter I, Splintered Bog, Sandbox, Aremol. Seen: 4 of 4 maps (worst frame 1446, 896, 832, 748 ms; Chapter I had two more, 524 and 360, Aremol one more, 730). Confidence: high that it happens, low on the cause
To see it: start any map, press 8x, watch the first dusk.
What happens / what should happen: one or two long still frames as night falls; scripts take only 7–10 ms in the ones logged singly, the rest is drawing. Chapter I had another of 499 ms at the first near view by night. Dusk should be smooth.
Cause: not proven. It fits shaders being compiled the first time a new kind of light is on: `scripts/core/village/central_fire.gd:237-238` switches the fire's shadow light on in the evening. A second evening in the same run was not measured.
Cure (idea): switch the night lights and shadows on once behind the loading picture.
Evidence: the four logs, lines "night falling at 8x".

### 3. A town of 44 runs at only about 36–50 frames a second by day   [serious]
Where: Sandbox seed 4, 44 people, 19 buildings, 1x. Seen: 1 run, all 6 views. Confidence: medium (disturbed machine)
To see it: Sandbox with 40+ people and about 20 buildings, by day, at any zoom.
What happens / what should happen: mean 20–28 ms, 86–100 % of frames over 16.7 ms, single frames of 50–70 ms. The same map young: 12–18 ms. At night, with people at home, the same town: 10–18 ms.
Cause: scripts 9.0 ms a frame, of which `villagers.gd:1966 _process` 4.0 ms (about ten steps for each person every frame) and `build_spots.gd` 3.1 ms (finding 5); the rest is drawing (670–1950 draw calls). Single script frames of 29–42 ms: cause not found.
Cure (idea): update people outside the view less often.
Evidence: sandbox log, lines "town day" and "PROFILE town day".

### 4. A fight of 30 against 30 runs at 22–40 frames a second, worst by night   [serious]
Where: Sandbox seed 4. Seen: 1 fight by day, 1 by night. Confidence: medium
To see it: `skirmish` test fight with 30 on each side, by day and after dark.
What happens / what should happen: day 24–26 ms (p99 71–91), 27 ms at 8x; night 35–46 ms (p99 81–393). Budget 16.7.
Cause: by night scripts took 26 ms in the profile: `core/units/night_fight.gd:87 _process` 9.2 ms (its `_warm` sets four shader values for every fighter, every frame), monsters 4.6, spearmen 3.8, outlaws 3.4. By day 11.8 ms: villagers 4.1, outlaws 2.2, spearmen 1.3. From the code: target choice compares every man with every foe and with every comrade (`spearmen.gd:1835 _foe_for`, `:1852 _gone_for`, `outlaws.gd:952 _nearest`).
Cure (idea): refresh the firelight on soldiers a few times a second instead of every frame; keep the chosen foe for a moment.
Evidence: sandbox log, lines "fight 30:30" and "PROFILE fight".

### 5. For the first minute or more the game spends 3 ms of every frame looking for building spots   [serious]
Where: Aremol, Sandbox, Splintered Bog, Chapter I. Seen: 4 of 4 maps. Confidence: high
To see it: start a map and measure the frame while doing nothing.
What happens / what should happen: `build_spots.gd` costs 3.0–3.3 ms a frame, over a third of the 8.3 ms budget and two thirds of all scripts in the young Sandbox (3.0 of 4.5 ms). Sandbox: 177 of 207 done after 47 s. Splintered Bog: 100 of 447 after 20 s. Chapter I: 62 of 458 after 21 s, where it is 3.0 of 4.8 ms of scripts; at that pace it goes on for minutes.
Cause: `scripts/core/village/build_spots.gd:49 BUDGET_MS := 3.0`, used by `:408 _process` in every frame, whatever the frame has already cost.
Cure (idea): 1 ms a frame, or search only near the view and when a building is about to be placed.
Evidence: "PROFILE" lines and the "[pegs a/b]" counts in the logs.

### 6. Choosing and setting down a building jerks   [serious]
Where: Sandbox seed 4. Seen: 17 of 17 orders. Confidence: high for the calls, medium for the frame times
To see it: Sandbox, click building spots and order buildings one after another.
What happens / what should happen: working out which buildings fit a spot (`zones.options_at`, needed for the ring) took up to 191 ms, planning the site (`zones.plan`) 26 ms on average and up to 112 ms. Frames of 92–222 ms at each order; my probe asked for the spot in the same frame, so a player's frame is probably shorter. The finished building costs one frame of 26–87 ms (first carpenter 455, fishers 191).
Cause (from the code): `scripts/core/village/zones.gd:404`, `:501`; both plan steps for trees and grass (`core/land/vegetation.gd:295`, `core/land/grass.gd:125`) go through `instance_fader.gd:56 scan`, which reads every plant of each patch the site touches.
Cure (idea): keep the plant positions in a grid by cell instead of reading them back each time.
Evidence: sandbox log, lines "BUILD", "ordered", "finished".

### 7. Loading takes 9–17 seconds, then the first picture stands still for 2–3 more   [minor]
Where: Aremol 14.7 s + 2.9 s, Sandbox 9.1 s + 2.6 s, Splintered Bog 16.8 s + 3.2 s, Chapter I 13.5 s + 2.3 s, prologue 13.8 s + 1.8 s (from the start of the program to the map, then the first frame). Seen: 5 of 5 maps. Confidence: medium (busy machine, first start in a fresh home folder, so perhaps no shader cache)
To see it: start a map and count.
What happens / what should happen: after loading, one frame of 1.8–3.2 s, nearly all drawing, then one more of 0.2–0.4 s in Sandbox, Chapter I and on the Bog. A second load in the same run took 11.0 s (Aremol), 13.4 s (Bog) and 16.0 s (Chapter I), nearly all of it as one still frame, but the first picture then only 0.32–0.35 s.
Cause: probably shaders being compiled and meshes sent to the graphics chip at first sight; not proven.
Cure (idea): draw the map once behind the loading picture.
Evidence: "LOAD" and first "HITCH" lines in the logs.

### 8. The widest zoom misses 60 frames a second by day on every map but the prologue   [minor]
Where: Aremol 20–22 ms (1130–1240 draw calls), young Sandbox 18 ms, town 25–26 ms (up to 1950), Splintered Bog 21 ms moving (855), Chapter I 23 ms moving (1014). Seen: 4 of 4 maps. Confidence: medium
To see it: zoom out fully by day.
What happens / what should happen: near and middle zoom cost 12–17 ms on the same maps (young, by day). The first look at the widest zoom also stops once: 556 ms on the Bog, 309 ms in Chapter I, 126 ms in the Sandbox.
Cause: the number of draw calls; which objects make them was not counted.
Cure (idea): leave out small props at the two widest steps.
Evidence: "widest" lines in the logs.

### 9. At 8x some work runs 8 times as often without need   [minor]
Where: Sandbox town. Seen: 1 run. Confidence: medium
To see it: open the woodcutters' panel in a town and switch to 8x.
What happens / what should happen: with the panel open scripts rose from 10.6 to 17.1 ms (frame 35 ms); at 8x without a panel they were 13.4 ms (frame 26 ms). Panels only need refreshing a few times in a REAL second.
Cause: `scripts/ui/building_details.gd:22 REFRESH := 0.25` and `npc_details.gd` count down in game time, so about 32 refreshes a second at 8x. The same for `villagers.gd:6127 _meetings` (every pair of people, 2.6 ms a run with 44 people).
Cure (idea): count real time in the panels; give `_meetings` a lower limit in real time.
Evidence: sandbox log, lines "panel open: woodcamp", "town day 8x", "JOB".

### 10. First-time jerks of about 0.1 seconds   [polish]
Where: Sandbox. Seen: once each. Confidence: medium
First villager selected 116 ms (the second under 25), first building selected 80 ms, road tool taken out 77 ms, all in the drawing step. For the villager, `pixel_view.gd _white()` converts his picture pixel by pixel the first time (from the code). Cure (idea): do it while loading.

## For the user to decide
- Which target counts: 60 or 120 frames a second? On this busy machine only the prologue came near 120 (4–15 ms); every other map was over 8.3 ms in every measured view by day, young maps at near and middle zoom at about 12–17 ms.

## What held up
- The prologue is quick: garden 4–13 ms, library 6–15 ms a frame, scripts 1–3 ms. Only single jerks of 50–200 ms, mostly when the zoom changed for the first time.
- Memory: 402 MB on Aremol, 351–385 MB in the Sandbox (a whole town and two fights added 34 MB), 435–447 MB on Splintered Bog, 382 MB in Chapter I; video memory 72–122 MB. No growth and no orphan nodes after a second load of Aremol, Splintered Bog and Chapter I.
- No script error in any run.
- Tree felled: 2.7 ms. Tree search within 30 m: under 4 ms. Fog of war upload 0.04 ms, worn ways 0.1 ms, a path across the town 0.85 ms: none of these is a problem.
- Night at near and middle zoom is no slower than day in the Sandbox town (10–14 ms).

## Not tested
- The prologue's terrace: the run reached its time limit while it was loading.
- A quiet machine, a second run of each map, and a second evening in the same run.
- Splintered Bog and Aremol with 40+ people.
- Boats, rams, wrecked buildings and big fires in numbers. Real mouse input (building and roads were called from a script).

Logs, all in `LAB/logs/`: `speed-map-aremol-014107-13594.log`, `speed-sandbox-sandbox-014157-14351.log`, `speed-map-splintered_bog-014321-15559.log`, `speed-map-chapter_1-014417-16380.log`, and the newest `speed-prologue-*.log`. Measuring script: `LAB/probes/speed/speed.gd`, started by `runs.sh` beside it (it used a project copy, `LAB/tmp-speed`, now deleted: the lab's own copy limits the game to 3 worker threads, mine did not).
