# Chapter I, first half: the road to the village (journey, wagon, homecoming)
Runs: 2 windowed games by real clicks, 9 story starts in them (new starts were loaded inside the running game). Seed 4 played from the very start to the workshop being laid out; seeds 4, 5, 7, 11 started from the journey, `travellers` or `homecoming`. Game time was sped up between the scenes.

No dead end and no script error of the game came up in this half on the ways I tried. (Two "SCRIPT ERROR ... 'steps'" lines in my log are my own test calls.)
Note: a normal player always gets seed 60094. The task asked for several seeds, and I did not get to play that one.

## Findings (worst first, at most 10)
### 1. The first instruction at the burning village, "[LMB] Select Harl", cannot be read: a "Can help" tag is drawn on top of it   [serious]
Where: burning village, right after Hedda's "Help us with the fires!". Seen: 2 of 2 tries where the lesson was due (seed 4 played through: "Select Bram"; seed 5 from `--beat=homecoming`: "Select Harl"). Confidence: high
To see it: `--scene chapter_1 -- --seed=5 --beat=homecoming`, Space (selects the lord), ride to the fire, click through Hedda's two lines.
What happens / what should happen: every helper gets a "Can help" tag, also the one the tutorial points at, at nearly the same height. Only the mouse picture and the last letters of the name stay visible. The tags of people standing in a row cover each other too (up to 5 overlaps at once, seeds 4, 5, 11).
Cause: road_home.gd `_helper_marks` puts HELP_TAG (HELP_LIFT 1.9) over everyone not yet at a fire, while `_fire_lesson` points at one of them (FIGURE_LIFT 1.7). Cure: no "Can help" tag on the one the lesson points at (or none until the lesson is over), and one tag for a group standing close.
Evidence: LAB/pics/ch1-road/canhelp.png (enlarged), h1/P_i3.png, h1/P_s1.png

### 2. Harl calls for the camp from the other end of the map when he was left behind, and the view goes black   [minor]
Where: the journey, at the camp's clearing. Seen: 1 try (seed 7); the lord was set down shortly before the clearing by a test call, then rode the last stretch by clicks. Confidence: medium, the cause is plain in the code
To see it: lead the men, then select Harl and Odo and right-click the ground near the start (they stay). Ride on alone to the clearing.
What happens / what should happen: Harl, 97 m away, asks "It's getting dark. Camp in the clearing?". The view jumps toward him: a black screen, his line at the top edge, the lord's answer in the bottom left corner. Your rule is that the two speak only when they are with the lord. At the wagon and in the village this is handled well.
Cause: road_home.gd:683, 685, 695 and 1005 let Harl and Odo speak without asking whether they are with him (`_with_lord` / `_say`). Cure: a line for the lord alone, or have them come along as at the muster ("Wait for us, my lord!").
Evidence: LAB/pics/ch1-road/h1/P_u1.png; positions Harl (37.8, -88.2), lord (60.6, 5.9)

### 3. The reed and wood the village is given for the rebuild disappear again within about two seconds   [minor]
Where: as "Rebuild the workshop and woodcamp" begins. Seen: 2 of 2 times this point was reached (seeds 4 and 11), 1 reed each time. Confidence: high for the loss, medium for how much it can hurt
What happens / what should happen: the story tops the stock up to what the rebuild costs. It only raises the number, no goods are laid down. The storage's own check finds fewer goods than counted and takes the difference off again.
Effect: with a normal stock only the 1 reed is lost. From the code, not seen: a village short of wood or reed by then (days lost, the big fire burns about 8 wood a day) would lose the whole top-up that is meant to save it.
Cause: road_home.gd:1939 `eco.add(res, short)` puts nothing in a pile or storage; storage.gd `_check_count` corrects it. Cure: lay the goods down through Storage, which counts and stores together.
Evidence: log "WARNING: Stock count off: 16 reed counted, 15 there - count corrected" (LAB/logs/ch1-road-play-005034-5092.log, lines 250 and 421)

### 4. The arrow to the travellers lies on top of the goal "Help the travellers"   [polish]
Where: on the road to the wagon. Seen: 1 time (seed 4), when the wagon lay to the upper left. Confidence: medium
What happens / what should happen: the small marker at the view's edge is drawn through the goal's letters in the top left corner; it should keep clear of the goal list.
Cause: probably the view band the markers keep to leaves out the top bar but not the goals (not traced to the line).
Evidence: LAB/pics/ch1-road/crop1.png (enlarged), h1/P_f3.png

