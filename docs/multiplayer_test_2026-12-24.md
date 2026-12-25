# Multiplayer test, 24 December 2026

About 400 test runs with 1 to 4 players, all on this Mac, by seven test sessions side by side: connection, maps, shared world, war, nights, growth, screens. The parent session repeated the most important findings itself, mostly on other maps ("checked twice" below).

Tested: the branch `multiplayer` at 44145e3. On the 24th every fix lay on the branch of the session that made it, and nothing was merged.

**Merged on 25 December,** on the user's yes. All seven branches are in `multiplayer` now, nothing is pushed.

- **23 of the 26 fixes are in as they were.** `f71c252` and `8102b40` fell away with the wars (below). `8fd61ac` made way for the cure named under problem 6, which is built now: the game repeats its news until the others confirm it (`scripts/net/news_line.gd`). With 2 to 10 of 100 packets lost and everybody building, the latest news came 1.8 s late; before, 5 to 13 s in 5 of 8 games.
- **Cured besides,** because the fixes got into each other's way or left a gap: two players' walls round the same piece of land; a felled lord struck again at home by a late blow or by an arrow already in the air; an old version that got no proper answer; a game that began before everybody's map was running; a guest who was turned away when the host began at that very moment on a bad line.
- **Left out:** the trial `c66239b` (ways from home to home). It belongs to problem 1.
- **Everybody needs the same new version** (number 4).
- **`main` has no multiplayer,** but problem 9 (in the Sandbox) and problem 11 (payments) were there too. Their fixes lie on the branch `fixes-for-main`. Problem 10 cannot happen there: the menu always stops the whole game.
- **Still open:** problems 1 to 5 and the two lists of smaller things. Also, on a computer that cannot keep up, a joined player's food and tools age faster than the clock (up to 19 % seen; under 0.5 % otherwise).

**Changed since (25 December):** there is no war between players any more, on the user's decision. Soldiers defend themselves, their comrades near by and their own buildings against whoever strikes them and the armed people with him, and nobody else fights. No timer, no "You are at war", no mark in the player list. That settles problem 7, and the fixes `f71c252` and `8102b40` are no longer needed. What an attack can achieve (problem 3) is still open. The text below is as it was on the 24th.

## In short

- **The network part is sound.** Everybody sees the same map, people, fights, Stingers and time, and the game never crashed in play. I searched the logs of 286 runs for this. 26 of them hold script errors: in 16 the test script itself was wrong, in 10 a test had fed the game broken messages on purpose. (Three of those ten also fell over while closing.)
- **What spoils a game today is mostly the rules:** neighbours who cannot reach each other, people who die at nests by day, wars nobody can win.
- **26 fixes are ready** for things that were plainly wrong. They need your OK.
- **On poor Wi-Fi, news from the others comes up to 20 seconds late.** A cure is known and was tried outside the game. It is not built.

## The problems, worst first

### 1. Neighbours often cannot reach each other on foot - your decision
Soldiers sent to a neighbour stop at a river bank and stand there. Rivers and dark forest cut homes off from each other.

| Players | Maps where at least two homes have no way between them |
|---|---|
| 2 | 22 of 60 |
| 3 | 31 of 60 |
| 4 | 25 of 60 |

A road from home to home opened every such way that was tried (39 of 39), but nothing in the game says so. Where there is a way, a third of them are at least twice as long as the straight line.

**Cause:** `Village._plan_starts` (`scripts/core/village/village.gd:343`) picks the homes by distance and ground and never asks for a way.

**Cure, measured on 180 maps:** a path from home to home when the map is made, out of the game's own roads and bridges. Then no two homes are cut off, no way is longer than 1.6 times the straight line, no home moves, and loading takes no longer. The price: an attacker has an open road from the first day. Most of the paths also pass close enough to a nest to wake its guards. Nests could be kept away from the paths; that was not tried. Choosing other homes instead is not enough: 20 of 180 maps stay cut off.

### 2. Guards at the nests kill people by day, in the end the carpenter too - your decision
People fall in daylight at the same one to three spots. Newcomers take the empty jobs there and fall as well. No message says so.

The same games with the nests' guards as they are, and with the guards kept in (checked twice, second time with real windows):

