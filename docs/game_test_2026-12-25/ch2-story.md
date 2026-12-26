# The story of Chapter II (Splintered Bog)
Runs: 1 whole opening from the ride in to the goals by real clicks, 4 more nights from `--beat=night` (at the old tower, in Neskon's village, lord felled, and the night again after that fall, watched up to its last waves), 1 night with all defenders killed, 1 start at `--beat=quarry`
## Findings (worst first, at most 10)
### 1. In the first morning the talk is held even when the lord is far away: the view jumps back to the stones and Cord and Ebba speak to nobody   [serious]
Where: Splintered Bog, beat "morning". Seen: 2 of 2 tries (lord at the old tower, ~40 m; lord by Neskon's village, 61-63 m). Confidence: high
To see it: ride out of the circle during the first night (to the old tower or down to the old village) and stay there till it is light.
What happens / what should happen: Veit walks up to the lord and says his line, then the camera cuts to the Last Watch for "It was you, my lord!" and "He's a wizard."; the lord is off screen ("SPACE lock onto you" shows at the edge). They should wait until he is back, come to him, or stay silent (your rule: people speak only when with the lord).
Cause: opening.gd `_morning`: only `_come([_veit] + _men)` is called (Ebba and Cord are not in it, and are sent to `_yard` when he is outside the circle); their lines check `_there()` only, which does not look at the distance. Cure: wait till he is within ~12 m of the stones, or add `_folk` to `_come`, or skip a far speaker.
Evidence: LAB/pics/ch2-story/a/P_23.png; log "FAR SPEAKER: 63 m from the lord: VoiceCord", "61 m: VoiceEbba"

### 2. Fallen defenders go on talking: a dead Veit shouts, dead Cord and Ebba speak their lines, and Hild greets Veit with "You live!"   [minor]
Where: first night, morning and old tower. Seen: 1 run, several lines in it. Confidence: high for the cause, low that it happens often: I killed the three by a direct call, and in the other nights no defender was even hurt.
To see it: `lab.py --who x --scene splintered_bog --windowed --time 120 --probe LAB/probes/ch2-story/pilot.gd -- --beat=night --sc=dead --sp=3`
What happens / what should happen: after their deaths Veit still shouts "Why can't they reach us?"; in the morning "It was you, my lord!" (Cord) and "He's a wizard." (Ebba); then "The defenders follow you" with nobody left; at the tower "Veit? You live!", and the view cuts to Cord's body 35 m away for "It was because of him, he saved us!". Veit's own talk lines do stay out. The dead should be silent, and Hild's greeting needs a version without Veit.
From the code, not seen: the same check decides who warns of the mire and the quarry later on, so a Veit who died in a later fight can still warn from his body within 24 m (`_tell_on_the_way`), instead of Neskon.
Cause: opening.gd:1727 `_there()` only asks whether the figure exists; the body stays on the ground with the same figure (`Spearmen._die`). `_veit_says` and `_soldier_near` check health, the rest does not. Cure: check `v.man.health > 0` in `_there()`.
Evidence: LAB/logs/ch2-story-dead-010824-62456.log ("FAR SPEAKER: 35 m from the lord (8.0, 10.0): VoiceCord")

### 3. Bows (or shields) made before their goal stage opens are not counted, so the goal asks for four more although the archers are already trained   [minor]
Where: the hill's goal, stage 3 "Make bows 0/4" (and stage 4 "Make shields 0/4"). Seen: from the code, not seen. Confidence: medium
To see it: with stage 2 still open (say no palisades yet) build two workshops and a training camp, make 4 bows, train 4 archers, then finish stage 2.
What happens / what should happen: `_count_made` starts counting only when the stage opens, with what lies in the store then; bows already taken by recruits are gone from the store. "Train archers" is ticked at once (the camp keeps its count), "Make bows" stays at 0/4 until four more are made for nobody. "Free the quarry" closes stage 4 whatever else is open, so only stage 3 really holds the player up.
Cause: opening.gd `_count_made` (`if _stage < stage: return`). Cure: count from the start, or let trained archers count as bows made (refuge_hunt.gd does this already: `axes := maxi(_reached("axes", _made), men)`).

### 4. If the mason is asked along to the hill instead of the quarry, the step "Bring the mason from the swamp village" vanishes, as if the mason had died   [minor]
Where: "Put the quarry to work". Seen: from the code, not seen. Confidence: medium
To see it: own the swamp village, right-click the mason, answer "Come to the Watchtower with me."; when they arrive, look at the quarry's goal.
What happens / what should happen: the step goes although no stone can be cut at the quarry; it should stay and say that the mason is on the hill.
Cause: quarry_steps.gd `_mason_gone` looks only at the Quarry and the Swamp Village. Cure: look at all settlements.

## For the user to decide
- Nothing holds the lord in the circle on the first night. At the old tower, 39 m from its middle, he and his three men stood through every wave: the lord kept 40/40, Odo and Neskon lost 4 of 60. In Neskon's village it was the same (54-59 of 60 left). So the first night is no danger to someone who ignores the circle, and he misses "Hold!". (Seen once each; beasts thrown back at the circle that night: 43 and 18, against 84 with him inside.)
- "%d follow you already, my lord." (recruiting.gd:150, said when six already follow) is not in docs/chapter_2_script.md, so you cannot have edited it.
- "Beds at the quarry 0/1" shows while nobody lives there yet (quarry_steps.gd `_show`, `maxi(n, 1)`).

## What held up
- The whole opening by real clicks: ride, village (table, door, drag marks in another order), Last Watch, fire, night, morning, tower, both goals, the first talk about the workshop. No script error came from the game.
- The trail skipped on the way up: Neskon still names the Last Watch and Veit calls.
- Circle and runes: off until nightfall, wake at 0.88 before the first beast, and nobody inside was hurt (84 thrown back, none among the people). Unseen by day in the pictures.
- The lord felled in the first night (by a direct call): black, then the night again from dusk, and it plays on.
- The lord outside the circle or in the old village at dawn: the story goes on (apart from finding 1).
- All 156 lines of docs/chapter_2_script.md stand word for word in the scripts (text comparison; who says them and when was checked by play only for the opening).
- With all three defenders dead the story still reaches the tower and both goals: no dead end.
- `--beat=quarry`: goal, steps and Veit's talk come up.

## Not tested
- Osmund's talk and the beast's goal; the hill's stages played through one by one; the stone tower stage; asking people along by click
- A later night at home (call to the circle, the lord felled at home)
- Speed: the runs were at 3x with the machine heavily loaded, one game at a time (the window queue was nearly always full from 00:53 on; the run for the swamp village, the goals and a night at home then waited without a window from 01:10 to 01:16 and never started)
- That run is ready for whoever has a slot, but its script has never been run in this form (about 2 minutes; it also checks findings 3 and 4): `lab.py --who ch2-story --scene splintered_bog --time 170 --name late --probe LAB/probes/ch2-story/pilot.gd -- --beat=quarry --sc=late --sp=3`, then read the lines starting with `W` in its log
