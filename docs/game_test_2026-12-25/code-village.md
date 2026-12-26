# The village code (villagers, village, construction, storage, economy, ox carts, hamlet folk, settlement, tools, building damage)
Runs: 3, all Sandbox at 8x, no window (seed 4 for 240 s, seed 11 for 190 s, seed 4 again for 95 s: captain, boats, mending); no script errors. One Splintered Bog run got a slot at 01:14 but had not finished loading after 2.5 minutes, so findings that need that map are from the code only. The computer was very busy (load about 200): most of the time went into reading.
Probe commands: `cd LAB; python3 lab.py --who code-village --time 240 --probe $PWD/probes/code-village/<file> --grep CV` followed by the end given at each finding.

## Findings (worst first)

### 1. A workplace finished while the helpers carry something stays empty, with idle helpers standing beside it   [serious]
Where: Sandbox, seed 4 (reed camp) and seed 11 (gatherers' hut); the rule is the same on every map. Seen: 2 of 2. Confidence: high
To see it: no free bed (or Chapter I before the train-men quest, where newcomers are off). Let a workplace be finished while every helper has something in their hands. Lab: probe c.gd, `--scene sandbox -- --seed=4 --t=carry --scale=8` (the probe switches newcomers off and finishes the building at once)
What happens: the reed camp has 0 of 1 workers (the hut 0 of 2), while all 3 helpers idle for the 60 game seconds watched. After Stop work and Resume work it is full at once. By its code the panel gives no reason for it. Should happen: a helper takes the place once their hands are free.
Cause: villagers.gd:1389 `_hire` skips helpers who carry something and puts the rest on `_open_jobs` (1404); a worker's death does the same (5559). Only newcomers (1261) and people sent away from another workplace (1610) take from that list, and `_fit_crew` counts the open place as filled. With one free bed a newcomer takes about 4 days (ARRIVALS_PER_BED 0.25), with none they never come.
Cure: about once a second offer the open places to idle helpers, as ox_carts.gd:1295 already does for the ox driver.
Evidence: logs/code-village-sand-010036-47766.log: "crew 0 of 1, helpers [Harl, Brit, Tilda] (idle 3), open places 1", then "after stop and resume: crew 1 of 1"; the second log (code-village-sand2-010626-82053.log) says the same with "crew 0 of 2 ... idle 3" and "crew 2 of 2"

### 2. Cancelling the boat being hammered gives its materials back, and the next boat in the queue comes out in its place, paid only in part   [minor]
Where: boatyard, Sandbox seed 4. Seen: 2 of 2 (two runs). Confidence: high
To see it: queue a small boat, wait until the boatwright hammers, queue a big one, right-click the small one off. Lab: probe c.gd, `--scene sandbox -- --seed=4 --t=boat --scale=8`
What happens: the small boat's 2 wood and 5 reed come back at once; when the hammering ends a BIG boat is launched, after the small boat's shorter building time. It costs only what helpers happened to bring to the yard meanwhile: 4 wood and 7 reed of 4 + 9 in the first run, 4 and 5 in the second - so 2 and 4 reed are saved, and the big boat takes 14 s of hammering instead of 26. Without helpers it would cost nothing (from the code). Should happen: the boatwright stops, fetches the big boat's materials and hammers again.
Cause: villagers.gd:3025 `unqueue_boat` refunds and swaps the order but leaves the boatwright in St.CRAFT; `_boat_done` (3219) launches whatever is first and never checks `need`.
Cure: when the front boat is taken off, send the boatwright at that yard into a new round.
Evidence: logs/code-village-sand-010036-47766.log and code-village-cap-011057-3741.log: "small cancelled: stock wood 162 reed 81, order big, need 13 units", then "boat came true: fleet [big]"

### 3. While aboard, the captain of a big boat cannot fall: at 0 health he "falls" again every frame and stays at the helm   [minor]
Where: any map with big boats; Sandbox seed 4. Seen: 1 of 1. Confidence: high
To see it: a hungry village with the captain aboard. Lab: probe d.gd, `--scene sandbox -- --seed=4 --t=captain --scale=8` (the probe empties the food store and sets both people's health low)
What happens: `_think` (villagers.gd:2003) runs `_helm_tick` for a captain aboard before it looks at DOWN, and `_helm_tick` (3500) sets him back to WAIT; `_fall` (5485) never takes him off the boat. So a starving captain sails on, writing a "FELL" line to the log every frame, until he steps ashore in the evening and falls for real (in the test he was dead the next morning, after 350 falls); with the boat away from its berth he stays aboard all night too. As long as he counts as living, the specialists do not go hungry (6411).
Cure: `_fall` lets go of the helm and puts him ashore; `_think` checks DOWN / CARRIED first.
Evidence: logs/code-village-cap-011057-3741.log: "captain WAIT aboard true health 0.00 falls 144 | helper DOWN health 0.00 falls 1"

### 4. One of the fallen, carried by the lord to another village by day, can leave a building site there waiting for ever   [minor]
Where: Splintered Bog (needs two villages). Seen: not, from the code. Confidence: medium
What happens: `move_to` (6033) lets them join, which at once reserves a unit for a site there; `_rest` (5818) lays them down without giving it back, and once up again their next round overwrites it. The site never gets its last unit. Way out: cancel the site and place it again.
Cure: `_rest` calls `_drop_task` first.

### 5. A helper called from a mending job to a farm never puts up its fences   [minor]
Where: Splintered Bog (damaged buildings, palisade breaches). Seen: not. One try in the Sandbox proved nothing (the farm hired another helper than the one mending); from the code only. Confidence: medium
What happens: `w.mend` is only cleared in `_leave_mend`, not by `_hire` or `_drop_task` (1909). `_think` (2082) then takes his fence walk for a palisade walk (`_wall_walked`), which ends at once.
Cure: clear `w.mend` in `_drop_task` or `_hire`.

### 6. Arms and forge work fetch each material from ONE place that holds all of it; split over two storages, the workshop can stand idle without a reason   [minor]
Where: any map with two storages. Seen: 0 of 1, from the code only. Confidence: low
What happens: `_bow_task` (villagers.gd:4340) counts all the wood in the village, but `Storage.source` (storage.gd:291) wants one place holding the whole amount, and `bench_info` (4331) shows no "waiting for wood" then. The smith (3857) works the same way. In my test (7 + 7 wood, a battering ram of 8) the ram WAS made, because helpers brought 4 loose wood to the workshop first; it can only stick when no loose wood lies about.
Cure: fetch what there is in the nearest place and come back for the rest, or at least show "waiting".

### 7. A boatyard badly damaged while the boatwright carries a unit: that boat is never finished   [minor]
Where: a map with beasts that wreck buildings and a boatyard. Seen: not, from the code. Confidence: low (rare)
What happens: `set_broken` (1500) calls `_drop_task`, which gives back only a unit not yet picked up, then empties his hands; the unit is missing from both `need` and `delivered`. Way out: cancel the boat, queue it again.
Cure: use `_drop_load` there, as a fall does.

## For the user to decide
- Helpers off their hands never move to a finished workplace by themselves (finding 1). The code comments call the open places "left open for newcomers", so part of it is meant. No decision of yours on it was found. Should idle helpers fill them, or should the panel at least say "waiting for a newcomer"?

## What held up (read; no fault found)
- Goods: hauls, bench and forge loads, a site's unit and ox cart loads are given back or laid down loose when somebody falls, dies or is called away; a cancelled site gives its materials back; Storage corrects its own count against the stock.
- Lists: deaths and graduations do not change the list of people while it is being walked; beds and crews are kept right when a building breaks or is stopped; moving people to new homes always ends.
- Loops and time: every open `while` in village.gd, ox_carts.gd, storage_visit.gd and hamlet_folk.gd has an end; work, hunger, tool wear, mending and ox carts run on game time. Real time is used only where it should be (talks at 8x, dust, how often the ox driver speaks).
- Packed arrays: fields are written back after a change; no lost `as` copies found.
- No division by zero found; empty lists are checked before a random pick.
- The three Sandbox runs (several days in all) gave no script error or warning.

## Not tested
- Findings 4, 5 and 7 in play: the Splintered Bog run did not finish loading in time. The probe for 4 and 5 is ready: probes/code-village/e.gd with `--scene splintered_bog -- --sandbox --seed=4 --t=move,mend --scale=8` (never run yet, so check it first).
- village.gd only in parts (sites, fields, fences, open loops): its 4,476 lines are mostly map building.
- Saving, multiplayer and Chapter I's own story code.
- Crafts being taught, and hamlet talks, were read but not played.
