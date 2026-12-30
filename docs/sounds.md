# The sound list

Sounds Tofu Harvest still needs, so that you can make or pick one for each. As of 30 December 2026. It starts with the trebuchet; more can be added below.

8 sounds: **3 are missing** (silent today), **5 are stand-ins** (the woodcutter's chop, played higher or lower).

## Where to put your sounds

Put them into `audio/`. Name the file as the list says, with a number for each version: `trebuchet_throw1.wav`, `trebuchet_throw2.wav`, and so on, up to 8. WAV, mono, no silence at the start.

They are used on their own, nothing has to be built in: the game picks one of the versions at random and never the same one twice in a row. As soon as version 1 is there, the stand-in is gone. A new file has to be imported once: open the project in the Godot editor, or ask me.

## How to read it

- **Must have**: a big moment, or heard all the time. **Nice**: makes it better.
- **Now**: what plays today.
- **Needs**: how many versions, and how long.

## Trebuchet

In the order you hear them.

### 1. It rolls

*Nice · missing* · file name `trebuchet_roll`

Four men push it. Heavy wooden wheels turn on dry axles: a slow creak and a low rumble over earth.

- **Now:** silent.
- **Needs:** 4, 1 s to 1.3 s. Single creaks, not a loop: one plays about every 1.6 m, which is every 1.3 s or more.

### 2. It is set up or folded up

*Nice · missing* · file name `trebuchet_set_up`

The props swing out and are driven into the ground, wood knocks on wood, and the stones are set down.

- **Now:** silent.
- **Needs:** 2, 2 s to 3 s. Setting up takes 4.5 s, folding up 3 s; it plays once at the start of either.

### 3. A pull at the winch

*Must have · stand-in* · file name `trebuchet_winch`

Two men haul the arm down by jerks. The rope tightens, then the pawl drops in: creak, clack.

- **Now:** the chop, higher and quiet.
- **Needs:** 4, 0.5 s to 0.8 s. It plays 6 times for each throw, about every 0.8 s.

### 4. The stone goes into the sling

*Nice · missing* · file name `trebuchet_load`

A heavy stone drops into leather and rope. Dull, with a short scrape.

- **Now:** silent.
- **Needs:** 2, 0.5 s.

### 5. The weight falls

*Must have · stand-in* · file name `trebuchet_throw`

Someone lets go, the weight drops and the arm whips round: a deep groan of wood that ends in a whoosh.

- **Now:** the chop, lower.
- **Needs:** 3, 0.6 s to 1 s. The stone leaves about 0.5 s after the start, so the whoosh should peak there.

### 6. The arm stops, the stone is gone

*Must have · stand-in* · file name `trebuchet_loose`

The sling cracks and the whole engine bucks and rattles. It comes about 0.5 s after number 5 and plays over its end.

- **Now:** the same deep knock as the battering ram.
- **Needs:** 3, 0.8 s to 1.5 s. The rattle may ring out.

### 7. The stone lands on the ground

*Must have · stand-in* · file name `trebuchet_land`

A deep, heavy thump into earth, then a few clods falling.

- **Now:** the chop, very low.
- **Needs:** 3, 0.8 s to 1.5 s.

### 8. The stone hits a building, a wall or a nest

*Must have · stand-in* · file name `trebuchet_crash`

The big moment: a thump, wood splintering, pieces falling down.

- **Now:** the same as number 7.
- **Needs:** 3 to 4, 1 s to 2 s.
