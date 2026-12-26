# Menus, Chronicle, settings, progress, console
Runs: 3 long windowed games by real clicks and keys (Chronicle, Prologue, Chapter I, Sandbox, Splintered Bog as story and as free play; about 20 changes of map, one full restart in between), 8 probes without a window. The computer was very busy: several probes hit their time limit while still loading.
## Findings (worst first, at most 10)
### 1. The Esc menu does not pause the story: Chapter II's first night goes by while the menu is open   [serious]
Where: Chapter II's first night (seen in 2 of 2 nights), Neskon's empty village (1 of 1), Chapter I's homecoming (1 of 1). Confidence: high
To see it: Chapter II, first night (console: `level splintered_bog beat=night`). When Veit calls "Hold!", press Esc until the menu is open, wait 45 s, Resume.
What happens / what should happen:
- Night: with the menu open and the clock standing still, wave after wave is sent: 2, 20, 28, 60, 78 beasts in 45 s. After Resume they stand round the circle all at once, and in the first run the night was over 6 s later (beat "morning"). The chapter's big scene is skipped by pausing.
- Village: Neskon's "Hello?", "...Father?", "...Anyone?" are said behind the menu and are gone; the goal already reads "Search the village".
- Chapter I (`level chapter_1 beat=homecoming fires-out`): the keeper's talk starts behind the menu.
Paused should mean that nothing goes on. (The P key's pause should be fine: these timers follow the game speed. From the code, not seen.)
Cause: `get_tree().create_timer(secs)` keeps running while the tree is paused unless its second argument is `false`. splintered_bog/opening.gd:1848 `_wait`; the timers in road_home.gd (29), assault.gd (22), smiths.gd (15), prologue_flow.gd (12), smiths_flee.gd, train_men.gd and story_hud.gd `card`. circle_refuge.gd:129 and arrows.gd:123 do it right. Cure: `create_timer(secs, false)` in all story timers.
Evidence: LAB/pics/menus/h1/P_night_paused.png, P_night_resumed.png; "HANDS P" lines in LAB/logs/menus-h1-011228-18654.log, menus-h2-012048-56592.log, menus-h3-012638-79845.log
### 2. "Chronicle" and "Quit" in the Esc menu throw the running game away without a word   [serious]
Where: every map. Seen: every time (Chapter I left and begun again once, the other maps several times). Confidence: high
To see it: play Chapter I or the Sandbox for a while, Esc, Chronicle (one click), then Begin / Play.
What happens / what should happen: the chapter starts from its first line again, the Sandbox on a new map. Nothing says that progress is lost, and the row shows "Begin" as if it had never been played. Chronicle sits right under Settings, so a slip of the mouse is enough.
Cause: pause_menu.gd:51-52 call Campaign.open_book and quit directly. The autosaves the user decided on (15 December, not built yet) are the real cure. Until then one question: "Leave? This chapter starts over."
### 3. No Esc menu in talks, title cards and cutscenes   [serious]
Where: all story maps. Seen: the Prologue's title card (3 presses) and Chapter I's first talk (1 press), never opened. Confidence: high (the controls tester found it too)
What happens / what should happen: Esc does nothing. A player whose phone rings can neither pause, turn the sound down nor leave until the scene is over.
Cause: player_controls.gd:156 drops all input while `enabled` is false. Cure: let Esc through to pause_menu.open() there, but only after finding 1 is cured.
### 4. A damaged or write-protected progress file loses the campaign silently   [minor]
Where: Chronicle. Seen: one probe run, 10 kinds of file, once each. Confidence: high for the behaviour; it will be rare
What happens: an unreadable file counts as "nothing finished", without a message, and the next finished chapter writes over it. A file cut off in the middle keeps the chapters, but loses Chapter I's entry and the villages that owe him. If the file cannot be written, the chapter just ended is not marked finished, the next one stays locked, and nothing says so.
Cause: campaign.gd:198 `_load` ignores load()'s error, `finish` / `write_entry` / `owe` ignore save()'s. Cure: write to a new file and rename it, keep the last good one as a copy, say so if it fails.
Evidence: LAB/probes/menus/saves.gd, output in LAB/probes/menus/queue_c.out
### 5. Leaving the map during the mason's talk at 8x: the Chronicle runs at 8x   [polish]
Where: Sandbox, seeds 4 and 11. Seen: 2 of 2. Confidence: high (the talk was opened with the console's `recruit talk`)
To see it: speed 8x, talk to the mason by the well (the game drops to 1x), Esc, Esc, Chronicle. The speed there is 8, not 1; hardly to be noticed, and the next map is at 1x again.
Cause: loading_screen.gd:83 sets the speed to 1 and only then frees the old map, whose hamlet_folk.gd:755 `_exit_tree` puts 8x back (LevelTalk.hold_speed). Cure: set it after `old.free()` (line 86); same order in campaign.gd:189 and dev_console.gd:546.
### 6. The Bog's settings show internal names: "Neskon fog", "WatchMist fog"   [polish]
Where: Settings on Splintered Bog. Evidence: LAB/pics/menus/h2/P_bog_settings.png. Cause: chapter_1.gd:1749 makes a switch out of every fog node's name. Cure: one "Fog" switch, or proper names.
### 7. "Finish the Chapter I first."   [polish]
Where: Chronicle, the padlock's tooltip. Evidence: LAB/pics/menus/h1/P_lock_tip.png. Cause: campaign_book.gd:176, "Finish the %s first." fits only "Prologue".
### 8. Two console commands can freeze the game   [polish]
`mireworm fight 9999` (Sandbox): no answer for over a minute, 1 of 1; mireworm.gd:414 `_arms` has no upper limit, the other commands have one. `slots` on Splintered Bog: the picture stands still for many seconds each time it is switched on, one to two minutes for four times (busy computer).
## For the user to decide
- The dev console (^) and the dev keys N, K, V, H are in every build. N wiping the Sandbox is in the controls report.
- There is no fullscreen or window setting, no separate volume for music, and no Settings on the Chronicle: the volume can only be changed inside a map.
- Season and weather are one setting for all maps: a blizzard picked in the Sandbox also snows on Chapter I and II, and on the first night.
- The Chronicle says nothing about a chapter that was begun but not finished.
## What held up
- The Esc menu in single player: Esc opens it, Esc closes it, Esc goes back from Settings, Esc on the open weather list closes only the list. The known "Esc does not close the Esc menu" did not happen here.
- All buttons of the Chronicle and the Esc menu; double clicks on Begin and Chronicle; Esc, Enter and Space while fading and loading; quitting while a map loads (clean end); locked chapter not clickable; the longest entry I could make up for Chapter I fits the page; wide and small windows.
- All settings act at once, are kept over changes of map and over a restart, and the page shows what is really set. The page fits at 960x540 on the Bog, its longest list.
- After free play on the Bog, Chapter II starts with its story as it should.
- The console: about 30 commands with no, wrong, negative and very large arguments on Sandbox (up to `mireworm`), Chapter I, Prologue and Splintered Bog: no script error, the game played on. Its text field keeps all letters and numbers from the game, also after clicking on the map; it opens over the Esc menu, and Esc closes only the console. `level`, `reload`, `beat` and `skip` twice in one frame: no harm.
## Not tested
- Console on Aremol; the console's commands on Sandbox after `mireworm` in the alphabet; losing every villager, then using the commands.
- A console `level` while the loading screen still loads (from the code two maps could end up running at once; my try came too late to hit it).
- Broken settings.cfg; real fullscreen; closing the window with the mouse; Esc menu with road tool or dragging (see the controls report).
- A chapter finished by real play and its entry (entries here were written by hand).
