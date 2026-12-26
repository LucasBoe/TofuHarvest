# Multiplayer with yesterday's fixes all merged

**Out of date since 03:57:** the fixes are merged into `multiplayer` (0e8c790), the clashes and the three faults below are reported solved. See the main report.
Runs: 26, with 1, 2 and 4 players, maps 4, 7, 11, 12, 14, 41, 4711; clone LAB/mpgame (0b978a7). The computer was overloaded (load 200 to 270): a game needed 40 to 120 s to start, so there was time for one run of most checks, not two.

**Added at 01:35: the answer below holds for `multiplayer` as it stood at c0d642e. Since then 1e1832f ("no war between players") was committed there, and with it four of the seven branches no longer merge cleanly:** `mptest-war` (scripts/core/units/outlaws.gd, scripts/net/neighbours.gd), `mptest-lobby` (neighbours.gd), `mptest-sync` (neighbours.gd, tools/mp_bot.gd, tools/mplab.py), `mptest-growth` (tools/mp_bot.gd). `mptest-maps`, `mptest-night` and `mptest-screens` still merge. All seven together clash with it in outlaws.gd and neighbours.gd. Checked with `git merge-tree` only; nothing was played with 1e1832f. War is gone there, so the rows `f71c252`, `8102b40` and `1435325` need a new look.

**Can the seven branches be merged as they are (into c0d642e)? Yes.** They merge without a conflict, the merged game ran without a crash or a script error of its own, and no fix made another one useless. Two pairs do disturb each other (findings 2 and 3), both in rare places and without damage. One fix does only half its work, merged or not (finding 1). All three need a few lines and can be done before or after merging.

