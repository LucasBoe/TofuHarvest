# Do all players share one world? (mp-sync), 24 December 2026

**Done, on the branch `claude/mptest-sync-ea0804` (nothing pushed, `multiplayer` untouched). Each fix is its own commit:**

| Commit | Fix |
|---|---|
| `cb3befb` | Two speed or pause changes that cross on the way no longer leave the machines at different speeds |
| `55b8ca8` | Nobody pulls down another player's palisade; where both walled in the same cell, both keep theirs |
| `19ab6ed` | A palisade runs along (nearly) the same line, gates included, on every machine |
| `d9d13d1` | A neighbour's fire that ran out of wood goes out on the others' screens too |
| `8d436f4` | A machine that missed the start message goes along as soon as it hears the host play |
| `8fd61ac` | News lost as the game begins comes again within a second, not after ten or more |

Tests: `d61cd94`, `dd94ef5`, `229a4ea` and the commits after it (`tools/tests/mp_sync.gd`, `mp_sync_compare.py`, `mp_sync_same.gd`). `fd5533b` only takes the lab's queue over from `multiplayer`.

**In short:** buildings, people, soldiers, blows, deaths, nests and the clock agree on all machines, normally within one or two looks (2 to 4 s). What did come apart were speeds, palisades, roads and buildings when two players act at the same moment. Speeds are fixed, palisades nearly. Roads and buildings on the same spot are not fixed: they need a decision who wins. On a line that loses packets a player can be cut off from the others' news for many seconds; the worst case, a loss right at the start, is fixed, the rest is not.

*Updated 17:45: real wars between bots, and the cause of the long stalls.*

## What was run

About 70 games, 2 to 4 players, no windows, 14:57 to 17:43 (a few did not count: a mistake in my script, or the fault I wanted to cause did not come about).
- With bots, compared every 2 s: 2 players at 1x and 4x without delay, 2 at 8x with delay and pauses, 3 at 8x with delay and with 5 % loss, 4 at 8x with 2 % loss.
- Staged: both act in the same moment (same peg, same tree, same road, same cell, speed, pause), settlements side by side, a small war.

NOT the full grid of 2/3/4 players x 1/4/8x x loss: the lab was full, so I took the harshest corners.

"Measured" = seen in runs. "Read" = only from the code. Line numbers are of my branch. `LAB` below = `tools/mplab.py --players 2 --seed 41`, `SAME` = `--script tools/tests/mp_sync_same.gd`. To see a fault that is fixed, run the scripts against the code before the commit.

## Findings, most serious first

### 1. Machines run at different speeds for good - FIXED (cb3befb)
**Player notices:** both change the speed at about the same time, and from then on one plays at 4x and the other at 2x, or one stands paused while the other plays. It lasts until somebody changes the speed again.
**How often (measured):** changes sent in the same moment: 6 of 12 without delay, 11 of 12 with 40 ms delay. After the fix: 5 of 5 speed changes alike with two players, 10 of 10 pause/speed changes alike with three players at 80 ms.
**Cause:** `multiplayer.gd` `set_game_speed` / `_on_told`: each machine kept what it heard last, nobody had the last word. Now the host's speed travels with its clock.
**Reproduce:** `LAB --time 90 --lag 40 SAME -- --same=speed,pause`
**Bad:** breaks the game.

### 2. On a line that loses packets, a player is cut off from the others for many seconds - worst case FIXED (8fd61ac)
**Player notices:** the neighbours' people walk about, but their new buildings, walls and fields do not appear; then all at once.
**How often (measured):** four 3-player games with 5 % loss: longest time behind 22 s, 6 s, 13 s, and in the worst 44 s, then a burst, then about 60 s up to the end.
**Cause, measured:** a lost message is sent again after a time that goes by the measured round trip, twice as long each time. While a machine makes its map it answers nobody. So just as the game begins that time stands at 5 to 15 s (without the fix, 6 games) instead of 0.15 s, and all later news waits behind the lost message.
**Test:** the line cut for 0.6 s as the game begins. Without the fix the host's news came up to 15.7, 17.5 and 10.3 s late, with it 0.8 s, three times of three. The same cut 15 s into the game: 0.4 to 3.7 s, with or without.
**Fix:** for 0.8 s before the start, under the waiting board, many small messages go there and back; that brings the time down.
**What the fix does NOT do:** stalls in mid-game stay. With 7 % loss and 100 ms, single messages still came up to 14 s late, with and without the fix. That the 44 s and 60 s came from this cause is my conclusion; I did not see a stall that long again.
**Reproduce:** `python3 tools/tests/mp_outage.py --players 2 --time 75 --seed 11 --lag 60 --script res://tools/tests/mp_outage.gd --grep '^OUT' -- --no-settle` (without `--no-settle`: with the fix) - on 25 December this fix was replaced by a better one, and `--no-settle` is gone: see the main report
**Note on mp-lobby's `f155cb1`** (ENet's throttle switched off), which is meant for the same trouble: I could not confirm it. With 7 % loss, 2 players, 30 s, the worst delays were 1.3 to 8.3 s in the plain game (3 games, both ways) and 2.9 to 15.6 s with the throttle off (5 games); in a sixth the guest heard one message and then nothing for the whole 30 s. Few runs, much luck, and four of the ways also had a trial of mine in them, so this is a doubt, not a finding. Worth a longer comparison before merging.
**Bad:** wrong. 5 % loss is a poor Wi-Fi; a cable should not show it. **Two real computers must be tried.**

