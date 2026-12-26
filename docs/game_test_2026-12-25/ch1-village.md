# Chapter I, second half (Jon, rebuilding, smiths, tools, the end)
Runs: see "What was played" at the end. The story runs on one fixed map (seed 60094; key N is off while the story plays), so other seeds matter little here.
## Findings (worst first, at most 10)
### 1. If Bram dies before the whole rebuild is laid out, nobody can build and Hedda never sends for Jon: the story stops   [blocker, rare]
Where: Chapter I, the first evening and night in the village. Seen: 1 of 1 run (Bram killed by the probe once the workshop stood; that he can die there by play is from the code). Confidence: high that the story stops, medium on how often it happens
To see it: play from the homecoming (`--beat=homecoming --fires-out --autotalk`), order the workshop, and let Bram fall that night without carrying him home (a fallen villager nobody reaches dies at dawn: villagers.gd:5781; only people without a bed fetch the fallen: :5848). The clock starts at 0.45 and the beasts come at 0.70, which is about one minute at 1x, so the first night usually comes before everything is laid out.
What happens / what should happen: every building is locked ("No carpenter to build it"), the rebuild's goal stays up and no quest follows. Hedda should send him for Jon, as she does when Bram died at the wagon.
Cause: road_home.gd:1306 looks for a missing carpenter once, at the homecoming. After that _rebuild_workshop (:1815) and _rebuild_village(true) (:1947) wait for sites nobody can lay out (zones.gd:360), so _errand (:2031), which would ask for Jon, never starts. Cure: end both waits when carpenter_count() is 0 and start _fetch_brother.
Evidence: logs/ch1-village-dead-010757-77412.log. Bram gone at 0.56 on the first day; a full day later (0.62) still the goal "Rebuild the workshop and woodcamp" with no hint, the woodcamp's goods all brought but nobody building, all 13 buildings locked, Jon's errand not begun.
### 2. With anything else on the horse, the food for Ulf does not fit, and nothing says why   [minor]
Where: the smiths' trade. Seen: 1 of 1 run. Confidence: high
To see it: put 1 wood on the horse, then load food for Ulf: it stops at 4/5.
Cause: the pack holds 5 (player_rider.gd:61) and Ulf wants 5 (smiths.gd PRICE_FOOD). storage_visit.gd:409 _take returns without a word when the pack is full, and pack_lesson.gd goes on saying "Food in its list: onto your horse (4/5)". (That the click lesson keeps asking is from the code.) Cure: a hint "The horse is full: put the wood back".
Evidence: logs/ch1-village-chain-011335-21000.log: with 1 wood on the horse it stopped at {wood 1, food 4}; further clicks did nothing, with no hint line and no note.
### 3. "Rebuild the village" stays up with every step ticked until an apprentice is taken   [minor]
Seen: 2 of 2 runs (hut, farm and storage ticked, the goal still up). In the longer one it went the moment the apprentice was asked for. The grey button is from the code. Confidence: high
Cause: road_home.gd:2031 _errand waits for _apprentice() (:2418) before it finishes the rebuild's goal and Hedda's "We have roofs again". With no free helper the "Take on" button is grey (villagers.gd:8318), so the player cannot even do it. Cure: let the two run side by side.
Evidence: logs/ch1-village-chain-011335-21000.log (40 s to 81 s); logs/ch1-village-play-011102-77413.log (ticked while Jon was still being fetched).
### 4. The hut hints know only reed, but a hut also needs 2 mud   [minor]
Seen: from the code, not seen. Confidence: medium
Cause: buildings.gd:81 (hut: 6 reed, 2 mud, 2 wood), :86 (farm: 6 mud). road_home.gd:1922 _stock_rebuild tops up reed and wood only; train_men.gd _hut_wants_reed and smiths_flee.gd _kin_quest look for missing reed only. The village starts with 12 mud: a farm and three huts use it up. Then the hint says "build huts for newcomers" while the hut waits for mud. Cure: the same hint for mud (a Bog Pit).
### 5. The trade's steps can all be ticked while the trade is not done   [polish]
Seen: 1 of 1 run that "Ride to Ulf" stays ticked after a visit without food; both ticked at 5/5 was not reached. Confidence: high
To see it: ride to Ulf without food, go home, load 5 food: "Food on your horse 5/5" and "Ride to Ulf" are both ticked, though he must ride there again.
Cause: smiths.gd _show_trade ticks the ride with `met`, which stays true after the first visit. (The hint "Ride to Ulf: pay him" is right.)
Evidence: logs/ch1-village-chain-011335-21000.log.
### 6. "Hedda wants a word" vanishes when he rides home at night, and she says nothing until morning   [polish]
Seen: from the code, not seen. Confidence: medium. That she waits for the day is meant (transcript); only the vanishing goal misleads.
Cause: road_home.gd:2279 clears the goal as soon as he is in the village, whatever the hour. Cure: "Hedda wants a word in the morning".
## For the user to decide
- Both carpenters dead before the training camp stands, with no apprentice: the chapter cannot be finished, and only the "No carpenter left" label and one shout say so. (No wandering carpenter is your decision of 21 December.) Should the game say that the chapter is lost, or offer a way back?
- Jon says "For a while" and Bram trains an apprentice "for when Jon goes back", but nothing in the chapter ever makes Jon leave.
## What held up (from reading the code)
- Jon, the smiths walking in and their folk at the reed hamlet cannot be hurt on the way: no beast goes for them.
- Every talk that takes the floor gives it back, also when its speaker is gone; everyone called over is let go again.
- Hedda, Ulf or Wido dead: every later beat has someone else to say it.
## What was played
Four starts on the story's own map (headless but for one), sped up. The probe topped up goods, finished buildings at once and moved the lord to Ulf and back:
- homecoming with Bram killed: one full day (finding 1);
- errand up to Jon's ride: stopped while he was leading Jon home;
- errand with Jon home: Hedda's word on the smiths, the first visit to Ulf without food, loading the horse, the apprentice (findings 2, 3 and 5). All these talks ended cleanly;
- one more ended before anything happened.
No script errors in any of them. The machine was overloaded (loading took 60 to 115 s).
## Not tested
- By play: Jon's walk home, the trade itself and the bridge, tools into the store, training, the smiths' flight, the forge, the kin quest, the judgment, riding on and the end card; night falling in between; quests in another order.
- One warning in the log, cause not looked for (my probe also adds goods): "Stock count off: 26 reed counted, 25 there - count corrected" (storage.gd:168).
