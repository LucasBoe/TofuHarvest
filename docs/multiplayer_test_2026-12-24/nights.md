# The nights with others (mp-night), 24 December 2026

**Done, on the branch `claude/mptest-night-6a4e42` (nothing pushed, `multiplayer` untouched):**
- `5cae5ac` The host leaves at night: tonight's Stingers are not raised a second time (`scripts/core/units/monsters.gd`)
- `0397446` Everyone hears the nests shriek, not only the host (`scripts/net/neighbours.gd`; network version 1 -> 2)
- `3779d3e` Stingers lurk by the nearest settlement, not only by the host's (`monsters.gd`, `neighbours.gd`; makes the night alike for host and joined; it does shift the balance: joined players get more than before)
- `de62c4e`, `832d301` the test scripts `tools/tests/mp_night.gd`, `mp_night.py`, `mp_day.gd`
The branch also contains `multiplayer` as it was this afternoon (fast-forward).

**In short:** who hosts does matter as the game is now: with everything else equal the host gets 5.9 stings a night, a joined player 2.2. The cause is found; with `3779d3e` it is 5.4 against 4.7. (An earlier version of this report said "no difference": that came from my test, see finding 3.) All machines see the same Stingers, also on a bad line and with four players. When the host leaves at night, twice as many Stingers are out until dawn (fixed). When the host's *computer* dies, all Stingers hang still for one to two minutes (not fixed). People who fall by day fall to nest guards, close to home, hosts and joined players alike.

## What was run

21 lab runs (20 with 2 or 3 players, 1 sandbox alone for comparison), 3 maps (seeds 11, 23, 37), about an hour of real time, most at 4x, one at 1x (5 nights), one at 8x. Later 20 more: 14 to repeat the comparison of host and joined (2 players, 8 nights each at 4x), 5 games that play themselves for 8 days (2 to 4 players, maps 6, 11, 23, 37), 1 with four players for 6 nights; and a few short ones to check a detail. No run had an error or warning in its log.
Everything is staged by `tools/tests/mp_night.gd`: each player gets the same 4 soldiers posted in the dark near the hall and 2 or 3 villagers kept out in the dark all night, the lord at his fire. Nobody clicked or fought by hand. Without windows: nothing was looked at or listened to.

Commands run from the worktree `mptest-night-6a4e42`. Short form `NIGHT ...` stands for
`python3 tools/mplab.py --script tools/tests/mp_night.gd ...`; the numbers come from `python3 tools/tests/mp_night.py sum|kinds|look <run folder>`.
"Measured" = seen in runs, "read" = only from the code.

## Findings, most serious first

### 1. The host's computer dies at night: all Stingers hang still for one to two minutes (wrong, not fixed)
**Player notices:** every Stinger stops in the air. The clock runs on, day comes and goes, nothing stings and no new night's Stingers rise. After 62 s in one run and 114 s in the other: "The host has left the game."
**Repeat:** `NIGHT --players 2 --time 200 --seed 23 --p0 "--nt-kill=15" -- --nt-nights=3 --nt-speed=2 --nt-out=2 --nt-look`
**How often:** 2 runs of 2 (seeds 23 and 37, host killed with `kill -9`, own process). In the second, 43 Stingers did not move at all from 0.80 in the evening to 0.44 the next day. No message appears meanwhile (read).
**Cause:** a host that quits says so, a dead one does not; the others wait for the line to time out, and `PATIENCE` is 60 s at the least (`scripts/net/net_session.gd:55`), set that long because a machine making its map answers nobody.
**Idea:** patience only while maps are being made; in the running game, after 3 to 5 s without a word from the host, stop the clock and write "Waiting for ...". A frozen host (20 s, 30 s) comes back fine today, so the line need not be cut earlier.

### 2. The host leaves at night: twice as many Stingers until dawn (wrong, FIXED: `5cae5ac`)
**Player notices:** right after "The host has left the game" a second lot rises. 57 out became 103 to 111, and the nests' old guards roam freely.
**Repeat:** `NIGHT --players 3 --time 200 --seed 11 --p0 "--nt-quit=20" -- --nt-nights=4 --nt-speed=2 --nt-out=2 --nt-look`
**How often:** always: on both machines left in the quit run and on the one left in the kill run (40 -> 80). The nights after are normal (57 again).
**Cause:** `Monsters.take_over()` (`scripts/core/units/monsters.gd`): the machine taking over does not know that tonight's Stingers are out (`_tonight` is false, so `_schedule` raises the whole number again) nor which of them guard a nest, so every nest makes 3 new guards.
**With the fix:** 49 -> 51 (seed 11, host quits), 44 -> 47 (host quits while a nest is under attack) and, after a crash (seed 37), no doubling, two normal nights after; gone at dawn, next night normal. The finished branch with all three fixes ran 2 more nights with a nest destroyed by the joined player (seed 23): same Stingers on both machines, 0 left at dawn, no errors.

