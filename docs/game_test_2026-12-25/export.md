# Export: is the game fit to be handed to somebody?
**Short answer: technically yes.** The pack is complete, every map loads from it, nothing is missing. Before giving it away: close the console and the debug keys (1), add a fullscreen setting (2).

Runs: 4 Windows exports (3 good, 1 crash) from a clean copy of b21518b (own project.godot, no lab files). The exported pack was then started 16 times in Godot's own macOS *release* program and 5 times in the normal Godot program (which also reports script errors that a release build keeps quiet about), on save folders of its own: Sandbox, Aremol, Splintered Bog, Chapter I (seed 4), Prologue (start, terrace, library), first start, the openings of Chapter I and II for 40 s, a night fight, damaged settings and campaign files.
The .exe itself was not started (no Windows here).

## Findings (worst first)
### 1. The dev console and the debug keys work for every player in the exported game   [serious]
Where: the console on every map; the keys in Sandbox, Aremol and the free Bog, and all but N in Chapter I and II too (from the code). Seen: keys K, V, H, T 1 of 1 by key events in the project run (Sandbox, seed 4); N and K also by the controls tester. Confidence: high (the pack holds the same scripts, and they never ask for a debug build).
To see it, press in a running settlement:
- **K**: a free soldier each press (2 -> 5 after three).
- **T held**: the clock runs 30 times faster; 3 seconds took 0.35 -> 0.60 of the day. A night is over in a few seconds.
- **N**: throws the whole map away and rolls a new one, without asking (see controls.md, finding 1).
- **V**: other tree style. **H**: heat map over the land.
- **^ / `**: the console: goods, people, `campaign finish`, story beats.
What should happen: none of it in a build for others, or only behind a switch.
Cause: chapter_1.gd:2150-2179 and day_night_cycle.gd:99 have no check; dev_console.gd:3 says "in every build" on purpose. Cure: `if OS.is_debug_build()` round these keys and the console (map_look.gd:30 already does it that way); testers get a debug export.
Evidence: logs/export-keys-sandbox-010752-90898.log

### 2. No fullscreen, window size or resolution setting, and the window opens at 1920x1080   [serious]
Where: whole game. From the code, not seen on a Windows screen. Confidence: high that the setting is missing, medium for the effect.
What happens: the settings hold volume, season, weather, fogs, god rays, clouds. On a 1920x1080 screen a 1920x1080 window plus title bar and taskbar does not fit; on a small laptop even less. Only the window's own maximise button helps.
Cause: project.godot `window_width_override=1920`, `window_height_override=1080`; no script calls window_set_mode. Cure: a "Fullscreen" switch in PauseMenu (and Alt+Enter / F11), first start fullscreen or fitted to the screen.

### 3. The export can crash at the very start   [minor]
Seen: 1 of 4 (the first, on an empty Godot home, machine very busy); the same command worked right after. Confidence: medium, a Godot fault rather than the game's.
What happens: "Pure virtual function called!", exit 134, no files written. Cure: run it again; always check that the .pck is new.
Evidence: logs/export-release.log

### 4. A dead scene fills the export log with 17 errors   [minor]
Seen: in the first good export (later ones take the scene from the cache and stay silent). Confidence: high.
Cause: scenes/main.tscn still points to scripts/main.gd and four scripts/world/*.gd that no longer exist. Nothing uses the scene. Harm: a real export error would drown in it. Cure: delete the scene.
Evidence: logs/export-release1.log:395-428

### 5. Damaged campaign.cfg: progress or the chronicle is lost for good, without a word   [minor]
Seen: 2 of 2 probe runs that call the game's own Campaign functions; the exported game itself starts and shows the book with a cut-off file. Confidence: high. Rare: it takes a damaged file (crash or power cut while saving, hand edits).
What happens: with the end cut off, "finished" is still read, but the next Campaign.finish writes the file without the chronicle's entry. With rubbish in the first line, everything counts as unfinished, Chapter II is locked again, and the next save keeps it that way.
Cause: campaign.gd `_load` ignores the error; `finish` / `write_entry` / `owe` then save over the file. Cure: on a load error keep a copy (campaign.cfg.bad) before writing.
settings.cfg: cut off, or with numbers out of range, the exported game starts normally. Wrong types (only by hand edits) gave five script errors in the project run (1 of 1) and left the settings menu empty but for one line; the exported release build starts normally with it (its menu was not opened). Cure: check the type in PauseMenu.add_slider / add_choice / add_toggle.
Evidence: logs/export-cfg-011140-14037.log, logs/export-cfg-010919-90895.log

### 6. Only Windows can be exported   [minor]
export_presets.cfg has one preset (x86_64, .exe + .pck). There is none for macOS or Linux, though the templates are installed. The .exe alone does not run: both files must be handed over (or switch on embed_pck).

### 7. The .exe is anonymous   [polish]
Version 1.0.0.0 by default, no company, no copyright, not signed: Windows SmartScreen will probably warn whoever gets it. The game shows no version anywhere, so bug reports cannot name one. The icon is the project's (200x200, Windows wants 256).

### 8. Workshop things in the pack   [polish]
Harmless and small: tools/*.gd, building_showcase (1.1 MB), deco_items (0.6), theme and dialogue previews, main.tscn, ten unused wagons with Terrain_new.png (2.8 MB), exports/pixel-icons-4x. Cure: exclude filter `tools/*, exports/*, scenes/ui/*_preview.tscn, meshes/wagons/*`.

## For the user to decide
- Rights: the prologue music is "St. Anthony's Fire (Thee Holy Sound)" by Plasticine Cowboy (tag in the mp3, 2022). The project has no licence note and the game no credits. May it be passed on? The fonts: Boiled Pasta is CC0; Cuboid (ollulf, "modified") and GrapeSoda (jeti) carry no licence in the file.
- Size: 97 MB exe + 70 MB pack. Music is 37 MB of the pack, that one song alone 26 MB (11 minutes at 320 kbit/s); at 128 kbit/s it would be about 10.
- Saves lie in the shared folder .../Godot/app_userdata/Tofu Harvest. A folder of its own (use_custom_user_dir) is nicer, but should be set before others have saves.

## What held up
- Kept out by .gdignore in the real folder (they were not in the lab copy): recordings, combat_shots.
- Not in the pack: docs, promo, season-look, ui-shots, sketches (.aseprite, .crocotile, .zip).
- No missing file: every res:// path in scripts and scenes exists with the same upper/lower case (except main.tscn's). meshes/material_overrides.json, read with FileAccess, is packed. The console's level list copes with .remap.
- All five maps from the pack, by day, two also at night: no script error, no failed load, look right (pics/export/pack_*.png, dbg_*.png). Only map warnings ("no room for hut", "no open rim for fishers", "no hidden corner"), nothing to do with the export.
- Pack against project, same seed and view: Sandbox, Aremol and the Prologue's title look the same (pics/export/pack_left_project_right.png), with the same map warnings.
- First start on an empty home: no error, no file needed.

## Not tested
- The Windows .exe itself, window size and SmartScreen on a real PC.
- Splintered Bog and Chapter I beside the project run (time ran out): judged by eye alone.
- Long play from the pack: 40 s at most per run. The night fight ran without errors, but no picture was taken.
- The settings menu and the keys by hand in the exported build (keys were tried in the project run).
