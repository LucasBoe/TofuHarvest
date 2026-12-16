# Prologue character sheets

Placeholder art for the prologue's characters. Paint over them freely; the
game reads them as described here (`FigureSheet`, scripts/level/figure_sheet.gd).

## Layout

- **One PNG per character.** It is a grid of **15 × 15 px cells** (the
  player's are 15 × 13).
- **One row per animation.** Row 0 is the walk, and its frame 0 also serves
  as standing still. The rows below are poses.
- **A row's frames run from the left up to its first empty cell.** Rows can
  have different lengths. The sheet is as wide as its longest row.
- **The figure stands on the bottom row of each cell.** Centre it on the
  middle column (column 7, counting from 0). The figure faces **right**, and
  the game mirrors it to face left.
- The game centres the figure by its walk row. If the walk sits off-centre,
  every row shifts with it, so keep the poses aligned to the walk.
- **Don't draw the dark outline.** The game adds a 1 px outline around every
  frame.
- Draw lying poses lying down in the bottom rows of the cell, head to the
  left, at a slant like the Emperor's (feet higher, toward the back right).
- **A single strip works too.** All cells in one row, the rows one after
  another, each padded with empty cells to the same number of slots
  (../emperor_sheet.png: 4 slots per row). The game cuts the strip into as many
  rows as the figure's `rows` has names.
- Bigger cells are fine. Set the figure's `cell` in the scene to the new size
  (for the player, `PLAYER_CELL` in prologue.gd).

## Rows and where they play

Row names live in the scene: each figure's `rows` property in
scenes/levels/prologue.tscn. For the player, they are `PLAYER_ROWS` in
scripts/levels/prologue/prologue.gd.

To add a row, draw it under the others, add its name to `rows`, then play it
from the story with `figure.play("name")`.

| Sheet | Row | Frames | Plays |
|---|---|---|---|
| ../emperor_sheet.png (a strip, 4 slots per row) | walk | 4 | walking; frame 0 when standing |
| | shake | 4: head right, front, left, front | after "...a fancy hat" (looped twice, 6 fps) |
| | sit | 2: upright, breathing in | on his throne during the drink (looped, slow) |
| | hit | 2: thrown back, on his knees | the stab (plays once and holds the last frame) |
| | dying | 2: lying, chest down and up | while he talks after the stab (faster when he gasps) |
| | give | 2: hand rising, artifact held up | "Take this..." (plays once and holds) |
| | dead | 1 | after his last line |
| assassin.png | walk | 4 | walking, standing |
| | attack | 4: wind-up, lunge, stab, recover | each attack; the hit lands on the stab frame (plays once and holds) |
| | down | 1 | beaten in the fight |
| barrek, servant, lady, scholar, guard | walk | 4: stride, passing, stride, passing | walking, standing |
| ../player_on_foot.png (15 × 13 cells) | walk | 4: stride, passing, stride, passing | his on-foot walk; frame 0 when standing; footsteps on the strides |
| | attack | 4: raise, swing, thrust, follow-through | each sword stroke in the fight (10 fps, then back to walking) |
| | throw | 3: wind-up (arm back, pebble in hand), release, follow-through | skipping a stone at the pond (10 fps; the stone leaves on the release) |
| ../player_swing.png (15 × 13 cells) | – | 4, one over each attack frame (the first empty) | the swing's trail, drawn over him while that attack frame shows; unlit, no outline, may be see-through |

The placeholder walks follow the player's walk: the near arm swings forward
as the far leg strides, with hands at the ends of the arms. The bodies are
drawn from the slightly raised view of the Emperor's sheet.

`player_no_horae_spritesheet.png` is no longer read. The prologue uses
`player_on_foot.png`.

`player_swing.png` lines up cell for cell with the attack row of
`player_on_foot.png`: draw the trail where the blade has just been, around
him and behind his body. Pixels over his body would cover him. The hit burst
is `../../fx/hit_burst.png` (see the README there).

## Harl and Odo

The lord's own men have their own sheets beside the spearmen's:
`../harl_spritesheet.png` and `../odo_spritesheet.png`, with
`../harl_sleep.png` and `../odo_sleep.png`. They are drawn in the
spearman sheet's 12 × 13 cells with the same rows (walk, bend, stab), and
the hands stay exactly where the spearman's are, because the game puts the
spear and the torch in those hands (`Spearmen.dress`). Chapter I uses every
row. The prologue uses only the walk, with the spear added
(`Spearmen.carrying`), so their figures under `Flow/Men` show the body
alone in the editor. Their portraits are `../portraits/harl.png` and
`../portraits/odo.png`. They are not in portraits.aseprite yet.
