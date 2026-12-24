# Multiplayer as players meet it (mp-screens)

Branch `claude/mptest-screens-f5adf7`, cut from `multiplayer`. Four fixes, a commit each, all four also run together at the end:
`a280bcf` Esc menu, `b4246c3` lords' duel, `ba7848a` palisade, `54ca6e0` players' list. Test driver and steps: `ed3f7fa` and later ones.

**What was run**
- 1 game of two in real windows, about 8 minutes, the whole way of both players by clicks and keys (and a second game started in the same programs).
- 1 game of four, about 14 minutes, two of them in windows, 14-letter names.
- 20 short games of two (40-75 s): each fix twice without it, twice with it, once with all four.
- 3 short games of two to measure movement at 60 pictures a second.
- 11 more games of two (up to about 3 minutes) after 16:45: a boat under sail, soldiers from the console, jumps at 8x.
- Runs of mine that gave nothing: 2 for movement (mistake in my script) and 6 for "Esc while waiting" (did not catch the moment).

Pictures: `/private/tmp/claude-501/mplab/reports/pics/mp-screens_*.png`. Clicks and keys were real input events at real window positions. Set-ups (finished buildings, soldiers, lords placed next to each other, daylight) were made by script, to save time. "Measured" = seen in a running game; "from code" = only read.

## Findings, most serious first

### 1. The Esc menu cannot be closed with Esc, and the game goes on taking orders behind it - wrong, every player meets it
- **Player:** Esc opens the menu, Esc again does nothing; only "Resume" closes it. Meanwhile 1-4 change everyone's speed, P pauses for all, B turns the road tool on, Space selects the lord, and a right click beside the panel sends him riding off.
- **How often:** every time: in the long game and in 2 of 2 short runs without the fix.
- **Cause:** `multiplayer.gd:31` sets `pause_menu.pauses = false`, so the tree runs on; `player_controls.gd:187-206` and `map_controls.gd:255` then get the keys before `pause_menu.gd:198`. The full-screen CenterContainer (`pause_menu.gd:34`) lets clicks beside the panel through.
- **Fix:** commit `a280bcf`. 2 of 2 pass with it. The game itself still runs on behind the menu, as decided.
- **Command:** `tools/mplab.py --players 2 --time 45 --seed 4711 --script tools/tests/mp_hands.gd --grep HANDS -- --hands=/tmp/esc --steps=$PWD/tools/tests/esc_menu.steps`
- Picture: `esc-menu-stays-open-lord-rides-behind-it`

### 2. Two lords who have met once duel for ever, across the whole map, without an order - wrong
- **Player:** a struck lord strikes back by himself. Whoever falls comes to at home, healed, still has his target, and rides straight back; the winner rides after him, away from his men. Nothing says a lord has fallen. Each fall leaves a dead horse; they pile up round the hall.
- **How often:** 2 of 2 short runs. In 40 s at 8x the lords fell 8 and 10 times, and 6 and 8 times. Also in both long games.
- **Cause:** `outlaws.gd:1199` strike_lord calls `lord_attack` (1203) even for the blow that fells him; `player_rider.gd` hurt() puts him home but keeps `lord_target`. For the winner the fallen lord's figure jumps home (`neighbours.gd` _figures_in) and stays his target.
- **Fix:** commit `b4246c3`. With it 2 of 2: one fall, and both lords stay home. A fall still brings no message (not changed: a design question).
- **Command:** as above with `lord_duel.steps`, `--time 75`
- Picture: `lord-duel-leaves-dead-horses-round-the-hall`

### 3. A palisade only ordered already stands, finished, on the neighbours' screens - wrong
- **Player:** the owner sees a rope on the ground and 21 of 118 stakes; the neighbour at the same moment sees the closed wall. An attacker has to go round, or batter, a wall that is not there.
- **How often:** both times I looked in the 4-player game; 2 of 2 short runs without the fix.
- **Cause:** `neighbours.gd:684` _walls_changed tells every cell as soon as it is ordered; `neighbours.gd:864` sets it up at once.
- **Fix:** commit `ba7848a`: told once it stands all round. 2 of 2 pass. The price: the neighbours do not see it going up.
- **Command:** as above with `wall_ordered.steps`
- Picture: `ordered-palisade-rope-for-its-owner-above_already-standing-for-the-neighbour-below`

