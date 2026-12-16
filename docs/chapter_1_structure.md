# Chapter I - The Road Home — Structure Plan

How the chapter as built (`docs/chapter_1_transcript.md`,
`scripts/levels/chapter_1/road_home.gd`) maps onto the design briefing's
seven milestones, what has to change, what is missing, and the order to
build it in. The user decides; their answers are under **Decisions**.

Status words: **built** = playable today · **change** = built, but the
briefing or a decision asks for something different · **missing** = not
built.

**Status as of 2026-12-16: the whole chapter is built**, start to end. The
second half (from the smiths on) did not follow this plan's steps 6-12: it
was redrawn on 2026-12-15 in `docs/chapter_1_second_half.md` ("The story
(decided)"), and what the chapter remembers of the player's choices is in
`docs/chapter_1_choices.md`. The lines are in `docs/chapter_1_transcript.md`.
Older reviews and drafts are in `docs/archive/chapter_1_review/`.

---

## Decisions

*(the user's answers, 2026-12-14)*

1. **The village is a stranger's village**, the first on the long way
   home, not the lord's hometown. Its headman died in the raid, so the lord
   takes charge. Every "home" line changes (draft below).
2. **Order: first linear, then open.** The road, the wagon, the burning
   village, the rebuild and the first trip run in order. Then it opens up.
   The user's own picture of the open part:
   - On the way to another village **the bridge has been burned**. Either
     go **all the way round and fight monsters at night**, or **have the
     village rebuild the bridge**. A choice.
   - **In that village you learn where the bandits are.**
   - **Both neighbouring places have people to recruit.**
   - **Recruits are paid**: the player learns to load goods and pay them.
3. **A new weapon craft** ties the economy to the military (not stone).
4. **The second place: the bog-iron smiths.** A smithy hamlet across the
   river that digs iron ore from the bog and forges it. They know where
   the outlaws are.
5. **Loading: saddlebags.** The lord's horse carries a few loads. RMB a
   storage loads him, RMB the one to pay hands it over.
6. **Completing the chapter: the bandits defeated in their camp.** No
   economy numbers.
7. **Leaving: the village sends help later.** Only Harl and Odo ride on
   with him. The village lives on off-screen; later chapters can call on
   it for people or supplies.

*(second round, 2026-12-14; replaces "the smith is recruited for pay")*

8. **Tools (a new mechanic).** Work uses up tools. The village needs more,
   and the smiths trade them: the lord **trades a free resource of his
   choice for tools**. A separate session builds the tool mechanic.
9. **The burned bridge is found only on that trade trip**, not before.
   Then the choice from decision 2: the night detour, or the village
   rebuilds the bridge.
10. **The smiths then want one specific resource**, for example **stone
    for their watchtower**. The lord either **buys it at the other
    village** (the reed hamlet) or **produces it himself**.
11. **Their reward: their freshly trained apprentice smith** comes to stay
    in the lord's village, so it can **make spears and tools itself**.
12. **The bandits have settled in a ruin nearby**, feasting on their
    plunder. The village and the smiths **fight them together** and
    destroy them.

*(third round, 2026-12-14: the saddlebags)*

13. **Sten is the first one paid:** at the reed hamlet he wants 5 food
    brought on the horse (was: 40 food in the stores).
14. **A storage is on the rebuild list.** The lord loads only from
    storages (not loose piles); food from the food store, which still
    stands.
15. **Paying is part of the talk:** with the price on the horse, the
    lord's answer "here, take it" hands it over.

*(fourth round, 2026-12-14: the trade trip)*

16. **The smiths live further north-east**, ~90 m from the village,
    across the big eastern river. The way round (south along the lake,
    over the southern bridge, north again) is ~250 m: going round means
    a night out.
17. **Hedda tells of the smiths** when *either* the farm and the
    woodcutter's camp stand *and* Jon has been fetched, *or* the tools
    actually run low. **Quests overlap:** the tools trade runs beside the
    rebuild, Jon and the apprentice.
18. **Overlapping goals show stacked** under the resource bar, each with
    its own ticks; a new one slides in at the bottom. The red night goal
    goes BELOW all of them (the user's word to the Campaign session,
    which overrides "stays on top" in the option picked here).
19. **The old deal was food for tools.** On the first trip the smiths
    still give some tools for the food; then they say that since the raid
    they need **iron or stone** (either will do).
20. **The game never forces a path** to their resources: iron is bought
    at the reed hamlet or dug in the village's own **bog-iron pit**
    (worked by ordinary villagers, needed later for spears anyway); stone
    is bought from Sten or cut in a quarry (with Sten hired).

*(fifth round, 2026-12-14: the bridge)*

21. **The rebuild is a building site** (helpers carry 8 wood, the
    carpenter puts it up; then the bridge and the short road). *As built:
    once found, a peg by the bank (Zones.extra_spots: extra story pegs
    beside the usual ones); LMB on it, the ring with the Bridge alone.
    At the bridge Odo is for riding round, Harl for the rebuild.*
22. **The way round passes a nest's woods**: by day the beasts sleep, at
    dusk you fight through; if it isn't late enough, the clock runs faster
    so you surely arrive at night. *As built: on this map the way round
    goes north round the river's head, past two swamp nests already there
    (6 m and 8 m off the way).*
23. **The smiths are just the people for now** (Ulf and Wido); their huts
    and forge come with the smithy (step 5; `meshes/buildings/smith_1x2.glb`
    exists).

*(motivation round, 2026-12-15, after the playtest: "we very quickly just
stay there and then randomly walk into a direction over the hills")*

24. **The outlaws sit on his own road home.** The road over the river
    (the burned bridge, the smiths, the outlaws' ruin beyond) is the lord's
    road on. Staying is the way on, not charity. *Built: Hedda "They went
    over the river." / Harl "Over our road, my lord." after the fires; at
    the bridge Harl "Our road, my lord. Burned."*
25. **Staying is the chapter, not a pick; dialogues may argue.** No clock,
    no urgency: he doesn't know what waits at home, only that it is far
    from the war. The Emperor's artifact plays no part. *Built: Harl "We
    could go round them." / Odo "And leave these folk to it?"; the lord
    says "We stay. Until you are safe." (no one-answer pick).*
26. **The village owes him: meta progression.** The villages he helped,
    to call on later. *Built: "We owe you, my lord." / "Send word, and we
    come." at riding on; `Campaign.owe` keeps its spearmen and folk; the
    Chronicle entry says so. How later chapters use it: open.*
27. **The exit is his road, not Neskon's.** He rides on over the river,
    past the burned camp, out of the valley. Neskon: "My valley lies off
    your road." The choice - a detour to Neskon's valley or the straight
    road to the lake town **Aremol** - comes in an **interlude** between
    the chapters (not built).

---

## The chapter, start to end

**Linear**

1. **The road** (beat `journey`) - built; "home" lines change.
2. **The wagon** (beat `travellers`) - built; "home" lines change.
3. **The burning village** (beat `homecoming`) - built; the greeting
   changes (a stranger's village whose headman is dead).
4. **The rebuild** (workshop, then the list) - built.
5. **The reed hamlet** (beat `errand`) - Jon built.

**Open** *(as built, 2026-12-16; see `docs/chapter_1_second_half.md`)*

6. **Hedda tells of the smiths** - built (`smiths.gd`): once tools run
   low, "We traded food for tools with the smiths."
7. **The trade trip** - built. Food on the horse; **the bridge is
   burned**: the way round by night, or the village rebuilds it.
8. **At the smiths** - built: food for tools, and nothing more. "They
   took our iron." (The iron-or-stone ask and Sten's quest were cut.)
9. **"They're still near"** - built (`train_men.gd`): a training camp,
   Harl and Odo as trainers, each recruit cuts his own wooden spear.
10. **The second raid** - built (`smiths_flee.gd`): the smiths come at
    night, wounded. Over the rebuilt bridge all of them; without it some
    run to the reed folk (a side quest to fetch them home). The village
    builds them a forge; the tool shortage ends.
11. **The attack** - built (`outlaw_camp.gd`, `assault.gd`): the scout
    leads the way, Harl and Odo argue day against night, the war band
    takes the ruin.

**Ending**

12. **The judgment and riding on** - built (`assault.gd`): Ulf and Hedda
    judge the captain (the spike), the spearmen stay, he rides on with
    Harl and Odo, the card, `Campaign.finish`, the Chronicle; the village
    is recorded as one that owes him (`Campaign.owe`).

---

## The seven milestones against what is built

### 1 · The Road Home — **built**
*Movement, unit assignments, resource gathering, campfire construction,
darkness.*

Built: the muster (select one, Shift/box both, RMB yourself to be followed,
lead again), the ride with the light going, the camp call, the campfire
through the real building flow, Harl and Odo gathering branches and
building it, night, the pack circling the light, rest, morning. Falling
on the road = a bad dream.

- **Change:** the "home" lines (draft below).
- **Could change (not decided):** resource gathering is automatic. Harl
  and Odo fetch branches by themselves once the fire is ordered. The
  player could order it instead (RMB a tree with them selected).

### 2 · Villagers in Need — **built**
*Combat, military target assignments, dialogue, recruitment.*

Built: the overturned wagon by a nest, four war refugees, outlaws who shot
the nest to rob them and flee, the fight (his strike, then his men sent at
a beast), the survivors asking to come along and following on foot.

- **Change:** the objectives *Bring them home* / *Ride home*.
- The outlaws here plant milestone 6 already.

### 3 · The Burning Village — **built, one part missing**
*Population management, task prioritization, firefighting.*

Built: smoke from the road, the village not his until he arrives (then
the HUD, picking and the clock come up), the greeting, two big fires, the
village's crew at one on its own, RMB fire orders with bars and pips, the
talk (outlaws, Per dead, nobody can build), Bram the carpenter.

- **Change:** the greeting and the takeover. A stranger's village needs a
  reason to take his orders: the headman is dead, and Hedda asks him to
  lead (draft below).
- **Missing (not decided): rescue.** The briefing says "firefighting and
  rescue". Proposal: two or three villagers lie hurt in the ruins, and he
  carries them to the hall with the existing *carry home* (RMB a downed
  villager). Anyone left lying dies by morning, so there is a real
  priority between fires and people.

### 4 · Rebuilding the Village — **built**
*Building slots, construction, professions, production, consumption,
transportation.*

Built: the workshop first (only it in the ring, on solid ground), then
*Rebuild the village* with a ticked list (huts, a farm, a woodcutter's
camp), site tags, ruins that settle away. Underneath: slots, helpers
carrying to sites, the carpenter as the only builder, crafts that unlock
their buildings, apprentices, food and torch wood as upkeep.

- **Changed 2026-12-14** (the user: the chapter must not end at the
  rebuild): the end card after the rebuild is gone - Hedda says "We have
  roofs again." / "But the outlaws will be back." and the quests go on (was
  "Our village stands again!", which still read as the end: 2026-12-15
  playtest). The card comes back at the end of the chapter (9).
- The specialist chain the briefing asks for comes with the smith (7).

### 5 · Reconnecting the Region — **built** *(changed: see below)*
*Exploration, dialogue, specialist recruitment, resource deliveries.*

Built: Hedda asks him to fetch Jon, her brother and a carpenter, from the
reed hamlet (~77 m from the fire, ~110 m up the old road). Jon follows and joins; then Bram
takes an apprentice. The village keeps working while he is away.

*Status 2026-12-16:* saddlebags, the smiths across the burned bridge and
both ways over (round or rebuild) are built. Their ask (stone or iron),
Sten as a recruit and the apprentice smith were cut in the 2026-12-15
redraw: the smiths come to the village themselves after the second raid.
The bullets below are the plan as it stood on 2026-12-14.

- **Missing: loading and paying (saddlebags).** The first use is the
  tools trade: at a storage, RMB loads the horse with a resource the
  player picks (sacks on the saddle); at the smiths, RMB the one he trades
  with hands it over. The second use is the stone for the smiths.
- **Missing: the second place, the smiths** (6-10 in the chapter above):
  - Why he goes: tools run short (decision 8). Someone in the village
    says the smiths across the river trade them.
  - The old road to them crosses a river; **its bridge is burned**, and he
    finds out only when he gets there (decision 9).
  - **Detour:** the long way round, through swamp and wood. He gets there
    after dark: monsters on the way.
  - **Rebuild:** order the bridge like a building (a peg at each end of
    the gap). The village's carpenter walks out, helpers carry the wood.
    It takes time and wood, but it is safe and stays.
  - At the smiths: the trade (his load for tools); then their ask, stone
    for the watchtower. **Buy** it at the reed hamlet (Sten, its mason,
    sells it) or **produce** it (a quarry at home; it needs a mason, so
    Sten is hired). Either way the stone goes in the saddlebags.
  - The reward: their apprentice smith follows him home and joins.
  - They tell where the bandits are: a ruin nearby (the edge arrow, a
    label on the map).
- **People to recruit in both places** (decision 2): Jon and Sten at the
  hamlet, the apprentice smith across the river. Others can come later.
- **Map:** the smiths, the burned bridge and the bandits' ruin are
  planned on the map like the hamlet (`Village._plan_hamlet`), the smiths
  across a river. `village.gd` is being changed by the main session right
  now, so that edit waits for it.

### 6 · The Plunderers' Camp — **built**
*Military equipment, mobilization, offensive combat.*

Built to build on: the training camp (a villager fetches wood for a spear,
drills, becomes a spearman), spearmen who guard, hunt a monster or attack
a nest on RMB, health bars, outlaws that only flee (`Travellers`).

*Status 2026-12-16:* built as redrawn on 2026-12-15: wooden spears cut
by each recruit at the training camp (`train_men.gd`), the smiths' forge
in the village for tools, outlaws who fight (`scripts/core/units/outlaws.gd`),
their ruin camp with fires and smoke (`outlaw_camp.gd`), the attack by day
or by night (`assault.gd`). No loot; the captain is beaten and judged. The
list below is the plan as it stood on 2026-12-14.

Missing (then):
- **The smith's chain:** the smithy (unlocked by the apprentice smith, a
  craft like the carpenter), bog ore dug from the swamp, then **spears and
  tools** forged. A spear at the training camp then needs the smithy, so
  the army grows with the economy; tools no longer have to be traded for.
- **Outlaws who fight:** an enemy unit (people, not monsters) with
  health, a strike, fleeing when beaten. A new file in
  `scripts/core/units/`, beside the spearmen and monsters.
- **Their camp: a ruin nearby** (decision 12), where they feast on their
  plunder: broken walls, a fire, the loot (the wagon's load, the village's
  goods) and, true to the theme, beasts they keep.
- **Allies:** the smiths' men fight beside the lord's (decision 12). They
  join at a meeting point, or come when he attacks.
- **Mobilization and attack:** the war band is selected and led there
  like Harl and Odo. RMB an outlaw: attack it. RMB the camp: attack it
  (like the nest).
- **After:** the loot back, the road safe, a line from Hedda.

### 7 · Continuing the Journey — **built**
*The village is stable, populated and protected; he leaves and rides on.*

*Status 2026-12-16:* built in `assault.gd` (riding on, decisions 24-27).
The interlude between chapters (Neskon or Aremol) is not built.

- **The goal:** the outlaws' camp defeated (decision 6). Then Hedda (or
  Harl) says the village can stand alone; the road out is marked; *Ride
  on*. Leaving stays his choice: play goes on until he rides out.
- **Riding out:** only Harl and Odo with him (decision 7). The card, then
  `Campaign.finish(&"chapter_1")`, then the Chronicle.
- **Help later:** the campaign saves what the village has when he leaves
  (people, crafts, goods), for later chapters to call on. No later chapter
  uses it yet.

---

## Draft lines for the stranger's village (step 1; the user edits)

| Where | Now | Draft |
|---|---|---|
| Road, opening | Harl: "Home by tomorrow night, my lord." | Harl: "Still a long road home, my lord." |
| Road, objective | *Ride home* | *Ride on* |
| Morning | *Ride on home* | *Ride on* |
| Wagon, after | *Bring them home* | *Lead them on* |
| Wagon, none left | *Ride home* | *Ride on* |
| Smoke | Odo: "Smoke! Over the village!" | Odo: "Smoke! A village burns!" |
| After the smoke | (no change of goal) | *Ride to the village* |
| Arrival | Hedda: "My lord! You're home!" | Hedda: "A lord! Thank the gods!" |
| Arrival | Hedda: "We knew you would come." | *(cut)* |
| Arrival | Hedda: "Help us with the fires!" | (unchanged) |
| After the fires, before the last line | | Hedda: "Our headman is dead." · "Please, lead us!" *(moved from the arrival, 2026-12-15 playtest: he earns it at the fires)* |
| After the fires, new last line | | Hedda: "Will you stay, my lord?" · **Lord:** "Until you are safe." |
| Errand | *Bring Jon home* | *Bring Jon to the village* |
| Errand | Hedda: "Will you bring him home?" | (unchanged: home is hers) |
| Bad dream | *Ride on home* | *Ride on* |
| End card | after the rebuild | gone (2026-12-14); comes back at riding out (9) |

The villagers need no new colour: ordinary folk wear their own brown, and
only specialists and spearmen wear the lord's magenta. Per, the village's
only specialist, dies at the start.

---

## Build order (proposed 2026-12-14; steps 4-7 were replaced by the 2026-12-15 redraw)

Each step is playable on its own, with a dev start (`--beat=<name>`).

*(The tool mechanic itself, tools wearing out as people work, is built
by a separate session: "Tool wear for village workers".)*

1. **Lines** for the stranger's village (transcript + script). Small.
   *Built 2026-12-14.* (The end card after the rebuild was then removed
   the same day: Hedda's shout instead, the chapter goes on.)
2. **Saddlebags:** loading a resource at a storage, handing it over.
   *Built 2026-12-14:* the pack existed (RMB a storage, click a good:
   onto the horse, 5 at most); new are paying in a talk
   (`StorageVisit.hand_over`), Sten's price, the storage on the rebuild
   list and the hints (`pack_lesson.gd`).
3. **The trade trip**, in parts:
   - 3a. The smiths' talk and trade: food off the horse, tools onto it.
     *Built 2026-12-14* (`smiths.gd`: Hedda's word, Ulf and Wido standing
     at a site found across the river, 5 food for 3 tools,
     `StorageVisit.receive`, the tools into a storage; dev `--smiths`).
   - 3b. Stacked goals on the HUD (overlapping quests). *Built 2026-12-14*
     (`StoryHud.goal(key, text, tasks)`; the red night goal under them all).
   - 3c. The smiths' place on the map, their road, the burned bridge.
     *Built 2026-12-14* (`Smiths.plan` as the story starts: the site by
     real walk lengths, the road with `Land.build_road`, the bridge
     charred - `LandGenerator.burned_bridges`, `RoadBoards._burned` - and
     blocked for walkers until `Land.rebuild_bridge`).
   - 3d. Hedda's trigger, the way round, the bridge rebuilt by the
     village. *Built 2026-12-14* (Harl's word at the bridge, the choice,
     dusk hastened; the "bridge" site: `Buildings` wild def, its timber
     yard model `BuildingGen._bridge_yard`).
4. *(cut 2026-12-15)* **Iron or stone:** the smiths' ask; iron from the hamlet or the
   village's own bog-iron pit (a new good and building), stone from Sten
   or a quarry; delivered.
5. *(changed: the smiths come as refugees and get a forge; built)*
   **The apprentice smith and his chain:** smithy, bog ore, spears and
   tools.
6. *(built: `outlaw_camp.gd`, `assault.gd`)* **The bandits' ruin:** the fighting unit, the ruin, the smiths as
   allies, the attack. The chapter's goal.
7. *(built: `assault.gd`)* **Riding on:** the departure, the card, the Chronicle, the village
   recorded for later help.
8. *(optional)* **Rescue** in the burning village.

Steps 3 onward need the tool mechanic (step 3 starts when tools run
short); 1 and 2 do not.

New beats go in new files beside `road_home.gd` (for example
`smiths.gd`, `bandits.gd`, `riding_on.gd`), so `road_home.gd`, which
another session edits, changes little.

## Still open

- Rescue in the burning village: yes or no.
- Whether resource gathering on the road becomes an order (milestone 1).
- The interlude between chapters: Neskon's valley or Aremol (decision 27).
- How later chapters call on the village that owes him (decision 26).