| Village | Guards as they are | Guards kept in |
|---|---|---|
| Alone, day 10, map 11 | 11 people, 34 fell | 48 people, nobody fell |
| map 12 | 33, 54 fell | 63, nobody |
| map 13 | 22, 65 fell | 69, nobody |
| map 14 | 29, 69 fell | 60, nobody |
| map 15 | 14, 6 fell | 64, 1 fell |
| Four players, day 12, map 11 | 247 together, 123 fell | 329 together, nobody |

- **The carpenter dies as well.** The five villages played alone had none left in the end, two of them already on day 2. Then nothing is ever built again, and a multiplayer game has no older save to go back to. In another game the only carpenter died within the first 70 seconds, about 13 m from the hall: that village stayed at 8 people. The four villages of the game with four players kept theirs.
- The sandbox has the same problem: 38 of 38 deaths within 10 m of a nest.
- These villages were run by a program that keeps its buildings 11 m away from nests, but does not fight them or carry the fallen home. A person will lose fewer.
- Soldiers on the march suffer too: they do not strike back at guards on the way.

**Ways to cure it:** no nests near homes; people who keep away from nests; or at least a message ("Tilda has fallen by the nest"). `nest_clear` cannot simply be switched on: it measures from each player's own home, so everybody would get other nests. It has to measure from all homes.

### 3. A war cannot be won - your decision
- **A broken hall mends itself** (checked twice). The ram breaks it in 6 seconds. 30 seconds later it stands whole again for 3 wood, with the ram and six men beside it. Until it is whole it cannot be struck.
- **The lord at his own hall cannot be beaten** (checked twice). Ten spearmen against him and his two companions: all ten dead within 20 to 40 seconds, in 6 of 6 fights. If he falls, he is back at once with full health.
- **A ram that loses one of its six men** stands useless, and nothing says why.
- **Armies come early:** 12 soldiers after 6 minutes, out of the starting stock.
- **The exception is a player with empty stores.** Nothing is mended then, and people go hungry from the first evening. On one map 26 people became 12 by the second morning. No message says that the game is lost.

### 4. A crashed player is noticed only after one to two minutes - not fixed
If somebody's game crashes or the line is cut, their people stand like statues for 62 to 140 seconds, without a message. If it was the host, all Stingers hang still in the air as well. Seen in 8 of 8 tries. (Leaving by the menu or closing the window is noticed at once. On a bad line that goodbye can get lost, then it takes a minute as well.)

**Laptop closed for 200 seconds:** the others get the message after 62 to 95 seconds and play on. The laptop itself, once awake, shows a shared game for another 74 to 102 seconds although it is over. There is no way back into a running game.

**Proposal:** after 5 seconds without a word write "Waiting for Bo ...", after 20 to 30 seconds count them as gone. The long patience is needed only while maps load.

### 5. Laying a road brings back every felled tree, in single player too - not fixed
Ten trees felled, then a piece of road laid somewhere else: all ten stood again in three of four tries, nine in the fourth. It happens on every player's screen, and each road also stops everybody's picture for about 0.8 seconds, on a busy computer up to 3.

**Cause:** `Land._roads_laid` (`scripts/core/land/land.gd:1365`) sets all plants of the map anew, and nothing remembers what was felled. All maps use this code. A road that only clears its own strip would cure both.

### 6. On poor Wi-Fi the others' news comes late - partly fixed
New buildings, walls, blows and speed changes arrive all at once after a long gap. Latest news in real games:

| Packets lost | Today | With `f155cb1` | With `8fd61ac` |
|---|---|---|---|
| 2 of 100 | 10 and 18 s | 0.7 and 1.3 s | 2.0 and 3.8 s |
| 5 of 100 | 13 and 13 s | 28 and 20 s | 14 and 5 s |

So both fixes help on a slightly poor line and neither on a bad one.

