# Fighting between players (mp-war), 24 December 2026

**Done, on the branch `claude/mptest-war-e9a515` (nothing pushed, `multiplayer` untouched):**
- `f71c252` No war by accident: arrows and swings leave players at peace alone (`scripts/core/units/outlaws.gd`)
- `8102b40` A blow at a building broken by then is war on both sides (`scripts/net/neighbours.gd`)
- `2a0e003` and `e035ca6` the test script `tools/tests/mp_war.gd`

**In short:** the network side of the fighting is sound and fair. War did start by itself, that is fixed. What does not work is winning: a broken hall is whole again after 25 s, and a lord at his hall cannot be beaten - felled, he is back beside it at once with full health, and ten spearmen die on him every time. And armies come very early: 12 soldiers after about 6 minutes from the starting stock alone.

## What was run

About 25 lab runs, 2 to 4 players, without windows, about 2.5 hours together. 556 staged fights (320 duels and 80 five-a-side without delay, 120 duels and 36 five-a-side with `--lag 150`), 9 nights with Stingers beside a neighbour, 12 sieges of buildings, 5 of palisades, 8 rams that lose a man, 16 war/peace scenes with 3 or 4 players, 7 fights under orders, 9 raids. In every run a check of every person once a second compares both screens.
All fights are staged by the script (men set down 3 to 17 m apart, given real orders); nobody clicked. The lab was full most of the afternoon: findings marked "1 run" were not repeated.

Commands below run from the worktree `mptest-war-e9a515`; short form
`WAR 2 420 7 'peace?only=bow&their=shield'` stands for
`python3 tools/mplab.py --players 2 --time 420 --seed 7 --script tools/tests/mp_war.gd --grep '^WAR' -- --war='...' --war-why`.
"Measured" = seen in runs; "read" = only from the code.

## Findings, most serious first