### 4. The village of someone who has left cannot be harmed, but the game offers to attack it - wrong
- **Player:** Di had quit. The hall's fire still burned, the name still hung over it, "Attack" showed, my click brought "You are at war with Di.", five soldiers struck the hall for about 20 s, and nothing ever happened to it.
- **How often:** once tried; by the code always. mp-lobby found the same and is testing a fix.
- **Cause:** blows at another's building are only passed to their machine (`neighbours.gd:228-232`), which is gone; `neighbours.gd:1238` _empty takes away people, boats and rams, but leaves the buildings marked as theirs.
- **Decision needed:** let such villages fall to our own reckoning, or take away the prompt and the name.
- Picture: `village-of-one-who-left_war-with-nobody`

### 5. A neighbour can take up your roads and build roads through your settlement - design question
- Measured: Bo laid a road by their own hall; Ada, at war with Bo, took it up with B and two Shift+clicks. No line told Bo. Building is instant and free, bridges included. Cause: `neighbours.gd:173` tells both to all, nobody asks whose it is.

### 6. The dev console works, for one player alone - design question
- The key left of 1 opens it in a game with others. `npc spearman 2`, `item wood 50`, `skirmish 2` and `polo` (no fog) all worked. The `skirmish` rivals existed on Ada's machine only; Bo had none. After `skirmish`, the keys 1-8 no longer set the speed but add fighters.

### 7. Attacked while looking elsewhere: easy to miss - design question
- One line for 5 s at the top and "- at war" in plain text in the list. No place, no arrow, no lasting mark. Only the last 4 lines are kept (`multiplayer_hud.gd:10`), so three people playing with the speed push a war line out. Sound was off in all runs: not judged.
- Picture: `attacked-while-looking-elsewhere_first-second_and-6s-later`

### 8. One click starts a war; "Attack" is the only thing offered at peace - design question
- With the lord selected, a neighbour's villager shows "[RMB] Attack", also with a gift on the saddle, and a click up to about 10 px beside them counts. A gift aimed at the crowd round the hall can become a war, without a question.

### 9. A neighbour's buildings say nothing under the mouse - unclear
- Hover: no outline, no name, the cursor stays "walk". Left click: nothing opens (good), but the lord is let go. Nothing tells that a right click brings a gift.
- With soldiers selected, buildings show "Attack" (with a ram "Ram it"); with soldiers only the cursor stays "walk", with a ram it changes to "attack". Unfinished sites and fields: nothing, no order offered. A boat: only the captain can be picked, with the "attack" cursor.
- Picture: `neighbours-hall-hover-shows-nothing_villager-only-Attack`

### 10. Goods lie on the owner's screen only - looks different
- Loose piles, stocks on a storage's deck, logs and boards in the yards, trees lying felled: none of it is on a neighbour's screen, so a rich village looks empty. Goods in people's hands are shown. Cause: `storage.gd` draws one's own settlement only; nothing of it is sent.
- Pictures: `same-moment_owner-above_neighbour-below_all-goods-missing`, `siege-with-ram_attacker-above_owner-below_goods-only-on-owners`, `own-town-above_as-the-neighbour-sees-it-below_goods-and-yards-missing`

### 11. The players' list covers other things - cosmetic
- It sits at a fixed 74 px (`multiplayer_hud.gd:30`): it covers the goods in the lord's pack and touches the hint "Camera unlocked - SPACE lock onto you". Up to seven selected soldiers fit above it.
- **Fix:** commit `54ca6e0`, the list moves down below the pack. 2 of 2 fail without, 2 of 2 pass with it (`players_panel.steps`, needs `--windowed --window-of 0`).
- Pictures: `players-panel-hides-the-lords-pack-and-camera-hint`, `players-panel-over-the-pack_before-above_fixed-below`

### 12. Neighbours' people move less evenly than one's own - cosmetic
- Measured in 3 runs at 60 pictures a second: from one picture to the next a neighbour's walking speed changes by a factor of 1.5-1.8 (middle value; own people 1.2-1.3), in the worst tenth by 2.9-4.8 (own 1.5-2.1). They run 0.1 m behind at 1x, 0.25-0.3 m at 8x, 1.8 m at most.
- Jumps of more than 3 m from one picture to the next: none at 1x. At 8x, 47 in about 42,000 moving pictures (7 later games of two, processor load 8-20). In the four-player game at 8x it was 24 in 1267, but at 18 pictures a second on a full processor: that number says little about a free computer. Which people jump, and whether some only step out of a house, was not looked into.
- Cause: places come every 0.1 s (`neighbours.gd:45`), and the figure eases towards them (`:73`, `:392`), quick after each message and slow before the next.

