# The connection: lobby, joining, drops, bad lines, hostile data (mp-lobby), 24 December 2026

Branch `claude/mptest-lobby-523aae`, on top of `multiplayer` 07fac34; nothing pushed or merged. Nine fixes, one per commit:
1d44ef2 (bad buildings and numbers), 1930fd7 (host gone while loading), 1435325 (no war with someone gone), 79b0076 ("Leave" while waiting), 1cd1d22 ("game is full"), a614fd0 (joining at the moment of the start), 3263a8a (one place each), ccba7ae (invisible names), f155cb1 (late news on bad lines).
Test scripts: 95d8777, a92a51e. A trial merge with each of the other six subchats' branches gave no conflict.
Last check of the finished branch: a 2-player game with building and war for 25 s, no errors, no message lost, latest 1.0 s late; the lobby tests for joining, names, start and double places all as they should be, but for the names of accents alone (see 8).

## What was run

About 55 runs with some 95 games in all (1 to 3 real players each, up to 5 with stand-in players inside one program), 15 s to 2 minutes each, about an hour of play together. Also two measurements of the network layer alone, without the game (24 and 72 pairs).

Load times were 6-9 s per map. All runs headless, map seed 11, on a heavily loaded computer (up to 14 games at once), so all times are on the slow side.

Commands run from the worktree `mptest-lobby-523aae`. Short forms:
- `WATCH n t '...'` = `python3 tools/mplab.py --players n --time t --script tools/tests/net_watch.gd --grep '^W ' -- --seed=11 ...`
- `LOBBY x` = `python3 tools/mplab.py --players 1 --no-lobby --time 200 --script tools/tests/net_lobby.gd --grep '^LOBBY' -- --only=x`
- `HOSTILE ...` = `python3 tools/mplab.py --players 1 --no-lobby --time 200 --script tools/tests/net_hostile.gd --grep '^H ' -- ...`

"Measured" = seen in runs. "Read" = only from the code. To see a finding without its fix, run from `95d8777` (scripts only, no fix).

## Findings, most serious first

### 1. A host who leaves right after "Start" leaves a broken game behind - FIXED (1930fd7)
**Player notices:** the guest gets a map without any message. He stands on the *host's* place, his own settlement also counts as a neighbour's, and no Stinger ever comes.
**How often:** 2 of 2 when the host quits within the 0.1 s between the start and the building of the map. After the fix 0 of 4; the message now stands there for 5 s (1 of 1 with the final version of it).
**Cause (measured, then read):** `leave()` sets `Net.my_slot` to -1, and `multiplayer.gd:24` then takes place 0; nobody tells the level that the host is gone.
**Reproduce:** `WATCH 2 60 '--drop=0 --when=load --how=quit --at=0.02 --secs=15'`
**Bad:** breaks the game, but the moment is short. (A guest leaving in that moment does no harm.)

### 2. Whoever waits for the others' maps cannot get out - FIXED (79b0076)
**Player notices:** "Waiting for Bo" stays; Esc does nothing, there is no button. If Bo's game has crashed, that is over a minute with no way out but closing the window.
**How often:** 2 of 2 (a guest killed while loading: still waiting when the run ended after 73 s; a host killed while loading: the guest was freed after 69 s).
**Cause:** the whole tree is paused, and so is the object that listens for Esc (`multiplayer.gd:50`).
**Fix:** a "Leave" button in the waiting box; a real click on it leads to the Chronicle and ends the connection (1 of 1).
**Also seen:** if the menu is opened there by code, closing it lets the clock run while others still load (`pause_menu.gd:73,81`). mp-screens works on Esc and the menu; whoever makes Esc work there should mind this.
**Reproduce:** `WATCH 2 110 '--drop=1 --how=kill --when=load --at=0 --secs=60'`
**Bad:** wrong, and annoying.

