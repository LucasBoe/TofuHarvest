# Everything of the interface that is drawn (panels, ring, lists, bars, prompts, window sizes)
Runs: 5 of my own. Splintered Bog `--beat=hill` with a window (7 min), the same without a window (4 min), Sandbox seed 4 (twice) and seed 7 without a window (3 to 4 min each, only words, places and sizes of the panels read out, at a view of 960x540). I also looked through about 70 pictures of the other testers (Prologue, Chapter I, Aremol, Sandbox, menus); where a finding rests on them it says so.
All pictures: `LAB/pics/screens/` (LAB = /private/tmp/claude-501/s/492055742324/scratchpad/lab).

## Findings (worst first, at most 10)

### 1. The training camp's panel keeps the lines of the building that was open before it   [serious]
Where: Splintered Bog and Sandbox, so probably every map. Seen: 7 of 7 changes from another building's panel to the camp (5 Bog, 2 Sandbox). Confidence: high
To see it: click the farm, then the training camp (nobody in training). The camp's panel says "Farmers 3 / 3, Fields 9 / 9, All its fields are ploughed." above its spearmen. After the pantry it says "Food 30 / 30", after the reedcamp "Reed cutters 1 / 1", after the Old Tower "Residents 8 / 8" with the button "Call the people". After the forge (Sandbox) it shows the smith's seats, "Take on", "Makes:" and "Waiting for bog ore". It still stood there after 4 seconds. What the foreign buttons do when pressed is not tested.
What happens / what should happen: wrong facts, and even a button, of another building. The camp should show only its own lines.
Cause (if found): scripts/ui/building_details.gd:160 empties `_shown`, and :205 skips the redraw when the new lines equal `_shown`. A camp with nothing to report has no lines at all, so "nothing" equals "nothing" and the old rows stay. A level's "campfire" (:259) can have no lines either (from the code, not seen). Cure (idea, one line): in show_building set `_shown` to something no building can have, or clear the rows there.
Evidence: LAB/logs/screens-hsb3*.log, lines "PANEL training_camp"; training_camp_stale.png (farm, camp after the farm, camp after the reedcamp, camp after the Old Tower, camp after the pantry); whole picture: bog/P_x_camp.png

### 2. The building ring is cut off when its peg is near an edge of the picture   [serious]
Where: every map with building. Seen: with real clicks 3 of 3 on the Sandbox (bottom, lower left, right) and once on Aremol (another tester); with the ring opened by script 5 of 5 edges on the Bog. Confidence: high
To see it: move the view until a peg is in the lowest quarter of the picture, click it.
What happens / what should happen: near the bottom the text under the ring (name, cost, "Needs a carpenter ...") is outside the picture, so one cannot read what a building costs or why it is grey; 2 to 3 buttons are cut. In the lower left corner of the Bog 7 of 12 buttons were cut or gone. At the upper left the quests' text runs across the ring. The ring should shift into the picture, or the view should move.
Cause (if found): scripts/ui/zone_ring.gd, `_follow()`: buttons, disc and text are put around the peg without any look at the picture's edges. Cure (idea, one line): keep the ring's centre at least its radius + text height away from the edges.
Evidence: ring_edges.png; LAB/logs/screens-hsb3*.log, lines "RINGT"; LAB/pics/aremol/a/P_14_ringshore.png

### 3. In Chapter II the place signs and click prompts lie on top of panels, buttons and the boss bar   [minor, but all the time]
Where: Splintered Bog, as soon as the places are known. Seen: in 8 pictures of 1 run, each kind at least twice except the two marked (once). Confidence: high
To see it: beat hill, `join all`, then look around with a panel open or during the Mireworm fight.
What happens / what should happen: "Quarry" and "Last Watch" stand in the middle of the boss bar and "Watchtower" covers the word "Mireworm"; "Last Watch" lies over "Residents" and "Call the people" in the open panel (once); "Watchtower" lies over names in the open people list (once); signs lie over the building ring; the prompt "A workshop" hides the pause and 1x buttons in the top bar when the workshop is near the upper edge.
Cause (if found): the signs, the prompts and the lord's pin are on layer 7, above all panels (layer 6). scripts/levels/splintered_bog/place_marks.gd:93 keeps the signs off the quest list, the portrait and the compass only; world_prompts.gd `_lay_out` (:218) lets a prompt go up into the top bar. Cure (idea, one line): add the boss bar and the open panel to the "taken" places, and fade signs and prompts under open panels and the top bar.
Evidence: signs.png, bossbar.png; whole pictures bog/P_x_marks2.png, bog/P_pin960.png, bog/P_t_camp.png

