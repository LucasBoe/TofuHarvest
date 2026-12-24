# Maps of the multiplayer: the same everywhere? fair? (24 Dec 2026)

Branch `claude/mptest-maps-25b268`, four commits, nothing pushed:
- `5defb11` fix: the map check at the start of a game compares the road graph too.
- `22e1cc0` test scripts `tools/tests/mp_maps.gd`, `mp_maps_compare.py`, `mp_maps_starts.py`; `0e2018f` adds the nest distances (`mp_maps_nests.py`).
- `c66239b` **Prototype, not for merging:** the two cures for finding 1, switched off (`Village.cure`), and `tools/tests/mp_cures.gd`.

**In short:** every computer made the same map, Apple and Intel chip alike. The starts are sound but not equal: on a third to a half of the maps some homes cannot reach each other on foot, and on most maps one player has no place for a fishers hut near home while another has.

## What was run
| what | how much |
|---|---|
| Fairness, seeds 0-59, 2/3/4 players | 180 maps, seen by every player (540 starts) |
| Apple chip against Intel (Rosetta), whole maps, part by part | 146 maps |
| the same, land only | 54 more maps |
| the same, only where cells are strewn | 1,797 maps |
| Real games | 6: 2 players seed 3 (twice) and 6, 3 players seed 5, 4 players seed 7 (twice); one Intel player in seeds 5 and 6 |
| Last digits changed on purpose | 87 maps with cell middles off by a last digit, 72 with angles off |
| Buildings for 40 people ordered | 540 starts, plus 90 more with careful placing |

All without windows; the computer was busy with other tests (load 10-86) nearly all the time.

## Findings, most serious first

### 1. Homes that cannot reach each other on foot (wrong; the user's decision how to solve)
**Noticed as:** soldiers sent to a neighbour stop at a river bank and stand there.
| players | maps with such a pair | pairs |
|---|---|---|
| 2 | 22 of 60 | 22 of 60 |
| 3 | 31 of 60 | 66 of 180 |
| 4 | 25 of 60 | 89 of 360 |

