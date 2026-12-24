# Growth, gifts, long games, and the maps played alone (24 Dec 2026)

Branch `claude/mptest-growth-c2e490`, on top of `multiplayer` (07fac34). Nothing pushed or merged.
- `3edd889` **fix**: gifts and payments counted twice while the goods still fly (`storage_visit.gd`, 12 lines).
- `69153cf`, `a0b7444`, `356cc99`, `6d3f5b2` test scripts: `tools/tests/growth_bot.gd`, `gift_test.gd`, `sp_test.gd`, `traffic_bot.gd`.

**In short:** the fast growth works: 20 people by day 2.5 to 4 and, on two of three maps, 40 by day 5 to 7, where the old rules gave 6 to 18 people after ten days. Food never ran short. One real bug: gifts could be multiplied by clicking again; a fix is ready. The biggest open point: nest guards kill people by day, which costs about half of the growth and sooner or later the last carpenter, after whom nothing can be built. With the guards kept in, nobody died.

## What was run
| What | Games | Players | Length |
|---|---|---|---|
| Growth, new rules against old (villagers.gd from before 8dd224e), multiplayer map | seeds 11, 12, 13 as pairs with Stingers; earlier runs on 11 and 12 without | 1 | 10 days each, 16x at most |
| Nest guards on against off | seeds 11 to 15 alone; seed 11 with four players | 1, 4 | 10 and 12 days |
| Sandbox against multiplayer map, same builder | seeds 11 to 14 | 1 | 10 days |
| Growth, sandbox, this branch against 61db188 | 1 pair, seed 11 | 1 | 5 to 6 days |
| Gifts | seed 11 (old code), 12 (fixed), 14 (old code) | 3, 3, 2 | 60 to 190 s |
| Gifts on a bad line (200 ms, 5 % loss), fixed code | 6, seeds 13, 15, 16 | 3 | 45 to 100 s |
| Long game with war | seed 12 | 2 | 20 days (620 s, 8x) |
| Long game, the parent session's `long4`, only read by me | 1 | 4 | 23 days (1380 s, 4x) |
| Traffic at fixed sizes | seed 11 | 2, 2, 4 | 75 to 80 s |
| Maps alone | sandbox, Chapter I (start, errand, free play), prologue, Splintered Bog (start, hill, quarry), Aremol | 1 | 30 s to 5 days |

A bot built from a fixed list. A person will place buildings better and can clear nests. The computer was overloaded throughout.

## Findings, most serious first

### 1. Gifts can be multiplied (wrong, can be exploited) - FIXED in 3edd889
**A player notices:** give 5 wood, right-click the neighbour's building again within about a second, and 8 arrive.
| Case | Old code | Fixed |
|---|---|---|
| Second click while the goods fly | 5 packed, 8 arrive | 5 |
| Five clicks while the game is paused | 5 packed, 25 arrive; I saw no limit | 5 |
| Goods clicked back down right after giving | 5 arrive and 4 return to one's own stock | 5 and 0 |

- **How often:** each case 2 of 2 on the old code (seeds 11 and 14); 0 of 2 on the fixed code (seed 12, and seed 13 on a bad line).
- **Cause:** `hand_over` in `scripts/core/village/storage_visit.gd:270` counted goods still in the pack although the neighbour had already been told of them. `scripts/net/neighbours.gd:1164` (`_errand_step`) also runs while paused.
- Chapter I payments use the same function, so they had the same fault. That is from reading the code, not from a test.
- **Reproduce:** `tools/mplab.py --players 2 --time 60 --seed 14 --script tools/tests/gift_test.gd --grep "GIFT|Stock count" -- --gift-only=twice,paused,putback` (without 3edd889).

### 2. Nest guards kill by day: about half of all growth is lost to them (can ruin a game; the cure is a design question)
**A player notices:** people fall in daylight at the same spots, day after day, and newcomers take the empty jobs there and fall too.

**Proof:** the same games with only the nests' guards kept in (`Monsters.guarded = false`, by day and night; the Stingers that raid at night, map and bot unchanged). Nobody fell in any of the 9 villages.
| People at the end | Guards as they are | Guards kept in |
|---|---|---|
| Alone, day 10, seed 11 | 18 (42 fell) | 50 (0 fell) |
| seed 12 | 34 (55) | 69 (0) |
| seed 13 | 40 (38) | 70 (0) |
| seed 14 | 36 (49) | 63 (0) |
| seed 15 | 44 (19) | 67 (0) |
| **Five villages together** | **172** | **319 (so 46 % lost)** |
| Four players, seed 11, day 12 | 13 + 19 + 37 + 25 = **94** (118) | 55 + 58 + 54 + 54 = **221** (0), so **57 % lost** |

**The parent's `long4`:** 156 of 158 fell within 10 m of a nest, the other two within 15 m; about 150 by day. Each player's deaths belong to one to three nests: Ada's all 37 to one 20 m from home, Bo's all 56 to one 26 m away, Di's all 14 to one 11 m away; 40 of Cy's 51 to one 25 m away.

