# Code of units and shared level parts
Runs: 4 short ones: Sandbox seed 4 three times, Splintered Bog `--beat=watch` once (about 250 s: I held its 150 s limit open because loading took almost four minutes at load 260; stopped before its later checks). Orders were given by calls into the game's own click code, not by a mouse. The rest by reading.
## Findings (worst first, at most 10)
### 1. When the lord falls while attacking, he comes to at home and at once gallops back to the same enemy by himself   [serious]
Where: Sandbox (plain respawn). Seen: 4 of 4 tries (2 against an outlaw, 2 against a Stinger; the fall itself was a direct `hurt(9999)`). Confidence: high
To see it: right-click an outlaw or a Stinger with the lord, let him be felled, touch nothing. Or: `lab.py --who x --scene sandbox --time 200 --probe LAB/probes/code-units/sand.gd -- --seed=4` (lines "U 2b")
What happens / what should happen: he wakes at home with full health and no order, but is on the move within a second, 7-12 m away after 3-4 s, at the gallop. He should stand at home and wait.
Cause: core/units/player_rider.gd:488 `hurt` teleports him without a new walk order, so `Outlaws.lord_target` (outlaws.gd:720) and `LordStrike.target` (lord_strike.gd:68) stay set. Only the assault knows it (assault.gd:1461 calls `lord_stop`). From the code the same holds for Chapter I once home (road_home.gd:2684 `_fell_home`) and Chapter II once the tower is his (opening.gd:1800 `_fell`). Cure: on `player.fell` call `outlaws.lord_stop()` and `world_input.lord.stop()`.
Evidence: log line "U 2b t2 lord (4.0, 1.0) from there 8.7 moving true target true"
### 2. Shift + right click also orders soldiers who are not the player's yet: the Last Watch takes the order   [serious]
Where: Splintered Bog, evening before the first night (`--beat=watch`). Seen: there the order was taken by 3 of 3 watchmen in 1 try (they had not moved yet 9 s later, on a very slow computer); in the Sandbox two men marked `not_ours` the same way walked off 10-12 m, 2 of 2 tries. Confidence: high
To see it: click Neskon, then Shift + right click on open ground.
What happens / what should happen: all three watchmen get a post beside the lord, 45 m from theirs, and hold there. They should ignore it: the comment at spearmen.gd:473 says they are never picked. From the code (not played) the same goes for the tower's archers, and for Shift + right click on an enemy or on something to guard.
Cause: core/map_controls.gd:1092 `_send_click`, :1111 `_assign_click`, :1151 `_attack_click`, :736 `_carry_click` take `range(sp.count())`; the filter used at :906 and :992 is missing. Cure: one function "all of mine" without `not_ours`.
Evidence: logs/code-units-bog-*.log "U 1 after shift+RMB: charge changed for 3 of 3 not-ours men"; logs/code-units-sand2a-*.log "U 1 try 0 ... not-ours spearman moved 10.5 archer 11.2"
### 3. At 4x or 8x the card "End of Chapter I" flashes by   [minor]
Where: Chapter I, riding out of the valley at the end. Seen: 1 of 1 timing at each speed in the Sandbox (5.9 s at 1x, 0.73 s at 8x); the chapter's end itself was not played. Confidence: high for the card, medium that nothing slows the game before it
To see it: ride on after the judgment at 8x and keep that speed to the end.
What happens / what should happen: the card is meant to stand about 5 s; it counts game time, so at 8x it is gone after 0.7 s, its fades too. It should last the same at every speed, as the talks do.
Cause: level/story_hud.gd:815 `card` (tweens and `create_timer(secs + 1.3)` on game time), and `fade`; `Level.cutscene` does not set 1x, and nothing in assault.gd:1388 `_end` does. Cure: 1x while a cutscene is on, or tweens with `set_ignore_time_scale` and a real-time timer.
Evidence: logs/code-units-sand2b-*.log "U 9 card at 8.0x stays 0.734 s"
### 4. Shield-bearers who carry the ram are given enemies to fight, and a free spearman keeps behind them   [polish]
Where: Sandbox, a ram with three shield-bearers among its six, one rival comes at a free spearman. Seen: 2 of 2 tries (0 of 2 with no shield-bearers at the ram). Confidence: high
To see it: `lab.py --who x --scene sandbox --windowed 320x180 --time 180 --probe LAB/probes/code-units/sand2.gd -- --seed=4 --part=b` (lines "U 6")
What happens / what should happen: all three bearers get the rival as their target though both hands are on the trunk, and the spearman waits for them. It cost him only 0.3 s here, because the rival went for him; from the code he waits up to 10 s when the enemy is busy with somebody else (not seen).
Cause: core/units/spearmen.gd:1901 `_call_shields` does not test `x.haul`; the wait is at :1356. Cure: skip men with `x.haul != null` there and in `_shield_for`.
Evidence: "bearers with shield 3: ... most bearers given the foe 3 ... first hit after 1.271 s"; without: 0.927 s
### 5. The soldier who looks after an unconscious Harl, Odo or Neskon goes on bending over the empty ground after the lord has carried him off   [polish]
Where: Chapter I and II. Seen: from the code, not seen (one try did not get a man unconscious). Confidence: medium
To see it: one of the three falls, a soldier bends over him, then right-click the man with the lord to carry him to the fire.
What happens / what should happen: the soldier keeps bending until the man lies by the fire. He should straighten up at once.
Cause: core/units/spearmen.gd:2786 `_lie` returns early for `carried`, so `tends` stays; :2838 `_bends_over` does not ask for `carried`. Cure: add `or s.tends.carried` there.

## For the user to decide
- Nothing from this reading.

## What held up
- WorkerThreadPool: every place is in core/land (fbm_texture:30; land_generator:407, 559, 1054, 1069; grass:81; vegetation_masks:189; terrain_builder:22, 37, 114; highland_cliffs:191, 447; vegetation:149). 66 functions reachable from there were scanned: no `match`, no `!= null`, no untyped operand left. No other threads in the scripts. By reading, not by a stress run.
- `instance uniform`: only the sun shafts (at most 10 a map), building sites, and the cutaway walls of the hand-built levels.
- Copies of packed arrays: no `(x as Packed...).append` anywhere in the scripts.
- Soldiers felled mid-fight: men are kept as objects, not numbers; a ram finds stand-ins for its dead; a selection does not go stale.
- Talks: they run on real time, 8x comes back after them, nobody waits for ever in `say`/`ask` by the code; one place asks at a time.
- Divisions by a list's size: each has its empty check (leaders' camps, monsters' places, names).
- A prompt over a thing that vanishes: it fades and goes; only a few error lines in the log (world_prompts.gd:164).
- Signals: none is connected twice in the files read.

## Would break later, cannot happen now
- A soldier guarding an ox cart (or any node) that is freed: `is` on a freed object is an error in Godot 4.5 and stops the function. Tried with a stand-in for the cart: 31 errors in about a second from `Spearmen._think` (spearmen.gd:1280, `charge is ...` before `is_instance_valid`), until he got a new order, which still worked. Today nothing pulls down a finished ox station, so no cart goes. Mind it when tearing down buildings comes.

## Not tested
- Beasts' own scripts (badgehorn, miregrub, mireworm) were only skimmed for waits and fire lists
- Finding 5 and Shift + right click on an enemy: a run was prepared (LAB/probes/code-units/last.gd, Sandbox, about 40 s after loading), but it got no slot between 01:13 and 01:16
- Tower archers with Shift; the lord felled in Chapter I's quests and in Chapter II at home (same code path, not played)
- A stress run of the map-building threads