### 4. With many kinds of soldiers selected their portraits cover the right end of the boss bar   [minor]
Where: Splintered Bog, Mireworm fight, window 960x540 or any 16:9 size. Seen: 2 of 2. Confidence: high
To see it: select spearmen, shield-bearers, axemen and archers (several of each), Harl, Odo, Neskon and the lord, and fight the Mireworm.
What happens / what should happen: the bar's end (x up to 706) lies under the first two portraits and their counts "x5"; at the start of the fight one cannot see that the worm loses health. A wide window (2560x1080) has room enough.
Cause (if found): scripts/ui/boss_bar.gd is always 440 px wide in the middle; player_portrait.gd `_place()` grows to the left without knowing of it. Cure (idea, one line): shorten or lower the bar while the portraits reach it.
Evidence: bossbar.png (rows 1 and 2), bog/P_many2.png, bog/P_many_worm.png

### 5. Prompts over people who stand close together cover each other   [minor]
Where: Chapter I, the burning village (other testers' pictures); the Prologue's two assassins. Seen: 2 places. Confidence: high
To see it: ride to the burning village; the four villagers on the bridge.
What happens / what should happen: four times "Can help" becomes "Ca Can Can help"; one lies over the first lesson "Select Harl" (ch1-road.md, finding 1, serious there). One "Attack" lies over the other assassin's health bar (prologue.md, finding 5). Prompts should step aside for each other, as the place signs already do.
Cause (if found): scripts/level/world_prompts.gd places each prompt alone. Cure (idea, one line): one common prompt for a group, or push overlapping prompts apart.
Evidence: help_overlap.png (from LAB/pics/ch1-road/h1/P_s1.png), LAB/pics/prologue/palace/P_fight1.png

### 6. With more than about 125 people the people list runs out of the picture at the bottom   [minor]
Where: Sandbox, 960x540 view (all 16:9 windows). Seen: 2 of 2 villages, measured, not seen in a picture. Confidence: high
To see it: `npc villager 160`, then move the mouse over the people in the top bar.
What happens / what should happen: the list is 512 px high with 124 people (just fits), 662 px with 164 and 812 px with 194; the picture is 540 px high. It cannot be scrolled, so the soldiers' rows at its end are lost first. Nearly all my people were helpers; with more workplaces the limit comes earlier.
Cause (if found): scripts/ui/workplaces_panel.gd `_open()` sets the left edge only, there is no limit of height. Cure (idea, one line): with many people show the number and the first few names, or make the list wider.
Evidence: LAB/logs/screens-hsb*.log, lines "PEOPLEH"; sizes 648,23 228x812 at 194 people

### 7. Two buildings in the ring have the same picture   [minor]
Where: the building ring, all maps. Seen: 4 of 4 pictures (Sandbox, Bog, Aremol, building tests). Confidence: high
To see it: open the ring; the bread is there twice, at the upper right and at the bottom.
What happens / what should happen: gatherers and pantry can only be told apart by pointing at them.
Cause (if found): scripts/ui/zone_ring.gd, ICONS: "gatherers" and "food_storage" both use "food". Cure (idea, one line): berries or a basket for the gatherers.
Evidence: c2.png (the ring at 3x), LAB/pics/controls/sb/P_ring1.png

### 8. Some panels print "[RMB]" as plain text where all others show a small mouse   [polish]
Where: the big boat's panel (Aremol, Sandbox). Seen: 3 of 3 pictures. Confidence: high. From the code, not seen: the ox trips window and an outlaw's panel.
To see it: click a big boat.
What happens / what should happen: "[RMB] water: sail there. [RMB] a shore or a deck: land there, unload." reads like code, five lines of it.
Cause (if found): plain labels in scripts/ui/boat_details.gd:101-105, scripts/ui/trip_planner.gd:50, scripts/core/units/outlaws.gd:1569; the hints elsewhere go through HudGlyphs. Cure (idea, one line): fill these lines with HudGlyphs too.
Evidence: boat_rmb.png, LAB/pics/aremol/a/P_71_aboard.png

### 9. The lord's pin can lie on the compass   [polish]
Where: lower right corner, Splintered Bog. Seen: 2 of 2 times the lord was off to the lower right. Confidence: high
To see it: unlock the camera and move away until the lord is off to the lower right.
What happens / what should happen: the face covers the compass, both are hard to read. The place signs keep clear of the compass, the pin does not. Once the prompt "A workshop" also lay against the pin's "SPACE".
Cause (if found): scripts/level/focus_marker.gd knows only a fixed distance from the edge (INSET). Cure (idea, one line): use the same "taken" corners as place_marks.gd.
Evidence: signs.png (upper right), bog/P_ring3_right.png, bog/P_ring3_top.png

### 10. In a window below 960x540 the texts can no longer be read, and nothing stops the player from making it that small   [minor]
Where: any map at 640x480. Seen: calculated from a real picture, not photographed from the screen. Confidence: medium
To see it: drag the window's corner.
What happens / what should happen: the picture is drawn at 960x720 and shrunk to two thirds; the letters lose whole strokes. At 1280x720 and 1440x900 the strokes get uneven but stay readable (that is your decision for fractional stretching).
Cause (if found): project.godot and the scripts set no smallest window size. Cure (idea, one line): smallest window 960x540.
Evidence: stretch_emulated.png

## For the user to decide
- The five small heads in the top bar (helper, carpenter, ...) differ in two or three pixels of the hat; at normal size only the numbers can be told apart (c2.png, top). Tool pictures instead?
- The people list lies over half of the boss bar while it is open. Fine, as one opens it oneself?
- A talk goes on while the Mireworm attacks, its bubble in the middle of the fight (bog/P_worm2.png). I started the fight by console, so this may be rare in real play.

## What held up
- Window sizes 640x480, 960x540, 2560x1080 and tall 900x1200, changed while a building panel, the people list or the Esc menu was open: everything moved to its right place, nothing was lost (bog/P_joined_900.png, P_joined_2560.png, P_pin2560.png). Cutscene bars stay at the edges after a change of size; they only keep their old height.
- Top bar with a place's name, 11 goods at 1000 each and all rates: fits into 960 px. Sandbox with 5000 of each good and 194 people: fits.
- Panels of farm, reedcamp, storage, pantry, hut, Old Tower, soldiers: clean. Quest list with 2 quests and 5 steps, "Survive the night" below it: clean.
- Esc menu, settings (also with the open weather list), Chronicle with a six-line entry, wide and small (pictures of the menus tester): clean. Bars hide the HUD in the Prologue's cutscenes (pictures of the prologue tester).

## Not tested
- Pictures of the Sandbox: resource tooltips, the look of the forge, boatyard, bog pit, quarry and carpenter panels (their words were read out and are right), the ox trips window, tooltips at the right edge, very long names. My windowed Sandbox run waited 18 minutes for a slot and was dropped.
- Window sizes 1280x720, 1440x900 and 1920x1080 as real pictures; sizes during a talk; the true look of the stretched picture on the screen (finding 10 assumes hard pixels).
- Whether the prompt over the pause button (finding 3) also takes the click.
- Quests pushed aside by a tall panel together with the boss bar; the ox trips window next to the quests (story_hud.gd `_past_panel` does not know it; from the code, not seen).
