# Economy over many days (Sandbox)
Runs: 5 maps with usable numbers, all windowed. Fewer than the 6 to 10 maps asked for: the queue for game slots was full most of the hour.
- Natural growth, played by the settling bot: seed 4 (5 days, no books kept), seed 11 (11.2 days, full books, nest guards kept in).
- Natural growth with the nest guards out, as a player has it: seed 8 (3.3 days) and seed 47 (3.1 days), both slowed down by the busy machine.
- A grown village set up at once (14 buildings, 14 people): seed 33 at 8x and again at 2x (1 day each); seed 8, only its first moments (cut off).
- Short rule checks on seeds 4, 8, 11, 21 (a death in a crew, a cancelled site, where farms are offered, no food).
- The bot orders every kind of building, but never fights, stops a workplace or carries anything. A person would do better.
Books: every good made, used, built in and in hand was counted against the stock.

## Findings (worst first)
### 1. A free workplace waits for a newcomer while helpers stand idle beside it   [serious]
Where: any map. Seen: seed 8 (6 helpers free, one of the 2 gatherers dies: half a day later the place is still empty; the second fisher's place was empty all along); seed 4 the same (7 helpers free); seed 33 in 2 of 2 runs (10 helpers without work beside 7 to 9 free places); seed 11 on day 8.25 (2 helpers, gatherers' hut one short, filled by a newcomer a quarter day later). Confidence: high. On seeds 4, 8 and 33 my probe had added people and set the buildings up, on 4 and 8 it also kept newcomers away (as with all beds taken); seed 11 is plain play.
How a player gets there: someone of a crew dies, or a building is finished while all helpers have a load in hand.
What happens / should happen: the place stays empty until somebody new moves in. With all beds taken, the death frees one bed, and one free bed brings one newcomer in about 4 days (ARRIVALS_PER_BED 0.25). While food is 0, nobody comes at all. A free helper should take it.
Cause: villagers.gd:1389 `_hire` asks the helpers only once, when the building is finished, and skips those carrying something. villagers.gd:5559 `_leave` puts a dead worker's place on `_open_jobs`, which only newcomers, joiners and crews sent away from another workplace read. Cure: let a helper in `_next_cycle` look at `_open_job_elsewhere` first.
Way round it (tried on seeds 4 and 8, works): stop the workplace and let it go on; the free places were filled at once.
Evidence: logs/economy-m3-010800-85878.log and economy-m1-010855-33413.log, RULE lines; logs/economy-m2-005945-33426.log, BOOK lines.

### 2. A farm can be ordered where no field fits; it then stands without farmers for good   [serious]
Where: seed 11: the game offers a farm at 6 spots near the first workshop, and at all 6 no field fits, so this start has no farming, yet nothing says so. Two farms built there (day 2.04 and 9.04) had no farmer and no crop by day 11.2. Seed 8: a finished farm with 0 fields and 0 farmers wanted. Seed 4: 6 spots, all fine; seed 33: the farm got a field. Seen: 2 of 4 maps. Confidence: high.
What happens: 12 goods and the carpenter's time are gone. Only afterwards the panel says "No field yet, so no farmers.", without the reason. Placing gatherers does show how good the spot is; a farm shows nothing.
Cause: zones.gd:313 checks only that the barn fits, never `Village.field_room` (village.gd:3741). Cure: grey the farm out with "No open meadow for a field", as other buildings do.
To see it: Sandbox with `--seed=11`, carpenter's workshop near the fire, then a farm next to it; look at the finished farm's panel.
Evidence: logs/economy-m1-010855-33413.log and economy-m3-010800-85878.log, "farm survey"; logs/economy-m2-005945-33426.log, last FARMS line; logs/economy-e11-005259-8470.log ("EVT built farm", no "farmer" in any BOOK line).