The game's own path search was asked. Worst seeds, a home shut in on 4-7 % of the dry land (my own reckoning from the walkable ground): 2 players 6, 36, 7, 45; 3 players 55, 23, 35, 43; 4 players 38, 55, 56, 0, 28. With 4 players on seed 24 all four are apart.
**Cause:** rivers lined with dark forest; walkers pass neither. Reckoned again by me from the walkable ground (179 cut pairs there, two more than the game's own search finds): with the forest open all 179 would be joined, with the water open 166. `Village._plan_starts` (`scripts/core/village/village.gd:343`) chooses by distance and ground and never asks for a way.
**A road helps:** laid from home to home it opened 39 of 39 cut pairs tried (a road is free and bridges the river), but nothing tells the player so.
**Even with a way** it is often long: at least twice the straight line for 35 of 96 pairs in the runs with roads; the longest of all 180 maps is 7.3 times.
**Cures:** measured, see "Cures for finding 1, measured".
**Repro:** `tools/mplab.py --scene res://scenes/levels/sandbox.tscn --players 1 --time 600 --script tools/tests/mp_maps.gd -- --maps-seeds=6,7 --maps-players=2 --maps-slots=all --maps-ways --maps-fair=/tmp/ways.jsonl`

### 2. No fishers hut for some (design question)
**Noticed as:** the fishers hut has no place near home, the neighbour has several.
Starts with none within 3 cells of the first workshop: 25 of 120 (2 players), 48 of 180 (3), 70 of 240 (4). Maps where one has none and another has: 23, 41 and 52 of 60. Worst: 2 players seed 34 (10 places against 0), 3 players 41 (13 against 0), 4 players 9 (12 against 0).
**Cause:** `_plan_starts` does not look for shore. Everything else needed fits at every start; a second workshop nearer the water moves the range.

### 3. Laying a road stops the picture for 0.9-3 s (wrong)
0.9-1.6 s with 2 players' maps, 1.1-2.2 s with 3, 1.3-3.0 s with 4, on the busy computer (135 roads).
**Cause:** `Land._roads_laid` (`scripts/core/land/land.gd:1368`) makes all plants, all ways and all grass of the map anew for each road. From the code, not measured by me: the others' machines do the same when the road arrives (`scripts/net/neighbours.gd:868`).

### 4. The map check missed other road numbers (fixed, `5defb11`; never seen in a real game)
**Would be noticed as:** a neighbour's roads and bridges lie somewhere else on one's own screen.
Roads are sent as numbers of the road graph's edges. `MultiplayerLevel.fingerprint` compared terrain, cell middles, homes, nests and the number of trees, not that graph. If another computer's sums differ in the last digit, the numbers can jump while the rest looks alike.
**How likely:** not once between Apple and Intel. With the last digit changed on purpose in a tenth of the cells: 28 of 87 maps numbered otherwise, 15 of them unnoticed. With only the angle functions off by a last digit, which is what I would expect of another system (assumption): 0 of 72. So the fix is a safety net, not a cure for something seen.
**Cause of the jump:** `LandGenerator._vkey` (`scripts/core/land/land_generator.gd:2020`) joins corners by rounding to 2 cm; a corner on a rounding edge becomes two.
**Test:** `-- --maps-finger=1000_3,1001_3,1004_3,1011_2,1022_4,1024_2,1028_2`: without the fix 7 of 7 unnoticed, with it all 7 noticed. A real Apple/Intel game with the fix starts as before.
**Still not compared by the check:** rivers, heights, cell borders, mushrooms, where trees stand (only how many), walkable ground, building pegs. All were alike in every comparison above, apart from finding 6.

### 5. Split road corners, in single player too (small, not fixed)
The same rounding leaves 1-8 split corners on 82 of 87 maps (250 in all): borders that meet there are not joined in the road graph, so a road should not be able to turn there. Found in the data; what it does in a game is my assumption. A fix changes the road graph of every map, so I left it.

### 6. One's own fire is solid, a neighbour's is not (cosmetic)
The only thing that differs by who looks at the map: 32-40 points of walkable ground, all within about 4 m of a home. One can walk through a neighbour's fire. Cause: `Village._keep_off` (`village.gd:429`) keeps off the halls (with 0.3 instead of 0.2 margin), not the fires.

### 7. A second map in the same level keeps old wear (cosmetic, not in multiplayer)
`Land.regenerate` reckons the walkers' ways before the worn ground of the last map is cleared. Seen on 3 of 146 maps, as slightly other walking costs. Only when a map is made anew in the running level (sandbox).

## Cures for finding 1, measured
Seeds 0-59, 60 maps per number of players, 180 in all; the game's own path search was asked. Figures are 2 / 3 / 4 players.
| | today | (a) other homes | (b) paths, as few as join all | (b) paths, each to each |
|---|---|---|---|---|
| Maps with a cut-off pair | 22 / 31 / 25 | 2 / 7 / 11 | **0 / 0 / 0** | **0 / 0 / 0** |
| Pairs cut off | 22 / 66 / 89 | 2 / 14 / 41 | 0 | 0 |
| Way against straight line, middle | 1.2 / 1.6 / 1.6 | 1.2 / 1.5 / 1.6 | 1.2 / 1.2 / 1.2 | 1.2 / 1.2 / 1.2 |
| the same, longest | 3.6 / 4.5 / 7.3 | 3.5 / 4.5 / 7.3 | 1.5 / 2.5 / 3.4 | 1.5 / 1.6 / 1.5 |
| Ways twice the straight line or more | 32 / 27 / 36 % | 31 / 31 / 37 % | 0 / 5 / 9 % | 0 % |
| Ways within 6.5 of a nest (guards wake) | 79 / 76 / 73 % | 74 / 76 / 76 % | 80 / 70 / 77 % | 80 / 68 / 74 % |
| Ways within 2.5 of a nest | 32 / 37 / 34 % | 33 / 39 / 29 % | 5 / 6 / 5 % | 5 / 2 / 2 % |
| Closest homes, cells | 7.5 / 8.2 / 7.0 | 6.9 / 6.1 / 7.0 | as today | as today |
| Homes with a nest within 15 units | 22 / 40 / 61 | 24 / 39 / 59 | as today | as today |
| Homes without shore within 3 cells of the home | 13 / 36 / 66 | 13 / 34 / 62 | as today | as today |
| Maps whose homes move | - | 26 / 33 / 22 | 0 | 0 |
| Path on the map, cells (middle) | - | - | 13 / 24 / 32 | 13 / 36 / 67 |
| Extra loading, middle (most) | - | 0.2 / 0.3 / 0.4 s (1.4 s) | under 0.03 s | under 0.03 s |

Ways are counted only where there is one. (a) with (b) for the maps where (a) finds no homes: 2 / 2 / 1 maps still cut, the same long ways as (a).

**I would take (b), each to each.** It is the only kind that leaves no pair cut off and no way longer than 1.6 times the straight line; it moves no home and costs no time to speak of. Joining with as few paths as possible does it too, with half as much path for 4 players, but then the way to one neighbour can lead through another's settlement. (a) is no cure by itself: homes that can reach each other are not always to be found, they come closer together, and the long ways stay.

**What (b) does not cure:** most paths still pass a nest close enough to wake its guards (50-60 of 60 maps have a path within 6.5 of one). Nests could be kept off the paths, as they are laid afterwards; not tried. An attacker then has an open road from the first day, which is a question of taste for the user.

**How it was done**
- (a) goes through sets of home cells, the nearest to today's first, at least 6 cells apart, 300 sets at most. Whether they would be joined is reckoned from a rough raster of dry ground, river banks and dark forest after the land round the homes is shaped. That was wrong on 5 of 180 maps (2 players seeds 24, 45; 3 players 43, 44; 4 players 58: said joined, is not), and it moved the homes on 20 maps where today's are joined. No set was found on 16 maps (6 with 3 players, 10 with 4); more than 300 tries might find some.
- (b) lays roads of the game's own road graph, bridges included, from lord to lord once the halls stand. It looks like any road; I have not looked at a picture.
- **Every machine alike:** same homes, paths and terrain planned as the first and as the last player, 900 of 900; Apple and Intel (Rosetta) alike, 75 of 75 (seeds 5-9).
- **Check of the measuring:** "today" agrees with the earlier run on all 600 pairs. Only the maps were tested, not a whole game with a cure switched on.
- Repro: `tools/mplab.py --slots 2 --scene res://scenes/levels/sandbox.tscn --players 1 --time 1200 --script tools/tests/mp_cures.gd -- --cures-seeds=0-9 --cures-out=/tmp/cures.jsonl` (on commit `c66239b`)

## Nests near home (asked later by the parent session)
30 maps per number of players (seeds 0-29), 270 starts, each seen as its own player. "Pegs" are the building pegs open within 3 cells of the first workshop. Distances in the game's units; nest guards wake at 6.5 (`GUARD_WAKE`, `scripts/core/units/monsters.gd:181`), a cell is 9.8.
| | 2 players | 3 players | 4 players |
|---|---|---|---|
| Home to nearest nest: least / middle / most | 7.4 / 20.4 / 29.7 | 9.4 / 19.1 / 30.4 | 7.8 / 18.2 / 28.8 |
| Farthest less nearest home on one map: middle / most | 5.3 / 16.5 | 6.3 / 21.0 | 11.3 / 19.7 |
| Homes with a nest within 10 / 15 units | 2 / 8 of 60 | 3 / 19 of 90 | 7 / 35 of 120 |
| Pegs within 6.5 of a nest: middle / most | 7 % / 14 % | 7 % / 14 % | 7 % / 16 % |
| Pegs within 10 of a nest: least / middle / most | 0 / 22 / 37 % | 6 / 21 / 39 % | 7 / 23 / 40 % |
| Starts with no peg within 6.5 | 2 of 60 | 1 of 90 | 0 of 120 |

- **It hits nearly everyone.** 267 of 270 starts have pegs where the guards wake, 5 or 6 of about 75 as a rule. One badly off (20 % or more of the pegs within 10) and another nearly not at all (5 % or less) on the same map: 2 of 90 maps, 2 players seeds 14 (30 % against 0) and 25 (22 % against 0).
- **What differs between players is mostly the home's own distance.** Seed 11 with 4 players: 19.7, 10.8, 10.3, 20.9 units. In the parent session's four-bot game on that seed the two near homes lost most (50 and 44 people, against 35 and 11). That fits, but four settlements of one game prove nothing.
- **Are the nests the same on all machines today? Yes.** Same places in the same order in all 180 maps, seen by every player. `_split` leaves out `village.cells`, the homes of all players, and the own fire counts only when `nest_clear` or `nest_quiet` is set.
- **If somebody just set `nest_clear` and `nest_quiet`:** each machine would clear its own home only, and the nests would differ. Tried with Chapter I's 5.5 and 3.5: other nests for each player on 12 of 12 maps (seeds 0-5, 2 and 4 players), and the map check notices all 12. Pokes at nests are sent by number, so they would hit another nest.
- **Cause:** `Nests.build` (`scripts/core/units/nests.gd`) takes `village.hearth_cell`, one's own home. It would have to measure from all `village.starts`. The own home then had its nearest nest 52 units away and no peg within 10 of one, so those values are strong; with four homes they could clear most of the map (not tried).

Repro: `tools/mplab.py --slots 2 --scene res://scenes/levels/sandbox.tscn --players 1 --time 1200 --script tools/tests/mp_maps.gd -- --maps-seeds=10-14 --maps-players=2,3,4 --maps-slots=all --maps-no-parts --maps-fair=/tmp/nests.jsonl`, then `tools/tests/mp_maps_nests.py /tmp/nests.jsonl`; with `--maps-nestclear=5.5,3.5` and without `--maps-no-parts` for the last point.

## How fair the starts are
| | 2 players | 3 players | 4 players |
|---|---|---|---|
| Homes apart, cells: least / middle / most | 7.5 / 10.2 / 11.9 | 8.2 / 10.1 / 11.7 | 7.0 / 9.4 / 14.5 |
| Closest homes, seed | 59, 39 | 16, 26 | 49, 41, 29 |
| Nearest nest, cells: least / middle / most | 0.7 / 2.1 / 3.2 | 0.9 / 2.0 / 3.1 | 0.8 / 2.0 / 3.1 |
| Most unequal nests, seed | 57 (0.8 against 2.8), 11 | 23 (1.0 against 3.1), 39 | 16 (0.8 against 2.8), 34 |
| Building pegs in range: least / middle / most | 54 / 73 / 90 | 55 / 76 / 88 | 50 / 76 / 89 |
| Fewest pegs, seed | 14, 55 | 55, 45 | 49, 14, 23 |

Land within 3 cells of the first workshop, fewest to most over all starts: meadow always 3 cells, wood 1-21, swamp 7-28, shore 0-14.
How many of a kind fit there, each kind alone:
| | fewest-most | typical gap best to worst on one map (2 / 3 / 4 players) | widest gap |
|---|---|---|---|
| huts | 10-60 | 7 / 14 / 17 | 2 players seed 14: 51 against 10 |
| farms | 2-10 | 1 / 2 / 2 | 3 players seed 36: 8 against 3 |
| fishers | 0-13 | 3 / 5 / 6 | 3 players seed 41: 13 against 0 |
| woodcamps | 1-22 | 2.5 / 6 / 7 | 2 players seed 7: 22 against 4 |
| reedcamps | 11-53 | 7 / 10 / 16 | 32 apart |
| digpits | 4-46 | 4.5 / 11 / 15 | 32 apart |
| training camps | 41-88 | 9.5 / 16 / 19 | 41 apart |

No player number has an advantage (middle of the pegs by player 72-78).

## Room for 40 people
I ordered 22 buildings for 40 people inside the first workshop's range, each on the nearest free peg. Everything but the second farm and, without shore, the fishers huts fitted nearly always; all 22 fitted in 8 of 120, 18 of 180 and 12 of 240 starts. The farm lacks room because other buildings took the 3 meadow cells first. With the farms placed first and the rest kept off the meadow (30 maps, 90 starts, seeds 60-69), everything but the fishers huts fitted at 90 of 90 starts, both farms with all their fields at 75. So there is ground enough for 40 people, if the meadow is kept for farms; fishers huts were short at 37 of the 90.
Building ranges of the first workshops never overlap: 0 of 600 pairs, closest 6.5 cells.

## Loading
- Making the map: 4.1-6.4 s (2 players), 5.0-10.5 s (3), 5.5-11.4 s (4); middle 4.7 / 5.9 / 6.6 s.
- Real games, start to play: 8.4-9.6 s (2), 14.8 s (3, waiting for the Intel player; the others were done after 9.6 s), 10.6-11.6 s (4). Nearly all of it is one frozen picture (6-15 s), because the level is built in one go.
- Memory at the most, per game: 491-547 MB (2), 518-567 MB (3), 598-610 MB (4).
- No seed failed and none took very long. "No room for player" never came.

## What held up
- Apple against Intel: 143 of 146 whole maps the same to the last bit; the other 3 are finding 7. 54 of 54 land-only maps and 1,797 of 1,797 strewings the same.
- Real games: check always passed, no errors or warnings; all parts the same between the players but finding 6.
- 540 of 540 starts: hall, fire and the 4 people on sound ground, nobody stuck, hall ground at most 1.2 m uneven.

## Not tested
- A Windows or Linux PC, or a real Intel Mac (Rosetta runs Intel code on this Apple chip). My assumption: plain sums come out alike there, only the angle functions of the system may differ.
- Loading times on an idle computer; long stalls of the graphics card (no window).
- Mushrooms and trees in windowless games keep no positions; their strewing was run again in the test and compared instead.
