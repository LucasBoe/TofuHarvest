# Roads, bridges and how everyone finds the way
Runs: 7 that gave results: Sandbox seeds 4 (2 runs) and 9, Chapter I map seed 4 (without the story), Splintered Bog (2 runs, all places joined), Aremol (plans only, 60 rides and 75 villagers' ways). The machine was overloaded; several other runs were cut or never started. The Bog's planned ways were about 110 for the lord and 480 for villagers, the Sandbox's 150 and 121.

## Findings (worst first, at most 10)
### 1. A road can be laid right through the old tower, and people then walk through its walls   [serious]
Where: Splintered Bog, Watchtower, border from (6,4) to (10,9). Seen: 1 of 1 try with the tool's own clicks; in another run the lord also walked through it on his own ride. Confidence: high
To see it: press B, click the border's corner on one side of the tower, then the one on the other side; send the lord across.
What happens / what should happen: the way goes 6.6 m through the building (14 m round it before); he disappears inside. It should be refused, or blocked ground should stay blocked.
Cause: the tool asks no building (land.gd:1316), and walk_paths.gd _mark_road clears "blocked" on every point of a road, after the buildings were marked. Cure: do not open points inside a building's footprint, and refuse such borders in the tool.
Evidence: logs/paths-bogp-011322-26215.log "T road over clan_hall"; pics/paths/road_through_clan_hall.png (he is hidden inside)
### 2. Only the home village learns of a new road; the other settlements' people do not   [serious]
Where: Splintered Bog, once a second place is yours. Seen: 1 of 1 try: after a road was laid in reach of the second settlement (30 people) 257 of 277 road points counted as road for them, the 20 new ones did not; at home 74 of 74 did. Confidence: high for roads; that they would still use a removed bridge follows from the code, not seen.
Cause: land.gd:1331 and :1360 call only _villagers.rebuild_paths(), while building sites tell everyone (chapter_1.gd:2011). Cure: do it for every one of folks().
Evidence: logs/paths-bogw-011144-16770.log "R folk 1"
### 3. Whoever is already on the way crosses the river after the bridge is taken away   [minor]
Where: Sandbox seed 9, bridge at (-3,22). Seen: 1 of 1 try, lord and soldier both; both reached the far bank through open water. Confidence: high
To see it: lay a road over a river, send the lord over it, remove the road with B and Shift+click while he rides.
Cause: player_rider.gd:627 plans anew only for land newly seen, and rebuilding the grid forgets that (walk_paths.gd:154); soldiers and villagers have no such check. A building placed in someone's way should do the same (from the code, not seen).
Evidence: pics/paths/Sandbox_lord_walks_removed_bridge.png; logs/paths-win-011057-4186.log
### 4. Laying a road freezes the picture for 1 to 3 seconds, even where the road already lies   [serious]
Where: every map. Seen: 3 of 3 real clicks. Confidence: high for which parts, medium for the seconds (busy machine). See the table below.
### 5. In Chapter I the burned bridge's road can be removed with the road tool; the quest's rebuild then gives no bridge   [minor]
Where: Chapter I map, crossing (50,-44). Seen: 1 of 1 try, but the rebuild was called directly, not played. Confidence: medium
What happens: Shift+click takes the burned piece away; the 8 wood rebuild then leaves no road there (walk still 293 m), though the text says "The bridge stands again!". Laying the piece again by hand, free, brings the bridge (9 m).
Cause: land.gd:1477 rebuild_bridge only lifts the "burned" mark; it does not lay the road.
### 6. Villagers' ways lead through the burning central fire   [minor]
Where: Sandbox seed 4 (18 of 121 planned walks) Splintered Bog's other places (6 of 170) and Aremol (6 of 75, up to 2.8 m). Not watched in play. Confidence: medium
Cause: land.gd:226 adds the fire after the villagers' walk grid is made (home village). Cure: refresh their grid there afterwards.
### 7. The road tool (B) is mentioned nowhere in the game   [minor]
Confidence: high (no text in scripts/ or scenes/ names it)
### 8. The preview does not show that Shift+click will remove   [polish]
It turns red only after a click with Shift (land.gd:1319). From the code, not seen.

## Where the freeze comes from (milliseconds, busy machine)
| Part | Sandbox | Splintered Bog |
|---|---|---|
| whole click (road already there) | 1027 | 3354 |
| all grass anew (grass.gd build) | 583 | 864 |
| all trees, bushes, rocks anew (vegetation.gd build) | 236 | 1396 |
| lord's and soldiers' walk grid (walk_paths.gd build) | 263 | 964 |
| road wood and road mask | 42 | 95 |
| villagers' grid, palisade plants | 28 | 42 |
Cure: only the cells along the new road (refresh and clear_where exist already), and nothing at all if no piece is new. The beasts' grid (254 / 916) comes on top when they next need it.

## For the user to decide
- Roads and bridges cost nothing and stand at once (3 of 3 maps: stock unchanged), while everything else needs goods and a carpenter. Whether a free road can replace Chapter I's burned bridge (8 wood) is not proven: the nearest other crossing I tried lies 117 m from it and did not shorten the walk (293 m).
- 424 of 462 road points on Sandbox and 772 of 976 on the Bog lie in land not yet seen; the tool does not ask the fog of war (from the code).

## What held up
- Sandbox: 150 planned rides never crossed water, buildings or palisades. No planned ride of the lord led through water on Sandbox, the Bog or Aremol. Planning takes 3 to 5 ms, 17 at worst.
- Cancel leaves nothing behind; clicking one point twice does nothing; pointing outside the map finds no point; removing gives back exactly what was laid where no road was before.
- The lord stranded on the bank when his bridge went found a way on; new bridges are used at once by lord, soldiers and home villagers.

## Not certain
- Aremol: 2 of 75 villagers' planned ways go about 3 m through water to or from (-32,27); it may be a work spot at the shore. Not looked at.
- Bog: some planned ways clip cliffs (10 of 50 rides, 0.9 m at worst) and the Quarry's people cross boulders (11 of 94, up to 1.7 m), both seen after a road had been laid for the latter. Planned ways only.
- Chapter I map, live, once: riding from (92,-25) to (-8,20) through unseen land the lord turned back 7 times and rode 206 m for 110 m. Finding out blocked land on the way is intended (he rides by what he knows); whether 7 turns look foolish was not watched.

## Not tested
the Prologue; Aremol live; live walks over many points (getting stuck, trembling, never arriving: only 6 live rides of the lord ran to their end on the Bog, 5 arrived, one ended 12.8 m short, cause not looked into; no soldier was counted in that run; the Chapter I run was cut after a few rides); villagers watched over days; worn ways (growth, look, fading, houses); building on the far side of a river (on Sandbox seed 4, 26 cells near the fire are cut off or a long way round, one 19 m away is a 143 m walk); a villager on the far side when a bridge goes.