### Where they clash with 1e1832f (read from the code, not run)
- outlaws.gd, `catch_arrow` and `swept`: `_let_be` (`f71c252`) against the new `_in_it`. Both do the same job; the new one replaces the old.
- neighbours.gd, `_fights`: keep the branch for a player who has left (`1435325`: `map.damage.mirror(...)`). The new code has only the line `_apart[at[0]].blow = ...` and does not ask whether he is still there.
- neighbours.gd, `_process`: keep the line `a.fire.low = move_toward(...)` (`d9d13d1`, a neighbour's fire goes out). It stands in the same block as the old war clock, and taking the new side whole would lose it.
- neighbours.gd, `_at_war` and `_on_told`: the new `_struck` replaces `_at_war`, so `8102b40` falls away.

## Findings (worst first)
### 1. At 8x a felled lord still rides straight back and falls again (`b4246c3`)   [minor]
Where: anywhere two lords meet. Seen: at 8x he rode back after 7 of 8 falls, at 1x after 0 of 8; in an earlier run at 8x he fell 6 times in 40 s, in another once and stayed. Confidence: high
To see it: `cd LAB/mpgame && python3 tools/mplab.py --players 2 --time 200 --seed 4711 --lag 20 --script LAB/probes/together/falls.gd --grep '^F '`
What happens: the lord falls and comes to at home. Blows struck before the other computer knew of it arrive 0.05 to 0.3 s later. They count as a new attack, and he sets off for the enemy's hall, 60 m away. Every ride back had such a late blow, and the one fall at 8x without one had no ride back. At 1x a late blow came once, without a ride back.
Cause: scripts/core/units/outlaws.gd:1205 `strike_lord`: a blow that does not fell him makes him strike back, however far away the striker is. Not a clash between branches: only this fix touches it. On a slow line it could happen at lower speed too (from the code, not tried).
Cure (idea, not tried): ignore a blow from another player's man who stands more than about 15 m from the lord.
Evidence: LAB/mplab/out/falls/p0.log, LAB/mplab/out/screens/p0.log

### 2. Two players wall in the same cell: while one wall stands and the other is only ordered, the second player cannot call his off, and loses it when the first is pulled down (`55b8ca8` with `ba7848a`)   [minor]
Where: a cell both can reach (3 cells round each one's workshop, so only where homes lie close). Seen: 1 game, each step read on both screens, the lock itself 2 of 2 times. Confidence: high
To see it: both order a palisade round the same cell; Ada's is finished first, Bo still has a rope there.
- Bo's ring has no palisade entry any more, and calling it off does nothing (137 stakes still to set).
- Bo does not see Ada's finished wall. On his screen only his own rope lies there.
- Ada pulls hers down: Bo's order is gone too, without a word.
- Once both walls stand, all is well: each pulls down only his own, and the other's stays. Walls in cells side by side were right as well.
Cause: `55b8ca8` asks "is it mine?" of the list `_walls` (scripts/net/neighbours.gd:272 and :911). Since `ba7848a` that list holds only walls that stand, no longer those ordered. Each fix alone is right.
Cure (idea, written but not run: LAB/mpgame-cure): ask the palisade itself whose the cell is (`_cells[id] >= 0`).
Evidence: LAB/mplab/out/walls/p0.log and p1.log, lines "BOTH", steps 0 to 9

### 3. Old and new version together: "No answer from that address." instead of "The host plays another version of the game." (`8fd61ac` with `0397446`)   [minor]
Where: lobby, joining by address. Seen: 2 of 2 (new host with old guest, old host with new guest). Confidence: high
Cause: `8fd61ac` adds a network function (`_beat`, scripts/net/net_session.gd:471). Godot numbers these functions by name, so all the others move up by one. The old game's "hello" arrives as "go" and is thrown away (host's log: "RPC '_go' is not allowed on node /root/Net"). `0397446` raised the version number so that exactly this would be told. Yesterday's test could not see it: its second player comes out of the same program.
Cure, tried once and it works: call it `_tick`, so that it sorts last. Then the old game reads "The host plays another version of the game."
Evidence: LAB/mplab/out/v_newhost, v_oldjoin, v_oldhost, v_newjoin; with the cure v_curehost, v_oldjoin2

## The 26 fixes in the merged game
"works" = seen in the merged game today. Mostly one run each, so read it as "still does what it says", not as a new proof.

| Commit | What it does | Merged | How seen |
|---|---|---|---|
| `f71c252` | No war from a stray arrow or swing | works | 60 Stingers over archers and shield-bearers: no war |
| `8102b40` | Late blow at a broken building is war on both sides | works | both at war |
| `cb3befb` | Speed and pause end alike | works | 6 of 6 crossed changes, 40 ms line |
| `55b8ca8` | Nobody pulls down another's palisade | works, but finding 2 | one try at pulling it down: it stayed |
| `19ab6ed` | Palisade and gates on the same line everywhere | works | 4 and 10 gate posts, 0.0 m apart; also alike at the end of a 5-day game |
| `d9d13d1` | A neighbour's fire without wood goes out | works | out on both screens |
| `8d436f4` | Who missed the start joins in | not tried | |
| `8fd61ac` | News lost at the start comes sooner | not tried (delay not measured); finding 3 | |
| `5cae5ac` | No second lot of Stingers when the host leaves | works | host left at night: 46 Stingers became 50, later 46 |
| `0397446` | Everyone hears the nests shriek | not proven | its joined player struck a nest, but the host left before the cries could be told apart |
| `3779d3e` | Stingers circle the nearest settlement | not tried (needs many nights) | |
| `3edd889` | Gifts are counted once | works | 5 given, 5 arrive, in 3 of 3 cases |
| `a280bcf` | Esc closes the menu, nothing gets through | works | keys and click, 1 run |
| `b4246c3` | A felled lord does not ride back | **only at 1x**, finding 1 | 0 of 8 at 1x, 7 of 8 at 8x |
| `ba7848a` | A neighbour's palisade shows once it stands | works, but finding 2 | 1 run by steps, 1 by real carpenters |
| `54ca6e0` | List of players clear of the lord's pack | not tried (needs a window) | |
| `1930fd7` | Host leaves while the map loads | not tried | |
| `1435325` | No war with a player who has left | works | host left during a siege: no war after that, and the hall took damage (0.06 to 0.35) |
| `f155cb1` | News sooner on a poor line | not tried | |
| `79b0076` | "Leave" while waiting | works | real click: Chronicle, connection ended |
| `1cd1d22` | A fifth player reads "That game is full" | works | after 0.1 s |
| `a614fd0` | Joining in the moment of the start | works | "That game has begun already." in 2 of 2 |
| `3263a8a` | One place per player | works | six hellos, one place |
| `ccba7ae` | No invisible names | works | (accents alone still pass, known) |
| `1d44ef2` | Impossible buildings and numbers refused | works for buildings | wrong numbers in blows not reached |
| `5defb11` | Map check compares the roads | works | two roads swapped: noticed |

## For the user to decide
- Merge now and mend the three small things after, or mend first. I see no reason in the game to wait. `3779d3e` still changes the balance (yesterday's problem 13) and is the one to say yes or no to by itself.

## What held up
- **Four players, 2.6 days at 8x:** no error, nothing differed between the four screens for longer than a few seconds. No fighting came about in it. The host lost one person on the first day and built nothing afterwards; that looks like yesterday's problem 2 (the only carpenter dies), but I did not check who it was.
- For those who joined, food and tools aged up to 19 % faster than the common clock (2.75 days in 2.30), with two players 8 %. Yesterday it was at most 5 %. The computer was overloaded, so this needs a look at normal load before anyone worries.
- **Two players at war for 5 days at 8x**, real carpenters, palisades, one raid sent: no error. A comparison of both screens every 2 s found nothing different at the end (buildings, walls, gates, fields, clock).
- **Alone on this branch:** Chapter I, Aremol and the Sandbox load and play on (16 s at 4x each, the Sandbox also a third of a day at up to 8x) without errors. The warnings in Chapter I's log are the same on main. A palisade can still be ordered, set and taken away alone in the Sandbox and Aremol.
- Merging: no conflict, and none with `main` (two commits further) either, by `git merge-tree`. Merged with `main` it was not played.

## For later tests
- `finish_now()` on a palisade tells the other players nothing since `ba7848a`. Yesterday's test scripts `mp_war.gd` (gates) and `mp_sync_same.gd` (upown) need the one-line change made in LAB/probes/together/mp_war2.gd and same2.gd. The game itself never does this in multiplayer.

## Not tested
- Anything with 1e1832f (no war between players).
- Splintered Bog and the Prologue on this branch: they were still loading when the time was up.
- The fixes marked "not tried" above; three players; anything with a window or sound; the cures for findings 1 and 2.

## Port clash with another session (01:04 to 01:12)
No sign of it in my runs. The only "Couldn't create an ENet host" is in `lobby` (00:59 to 01:02), where the test takes the port on purpose. The version runs of finding 3 reached the right host: its log shows the guest's hello arriving.
