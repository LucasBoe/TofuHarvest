# Sound
Runs: 3 sandbox runs (seed 4 twice without a window, one of them cut short; seed 7 in a window with the console's `skirmish`). All 39 sound files measured (ffmpeg, numpy), all sound code read.
Nobody has listened to anything. The mix was measured inside the game, before the volume slider. "(calc)" = only calculated from the file and the code's levels.
Probe: probes/sound/snd.gd (`--part=a` riding, speed 0, Esc, slider, a day at 8x, Chronicle; `--part=b` chops, fight, single sounds).

## Findings (worst first)
### 1. One axe stroke plays a whole recording of five chops, and most strokes then have no sound   [serious]
Where: every map with woodcutters. Seen: all 4 players taken in 3 of 3 runs, strokes counted in one. Confidence: high for the rule, medium for how it sounds
To see it: let one woodcutter work close to the view and listen after he stops.
What happens: tree-chop.wav is 4.8 s long with five blows (at 0, 0.45, 1.0, 1.5, 2.05 s) and a weaker sixth. A man strikes every 0.77 s, and each stroke starts the whole file. One man sounds like several and is heard 2 to 2.6 s after he stopped. After the third stroke all 4 players were taken, for almost 5 s: of 15 strokes by three men about 11 had no sound of their own.
Cause: `audio_manager.gd:_on_chop` never cuts the file. The builders' hammer uses the same file and is cut after its first blow (`HAMMER_LEN`). Cure: cut the chop after about 0.4 s too.
Evidence: line "CHOPS" in logs/sound-b-011004-72395.log

### 2. At speed 0 the lord stands still but his horse gallops on   [minor]
Where: every map. Seen: 1 of 1 tries. Confidence: high
To see it: send the lord on a ride and set the speed to 0 while he rides.
What happens: he moved 0.000, the horse sound ran on from 1.49 to 3.35 s. From the code, not seen: the Stingers' wing beats and the boats' oars and waves go on too. The Esc menu does stop them all (only the music plays on).
Cause: `player_rider.gd:603` stops the horse only once he is no longer moving, and at speed 0 he still counts as moving. Cure: pause the positional players while `Engine.time_scale` is 0.
Evidence: line "PAUSE0" in logs/sound-a-010931-56902.log

### 3. At 8x the music restarts from the beginning at every dusk and dawn, and the bells ring all night   [minor]
Where: every map with day and night. Seen: one dusk and one dawn at 8x. Confidence: high
What happens: a day is 30 s at 8x. The night track came in at 0:00 at dusk and, about 9 s later, the day track again at 0:00. So only the first 10 to 20 s of each track are ever heard, and both files open with 1.2 s of silence. The bells are 9.5 s long: they were still ringing at dawn.
Cause: the tracks follow the game's clock and start over whenever they come in (`level_audio.gd:_fade_music`). Cure: go on where the track was, and fade in real time.
Evidence: lines "MUSIC8" in logs/sound-a-010931-56902.log

### 4. The hiss of a fire being put out is much quieter than meant   [minor]
Where: Chapter I, burning ruins. Seen: the sound alone, measured in the sandbox, not in the scene. Confidence: medium
What happens: the recording is very quiet (peak -26 dB) and the code lifts it by 10 dB. But Godot caps a 3D sound at `max_db`, 3 by default. Asked for 17 dB more, the hiss got only 8 dB louder: about 9 dB are lost. Its first second peaks at -28 dB, a hit in a fight at -10 dB.
Cause: `fire_out.gd:79`, `max_db` left at 3. Cure: make the file itself louder.
Evidence: lines "ALONE" in logs/sound-b-011004-72395.log

### 5. The night's own sounds are probably lost under the music   [minor]
Where: open land at night. Confidence: medium (calc)
What happens: even at the closest zoom the night loop averages -49 dB, the night music (Dust) -24 dB. By day the meadow is at -38 dB and the forest at -31 dB, against -22 dB for Blue. So the ambience also gets clearly louder where the view crosses into a forest.
Cause: ambient_open_night_loop.wav is 9 dB quieter than the meadow's file and 18 dB quieter than the forest's; all three get the same level (`audio_manager.gd:_process`). Cure: a level of its own for each.

### 6. Every third stroke at the anvil is about 11 dB louder   [minor]
Where: Chapter I smithy, any smith. Confidence: medium (files + code)
Cause: `audio_manager.gd:clang` plays swords_clash1 and 2 at one level; the parts it uses average -18.6 and -7.8 dB. The Prologue's fight evens this out (`CLASH_DB`). Peaks are alike; it is the average that differs. The cut-off also runs on game time, so at 8x a clang lasts only 25 ms (from the code).

### 7. Hand-to-hand fights have no weapon sounds, only the hits   [minor]
Where: every map but the Prologue (which has clashes and swings). Seen: from the code. Confidence: high
What happens: a blow plays the victim's hit or the Stinger's shriek. Bows, caught arrows, broken shields and the ram do have a knock of their own. Swings and blades have none, nor has a palisade stake going over.
Cause: `audio_manager.gd:_on_struck` gets no signal for them. Cure: the clash files are already there.

### 8. The Prologue's music is about 6 dB louder than Chapter I's   [polish]
Confidence: high (measured: -8.4 against -14.5 LUFS, both played at -6 dB). Cure: `music_db` about -12 in prologue.tscn.

## For the user to decide
- There is one volume slider for everything (no separate music / sounds, no mute box). 25 % at the first start is a drop of 12 dB.
- No sound at all (from the code): the Chronicle and the loading screen (no music, no button sounds), the Esc menu's buttons, a tree falling, newcomers arriving, hunger, a death as such, tools breaking. No music or alarm for a night attack or a fight. The bells ring only where a clan hall (or the old tower) stands.
- Changing maps cuts music and sounds off at once, without a fade.

## What held up
- Every sound file named in the code exists, and every file in audio/ is used. No sound errors in the logs.
- Loops: ambience, boats, fire and horse are set to loop and join without a jump; the flap is set to loop in code. Blue has about 2 s of silence where it loops.
- All players are on the one bus. The slider at 0 silenced everything, and a new value (60 %) was written to settings.cfg; every map reads it at the start (code).
- Day and night music hand over properly; outside that short fade only one track plays.
- A skirmish: at most 18 players at once at 1x and 22 at 8x. The mix just touches 0 dB at full volume (34 samples in 4 s), so no clipping to speak of; none at the default 25 %.

## Not tested
- The volume after a real restart, and silence after going back to the Chronicle: runs for both waited in the fast lane from 01:11 to 01:16:47 and got no slot. Ready to run, about 1.5 min: `python3 LAB/lab.py --who sound --scene aremol --time 100 --name c --probe LAB/probes/sound/snd.gd --tail 20 -- --part=c` (Aremol by day and at dark, saved volume, then the Chronicle; use the home of `--who sound`, where 60 % is saved). From the code both should be right (the old map is freed before the new one loads).
- Splintered Bog, Aremol, the Prologue and Chapter I in play (sounds there from the code only), beasts' cries, boats, the bells at the old tower, talks.
- How any of it really sounds to an ear.
