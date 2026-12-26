# Units: soldiers, rivals, rams (Sandbox)
Runs: 5 with results, all Sandbox, seed 4, headless, own probes (LAB/probes/units). Much of the hour went into waiting for slots, so repeats are few: see the counts. Test men were placed by the probe, orders given through the same functions the mouse uses.

## Findings (worst first)
### 1. The first men of an arm: one finishes his training, the others stop just before the end   [serious]
Where: training camp, any arm the village has nobody of yet. Seen: 3 of 3 arms in one run (shield-bearers, axemen, archers). Confidence: high
To see it: no archer yet, a training camp, 3 bows in store, enough free villagers; queue 3 archers.
What happens: two recruits drill side by side. The moment the first is done, the other's drill stands still: at 97 % (shield), 94 % (axe) and 92 % (bow), no progress in the next 60 s, "waiting for a trainer". They and all queued after them wait until that one man has fought on 3 nights.
What should happen: the hover text says "Your first archers train without a veteran" (plural), so at least those already drilling should finish.
Cause: chapter_1.gd:522 _trained_by (arm_count == 0) is asked every frame (villagers.gd:2095). Cure: settle it when a recruit begins his drill.
Evidence: LAB/logs/units-orders3-010900-95993.log, lines "TRAIN 40s" to "TRAIN 100s"
### 2. Soldiers told to go with the lord do not strike back while he rides, and are cut down   [serious]
Where: open ground. Seen: 2 of 2. Confidence: high (the code does exactly this)
To see it: select a few soldiers, right-click the lord, ride off at once past enemy soldiers.
What happens: 2 spearmen, a shield-bearer, an axeman and an archer rode with him, 3 rival spearmen were set in their way. After about 11 s two (first run) and one (second run) of ours were dead and nearly all hurt, all 3 rivals still stood; our men only walked on the whole time.
What should happen: a man being stabbed defends himself, at least against a foe within his reach.
Cause: spearmen.gd assign(firm): with someone on the move the order counts as "under way" until the lord stands still; _think looks for no foe and _answer_hit forgets the attacker while `firm`. Cure: while firm, still strike a foe within his own reach, without leaving the way.
Note: "no self-defence on the way" was Claude's own choice, never confirmed by the user (memory feedback-direct-unit-control). 
Men who had already reached the lord before he rode off do little better (1 run): they went for the rivals for a moment (firm false), then broke off and walked on; the shield-bearer was killed, the others hurt, again all 3 rivals stood. Likely cause: held men let go of any foe out of reach of the one they guard (_in_hold), and the lord rides away.
Evidence: same log and LAB/logs/units-orders-010103-52221.log, lines "RIDING"
### 3. The warning "No veteran archer here" can be clicked, but does nothing when there is no such veteran   [minor]
From the code, not seen (building_details.gd:1195-1209: `best` stays -1, nothing is said). It is the usual case after finding 1. Cure: no click, or a word on how a man becomes a veteran.

## For the user to decide
- Men sent to a spot stand still while archers beyond their reach shoot them dead: 3 held spearmen against 2 rival archers, 5 and 9.5 m off, 2 of 2 times all three died without a step, no archer fell. The same men without an order went for the archers and won both times (3 and 2 left). It follows the rule "an order sticks until the next order", but it looks like men asleep. Perhaps step back out of range, or a warning shout?
- The axeman beats spearmen and shield-bearers hands down: 3 of 3 against each, one to one; 5 axemen beat 5 spearmen twice without losing a man (4 to 5 s). That fits "3 spearmen for 1 axeman", but on equal numbers nothing hand to hand stops him. Axemen against archers was not measured.

## What held up
- One to one, 3 fights each: spearman beats archer, shield-bearer beats spearman, axeman beats both. Equal arms come out either way (spears: ours won 1 of 4, shields 2 of 4), too few to call it uneven. (5 against 5 spears: the rivals won both.)
- Unordered men attack rivals 5 and 9.5 m off by themselves. Held spearmen stay within 1.6 m of their spot against spearmen and win 3 against 2.
- Mixed groups of six sent 45 to 84 m: all there, nobody stuck (4 of 4).
- Rams: five men are refused, six (one an archer) take it up, carry it to a hut, stop by themselves after 4 blows when it is badly damaged (2 of 2). Sent 40 m on over open ground, it gets there (2 of 2).
- No script errors in any run.

## Not tested
Arrow catching, shield breaking, 4 archers against 1 shield-bearer, mixed groups' rows, bridges, gates, guards at a building, carriers dying, a ram far from a target or at a wall, the rivals' ram, cancelling training, veterans as trainers, bodies, box selection, fights by night. (First attempts at some of these were thrown away: the probe had put the men on ground cut off from the rest.)
A packed probe for much of this is written but never got a slot (queued 01:12 to 01:16), so it is untried: fights with bows and shields, axemen against archers, lost ram carriers, guards at a hut, walls and gates:
`python3 LAB/lab.py --who units --time 170 --probe LAB/probes/units/p4.gd -- --seed=7 --palisade=3 --t=more` (look for MIX, RAM2, GUARD, GATE, TRAIN in its log)