### 5. Harl's panel tells the player to use a training camp in the first minute   [polish]
Where: start of the journey, Harl selected as the tutorial asks. Seen: every time his panel was read (seed 4: start, camp, morning). Confidence: high
What happens / what should happen: "Right-click a training camp: he trains archers there." There is no village and no training camp yet, that comes much later. The line should wait until one can be built.
Evidence: LAB/pics/ch1-road/h1/P_d4.png

### 6. On some maps there is no outlaws' camp, and then the chapter has no end   [polish, only with the `--seed` option]
Where: seed 5. Seen: 1 of 4 seeds (4, 7 and 11 found a place). Confidence: high for the log line; what follows is from the code, not seen
What happens / what should happen: the log says "OutlawCamp: no place for it". assault.gd:259 then stops with "no attack, no end": the player could go on in the village for ever without a word about it.
How it can reach a player: not in normal play. Chapter I always uses the built-in map (seed 60094, land_settings.gd:7), and the N key does nothing while the story plays (chapter_1.gd:2151). Only `--seed` leads there.
Cure: try another seed when no place is found, as part of making the map.
Evidence: LAB/logs/ch1-road-play-005034-5092.log line 496

### 7. Large see-through squares over the ground beside the start   [see looks.md]
Seed 4, all three pictures of the start. looks.md found the cause (the smoke trail over the outlaws' camp). Pictures: LAB/pics/ch1-road/squares.png, h1/P_a2.png, h1/P_b2.png

## For the user to decide
- With the travellers dead, Hedda sends the lord for Jon at once, whatever the hour. In my run "Survive the night" was already up beside "Fetch Jon". Her normal errand waits for daylight. (That she asks at once is your decision of 21 December; the hour may not have been meant.)
- "We make camp." and "Come with us." are picks with a single answer, against your own rule. Space does not answer them, though it goes on everywhere else; a click or Enter does. (Also in texts.md.)
- Whoever rides past the clearing without making camp gets no arrow back to it. In the burning village only "Make camp in the clearing" stands in the corner, and nobody there reacts to him (seed 7, lord set there by a test call: h1/P_u2.png). The story waits, it does not break.
- The goal still says "Wait for the fire" while the fire already burns and the beasts are out, until Odo sends the lord to rest.

## What held up
- Muster: selecting one, adding the other, "follow me", leading again; the hint follows each step. Riding off without them: they call and come along (seed 7).
- Camp: pegs, ring, fire, night, beasts, rest, morning. Ordering Harl and Odo back to the lord just after the fire was ordered did not stop it being built.
- Harl and Odo left standing at the camp: the wagon, the rescue, the ride in, the fires and Hedda's talk all go on, their lines are left out properly.
- Sending nobody to the fires: the villagers put them out alone, the story goes on (seed 11).
- All travellers dead (killed by a test call on seed 5, not in a fight): the right talk, "Fetch Jon" with both steps, no missing person speaking.

## Not tested
- Skipping the camp and riding all the way to the village by clicks (only looked at by a test call); reaching it off the road.
- Falling on the road (the bad dream) and waking.
- The travellers dying in a real fight, "Too late for them", their graves.
- The rebuild list after the workshop, and Jon's ride itself.
- Whether the wagon's fight lesson shows when Harl and Odo come along: on seed 4 from `--beat=travellers` the fight was over about 6 s after arriving. Seen once, hints not recorded.
- The map a normal player gets (seed 60094), and any seed besides 4, 5, 7, 11.

Ready to run, never started (no fast-lane slot between 01:12 and 01:17), so the probe itself is untested: LAB/probes/ch1-road/normal.gd. On the normal player's map it prints whether the outlaws' camp has a place, then rides past the camp to the village, falls with and without a camp (the bad dream), and rides in at the homecoming.
`python3 LAB/lab.py --who ch1-road --name normal --time 235 --scene chapter_1 --probe LAB/probes/ch1-road/normal.gd --grep "NORMAL|OutlawCamp|Stock count" -- --autotalk`
