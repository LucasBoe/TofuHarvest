# Controls, camera and selection
Runs: 4 live windowed games played by real input events (Sandbox seed 4, Chapter I from its start, Aremol, the Prologue's garden). Splintered Bog never got a game slot; what is said about it below comes from the code.

## Findings (worst first)
### 1. Pressing N throws the running village away at once   [serious]
Where: Sandbox (seen); Aremol and the free-play Splintered Bog have the same code (from the code, not seen). Chapter I and the Chapter II story are guarded. Seen: 2 of 2 presses. Confidence: high
To see it: Chronicle > Sandbox, play a while, press N once.
What happens / what should happen: no question, no way back: a new random map, stock, people and buildings back to the start (5 people, 3 soldiers -> 4 people, 2 soldiers, seed 4 -> 552255). N lies beside B (roads), the one letter key a builder uses all the time. A normal game should not have this key, or it should ask.
Cause: scripts/levels/chapter_1/chapter_1.gd:2150 (KEY_N -> map.randomize_seed()), only guarded by `story == null`. Nothing checks for a debug build. Cure: move it to the console, or into the Esc menu with a question.
Evidence: LAB/pics/controls/sb/P_n_before.png, P_n_after.png

### 2. A selected boat ignores its sail order when the lord was selected with Space   [serious]
(Probably the cause of the known "a boat sometimes does not sail when ordered".)
Where: any map with a big boat; seen on Aremol, with a big boat put at the fishers' pier by the probe. Seen: both selected 2 of 2, the order going to the lord 1 of 1 (and the same click working once he was let go of). Confidence: high
To see it: left click a big boat, press Space (or click the lord's portrait), right click open water.
What happens / what should happen: Space selects the lord but does not let go of the boat. Both are lit gold and the boat's panel stays up, still saying "[RMB] water: sail there". The right click goes to the lord: he walks to the bank, the boat gets no order. With the lord let go of (Esc) the same click at the same spot does send the boat.
Cause: scripts/core/map_controls.gd, select_player() clears building, villager, spearmen, story people and outlaw, but not the boats; _boat_click() then returns early because player.selected. A box drag round only the lord goes the same way (_finish_box; from the code, not seen). Cure: boats.select(null) in both.
Also: Esc never lets go of a boat (it is missing in _escape()): Esc with only a boat selected opens the pause menu, and the boat is still selected after it. Seen 1 of 1.
Evidence: LAB/pics/controls/ar/P_boat2.png, P_boatlord.png (both gold; the arrow is the lord's)

### 3. Opening the Esc menu while a mouse button is held leaves the button "stuck"   [minor]
Where: Sandbox, Aremol, Prologue. Seen: box 2 of 2 (Sandbox, Aremol), turning 2 of 2 (Sandbox, Prologue). Confidence: high
To see it: a) drag a selection box, press Esc with the button still down, let go, close the menu, move the mouse. b) the same while turning the view with the right button.
What happens / what should happen: a) the box goes on following the mouse with no button down until the next click, which is swallowed by it. b) the view spins with every mouse move until the next right click. Needs nothing selected (else Esc only deselects).
Cause: the tree is paused, so the release never reaches PlayerControls (_dragging, _lmb_down) or CameraController (_rotating, _panning). Cure: clear them when the menu opens.
Evidence: LAB/pics/controls/sb/P_ghostbox.png, ar/P_ghostbox.png; yaw 0.34 -> -1.28 by hovering only

### 4. A talk or cutscene that starts while a box is dragged leaves the box on the screen   [minor]
Where: Sandbox. Seen: 1 of 1 (controls switched off by hand as a talk does, not by a real talk). Confidence: medium
What happens / what should happen: the white frame stays through the talk and after it, a plain click does not clear it; only the next box drag does.
Cause: PlayerControls.enabled setter resets _dragging but nobody calls box.hide_box() (only _finish_box does). Cure: hide it there.
Evidence: LAB/pics/controls/sb/P_boxtalk.png

