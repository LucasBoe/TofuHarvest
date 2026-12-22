# Building panels: suggestions and variants

Screenshots of every panel today: `before/` (and `all_building_panels.png`).
Mockups, in the game's own theme at the panel's real 185 px width: `mockups/`.
Each sheet shows a window as **Now**, then three directions:

- **A Trim**: today's layout, cut down. Fewest code changes (mostly the rows in `BuildingDetails._spec`).
- **B Status first**: a one-word status chip by the title, what needs the player on top, icon rows, actions in a footer.
- **C Slots & icons**: people, goods and choices as slots and icons, very few words. The most compact, but it leans on tooltips, and some icons look alike (mud and bog ore).

Re-render the mockups: `Godot_v4.5-stable_win64_console.exe --path . -s exports/ui-shots/panel_mockups.gd -- exports/ui-shots/mockups exports/ui-shots/before`
Re-render the v2 or v3 sheets: the same, with `exports/ui-shots/v2 exports/ui-shots/before v2` (or `v3`) after the `--`.

## For every panel

1. **Drop the subtitle** (the cell type: "Settlement", "Shore"). It says little, and sometimes misleads: Storage says "Fields", the Old Tower "Wilderness".
2. **Explanations go into tooltips** (see "Tooltips" below). Keep only lines that say what is blocked or what the player can do, one line each.
3. **Tighter wrapped notes.** Wrapped dim notes have the Label's default 3 px line spacing. 0 reads better (every mockup uses it).
4. **No full-width buttons.** Use a small button on the row it acts on (A), in a footer (B) or by the title (C).
5. **Cap name lists** at two lines plus "+N more" (A), hide them behind a toggle (B) or show counts only (C).
6. **"2 places open - newcomers will take them"** repeats the count ("0 / 2"). Move it into the tooltip.

## Window by window

**Gatherers Hut, Woodcamp, Fishers Hut, Reedcamp** (sheet 1)
- Delete the open-places note. "Stop work" becomes a small "Stop".
- The forage note ("A few mushrooms near.") stays, on one line.

**Bog Pit** (sheet 1)
- The same crew changes. "Bog ore for the smith's tools." is already in the buttons' tooltips, so it can go.

**Farm** (sheet 1)
- "One farmer per field" goes into the tooltip. "Field slots" becomes "Fields".
- The ploughing label and its bar share one row. "Fresh soil" fits in one line.
- Show the fence only while it is being put up, not at 36 / 36.
- Possible bug: "Field slots 9 / 9" and "Ploughing a new field." show together.

**Hut** (sheet 2)
- Only the subtitle goes. It is already lean.

**Storage, Pantry** (sheet 2)
- Goods in two or three columns instead of one row each.
- The Pantry shows food twice ("Food 30 / 30" and "Food 30"). One row is enough.
- "Full" is the one line that matters: show it in red.

**Old Tower** (sheet 2)
- 25 helper names take six lines. Cap or collapse them.
- "Call the people" stays the one big button.

**Central Fire, Stone Tower** (not on a sheet: one line each)
- Drop the subtitle.
- The stone tower says "No workers or beds". Say what it is for, or nothing.

