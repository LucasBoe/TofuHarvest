# First time player (newcomer)
Runs: 4 windowed games by real clicks, decided from pictures only, fresh saves, 4 to 7 minutes each (the lab's limit is 7): Prologue (start to the fight on the terrace), Chapter I (start to the morning after the first camp), Sandbox twice (two different maps). Code read only after the Prologue and the first Sandbox; the second Sandbox was a check of the findings.
Pictures: LAB/probes/newcomer/hA (Prologue), hB (Sandbox 1), hC (Chapter I), hD (Sandbox 2), all named P_...png. Play notes: LAB/probes/newcomer/notes.md

Short verdict: the Prologue and Chapter I carry a newcomer well. The Sandbox does not: it starts without one word, and it lets a beginner build themselves into a corner they cannot leave.

## Findings (worst first, sorted by how likely a real newcomer gives up there)

### 1. Sandbox: whoever has not built a Woodcamp before the wood runs out can never build one   [blocker]
Where: Sandbox. Seen: 2 of 2, two maps. Confidence: high
To see it: Sandbox, build Carpenter, Hut, Gatherers Hut, Farm, Bog Pit, Reedcamp (all sensible first choices), let it run at 4x or 8x. The 60 wood were gone on about the third or fourth day. Then plan a Woodcamp.
What happens / what should happen: a Woodcamp costs 6 wood, there is 0, the site shows "No wood" from then on. Its label says "Short of wood: from a Woodcamp", a circle. The fire sinks, the torches go out. In the second game the next night killed 4 of 7 people, the only carpenter among them; two days later there was still 0 wood. In the first game nobody died, but wood also stayed at 0. The game never says that this is the end. The warnings before: red numbers and a "!" at the wood count.
Cause: Woodcamp cost wood 6 (core/village/buildings.gd:90), and in the Sandbox I found no other source of wood than its woodcutters; trees felled for a site stay lying for them (core/village/timber.gd, head comment). `_short_hint` (ui/zone_ring.gd:431) does not see that the producer is the very building. Only way out I see in the code, not tried: calling off another site gives back the wood lying there. Cure: the first Woodcamp for free, or 6 wood kept back until one stands.
Evidence: hB/P_50_wc (label), hB/P_52_wood to P_57_esc; hD/P_14, P_15 (label), P_16, P_17 (3 people left), P_22, P_23

### 2. Sandbox: no word on what to do, who you are, or that the night brings creatures   [serious]
Where: Sandbox, first two minutes. Seen: 2 of 2. Confidence: high
To see it: Chronicle > Sandbox > Play.
What happens / what should happen: no goal, no greeting, no key hints, no day or clock. The lord stood half behind a tree and looked like one of the crowd. The first night came after about 70 s (partly at 4x) without a sign, with winged creatures all round. Chapter I explains them in one line ("Stingers. Stay in the light."), the Sandbox never does.
Cause: goals and hints (hud.objective, hud.hint) exist only in the story levels, none in levels/sandbox. Cure: a short first goal list (Carpenter, Woodcamp, Hut, food), or a line in the Chronicle that sends newcomers to the Prologue first.
Evidence: hB/P_02_start, P_18_hover_top, P_19_monsters

### 3. Chapter I: "Click yourself" means the right button once and the left button right after   [serious]
Where: Chapter I, first lesson "Lead your men". Seen: 1 of 1, both lines confirmed in the code. Confidence: high
To see it: Chapter I > Begin, select Harl and Odo, read "Click yourself: they follow you", left click the lord.
What happens / what should happen: the left click selects the lord, drops both men and puts the lesson back to step one, with no word on what was wrong. Only the gold half of a mouse icon a few pixels wide says that the right button is meant. The next hint, "Click yourself or Space to lead again", means the left one.
Cause: levels/chapter_1/road_home.gd:761 and :763, same words, [LMB] and [RMB]. Cure: write "Right-click yourself: they follow you".
Evidence: s31b.png (both icons enlarged), hC/P_08, P_09, P_11

### 4. An empty framed box covers the headline of the people panel   [minor]
Where: top bar, people count, Sandbox. Seen: 4 of 7 hovers, both maps; the other three lasted only about half a second. Confidence: high
To see it: hold the pointer on "4/8" for a good second.
What happens / what should happen: the panel opens, then an empty tooltip lies over "4 villagers, 4 beds free" and stays as long as the pointer does.
Cause (likely, from the code, not tried): the box is a TooltipEntry whose `_make_custom_tooltip` (ui/resource_bar.gd:106) builds a panel even for an empty text; `_opens_people` (:576) only empties the text. Cure: a plain box for the people entries.
Evidence: hB/P_04_people, P_24_panel; hD/P_04, P_19, P_20, P_21

### 5. People die and nobody says so   [minor]
Where: Sandbox 2, the night without wood. Seen: 1 of 1. Confidence: medium (pictures 6 s apart at 8x: a short shout may have been missed)
What happens / what should happen: the count fell from 7 to 3 overnight. Not told: who died, where, of what. The one line was "Our last carpenter's gone." The workshop's "Take on" is grey; its tooltip says "No master here to teach", nothing says how to get a master (that nobody comes by themselves is decided, that the player is not told is the point here).
Cause: a search of the code found a note "... is dead." only for Chapter I's war party (levels/chapter_1/road_home.gd:1113, :1132), none for villagers in the Sandbox. Cure: one line or a mark on the spot, "Silke was killed by Stingers".
Evidence: hD/P_15 (7/14), P_16 (3/14), P_17, P_18

### 6. Prologue: "Meet Barrek in the courtyard", but nothing shows where the courtyard is   [minor]
Where: Prologue, after the talk at the pond. Seen: 1 of 1. Confidence: medium
What happens / what should happen: Barrek walks off and is out of view. The path runs two ways, there is no arrow. I took the wrong one to a dead end at the wall and lost about a minute. Chapter I has the right thing for this, the arrow at the edge of the screen.
Cause: levels/prologue/prologue_flow.gd:412 sets the goal, then a walking and a camera hint, no pointer. Cure: the same arrow while Barrek is out of view.
Evidence: hA/P_15, P_19, P_20 (dead end), P_22 (found)

### 7. Chapter I: the goal stays "Wait for the fire" through the whole first night   [minor]
Where: Chapter I, first camp. Seen: 1 of 1, the code sets no other goal there. Confidence: high
What happens / what should happen: the fire burns, the Stingers come, Harl and Odo talk, and the goal still says "Wait for the fire". I did not know whether to ride to it, fight or wait.
Cause: levels/chapter_1/road_home.gd:809. Cure: "Stay in the light until morning" once it burns.
Evidence: hC/P_32, P_38, P_41

### 8. The building ring tells name and price, never what a building is for   [minor]
Where: every building ring. Seen: 2 of 2 maps. Confidence: high
What happens: Storage, Pantry, Training Camp, Forge: no word on what they do. Gatherers Hut and Pantry have the same bread icon. "Needs a mason", "Needs a smith": no word on where such a person comes from.
Cure: one short line each ("Keeps food", "Trains soldiers").
Evidence: s11.png (all nine labels of one ring)

### 9. The stock beside the hall looks like armed people   [polish]
Where: Sandbox start. Seen: 2 of 2 maps. Confidence: medium (a matter of taste)
What happens: the pile of stones reads as a knight, the goods as a troop: same size as the people, same black outline, in the middle of the crowd. I clicked the "knight" three times and got the building ring. A right click beside it made the lord carry off 5 mud without a word; the farm then showed "No mud" while he held it.
Cure: no black outline on piles, or a name on hover.
Evidence: s8.png (enlarged), hB/P_20_soldier, P_21_soldier, P_26_lord_walks

### 10. Texts that do not fit the moment   [polish]
- "Wood for the sites, none for us." with 0 wood and the site waiting for wood; 2 of 2 (levels/chapter_1/shortage_barks.gd:18). hB/P_55_dark2, hD/P_16
- Harl's panel on the road, no camp anywhere: "Right-click a training camp: he trains archers there"; "right-click to assign (Shift: all)" does not say what to assign (core/units/spearmen.gd:3211, 3217). hC/P_05
- Tools: "Building -, Clearing sites -, Per day: -" says nothing. hB/P_16_tools
- Harl asks "Camp in the clearing?" and there is one answer, "We make camp." (road_home.gd:684); the notes say "no one-answer picks". hC/P_20
- The edge arrow can lie on top of the goal's text. hC/P_18
- A villager and a spearman were both called Ilse, and both names are links. hD/P_19

## Not explained (in the order met)
1. Chronicle: which of the entries to begin with; what "Sandbox" and "free play" are. No title of the game, no settings or volume on this page (they are in the Esc menu of a running game).
2. Prologue: that a left click on the ground lets go of the lord. His portrait and the hint vanish. "Select" over him came later on, but was not there at the pond, where I stood about ten seconds until Barrek came by himself (prologue_flow.gd:285: the hint only comes once walking has been taught, which is after that talk).
3. Prologue, fight: that the lord does not strike back by himself; each enemy needs a right click.
4. Sandbox: which figure is me (Space finds him, nobody says so).
5. What day it is, how late, when night falls. I found no day count and no clock.
6. "Nothing can be built yet" beside the hall: why, and what would change it.
7. What the five small figures after the people count stand for, until one hovers them.
8. Sandbox: what Stingers are, and that fire and light keep them off.
9. That fire and torches use up the wood.
10. How more people come: a fifth, sixth ... tenth simply stood there, no word who or why.
11. How to get a mason, a smith, a second carpenter.
12. Whether the game is saved: no word, nothing in the Esc menu (autosaves are planned, so only a note).
13. What the Sandbox is about in the long run, and when it is lost. I found no end screen for it, in play or in the code.

## For the user to decide
- Should the Sandbox get a first goal list, or should the Chronicle send newcomers to the Prologue first?
- Should wood be able to run out for good at all, or is that meant as the punishment?
- Esc lets go of the lord first and opens the menu only on the second press. As a newcomer I took the first press for a broken key.

## What held up
- Ring in the Sandbox: only the Carpenter lit, all others "Too far from a carpenter's workshop". That led me to the right first building at once.
- "Survive the first night and get ten people" worked in the first Sandbox: 10 of 14 beds on the fourth or fifth day, nobody lost, without one order to a soldier.
- Red "No mud" signs over a site and "Short of mud: a Bog Pit digs it": clear, helped at once.
- Names in the people panel are links; that is how I found my spearmen.
- Chapter I: names over the men, the edge arrow, the camp with pegs, "Stingers. Stay in the light.": the best teaching in the game.
- Prologue: no stop between the courtyard and the terrace; "Talk", "Follow", "Attack" at the figures are clear. The burning city is a strong picture.
- No errors or warnings from the game in the four logs, no crash (one script error in the second Sandbox's log is from my own query).

## Not tested
- Prologue from the end of the fight on; Chapter I after the first night (the village, building there); the Settings page; loading.
- 10 minutes each were not possible: runs end at 7 minutes and slots were scarce.
- Findings 3, 5, 6 and 7 were played once only.
- Trackpad and other window sizes.