- **Cause:** guards wake for anyone within 6.5 m and chase to 9 m, by day too (`scripts/core/units/monsters.gd:180-183`, `_near_nest` at 1457). Village work takes no notice of nests, nor does the choice of jobs for newcomers (`_take_open_job`, `villagers.gd:1637`).
- **Keeping buildings away is not enough.** My bot put none within 11 m of a nest (17 m for gatherers, reed and wood cutters). People still fell: their work and the ways to it reach further. In solo games mostly helpers, fishers and farmers; in `long4` gatherers and farmers.

**The sandbox has it too** (one simple builder on both maps, 10 days, seeds 11 to 14; the maps differ, so compare roughly):
| | Fell | Within 10 m of a nest | People on day 10 |
|---|---|---|---|
| Sandbox | 0, 2, 21, 15 | 38 of 38 | 44, 14, 26, 32 |
| Multiplayer map, alone | 5, 9, 3, 29 | 46 of 46 | 8, 20, 8, 41 |

**Could a player see and avoid it?** (read from the code, not watched on screen)
- The game shows: the hive itself, a shriek as the guards climb out, a sound and a health bar when someone is hit, and the fallen lying there until morning. All of it only where the camera is, and before mp-night's `0397446` only the host heard the shriek.
- The game does not say: anything in the HUD. `Villagers.fell` is connected nowhere in the game, so there is no message, no mark on the map and no line from the others. The people count drops the next morning. The building ring gives no warning near a nest.
- The fallen can be saved until morning: the lord carries them home by right click. The bot never does, and a player who is not looking will not know. Soldiers can destroy a nest; the bot does not do that either. So a careful person will lose less than these numbers.

**Possible cures, for the user to choose:** keep nests away from homes; let work avoid nests; or say it ("Tilda has fallen by the nest"). `nest_clear` cannot simply be switched on in `multiplayer.tscn`: `Nests.build` measures from the machine's own hearth (`nests.gd:97` and `318`), so each player would get other nests. It would have to measure from all `village.starts`. The Bog's 2.5 cells (24.5 m) would not be enough: Bo's deadly nest lies 26 m from home. Chapter I and Aremol keep 5.5 cells (54 m) clear. I did not test any of these cures.

### 3. The carpenter dies there too, and then nothing is ever built again (design question)
**A player notices:** building sites stand for the rest of the game with "No carpenter left".
- **How often:** with guards, all 5 solo villages were without a carpenter by day 10, and all 4 villages of the four-player game by day 12. Without guards: 0 of 9.
- With the simple builder the only carpenter fell at a nest in 6 of 8 villages, twice on multiplayer maps on day 1: those two stayed at 8 people for good.
- **Cause:** the one carpenter walks to every site, and nobody can learn the craft once the last one is gone. No replacement is the user's own decision, made before multiplayer, where nobody can load an older save.

### 4. Tools run out by day 5 to 8 and cannot be replaced (design question)
**A player notices:** woodcutting and other tool work drops to half speed for good.
- No smith can be had in a multiplayer game or the sandbox. 8 tools at the start, 0 left on day 5.5, 6.25 and 8.25 with the new rules; 7.25, 8.25 and not within 10 days with the old.
- **Cause:** half speed is `tool_wear.gd:50`. The forge can only be ordered while a master smith is there (`zones.gd`, `people_reason`), apprentices need a master, and the only smith joins in Chapter I (`assault.gd:1639`, `smiths_flee.gd`). Newcomers never bring a craft. The one way in is the developers' start option `--crafts=smith`. All this is from the code. Gifts only move tools about. The same holds for masons and boatwrights in multiplayer.

### 5. On a bad line a player can fail to join, and the game begins without them (wrong, rare on a home network)
**A player notices:** "No answer from that address." after 8 s, while the others see all three names and start.
- **How often:** 2 of 6 three-player games at 200 ms and 5 % loss. The message was logged in the second; the first looked the same, but I was not logging reasons yet. mp-sync saw it twice too ("Never in").
- **Cause:** the host takes the player in at once, but `JOIN_TIMEOUT` (8 s, `scripts/net/net_session.gd:52`, checked in `_process`) ends the attempt if the answering list is late. That fits the log; the late list itself I only infer.
- The others then waited 10 s and 26.6 s for "go".
- **Reproduce:** `tools/mplab.py --players 3 --time 65 --seed 15 --lag 200 --jitter 80 --loss 5 --script tools/tests/gift_test.gd --grep GIFT -- --gift-only=two --gift-wait=20` (repeat a few times). No fix from me: connection code is mp-lobby's.

### 6. Clicking the hall of a player who has left does nothing (cosmetic)
The lord rides there, keeps the goods, and no message explains why (`neighbours.gd:1164`). Seen once.

