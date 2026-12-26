# Stability (wild random play, leftovers, crash hunt)
Runs: 12 stretches of random play with real mouse and key events (9 of them in a real window, 3 without), 1158 actions; 3 leak and quit runs (15 full loads, 7 ways of leaving); 2 tries of leaving a talk at 8x; the logs of all other testers searched for crashes and script errors.
The computer was so busy (about 22 games at once, load over 200) that a map often took 60 s or more to load. So this is much less than was asked for: see "Not tested".
## Findings (worst first, at most 10)
### 1. The reed that Chapter I gives for the rebuild is taken away again a second or two later   [minor]
Where: Chapter I, start of "Rebuild the workshop and woodcamp". Seen: 3 times in the logs of 2 other testers (ch1-road-play, checka-vil), not in a run of my own. Confidence: high for the cause, low for how much it can hurt
To see it: play Chapter I to the rebuild and watch the reed count (15 > 16 > 15); the log says "Stock count off: 16 reed counted, 15 there - count corrected".
What happens / what should happen: the story means to keep the rebuild affordable and tops the stock up to its cost plus a spare. The number rises, then falls back. In the logs it was only 1 reed. The more he lacks at that moment, the more is lost (from the code, not seen).
Cause (if found): road_home.gd:1939 calls economy.add, which only raises the count. No goods are put into a storage, so Storage._check_count (storage.gd:157) takes it back. Cure: storage.deposit instead, as Splintered Bog's head_start.gd does.
Evidence: logs/ch1-road-play-005034-5092.log:250 and :421, logs/checka-vil-011620-41320.log:12
### 2. Leave in the middle of a talk at 8x, and the Chronicle runs at 8x   [polish]
Where: Sandbox (mason's talk). Seen: 2 of 2 tries. Confidence: high
To see it: speed 8x, start the talk with the hamlet's mason (it drops to 1x), Esc, Chronicle. My script called the function behind that button; I did not click through the menu.
What happens / what should happen: the book's fade runs 8 times too fast; it should be 1x. The next map starts at 1x again (2 of 2).
Cause: loading_screen.gd:83 sets the speed to 1 first and only then frees the old map; as that goes, LevelTalk._exit_tree / HamletFolk._exit_tree (hold_speed, level_talk.gd:97) put the 8x back. Cure: set the speed after old.free() (campaign.gd:189 and dev_console.gd:546 have the same order).
Evidence: logs/random-talk8-012550-77684.log ("T8" lines)
### 3. Leaving Chapter I can write an error line: "Lambda capture at index 0 was freed"   [polish]
Seen: twice in 8 leaves (1 of 5 through the Chronicle, 1 of 3 between story beats), and once in another tester's log. Confidence: medium for the cause (the line has no backtrace). The player notices nothing.
Cause: probably audio_manager.gd:333, the timer that stops a smithy clang and outlives the map; it is guarded, only the line remains. Cure: a Timer or tween that belongs to the sound.
Evidence: logs/random-leakbook-012034-55056.log:15, logs/random-story1-012721-41354.log:337, logs/menus-h3-012638-79845.log:506
## For the user to decide
Nothing.
## What held up
- Random play: no script error, no broken state (stuck pause, wrong speed, lost lord, negative goods) in 1158 actions. Played: Sandbox town, Sandbox with 8 enemies and a ram (only 16 s), Splintered Bog at the quarry with 4 Badgehorns, Prologue start, Chapter I journey, travellers, homecoming and errand.
- Loading again and again: Sandbox 5 times and Prologue 5 times by the console, Chapter I 5 times through the Chronicle. Same number of nodes each time, 31 left in the book, no orphans, tweens or sounds left over, memory level. The console's way of loading keeps 1.3 MB more video memory each time; the Chronicle's does not.
- Leaving for the Chronicle in the middle of a fight, of loading (Sandbox, Chapter I), at 8x, while paused, and in a palace talk (Prologue): always clean, 1x, not paused. Only a talk at 8x is not (finding 2).
- Crashes: none in my runs. In all testers' logs together: 257 game starts, no log shows a crash (many were stopped by the time limit).
## Seen, but not the game's fault
- Mac crash reports: 25 Dec 00:54 is Godot's export tool (see export.md). The three of 24 Dec 12:56 happened while quitting, with a script freed after the script engine. That fits a wait for RenderingServer.frame_post_draw, which only the screenshot code uses (from the code and the backtrace, not reproduced).
- One of my runs still existed 51 s after its last log line while quitting; the few other ends I could time took 3 to 31 s. Probably the busy computer; worth a look if quitting ever hangs for you.
## Not tested
- The crash hunt as asked. I began 2 of the 10 or more headless starts per map, and both were cut off before the map had loaded. The lab copy also allows only 3 worker threads (your project uses the default), so a rare thread crash at loading is less likely here than on your screen.
- Five loads of Aremol and of Splintered Bog. Aremol was begun once and left while still loading; Splintered Bog was not reached.
- Random play on Aremol, in the Prologue's palace, library and terrace, and on Splintered Bog's village, watch, night, morning and tower beats.
- The key N (skips the night) in random play. Each place had one or two seeds, and most had 45 s of play.
- Leaving a talk at 8x in Chapter I: no talk came up in that run. Only the Sandbox talk was tried.