### 3. The host has the worse nights (wrong, FIXED: `3779d3e`)
**Player notices:** Stingers circle the host's houses all night, the others see few. Whoever of the host's people is out in the dark is stung more.
**Measured,** maps 11 and 23, every home played once by the host and once by the joined player, people posted equally far from every home (15 to 24 m). A night, mean +- standard error, 32 nights each:

| | host now | joined now | host with the fix | joined with the fix |
|---|---|---|---|---|
| Stinger-seconds within 32 m of home | 724 +- 36 | 166 +- 26 | 607 +- 28 | 325 +- 30 |
| dives | 26.5 +- 2.1 | 5.2 +- 0.8 | 26.2 +- 1.7 | 9.5 +- 1.1 |
| stings | 5.9 +- 0.9 | 2.2 +- 0.6 | 5.4 +- 1.0 | 4.7 +- 0.9 |
| villagers down | 0.8 +- 0.2 | 0.2 +- 0.1 | 0.7 +- 0.2 | 0.4 +- 0.1 |

With nobody posted outside (map 23, 16 nights each, both homes): 1186 against 86 within 32 m now, 858 against 448 with the fix, and **no sting at all** for anybody. So a settlement whose people are home at night is safe either way; the difference bites only those who are out.
**Repeat:** `NIGHT --players 2 --time 330 --seed 11 -- --nt-nights=8 --nt-speed=4 --nt-out=3`, with and without `3779d3e` (swapping the homes needs one line in `Village._plan_starts`, not committed).
**Cause:** a Stinger with nobody near lurks by "the settlement's buildings", and those are only the host's: `_places()` and `village.center` in `_next_target()` (`scripts/core/units/monsters.gd`). With the fix they lurk by the nearest settlement. Alone and in the campaign nothing changes (read).
**What is left:** the host still draws more dives, mostly broken off; not explained in full (see 7).
**Side effect:** they also lurk by the home of a player who has left, which takes some off those still playing (seen once).
**Correction:** my first comparison (37 nights of a host, 47 of joined players: 5.0 against 4.6 stings) is not usable for this. The test had put people 17 to 20 m from some homes and 35 to 45 m from others.
For scale, sandbox alone, 10 nights with the first way of posting: 13.6 +- 1.5 stings, 2.9 villagers down.

### 4. A joined player's soldiers strike back too late (wrong, small harm, not fixed)
**Player notices:** the host's soldiers kill a diving Stinger before it stings; a joined player's soldiers get stung first and kill it just after.
**Measured:** stings on soldiers 0.1 a night for the host, 1.1 for joined players (2 of 20 health each; no soldier went down). Killed before the sting : just after it: host 4.0 : 0.2 a night, joined 0.5 : 1.3 (seed 23, 4x). At 1x 3.4 : 0 against 0.6 : 0.8, so it is not only the fast clock; at 8x on a bad line it was 3.0 stings a night on the joined player's soldiers against 0 on the host's (6 nights, uneven).
**Cause:** the host's machine decides the sting. The joined machine hears of a Stinger ten times a second, shows it a little behind, and its blow travels back; the dive's last part lasts only about 0.6 game seconds. (Timing read, effect measured.)
**Idea:** let the stung player's machine decide: the host says "strikes now", the player's machine lets the sting land unless a soldier got it first. That changes the way messages go, so not done here.

### 5. Joined players never hear the nests shriek (wrong, FIXED: `0397446`)
**Player notices:** the warning cry when guards climb out of a nest sounds only at the host's, also when it is the joined player who struck the nest.
**Repeat:** `NIGHT --players 3 --time 170 --seed 11 --p1 "--nt-nest" --p2 "--nt-nest" -- --nt-nights=2 --nt-speed=2 --nt-out=2`
**How often:** always. Nest run: 11 cries at the host's, 0 and 0 at the others'.
**Cause:** `_climb_out` runs only where the Stingers are thought out; the sound hangs on its signal (`scripts/audio_manager.gd:118`).
**With the fix:** 22 cries at the host's, 22 at the joined player's (final run). The number of the network version goes from 1 to 2 with it, so old and new builds do not play together.

### 6. `reload` in the console of a joined player: no Stingers ever again (breaks that player's game, console only, not fixed)
**Repeat:** `NIGHT --players 2 --time 100 --seed 23 --p1 "'--nt-cmd=5:reload'" -- --nt-nights=3 --nt-speed=4 --nt-out=2`
**Measured (2 runs of 2, seeds 23 and 11):** the player falls out of the game and starts the map anew alone, on the host's place; in the two nights after, 0 Stingers. The host's nights go on normally.
**Cause:** `scripts/net/neighbours.gd:186`: not hosting = "somebody else thinks for the Stingers", also when no game is on. Fix would be one condition (`Net.hosting() or not Net.active()`), but better to shut the command in a game with others.