### 3. A crashed or cut-off player is noticed only after 63 to about 140 s - not fixed, needs a decision
**Player notices:** Bo's game crashes; his people stand like statues for a minute or two and no message comes. Soldiers go on striking them, which keeps the war going. If it was the host, the Stingers stand still too; the clock runs on.
**How often:** always, 4 of 4 games. Guest killed in war: noticed after 97 s, the war stood at "59 s left" all that time. Host killed in peace: after 64 s. Two shorter games had noticed nothing when they ended after 71 s; while loading 69 s; in the network-only test 64.5 s and 139.6 s.
**Afterwards all is well:** the message comes, the gone player's people vanish, the war is over, and at night the Stingers come as usual (49 in both games, also with the host gone).
**Cause:** `net_session.gd:50` `PATIENCE` = 60 s, but ENet checks it only when it sends something again, and it waits twice as long each time.
**Proposal:** the game itself notes when it last heard of each player: after about 5 s "Bo does not answer" with a pause or a Leave choice, after 20-30 s he counts as gone. The 60 s are needed only while maps load, because a loading game does not answer.
**Reproduce:** `WATCH 2 200 '--war --drop=1 --how=kill --at=9 --secs=170'` (host: `--drop=0`); network only: `Godot --headless --path . --script res://tools/tests/net_enet.gd` (150 s).
**Bad:** wrong; probably the drop players will meet most often.

