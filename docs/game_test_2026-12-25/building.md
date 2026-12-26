# Building
Runs: 1 live windowed sandbox, 3 maps rolled in it (seeds 4, 740931, 860455), about 7 minutes in all: orders through the real build ring, one by real mouse clicks, the rest by probe. Two earlier headless runs (seeds 4, 11) ran out of time before any order. About 10 of my 22 minutes went on waiting for a game slot, so this is thinner than planned. In the extra time (01:10 to 01:15) one more headless run waited 5 minutes for the fast lane and never started; I called it off.
## Findings (worst first, at most 10)
### 1. Palisades often lack the small gates "on every side", so people walk 2 to 4 times as far   [serious]
Where: walled cells next to the village fire, sandbox. Seen: 2 of 2 maps. Of 10 cells walled alone, 4 got a single gate and no small one; in 3 of 6 joined pairs one of the two cells had no opening of its own. Confidence: high (that it happens), medium (the cause)
To see it: sandbox, `--seed=4`. Put a workshop by the fire, order palisades round cell 8 (beside the fire) and the cells next to it (0 or 16), let the carpenter build them, watch the folk go in and out.
What happens / what should happen:
- Cell 8 alone (seed 4): one gate, on the far side. From the fire to its middle 23.9 m of walking; 13 m before the wall stood (6 m as the crow flies).
- Cells 0+8 or 8+16 joined (seed 4), cells 0+8 (seed 740931): cell 8 has NO opening of its own. Everyone goes through the neighbour's gate: 30.6 and 35.5 m (seed 4), 28.7 m (seed 740931).
- Cells 8+16+19, built by the carpenter while cell 8 was still empty: over 32 m to cell 8. So it is not only the buildings.
- Walling a second cell also takes away a small gate the first one had (cell 0 lost its wicket to cell 7, cell 16 the one toward the fire: 6.4 m became 25.3 m).
Expected (user, 22 December): small gates on all sides so that people need not walk round.
Cause: palisades.gd `_through` (from line 1704) only accepts a gate that opens onto `yard`, the ONE largest open patch inside the whole wall (`_gate_ground`, from line 1577). On cell 8, sides 6 to 9 m long were open and clear at every point, yet `_through` refused all of them (e.g. 35 of 35). Likely reading: buildings, or the narrow neck between two joined cells, split the inside into patches, and every side of the smaller patches is refused.
Cure (idea): accept any inside patch of a useful size, or look for the yard per cell.
Evidence: `SIDE` and `SET` lines in LAB/logs/building-h1-010215-39168.log; probes q.gd, r.gd (r.gd puts the walls up at once with a dev call, p.gd had the carpenter build them: same numbers).
### 2. Order a building in a wooded cell and cancel it: at the next road, anywhere, all of that cell's trees vanish   [serious]
Where: sandbox, any map with the road tool. Seen: 2 of 2 (12 trees -> 1 on seed 4, 9 -> 0 on seed 740931). Confidence: high
To see it: order a workshop in a wooded cell, cancel the plan at once (nothing felled yet), lay a short road 30 m away.
What happens: the trees go without a trace and without any wood. 20 other wooded cells watched as a control kept theirs. The trees should stay, the plan is gone.
Cause: village.gd `add_site` marks the cell as village ground (`cells[cell_id] = true`), `remove_site` (line 4469) never takes that back, and every road replants the map without trees on village ground (land.gd:1330, vegetation.gd:1095). A cancelled woodcamp's clearing (`clear_spots`) stays the same way (from the code, not seen).
Cure: take both marks back in `remove_site` if nothing else stands in the cell.
Evidence: `TREES` lines in the same log; probe t.gd.
### 3. Buildings can be ordered on the far bank of a river, where nobody can walk, and they still get built   [minor]
Where: sandbox seed 740931, cell 17 (a river cell north of the fire). Seen: 1 of 1 (a hut); a third map had no such place, so NOT repeated. Confidence: medium
To see it: seed 740931, a peg across the river; order a hut, 8x.
What happens: the folk's way (also their longer one) ends on the near bank, 7.9 m from the door, yet the hut stood after 22 s at 8x. Nobody was seen in the water (14 s watched). So the goods are probably laid down and hammered in from across the river; I did not see that itself. A hut there may also be out of reach for whoever sleeps in it (not checked). Expected: the peg is not offered, or says "No way there".
Cause (from the code): neither Zones.options_at nor BuildSpots asks whether one can walk there, and a villager whose way ends early counts as arrived there (villagers.gd:2080 `if _walk(): _arrive()`, _walk from 4902), so they set the goods down and hammer on the near bank.
Cure: grey the peg when the folk's way ends more than about 2 m off.
Evidence: `REMOTE` and `ROUND` lines in the same log; picture LAB/pics/building/h1/P_cell17.png (the site across the river).
### 4. After a cancelled plan the palisade can keep its bulge round a building that is not there   [minor]
Where: a walled cell with a site right at the wall. Seen: not seen, from the code. In 3 tries the site was not close enough to push the wall. Confidence: medium
Cause: construction.gd:432-433 sends `site_cancelled` (land.gd:609 lays the wall anew) BEFORE `village.remove_site` takes the site's ground off the list. Cure: remove first, then send the signal.
## For the user to decide
- A finished building can never be pulled down; only plans and palisades can. (So "last hall, storage or workshop pulled down" cannot happen.) Is that wanted?
- "Cancel plan" removes every site of the cell at once, one alone can't be called off. What is already hammered in is lost (a hut cancelled at 3 of 10 cost 3 reed), what only lies there comes back. The ring does not say so.
## What held up
- Layout, seed 740931: 46 orders of 14 building kinds (all but ox carriers and stone tower, not offered here) on meadow, swamp, forest and shore, none refused after the ring offered it. No two ordered buildings in each other, none in water (fishers and boatyard stand there on purpose), none on a road. The same after finishing or cancelling them and ordering 24 more.
- Costs: nothing is taken when ordering, only as the goods are fetched; 10 times order and cancel a storage: stock unchanged; a wall shown at 9 wood took 9; three walls together 22 of the 23 shown.
- Range: 58 pegs in and out of the 3 cells checked, none wrong. "Too far" reasons were right.
- Paused: orders by real click and by probe are taken, nothing is fetched, work starts afterwards. 8x: huts, workshop and three walls were built normally.
- Palisades: the only gap was at water; no stakes in buildings; pulled down at once, no wood back (as decided), ways free again.
- One workshop per carpenter: a second needs a second carpenter without a workplace (from the code). No script errors in the live run.
## Not tested
Removing a finished building with people, goods, trainees or orders in it (not possible in the game). The last carpenter dying with sites open (a second one was there). Walls laid across a road or closed with someone in the way, breaches and mending, enemies at the small gates, Splintered Bog, Aremol, Chapter I, carts at the wall.
Ready to run for the open points (one headless run, 1 to 2 minutes, never run so far, so it may need a fix): LAB/probes/building/k.gd with `--seed=740931`. It tries finding 3 again (where people stand when they set goods down), finding 4 with a road along the wall, a breach and its mending, and the last carpenter dying with a site open.
