# Boats (Sandbox and Aremol)
Runs: 15, all Sandbox, seeds 4 and 11 (one on 23), small window, 6 to 8x. Four of them gave little or nothing (a probe mistake, one stopped early, two found no fitting shore). Yards, boats and helpers were put there by the probe LAB/probes/boats/b.gd; the orders went through the functions a right click calls (boat_order, board_men), not through real clicks. None on Aremol.
To repeat a test: `lab.py --who boats --windowed 640x360 --scene sandbox --time 70 --probe LAB/probes/boats/b.gd --grep BT -- --seed=4 --scale=8 --t=<test>`
## Findings (worst first)
### 1. Goods cannot be shipped across the lake: where the captain steps ashore outside the villagers' walk grid, they never get back aboard, and the boat stays there for good   [serious]
Where: landings where the walk grid ends more than 2.5 m short of the landing. Seen: 3 of 3 such landings tried (two on seed 4, one on seed 11). Confidence: high
How common: depends on the shore. 7 of 14 landings measured on seed 4; 5 of 12 on seed 23; on seed 11 29 of 78 in one sample and 2 of 54 in another.
To see it: load a big boat, land it on such a bank, then order it home (`--t=ship`, seeds 4 and 11).
What happens:
- Far shore, seed 11: as the boat lands, the captain and the 8 wood jump 24 m back over the lake to the home bank. The wood lies there, the boat lies on the other side without a captain.
- Rough bank near home, seed 4: the captain unloads and then stands 4.1 m from the landing, right beside the hull.
In both the order home is accepted and the boat never moves (watched for 30 to 45 s here, half a day in the third case). Panel: "The captain is on the way to the boat. Waiting for the captain to cast off."
Cause: villagers.gd:3492 _step_ashore and 3633 _unload_next put the captain on walkable_position(landing), the nearest free cell of the walk grid, however far that is; 3473 _captain_arrive lets them aboard only within 2.5 m of the landing. They wait 2 s and try again, for ever.
Cure: let the walk grid cover the shores a boat can reach (or set the captain down at the landing itself), and measure from the spot they were sent to.
Evidence: LAB/pics/boats/captain_left_behind_4.png and captain_left_behind_11.png; LAB/logs/boats-wship11-013033-72155.log, boats-wship4b-012612-78903.log, boats-wlost4-011708-42255.log
### 2. An order given in the evening or at night only takes effect the next morning, and the panel says the captain is on the way   [serious]
Where: any big boat at its berth. Seen: 2 of 2 orders with the captain asleep (seed 11): given at 0.76 the boat was still there after 60 s, given at 0.95 after 30 s; both left at 0.31, about 07:30. Orders by day left at once (2) or after 10 s (the captain's first walk). Confidence: high
Probably yesterday's "3 of 6 had not left after 90 s": the text is the same, though I did not have those runs to compare. Finding 1 gives the very same text by day, so it may have been that. Another way to lose an order is in controls.md, finding 2.
To see it: `--t=sail`, or send a boat out after sunset.
Cause: villagers.gd:3544 boat_order takes the order whatever the captain is doing; boat_details.gd:84 knows only "ashore" and "on the way".
Cure: wake the captain, or say "The captain sleeps until morning."
Evidence: LAB/logs/boats-wsail11-011401-25444.log
### 3. Small boats get stranded on the lake, and rowers jump ashore   [serious]
Where: a fishers hut or reed camp whose own water is cut off from the lake. Seen: stranded 2 of 2 runs (seeds 4 and 11), the jump on seed 4 only. Confidence: high
What happens: seed 4: at the end of the catch two rowers were on land at once, 21 m and 13 m away. Seed 11: one of five boats lay idle in the lake 12 m from its new berth, which is on 2 cells of water, with no way there.
Cause: a boat gets a new home without anyone asking whether it can get there: villagers.gd:3324 (_trip_tick, on the way back) and Boats.rehome. sail() then fails, _trip_landed puts the rower ashore and the boat stays out.
Cure: check water_path to the new berth before rehoming.
Evidence: LAB/logs/boats-wfish4-011815-53149.log ("JUMP"), LAB/logs/boats-wfish11-012512-75432.log (last lines)
### 4. Soldiers on their way to a boat cannot be called back   [serious]
Seen: 2 of 2 (seeds 4 and 11, two men each). Confidence: high
To see it: send men to a boat, then right click the ground elsewhere while they walk. They go aboard all the same (`--t=board`).
Cause: spearmen.gd:914 assign() leaves the walk from Boats.board_men (Spearman.task) in place.
Cure: drop a task tagged "boat" on a new order.
### 5. Sent to its own dock, a boat lands nobody and nothing   [minor]
Seen: 1 of 1 (seed 4): 20 s after docking still 2 men and 10 wood aboard; a man then sent ashore stayed aboard. From the code, another yard does unload. A right click on the bank beside it works. Confidence: high
Cause: villagers.gd:3583 turns "dock" at the own yard into "home", which has no landing.
### 6. Boats lie in one another and pass through each other   [minor]
Seen: seed 4, two big boats sent to one shore ended on the same spot; two of five small boats of one yard had the same berth. Seed 11: shared berths with several yards. Confidence: high
Cause: boats.gd:712 clear_spot and shore_stop look at buildings only; _berth_for falls back to the nearest water without looking at boats.
### 7. A yard's later boats can be moored on a puddle   [minor]
Seen: seed 4, the second of three big boats got a berth and could not be sent to a shore the other two could reach. Seed 11: one berth on 2 cells of water. Confidence: medium
Cause: boats.gd _berth_for checks for open lake (_joined) only for the slip, not for berths alongside.
## For the user to decide
- Should an order wake a sleeping captain (finding 2), or should the boat wait for the morning and say so?
- Should docking at the own yard unload, as it does elsewhere (finding 5)?
- Goods always go ashore when a boat lands; nobody can be landed while the goods stay aboard (from the code).
- There is no selling of boats and no pulling down of a boatyard in the Sandbox, so neither could be tested.
## Smaller things, from the code or one sighting
- A right click the boat cannot follow gives no answer but the plain arrow cursor. Seed 4: 3 of 4 storages were refused; the water nearest to them was a separate patch of 121 cells. shore_stop (boats.gd:932) looks only at the nearest water, not at the nearest the boat can reach.
- A captain who falls ashore with goods in hand loses them, up to 4 units (villagers.gd:5504 _drop_load). Not seen.
- A man killed on his way to a boat may keep his seat taken for good (boats.gd _boarding is cleared only on arrival). Not seen, the run for it did not finish.
## Reported by others, not repeated here
No boatwright to be had (aremol.md 1), a boat in its slip hard to click (aremol.md 6), lord not counted aboard (aremol.md 9; seen here too), cancelled boat (code-village.md 2), captain who cannot die (code-village.md 3; now seen, 1 of 1, seed 4: struck to 0 health aboard they stayed at the helm and healed).
## What held up
- Loading: 156 goods before, during and at the end, with the deck filling to 24 of 24 and no further.
- By day, with the captain aboard, every accepted sail order left at once. The first captain was hired and aboard within about half a minute.
- Lord and two soldiers board and count against the four seats.
- Fishers bring 9 fish a trip (5 of 5 trips, seed 11) and were all in at midnight.
- A captain who fell ashore recovered by the morning. When a captain was removed at the berth, a new one was aboard within 20 s, with the lord and two soldiers still in their seats.
- No boat was seen on land or in another's building in the runs that watched for it (seeds 4 and 11, about 2 days in all).
## Not tested
Aremol; unloading at dusk and by count at the far end; a captain lost out on the water; Stingers over the water at night; building boats from the queue, and a yard without a boatwright; trips under bridges; orders while paused; goods left on a shore nobody can walk to; seeds other than 4 and 11.