### 3. Building sites starve beside full piles, because every newcomer goes to a workplace   [serious]
Where: all 3 natural games with books (seeds 8, 11, 47). On seed 11, from day 0.5 to day 7 there was not one helper: the carpenter fetched and hammered every unit alone. Seven sites waited 2 days or longer, with 172 to 409 wood in stock. 17 buildings stood after 10.2 days. With 7 helpers on day 11 all orders were done. Seeds 8 and 47 the same by day 3: 5 people, no helper, a hut waiting 2 days, 221 and 191 wood lying there.
It also hits food: free places are filled in the order they opened, not by need. On seed 8 both gatherers were killed near a nest (known) around day 1; the next newcomers went to the bog pit, and no food at all was made from day 1.3 to the end at day 3.3. Confidence: high for the numbers; the bot orders workplaces faster than people come, as an eager player would.
What should happen: the game should at least say it ("nobody to carry for the sites").
Cause: `_arrivals` (villagers.gd:1261) gives each newcomer the next free place; only when none is left does one become a helper. Cure (idea): keep one helper while sites wait, or say so at the site.

### 4. Stone and turf are shown and stored, but nothing in the Sandbox uses them   [minor]
Where: Sandbox, every seed. From the code, not seen in play. The bar shows 18 stone and 12 turf from the start. The only building that takes stone is the stone tower, offered on Splintered Bog only (zones.gd:277, buildings.gd:94). No building on any map takes turf. Still, a mason can be won and a quarry built (8 wood, 2 reed) for a good without a use, and turf is hauled into the 30 places of a storage (2 of the 12 by day 11 on seed 11).
Cure: `leave_out` both in the Sandbox (Chapter I does that with stone), or give them a use.

### 5. Out of food with no food workers left, the village can never recover   [minor, from the code, not seen]
What happens: newcomers stay away while the village is hungry (villagers.gd:1267, the user's rule). It counts as hungry as long as anyone eats, and soldiers eat but never starve (villagers.gd:6283 `_upkeep` uses `mouths`). With 0 food and nobody left to gather, no food comes, so nobody comes, for good, and no message says the game is over. Rare, because food is plentiful (see below), and there is a short way out: with many free beds a newcomer can still move in before the next meal is due. A run on seed 21 (only the carpenter and 2 soldiers left, 0 food) was cut off a quarter day in, before it showed which way it goes.
Cure (idea): let newcomers come when no food worker is left, or say that the village is lost.

## For the user to decide
- **Far too much of everything.** Seed 11, 11.2 days, made against used (building included): wood 640 / 192, mud 287 / 28, reed 191 / 56, food 267 / 64. One woodcutter alone brings about 57 wood a day. At the end 1100 goods lay on the ground. Nothing ever ran short except tools.
- **From about day 3 the stock no longer matters.** That is the point where it gets boring: goods are never the question any more, only people and the one carpenter.
- **A storage hardly matters.** It holds 30, and goods on the ground neither spoil nor get lost.
- **Hunger is no threat.** The starting 50 food feed 6 people for about 16 days, and one gatherers' hut brings more than twice what 8 eat.
- **Nothing happens when the last villager is dead.** I found no "lost" anywhere in the code (not played).
- Tools: 0 on day 9.3 and never again, since no smith can come in the Sandbox (known; here with only 1 woodcamp and 1 reedcamp).
- Growth was slow (4 to 20 people in 11 days, 24 beds free at the end); already changed on the multiplayer branch, so not counted as a finding.

## What held up
- The books balanced on every line of every run: no good lost, none made from nothing, no "Stock count off" warning.
- No storage over its 30, no negative stock, nobody hungry beside food, torches never went out.
- No script error from the game in the long runs; no worker stood still for more than 40 s at work; no building stayed unfinished for good (on day 11.2 no site was open).
- A cancelled site gives back every unit not hammered in yet (seed 8: 6 brought, 2 built in, 4 back).

## Not tested
- 1x against 8x: only 2x and 8x on one seed for one day, and the two runs started at different hours of the day. No difference stood out, but this is no proof.
- Starvation to the end (see 5), forge, boatyard, training, arms: no time or no slot.
- Maps: 4 were played for 3 days or more (seeds 4, 8, 11, 47), instead of 6 to 10; only seed 11 went past day 5 (11.2 days, not 15). So the balance numbers after day 5 rest on one map.
- Errors while changing maps: my probe left a map in its first second and got thousands of "is_inside_tree" errors (2652 in the first run; land.gd:730 `_check_cleared`), in each of the three runs that did so. Leaving a map later gave none that I noticed. Hardly possible for a player, not followed up.
