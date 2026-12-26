# Nights (Sandbox, Chapter I's free play)
Runs: 2 of my own (Sandbox seed 4, self-building village of 4 to 6, 3 nights and half of the fourth, cut by the deadline: log nights-grow-011011-64487; Sandbox seed 11, 14-19 people in huts by the fire, 7 nights and half of the eighth, nobody cutting wood: log nights-big-010510-64485) and the night data of the economy tester's self-playing Sandbox village (log economy-e11, 11 days, 4 -> 20 people). The game slots were full from 00:52 to 01:05, so most of the rest is "from the code, not seen".
## Findings (worst first)
### 1. A village without any wood is as safe as one with a burning fire   [serious]
Where: Sandbox seed 11. Seen: 2 whole nights and half of a third with no wood, no torches and the fire in embers, 16 Stingers out: nobody stung, nobody even hurt. Confidence: high that it is so; whether it is meant so I could not find written anywhere
What happens: the fire "burns low", but its light ring keeps every Stinger out as before, and the people in the ring need no torch. Running out of wood costs nothing at night. (Everybody in that village lived and worked within 10 m of the fire; people farther out would be missing their torches.)
Cause: hearth.gd:48 only sets CentralFire.low (looks); the light the Stingers mind is the cells' heat (monsters.gd:1443 _fire_lit), which never changes. Cure: shrink the heat to the fire's own cell while `starving`. (If it is meant so: see below.)
### 2. When someone falls or dies, the player is not told   [serious]
Where: Sandbox and Chapter I at home. From the code, not seen. Confidence: high
What happens: a hit sound at the place, the person lies there, and next morning (0.27) they are dead and the population is one less. No note, no shout, no mark on the edge of the screen - but the only cure is that the lord rides there and carries them home before dawn.
Cause: Villagers.fell (villagers.gd:100) has no listener in the game; the folk's shouts (shortage_barks.gd) know only torches, hunger and low food. Cure: a shout or a marker on the fallen.
### 3. The better housed the village, the surer the fallen die   [serious]
Where: all maps. From the code, not seen. Confidence: high
What happens: only people WITHOUT a bed (sleeping by the fire) go out to fetch the fallen, and only within 2.5 cells of the fire. Once everyone has a bed nobody ever comes, however near the door they lie.
Cause: villagers.gd:5851 _rescues asks for `w.house == null`. Cure: let the nearest one at home get up when nobody sleeps by the fire.
### 4. People set out for work while all the Stingers are still out: most stings fall at dawn   [minor]
Where: Sandbox, seed 4 (my second run, stopped at the deadline) and the economy tester's village. Seen: seed 4: 6 stings on villagers in the run, 4 of them between 0.28 and 0.30 (6:45-7:10) on people walking to or carrying at work 10 to 13 m from the fire, all with beds, torches lit or just out; economy village: 7 of 12 recorded mornings someone had just been stung (health 8 of 10; once 4 people), 5 of 11 evenings. Nobody died of it. Confidence: high for the times, medium for "most at dawn"
What happens: work starts at 0.258-0.282 (6:12-6:46), the Stingers hide at 0.2775-0.3025 (6:40-7:15). Torches burn till 0.29, but three Stingers dare a small torch and 16 are about. At dusk the bells ring at 0.794 (19:03), about 22 s at 1x after the first Stinger rises (0.70).
Cause: villagers.gd:530 WORK_START 0.27 against monsters.gd:85 HIDE_AT 0.29 (the comment there says it is meant); audio_manager.gd:43 BELLS_DARK. Cure: start work at about 0.30, bells at RISE_AT as on the Splintered Bog.
### 5. Someone stung down just before the morning dies within seconds, just after it they have a whole day   [minor]
From the code, not seen. The fallen die at the next 0.27 (villagers.gd:5768 _lay_down). Stingers still fly from 0.258 to 0.3025, when people are out: a fall at 0.262 leaves about 2 s. Cure: at least half a day.
### 6. In the Sandbox nothing says that the fire is out of wood   [minor]
The tag "No wood: the fire burns low" is the story's (road_home.gd:2792). The Sandbox has only the sinking flames, a small red "!" and the tooltip "Torches are out". "Survive the night" is the story's too: without one it never shows (chapter_1.gd:2134); with one it shows from 0.70 to 0.29, a little before the last Stingers are gone. From the code.
## For the user to decide
- Nights never get harder: 16 Stingers and 3 guards per nest on every night of the run, whatever the day or the size of the village (monsters.gd:496 _night_count: from the swamp cells alone, 16 at most). They only get easier, with each nest destroyed.
- What kills most over ten days: nothing. 0 deaths in 7 1/2 nights (19 people) and 0 in 11 days (20 people); seed 4: none in 3 nights and half of the fourth. A compact village needs no soldiers, no walls and no wood at night.
- A destroyed nest gives no goods and no word about its real reward, the quieter nights.
- In the Sandbox the lord killed in the dark stands by the fire at once, whole again, without a word (player_rider.gd:488).
## What held up
- Everyone is indoors by 0.82 (19:40) every night; those still out at 0.78 were on their way home, at most 10 m from the fire.
- Nobody was stung indoors (`outdoor()` lists only people who are seen outside); no Stinger stuck for more than 40 s; all gone by 0.33 (7:55) each morning.
- Wood order: torches out first (at 3 wood left), then the fire (0 wood), as meant.
- Fire and torches for a village of 4 -> 20: 42 and 72 wood in 11 days, no strain.
## Not tested
Nests by play (men needed, losses), soldiers on night watch, torches one by one, night at 8x against 1x (at low fps a dive may step over its goal: suspicion only), pause at night, fog of war at night, Chapter I's own free play; findings 2, 3, 5 and 6 are from the code only. The run for these waited for a slot until 01:16:51, and I stopped it a few seconds later, still loading, because it could not have finished by 01:18. So it has never been tried out and may need a fix first (about 3 minutes, no window):
`python3 LAB/lab.py --who nights --name mega --time 230 --fps 200 --probe LAB/probes/nights/mega.gd --grep '^[A-GPX] |MEGA|FELL' -- --seed=4`
