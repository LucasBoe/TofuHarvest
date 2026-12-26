# Places and separate settlements of Splintered Bog
Runs: 3 useful ones, all free play with the three places joined: one windowed (joining, ways, rings), one headless (places over 1.3 days), one windowed (fire, ox cart over 1.3 days). One more hit its time limit while loading. For most of the time the machine was overloaded, so the ox cart got one short run only.
## Findings (worst first)
### 1. At the Quarry the building ring offers buildings on two cells by the rock wall that nobody can walk to   [serious]
Where: Splintered Bog, Quarry, cells 87 at (-31, -35) and 95 at (-41, -35), just behind the quarry's cut. Seen: cell 87 in 2 of 2 runs (no way on foot), cell 95 in 1 of 2 (the first run only tried the middle of the cell, not the building spot). Confidence: high that they are offered and cut off; what happens after ordering there was not tried
To see it: free play, `join quarry`, click those cells, look at the ring; probe: `python3 lab.py --who x --scene splintered_bog --time 230 --probe LAB/probes/ch2-places/both.gd --grep '^T ' -- --sandbox`
What happens: gatherers, woodcamp, ox station, stone tower, storage, food storage and training camp are all offered. The way there ends short: 2.2 m (cell 87) and 4.7 m (cell 95) from the nearest walkable ground, which is itself 3 m from the building spot. A walker counts as arrived where the way ends (villagers.gd:4902), and what they bring is set down where they stand, however far from the site (villagers.gd:2750-2756). So I expect the building to go up with everyone working from below the rock, and an ox station's cart to be shut in up there (from the code, not seen).
Should happen: greyed with "No way there on foot", as the campfire already is.
Cause: zones.gd:295 asks for a way on foot (`wild_reason`, forward_fires.gd:74) for wild buildings only. Cure: ask it for every building.
Evidence: logs/ch2-places-both-010000-41106.log, lines "T UNREACHABLE"; logs/ch2-places-run-005141-7699.log
No such cell at the Swamp Village (29 cells with an offer) or the Watchtower (42, first workshop only).
### 2. In free play nobody can be asked to move to another place   [serious]
Where: "Splintered Bog, free play". Seen: from the code, not seen as a dead end in play. Confidence: high for the cause
What happens: a place whose only carpenter dies before teaching an apprentice can build nothing more. The hill starts with one carpenter and no other craft: its ring said "Needs a mason", "Needs a smith" and "Needs a boatwright" on all 50 cells looked at, while the other places have a mason and a smith who cannot be brought over.
Cause: recruiting.gd is made only by the story (opening.gd:299); in free play splintered_bog.gd:75-82 returns before that. No wandering masters is your decision, but it counts on this way of recruiting. Cure: make Recruiting in free play too.
### 3. In free play the fire among the old stones burns high although the hill has no wood   [minor]
Where: the Last Watch. Seen: 1 of 1 tries. Confidence: high
To see it: free play, use up the hill's wood, look at the stones at night.
What happens: the hill's fire counts as out of wood (low 0.96, starving), the flames stay full. They should sink to embers as in the story.
Cause: last_watch.gd:247 follow() is called only in three_places.gd people_come_out(), which returns at once unless the story shut the place first. Cure: call follow() in free play too.
Evidence: pics/ch2-places/fire_nowood.png (wood 0 in the top bar), fire_wood.png
### 4. The console suggests `join refuge`, but the place is called "Swamp Village" now, so nothing joins   [polish, dev only]
Where: console, also `--join=refuge`. Seen: 1 of 1. Confidence: high. Cause: the list in chapter_1.gd:1954.
### 5. The ox station says "At the station" while its cart stands abandoned on the road and the new driver walks out to it   [polish]
Where: station's panel, after a driver fell on the road. Seen: 1 of 1. Confidence: high. Cause: ox_carts.gd status() treats Step.CALL as at home, also when c.back is LEFT.
### 6. Villagers of the other places get names already taken, also those of story people such as Harl and Odo   [minor]
Seen: 1 of 1 in free play (an Arn at the Quarry and another at the Swamp Village; a helper called Harl at the Swamp Village). In the story: from the code, not seen. Confidence: high for free play, medium for the story
Cause: villagers.gd:7791 _new_name() looks only at its own settlement, and opening.gd:275-279 reserves the story's names (kept_names) only for the hill. The name list (villagers.gd:7742) holds Harl, Odo and Bram. Cure: look at all settlements' people and share kept_names.
Evidence: FELL lines in logs/ch2-places-fire-010850-53691.log
## For the user to decide
- An ox trip from the Quarry to the Swamp Village is 160 m. Setting out at 11:00 the cart got there about 15:00 and the driver stayed the night, so 12 goods take two days. Fine as a "long road", or too slow?
- Buildings cannot be pulled down by the player at all, so "ox station pulled down mid-trip" cannot happen.
## What held up
Seen in play:
- The lord standing near a place joins it (I set him down there, he did not ride): the Swamp Village (30 people, 24 beds) and the Quarry (6 people, 6 beds); home is the Watchtower (14 people, 8 beds in the tower). The top bar shows the place closest to the view, at all three.
- Building in all three at once: a workshop at the Watchtower, a hut and a training camp at the Swamp Village and a hut at the Quarry stood within 0.3 days. The Watchtower paid exactly the workshop's price from its own stock.
- Separate troubles: with the food taken from the Swamp Village and the wood from the hill and the Quarry, only those places went short; only the fires of the two without wood sank. The Swamp Village had 19 food again by the next noon. The Quarry without its carpenter left its site at 0, as it should.
- Every place can be reached from every other on foot (65 to 145 m) and by cart (90 to 250 m). 38 of 424 playable cells cannot be reached, most of them in one corner (x 10 to 96, y 38 to 86).
- Ox cart: loaded and left for the Watchtower. The driver fell on the road: ox and load (8 stone, 4 tools) waited there, a new driver fetched them next morning. The ox killed: the full load lay on the road. A new ox cost 10 food and the next trip brought 12 stone to the Swamp Village, where the driver stayed the night. A running count of all goods found nothing lost or doubled (one short run, 1.3 days).
From the code only: the ring counts the stock of the place it builds for; a stopped ox station lets the driver finish his trip.
## Not tested
- Ordering on the two cut off cells (finding 1), and an ox station up there.
- Ox cart: the way home, picking the loose load up, a full target, food as load, a driver moved away, several days in a row.
- Both are ready to run, but no slot came free between 01:11 and 01:16: `python3 LAB/lab.py --who ch2-places --name last --scene splintered_bog --time 235 --probe LAB/probes/ch2-places/last.gd --grep '^L |FELL|Stock' -- --sandbox` (headless; the script itself has never been run, so expect to fix a line or two).
- Forward fires, tents, tunnels, stone towers; Neskon's village; the quarry steps of the story.
- Starting free play through the Chronicle's row; riding in instead of being set down.
