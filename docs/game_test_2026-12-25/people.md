# People, professions and the panels about them
Runs: 28 that got into the game, all Sandbox, seeds 4 and 11. Probes in `probes/people/`, logs `logs/people-*.log`.
The computer was overloaded (load over 200), so the runs were short and fast: at most 3.2 game days.

## Findings (worst first)

### 1. If the only carpenter dies before the apprentice is halfway, nobody can ever build again, while the workshop's panel promises "Dagny becomes the master once taught."   [serious]
Where: Sandbox, seeds 4 and 11. Seen: 2 of 2 tries. Confidence: high
To see it: build a carpenter's workshop, click it, "Take on" an apprentice, let the carpenter die within the first day of the two (bandits, Stingers by night; console `lose <name>`). Or `./go.sh craft25b craft "" 100 "--seed=11 --share=0.25"` in `probes/people/`.
What happens: the apprentice stays an apprentice for good (taught 0.51 of 2 days, the same 0.45 days later), every site says "No carpenter left", every building is locked with "Needs a carpenter". The seat cannot be freed: the panel has no button to dismiss them. With the apprentice past halfway it is fine (they stand in, finish the hut and learn on; seen with seed 11, `--share=0.6`).
What should happen: some way back, or at least a true sentence.
Cause: `villagers.gd:8756` `_learn` stops without a master unless the apprentice can stand in, and `:8509` `_stands_in` needs half the course. `building_details.gd` `_seat_spec` (about line 479) prints the promise for every apprentice without a master.
Cure (idea): let an apprentice alone learn on slowly from the start, or say "Nobody left to teach Dagny" and offer to call a carpenter.
Evidence: `pics/people/workshop_no_master.png` (seed 4), `logs/people-craft25b-011457-36601.log`, `logs/people-craft25-011720-22529.log`

### 2. On seed 11 the recruit Sten (mason) stands behind a barrier: the lord can talk to him across it, but he has no way to the village   [serious]
Where: Sandbox seed 11, hamlet west of the fire, Sten at (-68, 26); the lord comes only to (-67, 24), 2.1 m away on the other side. Seen: the missing way in 3 of 3 runs on seed 11; on seed 4 the same check found a good way. How many maps are like this is not known (maps.md found the hamlets of seeds 1 to 7 walkable). Confidence: high for the missing way, medium for the hiring (played twice: once to the end; in the second the lord left the fire again at once, and Sten had not joined and was still on his side; the lord was put beside him by the probe, but an earlier run rode there from the fire and the talk began across the barrier too)
To see it: Sandbox seed 11, bring 5 wood to the hamlet, hire Sten, ride home, look for him in the people panel. Or `./go.sh lord3e lord3 "" 120 "--seed=11"` (the ways) and `./go.sh lord8w lord8 "--windowed 320x180 --fps 60" 130 "--seed=11"` (the hiring) in `probes/people/`.
What happens: Sten takes the 5 wood across the barrier, says he comes, and stops once the lord is 12 m away. When the lord reaches home, Sten "joins": the village counts 5 people and a mason, but he stands at (-47, 30), 51 m from the fire, and was still there 0.6 days later. Nothing says that he cannot get through.
On the full map of the land, the way from Sten's side to the fire ends 51 m short of it, at (-47, 30). A lord put on that side by the console's `recruit talk` is caught there too: every order home then finds no way, with no message.
What should happen: a recruit can always walk to the village.
Cause: not found; what blocks (river, wall or forest) was not looked at. `village.gd` (about line 700 to 727) picks the hamlet's cells by river, rim and ground, and I saw no check there that they can be walked to.
Cure (idea): after the map is made, ask `player_paths` for the way from the recruit to the fire and move him, or lay a bridge, if there is none.
Evidence: `logs/people-lord3e-012741-82578.log`, `logs/people-lord3a-012642-76870.log`, `logs/people-lord11-012444-73787.log`, `logs/people-lord8w-013051-94070.log` (the hiring), `logs/people-lord6w-012820-85944.log` (the ride there)

