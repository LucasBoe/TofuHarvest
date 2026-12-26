# Fights of Chapter I (outlaws' camp, unconscious heroes)
Runs: 3 useful games, headless. Seed 4: 2 fights. The chapter's default map: 1 fight and the edge cases. All fights with 6 men, Harl and Odo.

## Findings (worst first, at most 10)
### 1. The lord carries an unconscious Harl or Odo into the outlaws' camp, to their fire   [serious]
Where: Chapter I, near the outlaws' camp. Default map, camp already seen, band still on guard. Seen: 1 of 1 with the camp discovered (0 of 1 with it undiscovered: he rode home). Confidence: high
To see it: march on the camp, let Harl or Odo fall (or pull back with him down), select the lord, right-click the man.
What happens / what should happen: the lord takes him to the nearest burning fire he has discovered, and the fires of the hostile camp count as such. He should ride to a friendly fire (or refuse while the band stands).
Cause: scripts/core/units/spearmen.gd fire_near() (about line 2964) accepts every lit WatchFire on explored land; the camp's fires are WatchFires (outlaw_camp.gd fire_points()). Only burning ruins are left out. Cure: leave the camp's fires out until its band is broken.
Evidence: P  28.8s/ 35.3 ENEMYFIRE Harl down 26 m from the camp; fire_near is 6.1 m from the camp middle, 97 m from the village fire; band broken=false
  P  29.1s/ 37.8 ENEMYFIRE carry ok=true 2.5s: lord hp 40, 21 m from the camp, carries true, band alarmed false, mending false, lord fell 0
  P  29.4s/ 40.4 ENEMYFIRE carry ok=true 5.0s: lord hp 40, 16 m from the camp, carries true, band alarmed false, mending false, lord fell 0
  P  29.7s/ 42.9 ENEMYFIRE carry ok=true 7.5s: lord hp 40, 12 m from the camp, carries true, band alarmed true, mending false, lord fell 0
  P  30.1s/ 45.5 ENEMYFIRE carry ok=true 10.0s: lord hp 37, 8 m from the camp, carries true, band alarmed true, mending false, lord fell 0
  P  30.4s/ 48.0 ENEMYFIRE carry ok=true 12.5s: lord hp 16, 6 m from the camp, carries false, band alarmed true, mending true, lord fell 0
### 2. The chapter can be finished with Harl and Odo left unconscious at the camp, and the goal still ticks "Harl, Odo and Neskon with you"   [serious]
Where: Chapter I, "Ride on" after the judgment. Seen: goal check 1 of 1 (called directly, with both men lying 104 m away); that the chapter then ends is from the code, not seen. Confidence: medium
To see it: win the fight with Harl or Odo down, do not carry him, ride home, hear the judgment, ride out of the valley.
What happens / what should happen: nobody mentions the missing man, the goal line counts him as being there, and the chapter ends. The story should ask for him, or bring him along.
Cause: scripts/levels/chapter_1/assault.gd _with_him() (line 1161) tests only `charge == level.player`; a man who goes down keeps his charge (spearmen.gd _go_down). The ride-out loop in _ride_on() waits only for the lord's own position. Cure: also test `not down` and the distance, and put both men back on their feet at the judgment.
Evidence: P  24.5s/  5.6 WITHHIM Harl down=true, 104 m from the lord, charge is the lord=true
  P  24.5s/  5.6 WITHHIM Odo down=true, 104 m from the lord, charge is the lord=true
  P  24.5s/  5.6 WITHHIM _with_him() = true

## For the user to decide
- Difficulty swings widely: with the asked-for 6 men and the same orders, 2, 3 or all 6 of them died. Only three fights, so a hint, not a verdict.
- Outlaws never heal unless the lord falls (from the code: only assault.gd _calm() restores them). A player can strike, ride home, heal at the fire and come back to a weakened band as often as he likes.
- Harl and Odo stop fighting outlaws at 25% health for good (healing away from a fire is 0.04 health a second), and while an outlaw fights within 14 m an attack order given to them does nothing, without a word. From the code, not seen.

## What held up
- Fights played (attack order on men and lord, as the hint says):
  - seed 4, day, 6 men: won in 16 s, 3 of 6 men dead, lord unhurt
  - seed 4, night, 6 men: won in 18 s, 2 of 6 men dead, lord unhurt
  - default map, day, 6 men: won in 23 s, but all 6 men dead, Harl unconscious, Odo at 7 of 60, lord at 26 of 40
- Soldiers before the lord: outlaws never picked the lord in the two seed-4 fights (0 of 620 looks). On the default map 58 of 706, never while one of his men was in reach.
- 60 health for Harl and Odo, spared, "unconscious" instead of dead (default map, probe). Neskon is only a walking figure in Chapter I and never fights, so his 60 health does not come up here.
- Not counted as population: 10 villagers and 8 soldiers gives population 10.
- No nest near the road before the camp clearing: the four nearest lie 30, 34, 44 and 55 m off the road (rule: 16 m).
- Bandits never flee: 0 in every fight; the men left yield when the captain falls. Nothing in the code calls the old running-off function.
- Lord falls while he carries someone (1 try): the errand ends, both men wake beside him at the village fire with half health, the goal stays correct.
- Carrying a man from the lookout before the camp is discovered: heads for the village fire, as it should. It is a long way round without the bridge (over 200 m walked); 45 game seconds were not enough.

## Not tested
- Second round (until 01:18): one more run with walking away, everyone down and more fights. The game was still loading after 219 s and gave no result.
- The machine was very loaded and my first games never got a slot or loaded too late, so far fewer fights than the ten asked for.
- Everyone unconscious and the lord alone, more fights (probe ready, not yet proven to run: LAB/probes/ch1-fights/all.gd with --assault=camp --p-do=walkaway,alldown,fights), walking away from a running fight, no fire burning anywhere, the ambush at the wagon (probe written, never got a slot: LAB/probes/ch1-fights/wagon.gd), Stingers joining the night fight, bodies.
- The real ride out of the valley with a man left behind (probe ready, never run: LAB/probes/ch1-fights/ride.gd with --beat=errand --jon --autotalk --assault=ride --p-do=ride).
- The lord's own clicks: all orders were given by probe, through the same calls that the right click uses.