### 7. Planks given away are lost (theoretical)
5 given, 0 arrive, 3 of 3. `neighbours.gd:1192` accepts only goods listed in `Economy.START`. No sawmill can be built in multiplayer, so nobody can own planks today.

## Growth in numbers
Day on which each size was reached, multiplayer map with Stingers:
| | 10 | 20 | 30 | 40 | Day 10 |
|---|---|---|---|---|---|
| Seed 13, new | 1.0 | 3.0 | 4.1 | 5.3 | 40 people, 38 died |
| Seed 13, old | 4.9 | - | - | - | 18 people, 0 died |
| Seed 12, new | 1.0 | 2.5 | 4.25 | 7.25 | 34 people, 55 died |
| Seed 12, old | 6.0 | - | - | - | 15 people, 5 died |
| Seed 11, new | 1.0 | 4.1 | - | - | 18 people, 42 died |
| Seed 11, old | - | - | - | - | 6 people, 10 died |

Sandbox, seed 11, no deaths: **36 people on day 5; before, 8 on day 5 and 9 on day 6.** Same building list in both.

**What holds growth back:** deaths at the nests first (see 2). Without them, beds, meaning the carpenters' time. Never food. Space ran short 14 times on seed 13, given my bot's spacing rules.

**Too easy to feed?** One farm and one fishers' hut feed roughly 50 mouths, and stock stood at 330 to 601 on day 10 with the new rules. So the "three days of meals" condition for fast growth is nearly always met and hardly acts as a brake. A village left alone grows to 8 and does not starve within 10 days.

**Soldiers' meals and torches:** in the long war game one player grew to 86 people with up to 30 soldiers, and food still rose to 1302. (The other sank to 6 to 12 people through deaths, see 2.) That run was topped up with goods whenever a stock fell below 40, so it is weak evidence. Everyone eats 0.5 food a day; torches cost about 0.6 wood per person a day, against 36 to 49 from one woodcamp.

## What held up
- **Gifts:** all goods except planks, mixed packs, 30 small gifts, a full store (30 of 30), two givers at once, gifts during war (accepted), and with the hall and stores broken. On a bad line gifts arrive late but complete (all goods, mixed packs, the repeated clicks; two givers at once complete once the test waited 20 s longer). If the lord is struck down or the receiver or host leaves, the giver keeps the load. No script errors, no "Stock count off".
- **Long games:** 0 script errors, 0 orphan nodes in both. `long4` memory went from 387 to 431 MB, nearly all in the first 12 days, then flat. The war game went from 357 to 393 and 407 MB, growing with its people. Production ran to the end.
- **Traffic, sent per player:**

| Figures per player | Players | Client | Host |
|---|---|---|---|
| 12 | 2 | 2.7 kB/s | 3.3 kB/s |
| 57 (40 people, 17 soldiers) | 2 | about 11 kB/s | 11.7 kB/s |
| about 116 (86 people, 30 soldiers), long war game at 8x | 2 | 11 to 16 kB/s, peak 22 | not reached: the host's village had shrunk |
| 57 | 4 | 29 to 34 kB/s | **91 to 104 kB/s, peak 110** |

  About 0.8 Mbit/s for the host in a full four-player game: no trouble for home WLAN. This is volume only; I did not test a real WLAN.
- **Maps alone:** no script errors on any of them.

| Map | Result |
|---|---|
| Sandbox | 5 days, 36 people |
| Chapter I from the start | waits for the player, nobody arrives early: correct |
| Chapter I, errand | 2 days, 4 to 28 people; again 3 days with 3 beds kept back: stops at 17 of 20, as it should |
| Chapter I, free play | 5 days, 31 people |
| Prologue | starts and stands for 30 s |
| Splintered Bog, start / hill / quarry | 2.5 days, 14 people / 1.5 days, 14 to 31 / 3 days, 26 of 26 beds |
| Aremol | 4.35 days, 35 people |

- **Fast growth and the stories (from the code):** Chapter I holds newcomers back until the training step (`train_men.gd:83`) and keeps the smiths' beds free (`smiths_flee.gd:435`). The Bog holds them back until the tower is his. "Beds for all" steps stay solvable, since newcomers come only for free beds. I found no story step that the growth breaks.

## Not tested, or only weakly
- **61db188 comparison:** only the sandbox was run on the old state. The other maps were judged on this branch alone, where they showed no errors.
- **Stories:** no chapter was played through; the maps ran without a player's input.
- **Frame time:** 8 to 35 ms up to 40 people, 60 to 140 ms with 60 to 86 people at 8x, but the computer was overloaded, so this is no verdict. Worth one clean measurement with 80 people.
- **Stuck people:** not measured directly.
- **A long peaceful game of my own:** never got slots. For peace I rely on `long4`.
- **Growth numbers** rest on three seeds per rule set with Stingers. The planned soldiers-and-growth run was spoilt when its carpenter died on day 2.