### 7. Somebody standing still with a torch counts as "in the dark" (old, also alone; design question)
**Player notices:** a single Stinger dives at a torch-bearer, though the rule in the code says light is only braved by three together. Most break off in the light.
**Measured:** of 84 looks at torch-bearers posted in the dark 82 counted as in the dark (host's and joined's alike). The host's soldiers drew about 27 such dives a night on seed 23, 24 broken off.
**Cause:** `_repel()` (`scripts/core/units/monsters.gd:1576`): the push away from a torch is (place - torch), and exactly at the torch that is zero = dark. The torch *is* at the bearer's place.
A joined player's soldiers drew only 1 to 4. Likely because their torch lags a hair behind them on the host's machine while they move, so they are not exactly at it (assumed, not measured).
Not touched: it would make nights milder everywhere, also in the campaign.

### 8. Nights are 2 to 3 times milder with others than alone (design question)
16 roaming Stingers for the whole map, however many play (`MAX_MONSTERS`): alone 13.6 stings a night, with two or three about 5 each (posted unequally, so only a rough measure). If every player should have a night like alone, the number would have to grow with the players.

### 9. People fall by day to nest guards, near home (design question; asked by the parent session)
5 games that play themselves, 13 players, 8 days each at 4x. `python3 tools/mplab.py --players 4 --time 620 --seed 11 --script tools/tests/mp_day.gd --grep '^D[BSFE]' -- --bot=peace --bot-speed=4 --bot-days=8`
- 112 fell by day, 29 by night. **All 112 within 11 m of a nest**, half within 4 m; 519 of 547 stings on villagers by day were guards'.
- **Distance from home:** middle 19 m, most between 14 and 22 m.
- **One place per player:** 107 of 112 at that player's single worst nest.
- **Host and joined alike:** 1.25 falls per player and day against 0.97; per villager and day 0.25 against 0.18. What decides is the map: 1 to 3 falls in 8 days for some homes, 28 for the worst.
- Mostly gatherers, farm people and helpers on their way. Nothing in the villagers' code looks at nests when choosing where to fetch or how to walk (searched, not read through).
- The bots build on whatever peg is free; a person might keep away from a nest.
- By day soldiers were stung mainly on the march to a neighbour (middle 81 m from home).

## Console commands in a game with others
Tried at 1x with 2 players (one run), no errors. How it looks on the other side is read from the code.
- `npc monster 5`: at the host's it works for all; at a joined player's they are gone at once.
- `skirmish`, `badgehorn`, `grubs`, `mireworm`, `npc outlaw`: exist only on the machine that typed them. The others see that player's people fight, fall and die against nothing.
- `level sandbox` at the host's: the host is gone, the others play on alone.
- `skip`: does nothing here. `polo`: changes only one's own view (both read).
**Advice:** shut all of these but `npc monster` at the host's while a game with others is on.

## What held up
- **Same Stingers for all.** Compared one by one over whole nights, number, place and state: 3 players, line with 80 ms delay, 30 ms jitter, 3 % loss (8 nights, 5610 looks on each of two machines): missing 19 and 5, too many 6 and 6, place off by 0.43 and 0.14 m (middle value), 95 % under 1.14 m. At 1x, 5920 looks: missing 10, too many 13, 0.27 m.
  At 8x with the same bad line (6 nights, 1316 looks): missing 1, too many 11, place off by 1.06 m, 95 % under 2.19 m, at most 5.5 m; all 22 deaths seen by both. The Stingers lag visibly there, but nothing breaks.
- **Four players**, 6 nights: 5050 looks on each of three machines, missing at most 5, too many at most 26, place off by 0.14 to 0.81 m. No errors.
- **Killing.** Every Stinger's death was seen by all (72 of 72, 64 of 64, 34 of 34 with loss), every blow of a joined player arrived (97 of 97). Two on one Stinger does no harm: 25 blows told, 21 deaths, none counted twice.
- **Nests.** Two joined players destroyed one together in 10 to 12 s; gone on all three machines within 0.5 s.
- **Light and shelter: the suspicion is wrong.** The host's machine knows the neighbours' torches, big fires and lords' lights and treats them as its own; for each player's people it came to the same protection as for the host's. People indoors are not on the list. Palisades stop Stingers for nobody (they fly).
- **Dawn.** All roaming Stingers gone; 3 or 4 guards stay out where somebody stands beside a nest, as when alone.
- **Someone leaves at night:** that player's people vanish as targets, the rest goes on.
- **Someone freezes 20 s or 30 s** (at 2x): the others go on; on waking, clock and Stingers are right at once, the stings of the meantime did not land in one heap.
- **The nights after the host left** are normal in number and end at dawn.

## Not tested
- Two real computers; anything looked at or heard (no windows).
- The wounded carried home: not watched (the same code as alone, on the player's own machine).
- A Stinger killed exactly as it stings: only counted (finding 4), no double effect seen, not staged.
- Host against joined with equal posting: two maps, 2 players.
- Campfires and forward fires: not in this map (read).