### 3. A player starts 20 s late, or never gets in - late start FIXED (8d436f4), joining not
**Late start.** The host plays already, the other still sits before the waiting board. Two games with loss (2 % and 5 %): one player began 20 s late, at 4x and 8x that is up to 0.4 day. Cause: the word to go is sent once (`net_session.gd` `_go`), and the resend took that long (the 20 s are measured, the resend is read). With that message held back on purpose the other machine never started without the fix (2 of 2) and started within the same look with it (2 of 2). In four more tries the message slipped through after all; they do not count (no NOGO line in the host's log, or the joined machine was in before it).
**Never in.** In three other games (5, 10 and 20 % loss) one player did not get into the game at all. In two the host began without him; in the third he had joined, the host made its map and he stayed in the lobby (that run had my fix for finding 2 in it, the other two did not). Cause not looked for.
**Reproduce:** `LAB --time 45 --script tools/tests/mp_sync.gd -- --bot=peace --sync-nogo`
**Bad:** wrong, only on lossy lines.

### 4. A road laid by one and removed by the other is there for one and gone for the other - NOT FIXED
**Player notices:** one sees a road, the other does not, for good. His people walk quicker on it, and the ways differ.
**How often (measured):** 2 of 2 runs, both ways round (7 and 6 pieces). One player alone laying it again puts it right.
**Cause:** `neighbours.gd:885` `&"roads"`: applied in the order of arrival, nobody has the last word.
**Reproduce:** `LAB --time 60 --lag 40 SAME -- --same=road`
**Fix idea:** as with the speed: the host tells the true list of roads now and then. Also open: may one player take away the other's road at all? Now he may.
**Bad:** wrong, rare.

### 5. Two buildings stand in one another - NOT FIXED
**Player notices:** both order a building on the same or the neighbouring peg in the same moment: a hut and a storage stand inside each other, and stay so.
**How often (measured):** 2 of 2 runs, overlap 5 to 8 m2 on the same peg, 17 m2 with the neighbouring one. Only within the delay of the line (well under a second), as a cell is closed to the others once an order is known.
**Cause:** `_site_in` (`neighbours.gd:1012`) and `mirror_site` (`village.gd:443`) set the other's building down without looking. The cell then stays open for both.
**Fix idea:** lower slot number wins, the other gets the wood back with a line of text.
**Reproduce:** `LAB --time 60 SAME -- --same=peg,near`
**Bad:** wrong, rare.

### 6. One pulls down his palisade and the other's goes with it - FIXED (55b8ca8)
**Player notices:** both walled in the same cell; one takes his away, and the other's is gone too, though that player's machine still counts it as ordered, so ordering it again is never told. The ring also offered "remove palisade" on a neighbour's wall.
**How often (measured):** 2 of 2 runs before; after the fix the other's 132 stakes stand and the ring offers nothing (1 run).
**Reproduce:** `LAB --time 60 --lag 40 SAME -- --same=wall,unwall`
**Bad:** wrong.

### 7. The same palisade stands differently on each machine - mostly FIXED (19ab6ed)
**Player notices:** a gate in a neighbour's wall that is not there on his screen; soldiers walking through a wall. On one map the neighbour's hall had no way out on my machine, while it had one on theirs.
**How often (measured):** in every game with walls: 10 to 20 % of the stakes elsewhere, most gates.
**After the fix:** 3 players: 466 of 466 stakes, two machines identical, the third 4 stakes off; in a later war game 13 of about 480 off. 2 players: 6 of 311 off, 11 of 601 off, 3 of 663 off. What is left is now and then one small gate. I think yard things that only the owner's machine sets down move it (read, not proven).
**Cause:** each machine works the line out anew (`palisades.gd` `_gates`, `_round_buildings`), with its *own* fire for the gate and without the neighbours' buildings. The clean way would be to send the finished line.
**Not tested:** playing alone. The new parts only act with other players about (read).
**Also read:** a neighbour's wall goes up by itself on the others' screens; it can stand there before its carpenter has built it.
**Bad:** wrong.

### 8. The enemy's fire heals my soldiers, even when it is out - design question
**Measured (4 runs):** a hurt soldier beside the other player's fire gains 2.5 % a second, in the cold 0.2 %: 12.5 times as fast. The same at a fire that has gone out.
**Cause:** `land.gd:298` counts every neighbour's fire as warmth; `spearmen.gd:3146` only asks whether the ground is warm.
**Meaning:** besiegers recover at the hall they besiege. Read: Stingers keep off a neighbour's fire as well.
**Proposal:** only one's own fire heals, or none does during a war.

### 9. A neighbour can wall in all the free ground round your hall - design question
**Measured:** 2 of 6 and 4 of 6 cells round the other's hall could be walled on two maps. A wall always has gates and everybody may use them, so nobody is locked in, but the ground is gone. Two walls that touch become one ring with nothing between the players.
**Whose ground is it?** Whoever orders a building in a cell first has the cell, up to 3 cells from a carpenter's workshop.
**Proposal:** the cells next to a hall belong to its player.

### 10. A tree felled by both in the same moment gives wood twice - cosmetic
2 of 2 runs. `neighbours.gd:1050` `_fell_in` finds the tree gone already, so it is "ours" on both machines.
Read, not measured: laying any road plants everything anew, and felled trees seem to stand again (`land.gd:1369`), also when playing alone.

### 11. A neighbour's fire that is out goes on burning on my screen - FIXED (d9d13d1)
1 run before, 1 after. Cosmetic.

## The clock
- **Everything counted by day happened once a day** on all machines: noons, dawns and nights came out equal in every game except where a player started late (finding 3). Longest: 9.3 days at 8x (10 noons, 9 dawns, 10 nights on all three), and 5.4 days at 8x with 5 % loss (6, 5, 6).
- **The days do not run apart.** Greatest gap: 0.0002 day at 1x, 0.003 at 8x with 40 ms, 0.007 with three players, 0.02 with 5 % loss.
- **Pauses do no harm:** a pause every 17 s for two minutes: equal counts, gap 0.008 day.
- **Small flaw:** what a joined machine adds up in passing time runs slightly fast, as its clock is set back a little and that stretch counts twice: +0.5 % with 40 ms, +0.6 to 5 % with loss. So food and tools wear a little faster for those who joined. After crossing speed changes before fix 1 it was far more.

## Keeping apart
- **Measured (2 maps):** own beds, stores, camps, wood and people only. The neighbour's store is not used, his cells offer no pegs. His hall is neither explored nor seen through the fog.
- **Read only:** unlocks, first-time lessons and the top bar go by one's own buildings. Soldiers only turn on the others in a war. Trees and mushrooms are everybody's, fields and stores their owner's.
- **Exceptions:** warmth and fear of the fire (finding 8).

## What held up
- No crash and no script error of the game in about 70 games (the only errors were in my own scripts).
- 2 players at 1x (180 s), 4x and 8x: comparer clean, nothing differed for longer than 3 looks.
- **Real wars between bots (with the repaired bot):**
  - 2 players, 4x, 60 ms, 4.9 days: both raided, 27 dead. People, soldiers, deaths and "at war" the same on both machines; only a few palisade stakes differed, for 6 looks.
  - 3 players, 8x, 40 ms, 9.3 days: 7 raids, 88 dead. The same, but for 13 of about 480 palisade stakes, which differed to the end. 10 noons, 9 dawns, 10 nights on all three; greatest clock gap 0.012 day.
  - The bots never damaged a hall, so blows on buildings were only compared in the staged war.
- **Small war, staged, 60 ms delay (2 runs):** 5 against 5, blows on a hall and a palisade. Deaths (5/5 and 6/6), soldiers alive, damage and "at war" were equal on both machines, at most one look late. Broken stakes 15/15, one of them in another place.

## Not tested
- Two real computers.
- Rams and boats in a fight.
- 4 players at 1x and 4x, and 4 players in a war.
- Whether differing walls also take differing damage (blows are matched by place within 1.5 m, so probably where the lines differ).

## Before merging
- `Net.VERSION` is still 1. The fixes for speed, fire and the start (`cb3befb`, `d9d13d1`, `8fd61ac`) change what is sent, and the comment there asks to raise it.
- A trial merge with `multiplayer` (44145e3) and with each of the other six subchats' branches gives no conflict. Played together they were not.
