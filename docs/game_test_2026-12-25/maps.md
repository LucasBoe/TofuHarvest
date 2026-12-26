# Generated maps
Runs: far fewer than asked. The computer was overloaded (load 180 to 265 on 10 cores) and test slots were scarce. In the extra time until 01:18 the seed sweep waited for a windowless slot from 01:10 on.
- Sandbox seeds 1 to 7: real generator, village plan and nests, headless, without the level around it (LAB/probes/maps/quick.gd). Seed 1 also with all building spots (light.gd).
- Sandbox seeds 77, 830129, 6 and 2: whole maps rolled in one windowed game, pictures of 6 and 2.
- Sandbox seeds 6 and 3 played by LAB/bot.gd at up to 8x (seed 6: 1.5 days).
- Not one seed of Chapter I, Aremol or Splintered Bog.

## Findings (worst first, at most 10)
### 1. In the Sandbox the N key throws the running game away and rolls a new map, without asking   [serious]
Where: Sandbox; Aremol too (from the code, not seen). Seen: 1 of 1 (a simulated key press in the running game: seed 77 became seed 830129 at once). Confidence: high
To see it: play the Sandbox, press N.
What happens / what should happen: the map with everything built on it is replaced, no question asked. Tested on a fresh map, nothing had been built yet. The key sits among those in use (B, G, H, P).
Cause: scripts/levels/chapter_1/chapter_1.gd:2150, KEY_N calls map.randomize_seed() whenever `story` is null. Aremol is laid out by hand for seed 4417, so there N would also give a map nobody looked at. Chapter I and Chapter II with their stories on are safe. Cure: only in debug builds, or ask first.
Evidence: LAB/logs/maps-pics-010433-67150.log, the two STATE lines

### 2. The Sandbox can put a monster nest right beside the clan hall, and it costs people on the first day   [serious]
Where: Sandbox (random seed each start). Seed 6: 10.2 m from the fire (same number in the full game); seed 2: 16.1 m; seed 7: 17.6 m. The other four: 20.9 to 26.8 m. Seen: 1 of 7 seeds next door, 3 of 7 nearer than 20 m. Confidence: high for the place, medium for the harm (one game played)
To see it: `python3 LAB/lab.py --who x --scene sandbox --windowed --time 150 --probe LAB/bot.gd -- --seed=6 --sp-settle --sp-speed=8 --sp-days=2`
What happens / what should happen: in that game villager Arn was struck down on the first afternoon (time of day 0.62), 14.6 m from home and 8.9 m from the nest, and one villager of four was gone by the next dawn. Nobody rescued him: the bot does not, a player could. Nothing more got built after that: 4 buildings and 3 open sites from the first noon until the run ended at day 1.5, with wood piling up from 26 to about 100 (cause not found; he may have been the only carpenter, or the sites lacked something else). The same bot on seed 3 (nearest nest 26.8 m) had nobody struck down in the first day, 6 buildings and 5 people at the next morning. One game each. Known already that nest guards hurt people by day; new is that the map itself sets them on the doorstep. Guards wake for anybody within 6.5 m and follow up to 9 m from their nest (monsters.gd:181). The fire's light holds them off only in the fire's cell and those around it.
Cause: scenes/levels/sandbox.tscn has settings of its own without nest_clear and nest_quiet, so both are 0 (land_settings.gd:203). Chapter I and Aremol have 5.5 and 3.5 cells (54 and 34 m). Cure: give the Sandbox values of its own.
Evidence: LAB/logs/maps-bot6-011115-13861.log (NESTS, FELL_AT), LAB/logs/maps-bot3-*.log (comparison), LAB/pics/maps/s6_near.png (the pink hive left of the hall), s2_near.png

## For the user to decide
- Should the Sandbox keep nests away from the first fire as Chapter I does, or is a nest next door part of the draw?

## What held up (Sandbox seeds 1 to 7 only)
- Every map had a dry fire cell with the hall planned on it, a neighbouring hamlet (5 to 9 cells, 6.2 to 7.0 cells away) that can be walked to, and a road to it.
- No building was impossible. Nearest spot a villager can walk to, from the fire's cell: carpenter and farm 7 to 8 m, bog pit 9 to 14 m, reedcamp 6 to 14 m, woodcamp 8 to 18 m, fishers hut 6 to 21 m, boatyard 6 to 21 m. All within 3 cells (29 m) of the fire, so in the carpenters' range with a workshop near the fire. Seed 1 in full: 74 spots within 29 m, every kind of building fits on at least 4.
- Water cuts off nothing for villagers: they reach 99 to 100 % of the land (water covers 8 to 11 %; checked on a 1 m grid, the game's own is 0.4 m).
- No script errors from any generated map, also when rolled again and again in one game (4 maps).
- A whole new map took 5 to 6 s in the window under this load (terrain and cells about 2 s of it).

## Not tested
- The seed sweep as asked (100 Sandbox seeds, 30 each for the others): 7 seeds are too few to find rare bad maps.
- Whether the same seed gives the same map twice: the check is written (plan.gd, quick.gd --twice) but never ran.
- Chapter I: road in, clearing, wreck, hamlet, smiths, bridge and outlaw camp. In play Chapter I always uses seed 60094, Aremol 4417 and Splintered Bog 96531, so other seeds there matter only for N and --seed.
- Pictures of three more bad seeds. tools/stress.gd.
- To go on: `python3 LAB/lab.py --who maps --script-main LAB/probes/maps/plan.gd --time 600 -- --plan=chapter_1:60094:1,aremol:4417:1,splintered_bog:96531:1,sandbox:8:400`, then `python3 LAB/probes/maps/sumq.py 'LAB/logs/maps-[QP]*'` (use full paths).
