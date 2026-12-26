# Aremol, the Lake Town
Runs: 1 long live game (windowed, 16 min, real clicks and keys where not said otherwise): map's own seed 4417 loaded 3 times, seed 11 once, a random one once (N key). 1 probe run of 3 days on 4417, 3 days of the self-playing settler (LAB/bot.gd) on 4417.
All pictures: LAB/pics/aremol/a/P_<name>.png. Log: LAB/logs/aremol-a-005034-4984.log.
Script errors in the log all come from my own tool calls (console `recruit pick` after a closed talk, test scripts). None came from play.

## Findings (worst first)
### 1. On the lake map nobody can ever build a boat: the start has no boatwright and there is no way to get one   [blocker for this map]
Where: Aremol, from the start. Seen: 2 of 2 starts (4417, 11). Confidence: high (play + code).
To see it: start Aremol, click a peg on the shore, hover the boatyard in the ring: greyed, "Needs a boatwright".
What happens / should happen: the town (8 decks) and the pirate island can only be reached by boat (the lord's paths end 22 m and 51 m short of them). A player sees shore, water and fog, and never gets to the two main sights of the map.
Cause: `Villagers.start_crafts = ["carpenter"]` (villagers.gd:609), aremol.tscn sets nothing else. The code has no other source of a boatwright: newcomers are plain folk, apprentices need a master, wandering masters were removed on purpose. The only recruit here, Sten, is a mason and sits in the town across the water. The boatyard's own reason line gives no hint.
Cure: start Aremol with a boatwright as well (start_crafts), or let the fishing village have one.
Evidence: P_15_ringboat, text "Needs a boatwright". Everything below about the town and the island needed the console: `craftsman boatwright`.

### 2. After the lord falls against outlaws he comes to at home and gallops straight back at the same man, alone, without any order   [serious]
Where: pirate island; the code is shared, so it should hit every map with outlaws. Seen: 2 of 2. Confidence: high.
To see it: land with the lord on the pirates' island and let him be struck down (second try: I set him there by script).
What happens: he wakes by the fire at (-38, 40) and at once rides off for the pirate at (1, -18). As the lake is in the way he rode south, then up the whole west side to the map's edge (-107, 18), then back again, looking for a way. Any order of the player stops it.
Cause: outlaws.gd:1175 `_deal`: `player.hurt()` already teleports him home, then the same blow still calls `lord_attack(o)` (he is "not moving"). `lord_target` is also never cleared on `fell`. `_lord_tick` only stops for a new walk order, and `teleport` gives none.
Cure: clear lord_target on player.fell, and return from _deal if that blow felled him.
Evidence: log lines "fell 1 (-38.4, 39.9)", then (-34,53), (-24,60), (-15,62), (3,65), all with target (1,-18).

### 3. Sten is paid and then cannot come: recruits cannot board a boat   [serious, once 1 is cured]
Where: the lake town. Seen: 2 of 2 (second time with boat and wood placed by script). Confidence: high.
To see it: sail to the town, talk to the "!", bring his 5 wood, "here, take it", go back to the boat, sail home.
What happens: he says "lead the way, my lord. i'm right behind you", walks to the deck's edge and stays there (stage WAIT) while the lord sails off. The wood is gone, the mason never joins, his "!" stays over the roofs.
(The wood came by console `recruit pack`; the rest was played, with the answers picked by script.)
Cause: HamletFolk._come_along (hamlet_folk.gd:857) only walks; Boats takes the lord and spearmen (board_lord, board_men), no folk.
Cure: let a following recruit take a seat when the lord boards, or have him turn up at the village by himself.
Evidence: P_52_sten_left, P_90_sten2 (his "!" on the town's west deck, the lord at home).

### 4. Sten speaks the lines of the dry-land hamlet   [serious, once 1 is cured]
Where: the lake town's talker. Seen: 1 of 1, fixed texts. Confidence: high.
What he says in a town of 16 houses on stilts, reached by boat: "oh! someone came up the old road", "we're the reed folk - a few huts and a well, that's all of us", "dug it and lined it myself!" (there is no well), "mind the woods on your way back".
Cause: HamletFolk.DIALOG is used as it is; Aremol sets no `lines` of its own.
Cure: own lines for Aremol, or no recruit there until its story is written.
Evidence: P_42_talk, P_44_talk_1.png and _2.png.

### 5. One press of N throws the running game away, and here it also leads to broken maps   [serious]
Where: Aremol and Sandbox (every map without a story). Seen: 1 of 1 by key. Confidence: high.
What happens: N makes a new random map at once, no question, the settlement is gone (seed 4417 with 6 buildings became 795749 with 5). (A pause menu was on screen, but the game had been unpaused by my script.) Aremol is laid out by hand for its one seed. On seed 11 the town's hall lies 3.3 m under its deck, so the main square is empty, and the pirates' west fire burns on open water with its wall standing in the lake.
Cause: chapter_1.gd:2150 KEY_N -> randomize_seed; the island's plan (fires, cells 71 and 66) has fixed places whatever the shore looks like. Why the hall sinks: Village._place (village.gd:3391) sets a building on the lowest ground under the four corners of its box. If one corner reaches over the deck's edge, that is the lake's bed (-3.9), and the hall goes down there (measured -3.95 = bed - 0.05).
Cure: take N out of play (or ask first), and never on Aremol.
Evidence: P_61_s11_town (no hall), P_62_s11_island (fire on the water, left).

### 6. A big boat lying in its slip can hardly be clicked: the boatyard takes the click   [serious]
Where: any boatyard with a slip. Seen: 1 real click on the hull selected the yard; then measured at 3 zooms on one yard. Confidence: high.
What happens: only 2 % (closest zoom), 7 % and 9 % of the boat's clickable area select it, a few pixels at the stern/bow end over the water. Elsewhere the boatyard's panel opens, and that panel has no way to the boat. A player cannot tell how to give the finished boat an order.
Cause: map_controls.gd:338-345, buildings are asked before boats.
Cure: ask boats before the boatyard they lie in, or list the boats in the yard's panel to click.
Evidence: P_33_aboard, P_36_slip_near.

### 7. Townsfolk cross the water where no gangway lies and are 3 m down on the lake's bed on the way   [polish]
Where: Aremol, round the hall's deck: about (28.2, 27.5), (26.9, 31.1), (35.1, 32.6). Seen: some 20 different people in 3 days on 4417, also on 11. Confidence: high.
What happens: they walk to the edge, are gone for a moment (figure at -3.87, planks at -0.67, water at -1.7) and pop up on the next deck. The lord's own path grid counts such a spot as walkable too.
Cause: the walk grids step 0.6 m, and the gap between two decks is about 0.6 m, so neighbouring points lie on both sides and nothing checks the water between (town_walks.gd STEP; HamletFolk._place takes the lake bed's height).
Cure: join points only if the middle between them is on a deck too, or keep the height of the last plank.
Hard to notice: two of the spots lie behind or beside roofs, and in my stills one cannot make the person out. Measured by the probe, not seen.
Evidence: log lines "FIND townsman ... stands in water", LAB/probes/aremol/struct.gd.

### 8. Esc with a boat selected opens the pause menu and keeps the boat selected   [minor]
Seen: 3 of 3. Every other selection is let go first. The next click on the map then meets the menu's buttons (mine ended the game that way, most likely on "Chronicle").
Cause: MapControls._escape (map_controls.gd:245) lets go of all kinds of selection, boats are missing there.
Cure: let Esc drop the boat first. Evidence: P_81_town_night (menu and boat panel together).

### 9. The boat's panel does not count the lord   [minor]
"Aboard 0 / 4" with the lord sitting in it, "2 / 4" with him and two spearmen, though he takes one of the four seats (Boats.free_seats). Seen: 2 of 2. Evidence: P_74_isl_b.

### 10. Stinger nests stand in open water   [polish]
Where: 4417 at (35.4, 66.1), just south of the town, in the middle of the creek; seed 11 has two. The lord gets no nearer than 7 m to the first. Evidence: P_21_nestwater.

Also: the ring's texts leave the picture when the peg is low on the screen (name visible, "Choose a building" / "Needs a boatwright" cut off at the lower edge): P_14_ringshore.

## For the user to decide
- Pirates and the island: a boat with the lord and two spearmen lay 9 m off the south beach for a whole day and night. The band was alarmed all that time but did nothing (they have no bows, their boats never sail). Landed with two spearmen, both spearmen and the lord fell within seconds against 15 men (map's own numbers, Confidence: 1 try). I found nothing to win there: no takeover (known to be open), no loot I could see.
- The lake town: no building on its decks (all 8 cells closed, 0 spots), no trade, nobody but Sten to talk to. After the talk with him there is nothing to do there.
- Nothing on the map tells the player that a town and an island are out on the lake: start is a black fog, no line, no goal.
- Refugees, traders and the broken ferry of the user's sketch are bare land (known from the notes, not a fault).

## What held up
- Seed 4417 by eye, near and far, day and evening: town, decks, piers, moored boats, smoke, lights on the water and the island all look finished. No holes in the decks (8 decks sampled every 0.25 m), no ground poking through, no townhouse in another (60 houses), every deck reachable on foot from the hall, nothing sunken or floating on this seed.
- Boats, once there is a boatwright: yard built in half a day, big boat built, captain finds his way aboard, lord and spearmen board, sail to town and island, land on a deck and on a beach, step off on dry ground.
- Living: 3 days alone with no orders 50 -> 105 food, 60 -> 36 wood. The settler bot after 3 days: 4 -> 9 people, 120 food, 123 wood, 10 buildings, nobody hungry, nobody lost, no Stinger deaths. Nearest nest 57 m from home.
- Spots enough by the shore for fishers, huts, reed camp and boatyard within the carpenter's range.
- No script errors from play in about 20 minutes.

## Not tested
- N in a clean running game (my one try had the pause menu on screen and the game unpaused by script). A second run waited for a slot from 01:10 to 01:16 and never started. It is ready to use: `python3 LAB/lab.py --who aremol --scene aremol --probe LAB/probes/aremol/last.gd --time 110 -- --what=n` (never run so far, so check the script itself too). It presses N four times in a clean game, lists what stands wrong on each new map, then lets the lord fall against outlaws in the Sandbox (finding 2).
- Nights after the first: whether Stingers go for the lake town's people. Seen only: none came there or home in 3 days.
- The lord's walk over the gaps between the decks (7) as a player sees it.
- Finding 2 on other maps (Chapter I's bandits, `--outlaws=n` in the Sandbox): from the code it should happen there too.
- The land beyond the village: road to the west rim, the broken ferry, the marsh in the south and east were only looked at from above.
- More seeds than 11 and 795749 in detail (a player only gets them through N). On 795749 the hall stood as it should.
- Goods by boat, beds and winter, more than 4 days.