**Carpenter (and the Quarry's seats)** (sheet 3)
- "1 of 2 days" becomes "1 / 2 days".
- "Bows in store" and "Enough bows in store: the carpenter rests." become one row and one short state.

**Forge** (sheet 3)
- "2 made, by the anvil: carried to the store 3 at a time." becomes "+2 at the anvil".
- "Making a battle-axe." and its bar become one row.
- "Made here 5" goes, or into the tooltip.
- The cost sentence becomes icons (B, C) or goes into the Makes button's tooltip (A).

**Boatyard** (sheet 3)
- "Boats on the water 2" and "Moored here: 2 small boat." become one row (this also fixes the missing plural).
- "Building: big boat (1 queued)." repeats the queue stack.
- The Small/Big toggle plus "Queue small boat" become two buttons, "+ Small" and "+ Big", each with its cost.

**Training Camp** (sheet 4, the biggest win: 405 px tall in a 540 px view)
- The four full-width "Train ..." buttons with their cost lines become one row per arm with a "+".
- The veteran hint fits in one line.
- "Bows and shields: a carpenter makes them..." shows only when that good is missing, on that arm.

**Building site** (sheet 5)
- "Under construction" becomes "Building", with "Build first" on the same row.
- The three-line carpenter note becomes one line. The cost becomes one line of icons.

**Damaged, Badly damaged** (sheet 5)
- One red line says what is wrong and what it stops.
- "To mend" gets the "Mend first" button on its own row.
- "Waiting for free hands." stays, in dim text.

**Ox Carriers** (sheet 5)
- "Ox Drivers" becomes "Ox drivers". Stop and Trips become small buttons.
- "No trips set." stays: it is the player's next step.
- The Trips pop-out can stay. Its two hint lines could move into tooltips.

## v2: after your notes on the basics

Sheets in `v2/`: per window the panel **Now**, then the new panel (two states where it matters), then the few tooltips left.

**Shared pieces**
- **Stop** is a power icon, top right: green while they work, red and held down while stopped.
- **Name lists fold out** (crews, residents, drivers): an arrow before the row. Folded by default.
- **Choices are icons**, the label ends in a colon ("Dig for:", "Makes:"). The item's name shows on hover; that is the only tooltip they get.
- **Master and apprentice**: "Nils (Master)", "Vesna (Apprentice)". The apprentice's days show on hover.
- **A status line** says what they are at ("Ploughing a new field.", "Making a battle-axe.") instead of a bar.
- **Building sites and damage**: "Prioritize", what is still needed in the panel, no bar.

**Window notes and open points**
- **Gatherers**: the yield line uses the three forage levels the game already has (pips and words). Woodcamp, fishers and reedcamp have no such measure yet: they need one (trips a day, say), or the line is left out there.
- **Farm**: uses the game's fields icon. "Fresh soil" stays as a dim line, since it has no tooltip any more. The fence line is gone (it only matters while it goes up).
- **Old Tower**: residents only. "Call the people" stays.
- **Forge**: the anvil note and "Made here" are gone. The battle-axe cost shows on hover over its icon.
- **Boatyard and Training Camp**: three ways to merge the queue with its buttons.
  1. **Cards**: one card per kind is both its queue and its button (click +1, right-click -1), the cost under it. The boatyard keeps its one shared queue: each card counts that kind, and the ring sits on the kind being built.
  2. **Rows**: a row per kind, its queue card in front, then name, cost and "+".
  3. **Pick + queue**: small icons pick the kind, the one queue card adds it. Fits the boatyard's shared queue as it is.
- The big boat icon is a placeholder (the small boat with a sail).
- **Ox Carriers**: shows what the cart is doing, what is on it, and the trips per place, with "Edit" opening the pop-out. Before any trip is set: "No trips set."

## v3: after your notes on v2

Sheets in `v3/`, only for what changed. Everything else stays as in `v2/`.

- **On/off toggle: the torch** (your pick). Top right on a square slot: lit, with a gold rim, while they work; burnt out, with a wisp of smoke and an ember, when stopped. Gatherers, woodcamp, fishers, reedcamp, bog pit, carpenter, forge and the ox carts get it. The drawing is mine (12 x 12, in `panel_mockups.gd`), still to be made a real icon in `sprites/icons/`.
- **Dig for:** the icons flow left from the label with wider gaps (6 px). Bog ore gets its own icon, three rusty nodules with an iron glint (a placeholder drawing), so it no longer looks like mud.
- **Choices everywhere** ("Makes:") use the same left flow and gaps.
- **Storage**: the tooltip ("Full - more is left lying loose.") sits on the "30 / 30" count. The gold tint on the sheets only marks what has a tooltip; it is not part of the panel.
- **Carpenter**: no resting. He makes what is picked until the building is switched off with the toggle. "Bows in store" and "Enough bows in store" are gone. A status line says what he is making. This is a game change: today the bench stops at 10 in store (`Villagers.BENCH` cap).
- **Forge**: the same treatment, to be confirmed: toggle, no store row, a status line.
- **Boatyard and Training Camp**: rows, with the queue card in front as the button (click +1, right-click -1), then name and cost. No "+" buttons. A kind nobody can pay for is greyed, its cost in red.

## Ideas: what could come next

Sheets in `ideas/` (re-render with `ideas` as the mode). Nothing here is decided.

1. **Shared pieces**: torch toggle, foldout row, icon pick, seat row, status line, warning line, value row, yield line, queue row, needs line. Built once in `BuildingDetails`, every panel made of them.
2. **Icons to draw for real**: torch (lit, out), bog ore, big boat. Mine are placeholders.
3. **Small bugs**: farm "Field slots 9 / 9" while "Ploughing a new field"; "2 small boat"; "Ox Drivers" / "Reed Cutters" (capitals from `Villagers.JOB_TITLES`).
4. **Warnings you can click**: a small arrow after the red line; a click selects what fixes it (the carpenter, the nearest veteran).
5. **Hover links to the map**: hover "Fields" and the farm's fields light up; hover a name and that villager is ringed. Drawn on a real Splintered Bog frame.
6. **The title shows the building**: hover shows a crosshair; a click centres the camera on it.
7. **Workplaces overview**: a list of every workplace with its crew and torch, opened from the villager count in the top bar.
8. **Foldouts remembered**: open the residents once and every hut opens that way; crews remember their own.
9. **Steady height**: a line that comes and goes keeps its space, so a click doesn't move the icons under the mouse.
10. **Yield for every camp**: the gatherers' pips for woodcamp, fishers and reedcamp (words are placeholders).
11. **The building site fills up**: "4/6 reed", green once all there.
12. **Blockers on the queue cards**: a red mark on the card, the reason on hover, instead of a warning line.

## Built (2026-12-22): ideas 1-11

In the game now (`after/` has the shots):

- **One set of row pieces** in `BuildingDetails`: torch, foldout, icon pick, "Name (Role)", status line, warning (some clickable), value row, yield, queue row, needs.
- **New icons** in `sprites/icons/`: torch lit and out, bog ore, big boat (placeholders).
- **Bugs:** the farm counts only ploughed fields ("3 / 9" while ploughing), crew names in lower case after the first word ("Ox drivers"), "Boats on the water 2" replaces "2 small boat".
- **Carpenter** makes arms until his torch is put out; no store row, no resting.
- **Clickable warnings:** "Nobody builds: carpenter makes arms" selects that workshop; "No veteran spearman here" selects the nearest veteran.
- **Hover outlines** (not rings): a name outlines that villager; "Fields" outlines the farm's fields.
- **Title click** eases the camera over to the building (crosshair on hover).
- **Workplaces list** from the villager count in the top bar: crew per workplace, torch for those that can stop, helpers at the bottom.
- **Foldouts remembered** over the session; **steady height** while the same building stays selected.
- **Yield** on gatherers, woodcamp, fishers and reedcamp; **site needs** as come/needed per good, green once complete.

Left as it was: the forge still rests at 10 in store (question open). Idea 12 (red mark on queue cards) was left out.