### 1. A war starts by itself at night - FIXED (f71c252)
**Player notices:** both have soldiers near each other, Stingers come, suddenly "You are at war with Bo" / "Ada attacks you!" and all soldiers fall on each other. Nobody gave an order.
**How often:** 4 of 4 nights in which one side had archers and the other shield-bearers within a few metres (three in one run, one before). By day, the same men walking through each other for 30 s: never.
**Cause (measured, every first blow was logged with its reason):** an archer's arrow at a Stinger is caught by the neighbour's shield-bearer in its way (`outlaws.gd:1123` `catch_arrow`), and that counted as a blow at him.
**Fix:** arrows pass over other players' people one is at peace with. After it: 5 nights, 300 Stingers sent, about half killed, no blow between the players (3 with the fix alone, 2 on the finished branch).
**Reproduce:** `WAR 2 420 7 'peace?only=bow&their=shield;peace?only=shield&their=bow;peace?only=spear+shield+axe+bow'` before the commit.
**Bad:** breaks the game (it may explain yesterday's wars; I did not see those, so that is a guess).

### 2. An axeman's swing drags bystanders into the war - FIXED (f71c252)
**Player notices:** Bo orders his axeman at Ada's man; Cy, whose man stands beside, is at war with Bo too, though nobody meant it. Villagers beside the target would be struck as well.
**How often:** 5 of 5 without, 0 of 4 with the fix (3 players).
**Cause:** `outlaws.gd:1132` `swept` struck everybody within 2 m. Now it spares people one is at peace with, and villagers who are not the target.
**Reproduce:** `WAR 3 130 8 'war?with-axe&watch=0'` before the commit.
**Bad:** wrong, in 3- and 4-player games serious.

### 3. A siege achieves nothing: a broken hall is whole again within half a minute - design question
**Player notices:** he breaks the enemy's hall down completely, and 25 s later it stands as if nothing had happened - with his ram and six men beside it. He cannot even go on striking: a badly damaged building cannot be struck until it is quite whole.
**Measured:** hall broken by a ram (100 %): still 100 % after 10 s, 67 % after 15 s, whole after 25 s, for 3 wood. In another run 100 % to 33 % in 24 s, and on another map (seed 6) whole after 30 s, both with the ram and with four spearmen beside it (4 of 4 in all). A hall 30 % damaged: whole 14 s after the attackers stop, for 1 wood; this is yesterday's "30 % to none in half a minute".
**Cause:** mending is counted in units of a third (`building_damage.gd:255` `units_for`: 30 % = one load, one load mends it all), starts 8 s after the last blow (`hold_mending`), goes on beside enemy soldiers, and `can_strike` (`building_damage.gd:196`) refuses a broken building, so besiegers cannot stop it.
**Proposal:** no mending while enemy soldiers stand within, say, 12 m; and/or none during a war; and a broken building can be struck on (which then only stops the mending).

### 4. A felled lord rides straight back into the fight, without a word - design/bug, mp-screens has a fix in work
**Player notices:** no message; the lord is suddenly at home with full health and rides off by himself, back to where he was felled; the attackers' men, too, go after him across the whole map (100 m and more).
**Measured:** 2 of 2 runs, 7 attackers: felled 6 s after the first blow, at home at full health (40) at once, on his way back within 1.6 s, 25-40 m from home when the run ended. His health was the same on both screens within one update, his new place too. He cannot be struck while down, because he is never down.
**Cause (read):** `player_rider.gd:488` resets him, `Outlaws.lord_target` is kept, `fell` has no listener in multiplayer. No fix from me; mp-screens tests one.

### 5. The lord at home cannot be beaten - balance, serious
**Player notices:** he brings ten spearmen, the enemy has two companions and his lord, and loses all ten within half a minute.
**Measured:** 5 of 5 attacks by ten spearmen set down 12 m from the hall (seeds 5 and 6; twice all ten ordered at the lord): all ten dead after 20 to 40 s, for one companion at most and up to two villagers struck down. In the four runs that counted it, the lord was felled two or three times within 30 s and fought on each time, healed.
**Cause:** no. 4: he comes to at home, and there that is where the fight is; plus his strength, below.
**Proposal:** down for a while (say half a day, or until the war is over) and back with little health.
**His strength, measured:** three spearmen and axemen ordered at him: he killed all three in 9 s and kept 12 of 40 health. With no soldiers at all, he alone killed a spear, a shield and an axe who had begun to batter his hall (1 of 1). Seven attackers fell him in 6 s for two dead.
**Cause:** 5 damage every 0.35 s, takes 0.6 of each blow (`outlaws.gd:95, 163, 164`); a soldier does 4 every 0.5 s or slower.
**Meaning:** protects a settlement without soldiers early on, but makes "send the lord" the best attack in the first days. Two companions and the lord against the same three at noon of the first day (1 run, 90 s): each lord fell once, the attacker lost both companions, the defender one, no villager was hurt.

### 6. Wars by a wrong click - design question
**Player notices:** with the lord (or soldiers) selected he right-clicks a neighbour's building to bring the gift or to walk there, and attacks.
**Measured:** on the neighbour's buildings, with the lord carrying a gift, a person standing near takes the click and it becomes an attack: 1.1 % of points at the closest zoom, 2.3 % at zoom 16, 5 % at zoom 26 (a person's hit area is about 40x40 px there). A person walking by when you click is enough.
**Read:** with soldiers selected and no gift on the saddle, *any* right click on a neighbour's building is an order to batter it (`map_controls.gd:1372` `_batter_at`); there is the prompt "[RMB] Attack", but no question. With the lord selected, `_right_click` (`map_controls.gd:452`) tries the attack before the gift.
**Proposal:** at peace, the first attack on a player asks once ("[RMB] again: war with Bo"); with a gift on the saddle never an attack.

### 7. A ram loses one man and is useless - design question
**Player notices:** yesterday's ram that stood for good. When one of the six falls, the ram drops at once and the five others stand about beside it.
**Measured:** 4 of 4 phases (called, carried, ramming, setting down): on the ground within 1 s, five men are refused, six are accepted, and with a new sixth man it broke the hall within 24 s (6 of 6). So nothing is stuck, but nobody says what is missing until one points at it ("Takes 6 men").
**With spare men sent along** (selected together with the crew) one steps in at once and the ram goes on: 2 of 2. Spare men left more than 8 m behind do not: 2 of 2.
**Cause:** `rams.gd:376` `_bearer_lost` / `_stand_in`, 8 m, nobody if an enemy fighter is within 5 m.
**Taking over an enemy's ram:** impossible (8 of 8: it cannot even be pointed at; on other machines a ram is only a picture, `Rams.pick` knows one's own only).
**Proposal:** let five or four carry it slower, or call the nearest free soldier within 25 m.

