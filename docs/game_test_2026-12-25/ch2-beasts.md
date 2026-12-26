# The beasts of Chapter II (Badgehorn, Miregrub, Mireworm, night pack, building damage)
Runs: two on Splintered Bog, free play, seed 4 (all other testers' games ran beside them: the first free slot came at 01:01:45, so the time was short). One map and one seed only. Dev men and huts were put there by the probe; the beasts' own rules were left alone.

## Findings (worst first, at most 10)
### 1. The lord can ride straight past the Mireworm through the guarded marsh, mostly without a scratch   [serious]
Where: Splintered Bog, the old road through the marsh, from (-5, 71) to (60, 27). Seen: 6 of 8 tries by day (alone 2 of 3; with 3 men 2 of 2; with 5 or 6 men 2 of 3). In three of the eight the clock said night, but the probe left the light and the torches at day (0 torches counted). Confidence: high for the result, medium for the numbers (few pictures a second in half of the runs)
To see it: free play, ride to (-5, 71) and send the lord to (60, 27) in one order. `lab.py --who x --scene splintered_bog --probe LAB/probes/ch2-beasts/server.gd -- --sandbox --seed=4` with `LAB/probes/ch2-beasts/crossb.gd` written into a file q/1.txt
What happens / what should happen: the worm does come out, 1.3 to 2.8 m from him, but he rides on and is through after 27 s, with 37 to 40 of 40 health; of his men one falls at most. In the two other tries he fell. Decided was (memory project-mireworm.md): "sneaking or running past is never possible" and "no group may survive crossing the bog while ignoring the worm".
Cause (likely, not proved): a good half of the way (100 of 190 steps) is not mire to the worm (on_mire), and there `_prey` leaves him alone, so its strike hits nothing (mireworm.gd:855-870, 1019-1030). Cure: let the guard strike the lord anywhere in its marsh, or make the road's dry strips shorter.
Evidence: LAB/logs/ch2-beasts-srv1-*.log, lines "CROSS" and "LORD CROSSING"
### 2. Nobody calls out when grubs eat a fallen soldier, and it takes them as long as a beast   [minor]
Where: Splintered Bog by day. Seen: the size and two grubs for each soldier's body, every time; that the shout is missing: from the code. Confidence: high
What happens / what should happen: a body's size is the width of its picture: a soldier counts 2.38, a Badgehorn 1.75 (the spear makes the picture wide). So two grubs come for him, they need 2.4 times as long, and the shouts ("They're eating our dead!") are left out as for a Badgehorn.
Cause: miregrub.gd:858 (frame width / 16) and 1364 (`size > 1.5`: "a Badgehorn's: nobody grieves"). Cure: ask what the body is, not how wide it is.
### 3. A body no grub could reach at the first look is not looked at again   [minor]
Where: Splintered Bog by day, a soldier's body with a palisade round it, the wall taken away later. Seen: 1 of 1 tries: 75 s after the wall was gone still no grub, with mire within 14 m; the same spot without a wall drew two at once. Confidence: high
Cause: miregrub.gd:1255 waits for 60 s of `_clock`, but that stands still while no grub is alive (`_process` returns before it counts): in the run it stood at 214 while the next look was set for 273. Cure: count `_clock` before that return.
### 4. If all grubs on their way to a body are killed, no other comes for it   [minor]
Seen: 1 of 1 tries: both killed, 45 s later no other had come (with one of two killed, the other ate the body). "Next day too": from the code. Confidence: medium
Cause: miregrub.gd:1257 marks the body as taken for ever; neither a grub's death nor the dusk (1226: those not yet up are dropped) takes that back. It then lies till it has decayed (7 days). Cure: clear the marks each morning.
### 5. Torches that are out for want of wood still keep the Mireworm off   [minor]
Seen: 1 of 1 tries: wood 0, night, five men and the lord by a worm: no torch drawn on the men, the worm counts 6 torches and does not come out in 14 s. Confidence: high
Cause: spearmen.gd:2547 torch_points() asks only for the hour, not `_torch_on()` (3006: wood in stock); mireworm.gd:750 counts those points. Cure: use _torch_on there.

## For the user to decide
- By night, four torches keep the worm off (decided). So the lord with three men crosses the marsh by night safely, while by day it is meant to kill: 5 men, full night: through in 27 s, nobody hurt. Is the night meant to be the safe time?
- One spearman beat one Badgehorn in 2 of 2 duels (7 and 8 of 20 health left); three beat three without a loss (2 of 2). The notes say one horn should beat a lone spearman.

## What held up
- The circle: ten Badgehorns ran about it for 54 s; the deepest was 0.95 m in for 0.2 s, then thrown out; the four men inside were not touched.
- The pack of ten went for tents first, then huts; in 54 s none of the 14 people fell. Called off, all were gone within 26 s, none stuck.
- One real night (0.72 to 0.34) with a pack of 4 against 4 spearmen: nobody lost, no beast left over in the morning, no building hurt.
- Huts are only damaged, never lost; the badly damaged ones were mended first, all four whole again after 65 s of the day with reed in stock.
- Grubs come by day for soldiers' and Badgehorns' bodies.
- No script errors in either log.

## Not tested
The extra time (01:12 to 01:18) brought no new run: the game asked for at 01:11:57 got no slot in over four minutes, not even in the fast lane. The probes are written and never ran, so they may need a small repair: `LAB/probes/ch2-beasts/batch2.gd` (pack of 10 against three walled huts, prey that vanishes in each step of a charge, a hut pulled down while it is battered), `combo.gd` (two kinds at once), `night.gd`, and in `server.gd` the tests `worm 6`, `worm 12`, `worm 12bow`. Start: `lab.py --who x --scene splintered_bog --time 240 --probe LAB/probes/ch2-beasts/server.gd -- --sandbox --seed=9`; they lie ready in `LAB/probes/ch2-beasts/q/`. From the code only: beasts drop prey that is no longer among the people about (badgehorn.gd:1505, 1533).

Too little time (one game, open from 01:04 to 01:11): palisades and gates against beasts, stakes butted down; whether a worm can be killed by a sensible force (6, 12 men, archers from firm ground); soldiers charging the worm unasked; two kinds of beast at once; prey that vanishes and a building pulled down while beasts are at it (the code guards for both); the lord carrying someone; losses over several nights (only one real night); the story's own nights; another seed; pictures (all runs were without a window). Beasts after prey they cannot reach: only one place tried (an archer across a gap): one horn was shot, the other stood off 7.6 m away and was shot as well; the archer lost 6 health. 8x speed was used where the frame rate allowed (up to x6), no fault seen from it.