### Smaller
- **Who paused?** The line goes after 5 s; then only the lit "II" is left. Picture: `paused_first-second_and-7s-later-nobody-knows-who`.
- **Where is my neighbour?** Nothing at the start tells it. Picture: `first-look_where-is-my-neighbour`.
- **First order refused:** "Too far from a carpenter's workshop", while there is none yet and only that one can be built (as in the Sandbox).
- **Lobby:** Start is grey without a reason. Everyone sees themself in crimson, so "the blue one" means nothing to the others. Leaving is called "Chronicle", asks nothing, and there is no way back in.
- **Field fences** round a neighbour's new field appear before the owner's farmer has put them up (`village.gd:514`). Seen on two fields, later alike. Picture: `broken-storage_owner-above_attacker-below_field-fence-only-attacker-sees`.
- **Health bar** over a neighbour's fallen or crouching man hangs too high (`neighbours.gd:435`, a fixed 20 px).
- **Road through a palisade:** the neighbour saw the wall partly vanish and rise again. Seen once.
- **Name tags** are small and dim. With lords side by side, a long name lies over the next lord, and "Attack" over the tag.
- **A boat that does not sail:** in 3 of 6 orders by right click on water the boat had not left after 90 s; its panel said the captain was on the way. Not looked into, and perhaps the same when playing alone.
- **Esc while waiting for the others' maps:** not caught by my runs; mp-lobby measured that it does nothing and has a fix.

## Colours
- **On screen, four lords side by side:** by day tunics are told apart close up; at the normal zoom the tunic is only a few pixels on an equal white horse with the same orange saddle cloth, so only the name tells. At night more so. Picture: `four-colours-night-above_day-below`.
- **Villagers without clan clothes and all buildings carry no colour**, so a neighbour's plain villager looks like one's own.
- **Computed from the code's colour values, not from pictures** (distance in Lab, under about 25 is hard to tell): normal sight at least 44; red-weak (protan) crimson-blue 24, ochre-green 24; green-weak (deutan) crimson-green 29, ochre-green 31; blue-weak (tritan) blue-green 17; night light, ochre-green-bone 25-27.

## Window sizes, four players, 14-letter names, four lines at once
960x540, 1280x720, 1440x900, 1920x1080, 2560x1080 and 640x480: no text cut off or outside the picture, no two texts over each other except name tags. The widest name fits the list ("- at war" was seen with a name of 82 px, not with the widest). At 640x480 everything is drawn at two thirds of its size.
Picture: `four-players-long-names-four-lines_960x540`

## Keys (measured, on both machines)
| Key | Here | For the others |
|---|---|---|
| N, K, T (also held), Tab, F1-F10, F12, 5-9, 0 | nothing (F11 not tried) | nothing |
| 1-4, P | speed, pause | the same, with a line |
| V trees, G grid, H heat | own view | nothing |
| B road tool | builds and removes at once | seen, no line (5.) |
| Space, D (camera) | as in single player | nothing |
| Key left of 1 | dev console (6.) | they see added soldiers (2 became 4, 9 games out of 9); the `skirmish` rivals are not there |

## What held up
- The whole way by clicks: Chronicle, Multiplayer, name, host, found in the list within 2 s, join, start, loading, ordering on a peg by the ring, selecting by box, packing goods, gift by right click, war by right click on a villager, a building and a palisade, speed, pause, leaving.
- Both screens matched in: buildings, people and their arms, a fight step by step, the ram and its swing, a broken storage, bodies and blood, a boat and its captain, time of day, roads and bridges.
- A neighbour's boat under sail (map seed 23, `boats.steps`): 2 voyages at 8x ended in the same place on both screens (22.2 m and 22.3 m), up to 4.9 m behind on the way. At 1x its largest step from one picture to the next was 0.06-0.08 m (own 0.03-0.04).
- A player leaving: line, list and people go at once, for host and guests. The host leaving: "You play on alone.", also while paused. A second game in the same program works.
- No error from the game's own scripts in the logs. The few script errors there came from my own test questions.

## Not tested
- More than one war at a time on screen.
- Two real computers, a real trackpad, edge scrolling (needs the real mouse), sound, full screen.
- Judging smoothness by eye at 60 pictures a second: the computer was busy with other tests (18-30 pictures a second in the windows of the long games).
- Colours with real colour-blind players.