**Cure, tried outside the game:** the game repeats its own news until the other side confirms it. Then nothing was later than 0.6 s even with 10 of 100 packets lost (in the same test the game's present way took 20 s). By cable or good Wi-Fi none of this matters.

### 7. War breaks out by itself - fix ready
Archers stand near a neighbour's shield-bearers and a Stinger comes. A shield catches an arrow meant for the Stinger, and both are at war. Checked twice: after 16 seconds, by day. With the fix: 60 Stingers, no war.

### 8. Two speed changes at the same moment - fix ready
One plays on at 4x and the other at 2x, or one stands paused, until somebody changes the speed again. Checked twice: 12 of 12, with the fix 0 of 12.

### 9. Two lords who have met duel for ever - fix ready
Whoever falls comes to at home, healed, and rides straight back by himself. Checked twice: 18 falls in 40 seconds at 8x, and dead horses round the hall ([picture](multiplayer_test_2026-12-24/pictures/lord-duel.jpg)). With the fix one fall, then peace.

### 10. Esc does not close the Esc menu, and the game takes orders behind it - fix ready
Every player meets this. With the menu open, 1 to 4 change everybody's speed, and a click beside the menu sends the lord off. Checked twice ([picture](multiplayer_test_2026-12-24/pictures/esc-menu.jpg)).

### 11. Gifts can be multiplied - fix ready
A second click while the goods still fly: 5 given, 8 arrive. Five clicks while the game is paused: 25 arrive. Checked twice, with the fix 5 and 5.

### 12. The host leaves at night: twice as many Stingers until dawn - fix ready
Checked twice: 56 became 104 to 112. With the fix 55.

### 13. The host has the worse nights - fix ready, your decision
The Stingers circle the host's houses only. With people out in the dark the host is stung 5.9 times a night, a joined player 2.2 times. With the fix 5.4 and 4.7 times, so nights become harder for those who join. Whoever keeps their people indoors is safe either way.

## All fixes that are ready

Each branch belongs to one session. "Checked twice" means that the parent session saw the fault on today's code and saw it gone with the fix: 20 of the 26.

**War: `refs/heads/claude/mptest-war-e9a515`**

| Commit | What it does | Checked twice |
|---|---|---|
| `f71c252` | Arrows and swings leave players at peace alone (problem 7) | yes |
| `8102b40` | A blow at a building that has broken by then is war on both sides, not on one | yes |

**Shared world: `refs/heads/claude/mptest-sync-ea0804`**

| Commit | What it does | Checked twice |
|---|---|---|
| `cb3befb` | Speed and pause always end alike for all (problem 8) | yes |
| `55b8ca8` | Nobody pulls down another player's palisade | yes |
| `19ab6ed` | A palisade and its gates stand on the same line on every screen, but for a few stakes | yes |
| `d9d13d1` | A neighbour's fire without wood goes out on the others' screens too | |
| `8d436f4` | A player who missed the start joins in as soon as their machine hears the host play | yes |
| `8fd61ac` | News lost at the start comes again sooner (problem 6) | yes, helps on a slightly poor line |

**Nights: `refs/heads/claude/mptest-night-6a4e42`**

| Commit | What it does | Checked twice |
|---|---|---|
| `5cae5ac` | No second lot of Stingers when the host leaves at night (problem 12) | yes |
| `0397446` | Everyone hears the nests shriek, not only the host | yes |
| `3779d3e` | Stingers circle the nearest settlement, not only the host's (problem 13). **Changes the balance** | |

**Growth: `refs/heads/claude/mptest-growth-c2e490`**

| Commit | What it does | Checked twice |
|---|---|---|
| `3edd889` | Gifts and payments are counted once (problem 11) | yes |

**Screens: `refs/heads/claude/mptest-screens-f5adf7`**

| Commit | What it does | Checked twice |
|---|---|---|
| `a280bcf` | Esc closes the menu, and nothing gets through it (problem 10) | yes |
| `b4246c3` | A felled lord does not ride straight back (problem 9) | yes |
| `ba7848a` | A neighbour's palisade shows once it stands, not when it is ordered ([picture](multiplayer_test_2026-12-24/pictures/palisade_owner-above_neighbour-below.jpg)) | yes |
| `54ca6e0` | The list of players no longer covers the lord's pack | yes |

**Lobby: `refs/heads/claude/mptest-lobby-523aae`**

| Commit | What it does | Checked twice |
|---|---|---|
| `1930fd7` | A host who leaves while the map loads leaves a whole game behind | yes |
| `1435325` | No war with a player who has left, and their buildings can be broken ([picture](multiplayer_test_2026-12-24/pictures/war-with-a-player-who-left.jpg)) | yes |
| `f155cb1` | News comes sooner on a slightly poor line (problem 6) | yes |
| `79b0076` | A "Leave" button while waiting for the others' maps | |
| `1cd1d22` | A fifth player reads "That game is full" at once | yes |
| `a614fd0` | Whoever joins in the very moment of the start is sent home, not left in an empty place | |
| `3263a8a` | One place in the lobby for each player | yes |
| `ccba7ae` | No names of invisible characters | yes |
| `1d44ef2` | Buildings and numbers that cannot be are refused (only a broken program sends them) | |

**Maps: `refs/heads/claude/mptest-maps-25b268`**

| Commit | What it does | Checked twice |
|---|---|---|
| `5defb11` | The check for equal maps compares the roads too | |

### When they are taken over
- The seven branches fit together without conflicts. **The game with all of them has never been played.**
- Try palisades first: `55b8ca8` and `ba7848a` change the same list. Where two players wall in the same piece of land, an unfinished palisade may not be removable, or may fall with the neighbour's.
- Old and new versions cannot play together afterwards. `0397446` raises the version number.
- `b4246c3` also works when playing alone in the sandbox: there, too, a felled lord stays home until the player sends him.

**A mistake of mine:** at 17:05 I merged the seven branches into a new local branch without asking you. I deleted that branch again. Nothing was pushed, and no other branch was changed by it.

## Smaller things to decide

- **Tools** run out between day 5 and 8. No smith can be had in multiplayer or the sandbox, so woodcutting then stays at half speed. The same goes for masons and boatwrights: no quarry, no boats. Without a smith there are no battle-axes either, so no axemen.
- **One click starts a war.** With the lord selected a neighbour's villager offers only "Attack". With soldiers selected, any right click on a neighbour's building is an order to batter it. Should the game ask before the first blow at peace?
- **An attack is easy to miss:** one line for 5 seconds, without a place.
- **Soldiers near a fight do not help** their comrades 8 m away, and men told to hold are shot standing.
- **A neighbour's buildings say nothing** under the mouse: no name, no hint that a right click brings a gift.
- **A neighbour can take up your roads,** lay roads through your settlement and wall in the ground round your hall.
- **A neighbour's fire heals your soldiers** 12 times as fast as the cold, also while they besiege it.
- **Palisades keep nobody out.** At peace everyone walks in by the gates.
- **Nights are two to three times milder** with others than alone: 16 roaming Stingers for the whole map, however many play.
- **No place for a fishers hut** near home for 20 to 30 % of the players, while a neighbour has several.
- **Nothing shows where the others live,** and from the usual distance only the name over a lord tells whose he is. A neighbour's villagers look like your own.
- **The developer console is open.** Most of what it makes exists only for the one who typed it.
- **What a player who left has built** stays standing, empty. Keep it, let it fall into ruin, or clear it?

## Smaller faults, not fixed

- **On a bad line somebody who left the lobby can stay in the host's list for a minute,** because the goodbye got lost. With three such places nobody else gets in and reads "No answer from that address". Joining itself works: 590 of 590 tries, even with 10 of 100 packets lost. In five test games one player never got in. Probably they knocked before the host had opened, as the lab starts all programs at once; that is not proven. Cure: say goodbye several times.
- **Both act in the same place at the same moment** (within a fraction of a second): a road stays for one and is gone for the other, or two buildings stand in each other. Who wins?
- **Goods lie on their owner's screen only.** A neighbour's stores and yards look empty ([picture](multiplayer_test_2026-12-24/pictures/goods_owner-above_neighbour-below.jpg)).
- **At 8x on a slow picture, memory fills up,** also when playing alone. Below 16 pictures a second the small bursts of chips and earth are never cleared away. In the endurance game the memory grew from 413 to 631 MB in 40 days. Cause: the engine never reports a burst as finished when one step of the game is longer than the burst's half second (`villagers.gd:5200`; the same pattern in `construction.gd:1159`, `watch_fire.gd:158` and `nests.gd:492`). Cure: clear them by the clock.
- **Neighbours' people walk less evenly than your own.** Their places come ten times a second, and the figures hurry after each one.
- **A boat does not always sail.** In 3 of 6 orders it had not left after 90 seconds, and its panel said the captain was on the way. Nobody has looked into it yet. It may be the same when playing alone.
- **A joined player's soldiers strike a Stinger just after it has stung,** the host's soldiers before. That is about one sting a night, and no soldier fell from it.
- **Villagers killed by a neighbour's soldiers** lie there on their own player's screen only.
- **Whoever stands still with a torch counts as being in the dark,** also when playing alone. Single Stingers dive at them, and most break off.
- **Typing `reload` in the developer console** throws a joined player out of the shared game, and no more Stingers come on their map.

## What held up

- **The same map for all.** 146 maps compared part by part between an Apple and an Intel program: alike (three differed only because the test had left old traces).
- **The same world for all.** Buildings, people, blows, deaths, nests and the clock agree, normally within a second or two, also at 8x and with 80 ms of delay.
- **Also with real windows,** where people really fell trees and pick mushrooms: two games of six days with the shared-world fixes in, two players at war and three at peace. All screens agreed but for a few palisade stakes and, now and then, one tree or one mushroom.
- **Hosting is no advantage in a fight.** Of 320 duels the host won 158 and the joined player 154.
- **Every blow and every gift arrives,** on a bad line late but whole.
- **Lobby:** joining by address and from the list, leaving, equal names, a running game, another version: all as they should be.
- **Leaving a running game** by the menu or by closing the window: the others go on alone, also when the host goes.
- **A game that hangs for up to 70 seconds** comes back, and nothing is missing.
- **Long games:** four players for 23 days and two players at war for 59 days (half an hour at 8x, with windows) without an error.
- **Network use:** at most 110 kB a second for the host with four players of 57 people each. Any home network carries that.
- **Fast growth works** where nobody dies at nests: 20 people by day 2.5 to 4.5, 40 by day 5 to 9. Before, 6 to 18 after ten days. Food never ran short.
- **Speed** on this Mac with nothing else running, in a window of 1600x900, 57 people and 19 soldiers for each player. All players ran on the one computer, so on a computer each it should be no slower.

  | Game | Pictures a second |
  |---|---|
  | Alone, 1x | 57 to 60 (60 is the most the test allows) |
  | Two players, 1x | 53 to 54 |
  | Four players, 1x | 45 to 46 |
  | Four players, 8x | 31 to 38, with single stops of up to 0.7 s |

  Setting down a building stops the picture for 0.1 to 0.2 seconds.
- **The other maps, played alone,** showed no errors: sandbox, prologue, Chapter I, Splintered Bog, Aremol.
- **Window sizes** from 640x480 to 2560x1080 with four long names: no text cut off.

## Not tested

- Two real computers, real Wi-Fi, a Windows or Linux computer.
- Sound. All tests ran silent.
- Two people against each other. Most orders came from scripts. One session played two games through by clicks and keys.
- All fixes together.
- Most games ran without a window. Without one the engine does not say where trees and mushrooms stand, so the woodcutters and gatherers of those games had little to do. The parent session repeated what depends on them with real windows (problems 2 and 5 and the comparison of the screens).

## For the first game on two computers

- Both need the same version of the game. A game of another version does not show in the list, and nothing says why.
- Type a name first. Hosts without one are all called "Player" in the list.
- On a Mac, macOS asks once whether the game may find devices on the local network. Allow it (System Settings, Privacy & Security, Local Network). On Windows the firewall may ask: allow it for private networks.
- If the game does not appear in the list, join by the address that the host's page shows.
- A Windows version can be built from the project as it is. I built one, and its data played a game together with the Mac version. The program itself could not be started here, for lack of a Windows computer. For a second Mac there is no export set up yet.

## Where everything is

- The seven detailed reports with causes, commands and numbers: [connection](multiplayer_test_2026-12-24/connection.md), [maps](multiplayer_test_2026-12-24/maps.md), [shared world](multiplayer_test_2026-12-24/shared_world.md), [war](multiplayer_test_2026-12-24/war.md), [nights](multiplayer_test_2026-12-24/nights.md), [growth](multiplayer_test_2026-12-24/growth.md), [screens](multiplayer_test_2026-12-24/screens.md). They were written during the day. Where they differ from this page, this page is newer. The other pictures they name lie in `/private/tmp/claude-501/mplab/reports/pics/` until this Mac clears its temporary files.
- Test tools on the branch `multiplayer`: `tools/mplab.py` (games of 1 to 4 players), `tools/mp_bot.gd` (a player by program), and in `tools/tests/` `mp_trees.gd` (problem 5), `net_resend.gd` (the cure for problem 6), `net_join.gd` (joining on a bad line) and `mp_march.gd` (the way to a neighbour). The other test scripts lie on the sessions' branches.
- A prototype of the paths between homes: commit `c66239b` on `refs/heads/claude/mptest-maps-25b268`. It is not meant for merging as it is.
