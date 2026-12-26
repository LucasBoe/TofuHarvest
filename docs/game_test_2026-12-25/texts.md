# Texts: everything a player reads
Runs: 7 games started, 2 gave results (Splintered Bog, seed 96531; the Chronicle's chapter list). Of the other 5, 4 (2 Sandbox seed 4, Splintered Bog, Chapter I) hit their time limit or were stopped before their probe printed anything, and one Sandbox run was set up wrongly by me (no carpenter's workshop, so no training camp stood): with a load of 200 and more a map took one to two minutes to build. The rest is reading: 3,631 strings pulled out of `scripts/`, `scenes/`, `ui/` by a script, and checked against the code and the docs. Findings marked "from the code, not seen" were not confirmed by play; nearly all cited lines were read a second time at the end.

## Findings (worst first, at most 10)

### 1. The training camp says spearmen drill "without a teacher", but from the second one on they wait for a veteran   [minor]
Where: training camp's panel, row "Spearmen", tooltip of the card (the spear picture one clicks to train); every map with training. Seen: from the code, not seen. Confidence: high
To see it: have at least one spearman and no veteran at a training camp, train another: hover the card in the row "Spearmen", then the row's name.
What happens / what should happen: the card says "Drills without a teacher. / Longest reach up close." The recruit stands still, the same panel warns "No veteran spearman here", and the row's name says "Veterans fought on 3 nights. Select one and right-click the camp." Only the very first spearman drills alone, exactly as with the other three arms. The panel contradicts itself, and the card is the text read at the click. (Minor, not serious as first reported: the panel's own warning tells the truth as soon as the recruit waits, and clicking it selects a veteran.)
Cause: `scripts/ui/building_details.gd:29` is older than the rule in `scripts/levels/chapter_1/chapter_1.gd:496-524` (`_trained_by(camp, "spear", ...)` = 0 without a veteran at the camp). Cure: "Taught by a veteran spearman.\nLongest reach up close.", like the other three rows.
Evidence: the two places above; the warning is `building_details.gd:414-415`, the name's tooltip `:430-441`.

### 2. Two talks in Chapter I still make the player pick from a single answer   [minor]
Where: Chapter I, the camp ("We make camp.") and the travellers ("Come with us."). Seen: from the code, not seen. Confidence: high
To see it: play the road to the camp, then talk to the travellers.
What happens / what should happen: a choice with one entry appears. The user ruled one-answer picks out (memory "Talk presence"), and the smiths' raid in the same chapter had its own taken out for that reason (`docs/chapter_1_transcript.md:752`); these two were left.
Cause: `scripts/levels/chapter_1/road_home.gd:683` and `:1224`, `talk.ask(..., [one line])`. Cure: let the lord simply say the line.

### 3. A soldier fighting a Badgehorn or the Mireworm reads "Going for a diving monster with his spear!"   [minor]
Where: Chapter II, soldier's panel while he fights. Seen: from the code, not seen. Confidence: high
What happens / what should happen: every prey that is not an outlaw is called "a diving monster". Only the Stinger dives; the Badgehorn walks and the worm comes out of the ground.
Cause: `scripts/core/units/spearmen.gd:3176-3178`. Next to it (3182-3184) shield-bearers and axemen also teach "the thrust". Cure: name the beast by its kind, "showing them the blow" for sword and axe.

### 4. The same goods have several names, one of them a raw code name   [minor]
Where: top bar, store, boat and lord's panel against dialogue and buildings; ox cart. Seen: from the code, not seen. Confidence: high (weapons are a load the trip popout offers: `ox_carts.gd:212-214`, `buildings.gd:148`)
What happens / what should happen: panels say "Ore" and "Battle Axes", all other texts "bog ore" and "battle-axe". With axes on the cart the ox driver's panel reads "Driving to ... with 2 battle_axes.", with an underscore.
Cause: `r.capitalize()` on the code's name in `resource_bar.gd:387,704`, `boat_details.gd:94`, `storage_visit.gd:402`, `player_portrait.gd:523`, `building_details.gd:937`; the bare name in `ox_carts.gd:326` (used at 337-363). Cure: one table of names used by all.

### 5. On the hill people talk of "the clan hall", but the building there is called "Old Tower"   [minor]
Where: Splintered Bog, villagers' and store's texts at the Watchtower. Seen: from the code, not seen. Confidence: high
What happens / what should happen: the building's own name is "Old Tower" (`old_tower.gd`, Hall.display_name: "What people call it, instead of a clan hall"), yet a player told that something lies in "the clan hall" finds no building of that name.
Cause: fixed text in `scripts/core/village/villagers.gd:8141, 8144, 8198, 8258` and `storage.gd:560`. Cure: use the hall's display_name() there.

### 6. Hild says "Veit? You live!" even if Veit died in the first night, and others say his lines   [minor]
Where: Chapter II, first morning at the tower. Seen: from the code, not seen (the run prepared for it, `LAB/probes/texts/veit.gd` with `--beat=tower --autotalk`, got no slot in time). Confidence: medium
To see it: let Veit fall in the first night (he can really die there: "Nobody is spared that night but his own three", `opening.gd:630`), then go up to the tower.
What happens / what should happen: `_keeper_says("Veit? You live!")` has no condition (`opening.gd:1017`); `_veit_says` gives his answer to somebody else. The note "The defenders follow you" is just as unconditional. Cure: skip the greeting when he is dead.