### 4. On a line that loses packets the host's news comes many seconds late - FIXED for mild cases (f155cb1)
**Player notices:** figures go on moving, but new buildings, blows, war messages and changes of speed arrive late and then all at once.
**Measured** (how late the host's messages reached a guest, 35 s after the start, without the fix / with it):

| Line | median | worst |
|---|---|---|
| 50 ms, 2 % lost, 2 players | 0.05 and 2.1 s / 0.04 s | 16.1 and 15.6 s / 0.7 and 0.3 s (2 runs each) |
| 150 ms, 10 % lost, 3 players | 4.7 and 4.1 s / 0.1 and 0.3 s | 17.6 and 21.5 s / 10.9 and 10.8 s (1 run each, two guests) |
| 300 ms, 20 % lost, 2 players | 2.6 s / not measured | 15.7 s / not measured |

In the fixed 150 ms run the way from one guest to the host was worse than before (median 7.3 s, 0.1 s without), so there it is partly luck.
**Cause:** ENet sends less and less at a time after a loss or a hitch (its "throttle"). Fix: that is switched off (`net_session.gd` `_patient`). What remains: every message waits for the one before it, and a lost packet is sent again after a pause that doubles each time. Without the game, the fix brought the share later than 1 s from 11 to 8 % at 150 ms / 10 %, a separate channel for the figures' pictures to 4 %; at 300 ms / 20 % nothing helped (about 60 % late).
**Proposal for later:** pictures on a channel of their own. Not done: they could then arrive after the figures that need them.
**Reproduce:** `python3 tools/mplab.py --players 2 --time 50 --lag 50 --jitter 20 --loss 2 --script tools/tests/net_watch.gd --grep '^W ' -- --seed=11 --sites --secs=30`; without the game: `Godot --headless --path . --script res://tools/tests/net_loss.gd` (60 s).
**Bad:** by cable no matter; with weak Wi-Fi it was serious.

### 5. After a player has left, soldiers strike his hall for ever - FIXED (1435325)
**Player notices:** Ada leaves during a fight. Bo's men go on hacking at her hall, which takes no more damage, and "You are at war with Ada" appears again.
**How often:** 2 of 2 (hall stuck at 6 % and 3 %). With the fix 1 of 1 the hall went from 7 % to 72 % broken in 41 s, without a war.
**Cause:** `neighbours.gd:228`: damage at a neighbour's building is only asked for, and its owner is no longer there to answer.
**Design question:** should what a gone player leaves behind stay standing, or be cleared away or fall into ruin? Now it stays, empty.
**Reproduce:** `WATCH 2 60 '--war --drop=0 --how=menu --at=9 --secs=45'`

### 6. A frozen game wakes up to all blows at once - design question
**Player notices:** Bo's computer hangs for a while during a fight; when it goes on, his hall is suddenly ruined.
**Measured:** hall 6 % to 60 % broken after 40 s, 29 % to 100 % after 70 s, both within a second (1 run each); a frozen attacker's soldier fell at once. Nobody was thrown out and no message was lost, even after 70 s (host and guest). A guest's clock jumps back to that of the host who was frozen.
**Proposal:** goes with 3: whoever has not answered for 5 s cannot be hurt, or the game pauses for all.
**Reproduce:** `WATCH 2 120 '--war --drop=1 --how=freeze:70 --at=9 --secs=100'`

### 7. Data from a broken or malicious game can hang ours - FIXED in part (1d44ef2)
Only a manipulated or broken program does this, no normal player.
- **A building with a place far off the map** hung the game and filled the memory: 2 of 2. The first time, over 5.5 GB before it was killed, which made the whole computer swap for a moment (my own test; it now stops itself at 1.4 GB). Fixed: refused.
- **A blow of "no number"** left the lord without any valid health. Fixed: such numbers are refused everywhere. Building shapes that do not exist caused script errors. Fixed.
- **Another could take down our palisade.** Fixed by mp-sync already (55b8ca8); I dropped my own fix.
- **Still open:** another can turn our hearth cell into fields (`neighbours.gd:852`) and take up all roads (`&"roads"`); 20 000 figures stop the game for 3.5 s, 300 buildings for 19 s, 989 roads or palisades one by one for over 30 s; a host's name of 100 000 letters makes the lobby 600 000 px wide.
**Reproduce:** `HOSTILE --only=site` / `HOSTILE --as=guest --only=hstung`

### 8. Smaller things in the lobby
| What a player notices | How often | State |
|---|---|---|
| A fifth player reads "No answer from that address." after 8 s; "That game is full." could never appear (`net_session.gd:159`) | 1 of 1 | FIXED 1cd1d22: told after 0.1 s |
| Who connects in the very moment of the start is led into the map without a place and stays there, paused | 1 of 1 with a stand-in player | FIXED a614fd0 |
| One program could take several places in the lobby | 2 of 2 | FIXED 3263a8a |
| A name of invisible characters looks empty | 1 of 1 | FIXED ccba7ae; a name of accents alone still does |
| A lost goodbye: only one packet is sent when leaving. On a line losing 10 %, about every tenth leaving is noticed only after 63-65 s (lost on purpose, 2 of 2) | - | open: send it several times, or see 3 |
| A game of another version is not in the list at all, only "Looking ..." | always | open: show it greyed out with the reason |
| If the port for being found is taken, the page still says "Others find your game by themselves" | 1 of 1 | open |
| Several hosts called "Player" look the same in the list | always | open: a default name of the computer or a number |
| "1.2.3" or a wrong address: 8 s of waiting, then "No answer"; an address with letters as port is "no address" | always | fine, a little slow |

## What held up
- **Joining:** by 127.0.0.1, the LAN address, "localhost" and from the list; 4 players all with the same list. A running game refuses in 0.1 s, another version is refused with a clear message, a second host on the same computer too.
- **Leaving the lobby:** noticed after 11-14 ms; six times out and in again without harm; with a gap in the places the start closes it up. The host leaving is heard after about 31 ms and he can host again at once; the game is off the list after 3.5 s.
- **Names:** equal ones get " 2" and " 3", empty ones "Player"; at most 14 characters; emoji, line breaks and [b] harmless.
- **Joining and leaving at the moment of the start:** the game always began properly for those left.
- **Leaving a running game** by menu or by closing: message at once; the others go on alone, the Stingers are taken over (menu and quit, host and guest).
- **Slow computer:** a guest who needed 51 s for his map was waited for and the game began properly (1 of 1). One who needed 75 s had not been dropped after 60 s, when that run ended; how it went on was not seen.
- **Freezes** of 10, 40 and 70 s: everyone came back, 0 messages missing.
- **Several games in one run:** 5 games, then the Chronicle and a single-player map: 33 nodes and 265 MB each time, no leftovers.
- **Broken packets:** 300 at each port, wrong types, junk player lists and a picture of 16384 x 16384: no crash. Three connected players who never speak do not keep a real one out.
- **Bad lines:** no message missing or out of order in any run; only late.

## Not tested
- Two real computers, firewalls, real Wi-Fi, two hosts on two computers (only made-up answers in the list).
- A guest leaving by the menu while maps load; a guest frozen for 40 s and a host for 10 s in a real game (only in the network test).
- The fixes together with the other subchats' fixes. All touch `neighbours.gd`, so play one game after merging.

## Notes
- The long standstills (20-30 s) in some of my early runs were my own doing: `--build` is also a developer switch of Chapter I, and the multiplayer map inherits it. Renamed to `--sites`.