### 5. Chapter I: after looking away during a talk, Space does not bring the view back   [minor]
Where: Chapter I, the very first talk on the road. Seen: 2 of 2 presses. Confidence: high
To see it: start Chapter I, press W for a moment during the first talk, then Space.
What happens / what should happen: nothing. The speaker and the bubble stay at the screen's edge until the talk is over; Space neither centres nor goes on with the talk (a click does go on). In the Prologue Space does bring the view back in a cutscene (seen).
Cause: level_talk.gd:363 leaves Space to the level once panned off ("Space brings it back, as the level has it"), but only prologue_flow.gd:273 has it; Chapter I has not. Cure: move that handler into the shared Level.
Evidence: LAB/pics/controls/ch1/P_c1.png (bubble cut to the bottom edge)

### 6. Turning the view with the right button cancels the road being laid   [minor]
Where: Sandbox. Seen: 1 of 1. Confidence: high
To see it: B, left click a start, right-drag to turn the view.
What happens / what should happen: the view turns and the started road is gone. Everywhere else a right drag is told apart from a right click. (Q / E turn without loss.)
Cause: map_controls.gd _right_pressed() cancels on the press, not on a click's release. Cure: cancel on release within the click slop.

### 7. Other test keys work in the normal game   [minor]
K gives a free spearman each press (seen in Sandbox and Chapter I on the road: 2 presses, 2 men), H lays the heat map over the land, V changes the tree style (from the code). Cause: chapter_1.gd:2167-2179, no debug guard.

### 8. Plus and minus do not zoom on a German keyboard   [polish]
Seen: 1 of 1 with the key codes of a German board (simulated). The keys at the places of ´ and ß zoom instead; the number pad's + and - work.
Cause: camera_controller.gd:365 goes by the key's place (physical_keycode). Cure: go by keycode for these two.

### 9. A double click on a building peg opens the ring and shuts it again   [polish]
Seen: 1 of 1. The second press counts as "beside the open ring". Cause: map_controls.gd _left_pressed(). Cure: ignore a press with double_click there.

## For the user to decide
- Esc does nothing during talks (seen in Chapter I) and cutscenes (seen in the Prologue's opening): no way to pause, change the volume or quit there. PauseMenu.open even has a line for being opened in a cutscene. Wanted?
- B with the building ring open leaves the ring standing and starts the road tool under it.
- Speed during a talk (from the code, not seen): a talk holds 4x at 1x, but P twice during it brings 4x back at once, and pressing 1 during it does not keep 1x afterwards (chapter_1.gd:2164 _last_speed, level_talk.gd:89).
- The Prologue's hint names only [MMB] drag and [WHEEL] zoom; on a trackpad it is two fingers.

## What held up
WASD, arrows, Q/E, R/F, Home, middle drag, right drag, two-finger zoom, Shift + two fingers, pinch, closest and widest step; Space selects + locks, panning opens the padlock and shows the hint, turning and zooming keep the lock; P and 1-4, speeds correctly dead on Chapter I's road; left only selects, right acts; Shift+click adds and removes, box takes lord + men, double click takes the whole arm; click on nothing deselects, a click that opens the ring does not; clicks, right clicks and drags on the HUD never reach the land; the ring works while paused; a right click with the road tool gives no order; typing in the console moves nothing. Prologue (garden): W, Q, zoom, right click walks, Space locks, click on nothing lets go, Esc opens and closes the menu, edge scroll off, and P, 3, B, N, K, H do nothing, as they should.

## Not tested
- Splintered Bog in play (no slot in either lane): camera, Space, Esc, the B / P / N / K keys, the place marks' clicks.
- The Prologue past the garden (library, terrace).
- Edge scroll (needs the real mouse pointer and a focused window) and losing the window's focus with a button or key held (`--focus`). From the code only: edge scroll is off in the Prologue and on in every other map, Sandbox, Bog and Aremol too.
- N on Aremol: my one try hit the open pause menu, so it says nothing.
- Chapter I after the road: its village, picking the travellers, keys during its later cutscenes.
- Overlapping figures beyond simple clicks (no wrong pick met), fights and carrying, the ring close to the screen's edge, rams, ox carts.
- Real key presses on a German keyboard (only the key codes were simulated).