### 7. Swamp Village and Quarry: lines said by the wrong person or against the facts   [minor]
Where: Chapter II. Seen: from the code, not seen. Confidence: medium
- With the smith Osmund dead, any villager standing near says his line "I'm the smith here. My forge is yours." (`refuge_hunt.gd:28, 87-90, 112-140`).
- After the Quarry is won: "First we need a carpenter!" is said even if one is there, and "The swamp village has a mason ..." even if the mason is dead (`quarry_steps.gd:39-41, 297`; `_mason_gone` only takes the goal's step away). Cure: one condition per line.

### 8. "Nobody heals, all lose health" is not true for all   [minor]
Where: top bar, the food warning and the food tooltip, when the food is gone. Seen: from the code, not seen. Confidence: medium
What happens / what should happen: people with a craft lose nothing until all others are dead, those at home or resting neither, and soldiers never sink below a quarter of their health (`villagers.gd:6268-6412`). A player who sees healthy smiths may think the warning is wrong. Cause: `villagers.gd:6383`, `resource_bar.gd:148`. Cure: "Nobody heals, people starve".

### 9. A locked Chapter II says "Finish the Chapter I first."   [polish]
Where: Chronicle, the padlock's tooltip. Seen: 1 of 1 tries. Confidence: high
To see it: with fresh saves open the Chronicle and hover Chapter II's padlock, or `python3 lab.py --who texts --name book --fresh --scene campaign --time 45 --probe probes/texts/book.gd --grep '^TX'`
Evidence: `LAB/probes/texts/out_book2.txt`, "TX tip: Finish the Chapter I first."
Cause: `scripts/campaign/campaign_book.gd:176`, "the" is put before every title. Cure: "Finish %s first."

### 10. One thing, several names   [polish]
Seen: from the code. Confidence: high
- The circle: "holed stone" (goal, `opening.gd:1512`), "circle" (:1514), "old stones" (`circle_refuge.gd:56-58, 429-431`, `raid_shelter.gd:76`, `hill_tents.gd:42`), "Last Watch" (map mark, `opening.gd:1122`).
- "Bog Pit" (building) and "dig pit" (`villagers.gd:7767, 7779`); "Fishers Hut", "Gatherers Hut" (`buildings.gd:43, 48`), "fishers' hut", "gatherers' hut" in barks (`strike_barks.gd:19`) and "a fishers hut's pier" (`boats.gd:40`); "Reedcamp" and "reed camp" (`boats.gd:40`).
- Chapter I's step lines ask for "A woodcutter's camp" and "The carpenter's workshop" (`road_home.gd:218-219`); the building ring offers "Woodcamp" and "Carpenter". The goal's title above the steps does say "workshop and woodcamp".
- Small grammar: "1 villagers," if a list has just one (`workplaces_panel.gd:184`, rare); "Spearmen selected, [RMB] the boat" also for archers and axemen (`boat_details.gd:105`).

## For the user to decide
- Chapter II's strangers can be named like Chapter I's people: in my run a hill villager was called "Ulf", the Chapter I smith's name (`villagers.gd:7742` holds Ulf, Wido, Bram, Tobin, Ilse, Harl, Odo; `kept_names`, `opening.gd:277`, only guards Chapter II's own cast). Wanted?
- "monster" (soldiers' panels), "beast" (prompts, talks) and "Stinger" (said once by the lord): which word do players read?
- `docs/chapter_2_transcript.md` is out of date (about 40 lines no longer in the game, still "Refuge"); `docs/chapter_1_transcript.md` still has Sten's hire talk and "you again! first jon. and now?". Refresh or delete?

## What held up
- Spelling: no mistakes and no German words found; British spelling throughout.
- `docs/chapter_2_script.md`: every line is in the game word for word. The prologue's lines match too.
- Mouse and keys: every hint names the right button (left selects, right acts); Space, WASD, P and 1-4 match the code.
- Numbers in texts match the code: smiths' 5 food and 3 tools, 6 beds, wood per spear, 3 nights for a veteran, one day unconscious, two archers on a stone tower.
- Fonts have every character the texts use.
- Spoken directions on Splintered Bog fit the map: "a bog just east of the tower" (nearest swamp 12 m east, from the run), the swamp village "east", the road round the north past the quarry, the mire in the south (from the map's coordinates).

## Not tested
- How long lines look on screen (cut off, overlapping) in play.
- Chapter I's "Over the river, north-east." (`smiths.gd:268`) against the maps it rolls.
- Findings 1-8 in play. Probes lie ready in `LAB/probes/texts/`: camp.gd for 1 (`--scene sandbox --time 200 -- --seed=4 --build=carpenter,training_camp`; got no slot before the deadline, never ran in this form), lines.gd for 3 (`--scene splintered_bog -- --beasts`), veit.gd for 6 (`--scene splintered_bog -- --beat=tower --autotalk`).
