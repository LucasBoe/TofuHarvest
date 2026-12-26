# Prologue
Runs: 1 headless game (palace to the end) and 3 windowed games (700 s from the Chronicle, 420 s, and one from the terrace to the end at 3x speed), beats garden, palace, library, terrace all started. Clicks and keys were real input events; long walks were sent with walk_to (what a right click on the ground calls).
## Findings (worst first, at most 10)
### 1. Run ahead of Barrek into the library and click him there: the story stops for good   [blocker]
Where: Prologue, "Follow Barrek", the library's door. Seen: 2 of 2 tries in a window at normal speed; 1 headless try at 4x speed with heavy lag went on normally. Confidence: high
To see it: after "There you are. Follow me." do not click Barrek; walk past him through the rotunda into the library (the globe, about x -8, z -28). Wait until he stands at the door with "Follow" over him, right-click him from there.
What happens: he leads on over the bridge to the terrace, the player follows, but without the cutscene. On the terrace nothing happens: no Emperor talk, no fight, the goal stays "Follow Barrek", Harl and Odo came along. Walking back to the rotunda did not help. Way out: the Esc menu's Chronicle button and starting over (button seen, not pressed). From the code he could also stand in the rotunda, pan the camera to Barrek on the terrace and right-click him there; not tried with success, and no player would guess it. What should happen: the cutscene starts once he follows Barrek, wherever he stands.
Cause: prologue_flow.gd, `_palace()`: the loop ends only while `_in("rotunda") and p.follow_target == _friend`. The rotunda zone ends at z -24 / x -6.5, just inside the door. `_lead()` lets Barrek go on as soon as he is followed, from any place, so the two conditions can miss each other.
Cure: end the loop also when the player follows Barrek from inside the library (or once Barrek has passed the door / `_lead_done`).
Evidence: LAB/pics/prologue/full/P_ahead1.png, P_terr_stuck2.png, P_rep4.png; second try: beat "palace", in_cutscene false, player (-1.3, -59.7) beside Barrek on the terrace.
### 2. Esc does nothing in talks and cutscenes: no pause, no volume, no way out   [serious]
Where: whole prologue. Seen: 5 of 5 presses (garden talk, Emperor's talk, the drink). Confidence: high
To see it: press Esc while Barrek or the Emperor talks, or while the player fetches the drink. The walk through the library runs under the same rule (from the code).
What happens: nothing. From the library's door to the assassins is one long cutscene, so for minutes the game cannot be paused. The transcript and pause_menu.gd `open()` both speak of the cursor coming back in the pause menu during a cutscene, so it was meant to open.
Cause: player_controls.gd `_unhandled_input`: `if not enabled: return` stands before the Esc key; pause_menu.gd takes Esc only while it is open.
Cure: let Esc open the pause menu also while the controls rest.
Evidence: LAB/pics/prologue/full/P_esc_talk.png, palace/P_drink4.png; pause_menu.is_open() false after each press.
### 3. The fight can be carried off the terrace: Harl and Odo look on, and the Emperor speaks his last words to an empty floor   [minor]
Where: terrace fight. Seen: the fight beside the men 2 of 2 (one in a window, one headless), the last words from afar 1 of 1 (headless). Confidence: medium
To see it: in the fight walk back over the bridge to the rotunda (about z -15) and win there.
What happens: both assassins follow and fight on some metres from the lord's own sworn men, who stand at the door and do not react. Won there, "Come here, son." comes with the lord 51 m away; the next lines go on while he is still walking (he gets 6 s). With --autotalk the artifact was "received" from 41 m away; a player who reads slowly will have come nearer by then. The ending and the finished flag still work.
Cause: nothing keeps the fight on the terrace; the men have no part after `_library()`; `_death()` in prologue_flow.gd waits at most 6 s for him.
Cure: close the arch during the fight, or wait until he has reached the Emperor.
Evidence: LAB/pics/prologue/palace/P_flee2.png; LAB/logs/prologue-far-011235-11469.log (PROBE lines)
### 4. The transcript says Barrek comes after 22 s, the game sends him after 8 s   [polish]
Where: garden. Confidence: high (from the code). `FRIEND_WAIT := 8.0` in prologue_flow.gd:52, docs/prologue_transcript.md:50 says 22 s. His walk round the pond takes about 25 s more. Cure: correct the document.
### 5. The two assassins stand almost in one another, their prompts and health bars overlap   [polish]
Where: terrace fight, when the player stands still by the side table. Seen: 1 picture, and 1.0 m apart a little later in the same fight. Confidence: medium
Cause: `_hold()` in prologue_fight.gd keeps the waiting one 1.4 m (HOLD_CLEAR) off only when it picks a new spot, not while the other walks up to him. Cure: move him on when the attacker comes close.
Evidence: LAB/pics/prologue/palace/P_fight1.png
## For the user to decide
- The prologue writes no entry into the Chronicle (only Chapter I calls Campaign.write_entry); the page shows just "Play again".
- There is no way to skip or speed up the walk and the talks when replaying the prologue.
- A player who does nothing in the fight sinks to 12 health and stays there: he cannot lose (as the transcript says), but the fight then never ends either.
## What held up
- The fight won by right clicks alone (never stepping back), the Emperor's death, the end cards, back to the Chronicle: Prologue now says "Play again", Chapter I "Begin", Chapter II still locked (LAB/pics/prologue/end/P_e4.png). This run used --autotalk: the last talk was not clicked through by hand, and I took no picture of the death scene or the end card.
- Start from the Chronicle; garden, stones ("Plop. It sank.", "3 skips! (best 3)"), Barrek's talk (third answer), Enter and Space to go on.
- Walking off before Barrek arrives: he meets the player on the path and talks there.
- Barrek waits at the library's door until he is followed; the library beat runs as a cutscene to the terrace; Harl and Odo take their places at the door.
- The Emperor's talk, the drink, the ambush, health bars, "Assassins!"; Esc twice in the fight (let go, menu, back) leaves the speed right.
- All of the story's spoken lines match the transcript word for word (compared by script); the courtiers' and men's lines too (compared by eye).
- No script errors from the game (one in the log came from my own test command).
## Not tested
- Why the headless try of finding 1 went on normally: probably his way touched the rotunda for a frame, not checked. A repeat is ready (LAB/probes/prologue/again.gd with `--scene prologue -- --beat=palace --autotalk`); it got no slot before the deadline.
- Prompts at the cursor ("Walk here", "Talk" while pointing): the test mouse does not move the system's mouse position, so they cannot be judged here.
- Clicking courtiers while Barrek starts to talk; all three garden answers (one seen); long stone skipping.