### 3. Newcomers get the name of a soldier who already lives there   [minor]
Where: Sandbox. Seen: seed 4 "Rurik" the helper and "Rurik" the spearman, seed 11 "Silke" twice; in 5 runs. The people were added by the console's spawn, which picks names the same way as an arrival; the 4 people who arrived by themselves in two 3-day runs had free names. Confidence: high
To see it: seed 4, add a few people, hover the people number in the top bar: both stand in the list.
What happens: two links with one name in the people panel; a message or bark about "Rurik" can mean either.
Cause: `villagers.gd:7791` `_new_name` looks at villagers and kept names only, `spearmen.gd:3250` `_new_name` at soldiers only. By the numbers (4 villagers and 2 soldiers from 32 names) about one new Sandbox village in four starts with such a pair already; computed, not counted.
Cure (idea): one list of used names for both.
Evidence: `pics/people/panel.png`, `logs/people-ui-011539-38164.log`

### 4. The people panel lists boat captains as "Helpers", but the bar's helper number leaves them out   [minor]
Seen: from the code, not seen. Confidence: medium
Cause: `villagers.gd:7701` `roster()` puts everybody without a workplace under Helpers; `:8373` `helper_names()` counts only those whose job is helper.
Cure (idea): an own row "Captains".

### 5. Stopping a fishers' hut or reedcamp may set a worker who is out in a boat ashore at once   [minor]
Seen: from the code, not seen. Confidence: medium
Cause: `villagers.gd:1432` `_fit_crew` sends the crew home when they carry nothing, without looking at whether they are on a boat trip; `_drop_task` then calls `_end_trip` (`:3346`), which puts them on the landing.
Cure (idea): let them finish the trip first, as somebody carrying a load does.

### 6. A selected recruit's panel closes without a word on the moment he becomes a soldier   [polish]
Where: Sandbox, seed 4. Seen: 1 of 1. Confidence: medium
What happens: the villager's panel closes, nothing is selected any more. What should happen: his new panel as a soldier opens.
Evidence: `logs/people-train3-011825-47073.log`

### 7. A workshop without any carpenter still offers "Makes: bows / shields / ram"   [polish]
Where: Sandbox, seed 4. Seen: 1 of 1. Confidence: high
What happens: the three buttons look usable though nobody can work at the bench.
Evidence: `pics/people/workshop_no_master.png`

## For the user to decide
- Newcomers are announced by nothing but the changing number in the bar (for deaths see nights.md #2, the same gap). A short "Rurik has come to live here"?
- The people list does not mark somebody who lies fallen; they stand in it like everybody else.
- Growth on `main` is slow: 4 villagers became 6 in 3.2 days with free beds and food (seeds 4 and 11). Already changed on the `multiplayer` branch.

## What held up
- **The recruit on the ride home** (seed 4, 2 runs): keeps 1.5 to 6 m behind the lord at 3x and at 8x, as far as the runs went (25 m from the fire).
- **Numbers:** the probes compared the top bar with the real people every frame: no wrong number in any of the village runs (the rides did not watch it), not while men train, die, get stopped or arrive.
- **Soldiers and population:** two men trained: population 9 to 7, soldiers 2 to 4, mouths stay 11. A recruit who only follows the lord is not counted yet.
- **Beds:** 18 people with 14 beds: 4 without; hut broken: 10 without; mended: 4 again.
- **Carpenter:** only the workshop can be ordered first; the rest of the ring gives its reason; "No carpenter left" on the site and one call, not many. A carpenter who has only fallen still counts, and the hut can be ordered.
- **Stopping and starting a workplace** three times: crew back to full, helper number right each time.
- **People panel:** opens on hover, stays on click, a real click on a name selects him, his death closes his panel and takes him off the list.
- Told by others, so not repeated here: free places not taken by idle helpers (economy #1, code-village #1), men who stop just before the end of their training (units #1).

## Not tested
Smith and forge, order of who goes hungry, more than 3.2 days, people lists of the other settlements on Splintered Bog, the bark of recruits who wait for a trainer, the boat captain and boat trip (the one run found no room for a fishers' hut).