### 8. A palisade's gates stand elsewhere on the other's screen - wrong
**Player notices:** enemy soldiers walk through a closed palisade, or stop before an open gate.
**Measured:** 6 of 6 comparisons of one palisade: gate posts 0.4 to 1.6 m apart, once a small gate was missing altogether on the other screen (nearest one 6 m away).
**Cause (partly, read):** each machine lays the wall itself from the list of cells; the wall bends round the settlement's buildings, but for a neighbour's wall `palisades.gd:1167` looks only at one's own buildings. Taking the neighbour's into account did *not* make them alike (tried, dropped), so something else differs too. Surest: send the gates' and posts' places along with `walls`.
**Reproduce:** `WAR 2 90 5 'gates;gates'`.

### 9. War on one side only - FIXED (8102b40)
A blow that reaches the other machine just after the building was broken put only the striker at war, for a minute; the other saw peace. one-sided in 3 of 3 without, both at war in 2 of 2 with the fix (the late blow was staged). Rare in play. Cause: `neighbours.gd:894`. Reproduce: `WAR 2 70 8 'war?broken&late&watch=2'` before the commit.

### 10. Palisades keep nobody out - design question
At peace, five of six soldiers of a neighbour, sent to the hall from all sides, walked in by the gates and wickets (the sixth stood on at his place). In war, three men ordered at the hall behind the palisade hacked down 13 stakes, each his own, and needed 57 s until the first blow at the hall, though the gates were open to them (seed 5; on seed 6 they reached it in 4 s without breaking anything, so it depends on how the hall stands to the wall; `spearmen.gd` `_batter_on`: he looks for the straight way, and a gap counts only when it is 0.75 m wide on both sides, `Rams.GAP`, the ram's measure).
A breach takes four spearmen 14 s, four axemen 7 s from the first blow, a ram one blow (3 stakes).

### 11. Small things
- Speeding up shortens a war: at 4x it was over after 18 real seconds; a pause stops it (measured).
- A villager killed by another player's soldiers lies there on his owner's screen only (2 of 2 runs: 8 bodies there, 5 on the attacker's screen, the three villagers missing; cause: `fx.lay` tells nobody, soldiers' bodies are told by `fall`).
- Read only: a fallen man's figure stands on the others' screens for up to 0.7 s beside his body.
- Companions are ordinary men in multiplayer: dead for good.

### 12. Orders in a fight
- **Comrades do not help.** Two pairs fight, four fresh men of each side stand 5 to 16 m off: nobody moves, the two attackers die, and then two shield-bearers with 5 of 20 health stand opposite four fresh enemies 8 m away for the rest of the scene (20 s), at war, without a blow. 2 runs, 3 scenes, always. Cause: an unordered man reacts to an enemy within 6 m only (`spearmen.gd:406` `FOE_REACT`; archers 13.5 m), not to a comrade being struck. Design question; suggestion: join a comrade who fights within 12 m.
- **Held men are shot dead standing.** Three archers against four men told to hold: three of four dead in 21 s, the shield-bearer alone lives, not one archer hurt (2 of 2). Without "hold" the same four kill the archers in 9 s for no loss (2 of 2). As decided ("player orders stick"), but the player gets no hint.
- **Retreat is death.** Three spearmen sent home after 3 s of fighting: all dead within 5 s, before they were 10 m away; the pursuers are as fast (2 of 2).
- **Chasing across the map:** men sent at the lord follow him, once felled, on their way to his home 105 m off, 40 m and more in 25 s (2 of 2, see no. 4).
- **Guarding the lord works:** his two companions killed two attackers unhurt, he lost 7 of 40. **By the water:** a normal fight, nobody in the water or stuck.

## Balance in numbers
**How early (2 runs, seeds 5 and 6, the same numbers of soldiers at the same times; player 1 does nothing but arm; 1 day = 4 minutes at 1x):**
| | game time | played at 1x | soldiers (two companions included) |
|---|---|---|---|
| carpenter ordered, then training camp | start | 0 min | 2 |
| camp stands | day 0.22 | 1.5 min | 2 |
| first two trained | day 0.33, evening | 2 min | 4 |
| second morning | day 1.0 | 4 min | 6 |
| second evening | day 1.35 | 6 min | 12 |
| third morning | day 2.1 | 8.5 min | 15, wood used up |

All from the starting stock (60 wood). A recruit leaves the population, frees his bed, and the fast growth sends the next settler: people stay at 3 to 6 while the army grows without end. Only wood (2 a spear) and the camp (two at a time, 30 s) limit it. Homes are about 105 m apart (seed 5); how long the way takes was not timed (after 35 s the lord still had 88 m to go).

**What an attack does to a settlement without trained soldiers:** two spearmen, an axeman and an archer set down 12 m from it at noon (2 runs, alike): in 20 s they killed one companion and struck down three of five villagers, then the lord and the other companion had killed all four. 50 s later growth had filled the settlement up to 7 people again.

**What it takes to break something (from the first blow, nobody defending; hall by ram, spears and axes and the palisade 2 runs, within 10 %, the rest 1):**
| | hall, hut (30) | palisade, first gap |
|---|---|---|
| 1 spearman | hut 5.3 min | - |
| 4 spearmen | 77 s (hut 80 s) | 14 s |
| 4 shield-bearers | 80 s | - |
| 4 axemen | 38 s (hut 39 s) | 7 s |
| 4 archers | 5.4 min | - |
| ram | 6 s | one blow |

**Prices:** spear 2 wood, bow 3, shield 4, axe one battle axe (needs a forge), ram 8 wood, training camp 8 wood and 2 reed; mending a hall from ruin 3 wood. So an attack that costs 12 wood for six men and 8 for a ram is undone for 3.

**A player whose buildings are all broken (with stores 1 run, without 2):** with wood in store his hall is whole within half a minute, people and food go on as before. With empty stores it stays broken for good: no wood, no mending, people hungry from the first evening, and on seed 6 26 people had become 12 by the second morning - and nothing tells him he has lost.

**Arms, one against one (share won by the attacker, 20 fights each):** axe beats spear, shield and bow 20 of 20 and keeps 55 to 80 % of his health; spear beats bow 20 of 20; shield beats bow 20 of 20 and spear 18 of 20; bow beats spear 14 of 20 (when he starts from his distance); archer against archer 18 of 20 for whoever attacks. (From mp-growth, and as far as I can read the code: no smith ever joins in multiplayer, so battle-axes cannot be made and axemen do not occur today. The numbers count once that changes.) Five axemen beat five shield-bearers 20 of 20 with nearly four left. The axe has no counter among the four arms; its only price is the forge.
**The defender has the advantage in groups:** five spearmen attacking five who stand: 0 of 20 won, about two defenders left; a mixed five: 3 of 20.

## What held up
- **Hosting does not matter.** 320 duels, each arm against each, 10 times with the host and 10 times with the joined player attacking: host won 158, joined 154 (p = 0.42 and 0.63 in the two halves). 5 against 5, 80 fights: host 36, joined 43 (p = 0.50). With 150 ms of delay the same: 156 fights, host 59, joined 68 (p = 0.48). What the delay does change: both fall in 29 of 120 duels instead of 7 of 120, because each strikes on for a moment at a man already dead.
- **Both screens agree.** Every blow sent arrived (654 and 669, 526 and 517 in the two duel runs, damage equal to the point); a check once a second of every person's health, place, life or death found nothing lasting (a few "ghosts" of one second where a man had just died).
- **War and peace agree** in 3-player games: both sides at war within 0.03 s, at peace again within 0.03 s after 60 s, the third left out (apart from no. 2), a pause and 4x speed alike for all. When one leaves in the middle, his war ends at once and the two others play on.
- **Four players:** two at war, two left out on all four screens; when the host leaves in the middle of a war it ends and the other three go on alone. (1 run)
- **Walking past each other** by day, soldiers and lords in each other's village: no blow (4 runs).

## Not tested
- Real clicks: orders were given by script. How often a player hits "Attack" by mistake is calculated from the hit areas, not observed.
- Two real computers, a real network.
- A gift handed over: not reached in my runs, but tested by mp-growth and mp-screens. In mine the lord was still 21 and 52 m from the door after 180 s (homes 105 m apart, the way is long and he rides 2.9 m/s, slower in forest). No blow fell on the way. Of six soldiers sent along, two died on the way each time (2 of 2 players): their health sank while they marched, they did not fight back, and no player struck them; probably nests.
- Sieges with defenders and mending together; mending with a carpenter at work on palisades.
- An enemy's ram taken over: not possible in the game, so nothing to test.
- What people indoors see when their house is struck.
