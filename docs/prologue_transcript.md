# Prologue: Returning Home — Transcript

*Act I: The End of an Age.* Everything said and shown in the prologue, in order.

**How to read it**
- **Player** lines are the answer choices; the picked one stays in the player's bubble for a moment.
- `~word~` waves in the speech bubble (only in the courtier lines).
- Where only "…" is offered, the player says nothing and the talk goes on.
- *[Italic brackets]* are stage directions: what happens on screen.

**Where it lives**
- **Story lines, hints, objectives, title cards and the artifact's name (`RELIC`):** [scripts/levels/prologue/prologue_flow.gd](../scripts/levels/prologue/prologue_flow.gd).
- **Courtier lines:** each courtier's `lines` metadata under `Flow/Courtiers` in [scenes/levels/prologue.tscn](../scenes/levels/prologue.tscn), editable in the Godot editor.
- **Barrek's way through the palace:** the markers under `Flow/Route` (R1–R8), in order. Move them in the editor to change his route.
- **Keep this file in step** when you change the lines.

---

## Opening

*[Fade in from black.]*

**Title card:** *Prologue: Returning Home* · *Act I – The End of an Age*

---

## 1. The Garden

*[The player stands by the pond.]*

**Hint:** "Left-click the pebbles by the water to skip a stone."

**After each throw**, a line in the middle of the screen:
- "3 skips!" (from the second throw on, with "(best 5)" added), or
- "Plop. It sank."

*[Barrek comes in through the garden gate: after 22 s at the latest, about 6 s after a throw, or at once if the player walks away from the pond.]*

**Barrek:** I knew I would find you here. What is it about this place?
> **Player:** It reminds me of home. / It helps me forget the war. / I'm hiding from the Emperor.

**Barrek:**
- *(It reminds me of home.)* Wild nature like the swamplands is hard to find between these walls.
- *(It helps me forget the war.)* Strange, isn't it? The world is falling apart around us, yet it's so peaceful here.
- *(I'm hiding from the Emperor.)* Funny. The old man used to hide here himself, back when his legs still allowed it.

**Barrek:** Anyway, the Emperor has asked to see you.

**Barrek:** He hasn't slept since the news arrived. He walks the terrace at night and watches the city burn.

**Barrek:** Take your time. I'll be waiting in the courtyard.

### Movement tutorial

*[Barrek walks ahead to the rune circle in the courtyard.]*

**Objective:** "Meet Barrek in the courtyard"

**Hints, one after another:**
1. "Right-click the ground to walk there." *(until the player has walked 4 m)*
2. "W A S D or middle-drag move the view – scroll to zoom – Space follows you." *(8 s, or until the player meets Barrek)*

*[Once Barrek stands on the circle and the player is beside him:]*

**Barrek:** There you are. Follow me.

---

## 2. Through the palace and the library

**Objective:** "Follow Barrek"

**Hint:** "Left-click people to talk to them – Barrek waits for you." *(until the player talks to someone, 20 s pass, or he enters the rotunda)*

*[Barrek leads through the court and into the rotunda. When the player falls more than 7 m behind, Barrek stops and turns to him, and walks on once he is back within 4 m. A player who runs ahead isn't waited for.]*

*[From the rotunda on, it is a cutscene: the bars slide in, the controls rest, and the player walks behind Barrek through the library and over the bridge to the terrace. In every cutscene the camera can still be panned, and Space or C brings it back onto the player.]*

*[Throughout the prologue: whenever the camera has lost the player for half a second, a round pin with his portrait sits on the edge of the screen, its tip pointing at him, with the key [SPACE] and the words "back to you". Clicking it works like Space. Once he has used it twice, only the pin and the key show.]*

*[In the library the light grows ominous, from the rotunda to the gallery.]*

### Courtiers (optional)

Each says their lines when left-clicked, any number of times. Right-clicking anyone (Barrek too) makes the player follow them until he is sent elsewhere.

**Servant:**
- Mind the floors, my lord. Half the servants left this week.
- The other half are packing. Quietly, so the steward won't notice. I am the steward.

**Lady of the court:**
- They say the ~harbour~ is burning. My cousin's ships were in the harbour.
- He'll be fine. He always is. Isn't he?

**Scholar:**
- Three hundred years of records up there, and not one tells us how to win a war already ~lost~.

**Palace guard:**
- The Emperor is expecting you, my lord.
- Through the library and up the bridge. He's on the terrace.

---

## 3. The Emperor's Terrace

*[Still in the cutscene. The Emperor stands at the parapet. The player walks up to him on his own.]*

**Emperor:** Thank you, Barrek. You may leave us.

*[Barrek leaves through the arch. Once he has gone, the bars slide out.]*

*[The Emperor looks over the burning capital.]*

**Emperor:** This city stood long before our oldest histories were written. And here I stand, watching it burn.

**Emperor:** All my life, I believed we had banished the ancient demons. But somewhere along the road, we became them ourselves.
> **Player:** There is still time to leave. / …

*If "There is still time to leave.":*

**Emperor:** An emperor who runs is only a man with a fancy hat.

*[He shakes his head.]*

**Emperor:** I need to sit down. Be so kind and fetch me a drink. Pour yourself one while you're at it.

### The drink (cutscene)

*[Cutscene bars slide in at the top and bottom; the player can't control anything until they go.]*

*[The Emperor walks over, climbs the step and sits on his throne. The player goes to the side table, pours two cups, takes one in each hand and carries them over.]*

### The assassination (combat tutorial)

*[Halfway back, two assassins appear: one comes at the player, the other goes for the Emperor. The player stops and the cups fall. The bars slide out.]*

**Hint:** "Assassins! Right-click one to attack."

- The player fights both assassins. Either can be right-clicked. Only one attacks at a time; the other keeps his distance, prowling round, and after each lunge they take turns. The player can't lose: stabs stop short of the end.
  - On guard, the assassin parries the player's blows (the blade bounces off, he holds his guard a moment), then steps in and winds up (blade raised, a red glow). The first wind-up plays in slow motion.
  - **Hint** (at every wind-up until the player has stepped back once): "He's about to strike - right-click the ground to step back!"
  - A player still in reach takes the stab. A player who stepped back makes him miss; he stumbles, off balance (stars over his head), and blows land twice as hard. Having stepped aside, the player goes back at him by himself.
  - **Hint** (first miss): "He missed! Strike now, while he's off balance."
  - **Hint** (first hard blow, for 3 s): "Hard blows land while he's off balance."
- The other goes for the Emperor first. The player can go at him, but he turns every blow aside without stopping. The Emperor rises from the throne and steps down to face him. He is stabbed, falls to his knees and lies dying; a pool of blood spreads under him while he speaks. The assassin then turns on the player and joins the fight.
- Once both are down, the Emperor speaks.

---

## 4. The Death of the Emperor

**Emperor:** Come here, son.

*[The player goes to him.]*

**Emperor:** We have failed. I have failed you.

**Emperor:** Your people still keep the old gods, don't they?

*[He raises the artifact.]*

**Emperor:** Take this. Go back to the swamplands. Go home. There may still be time.

**On screen:** "Received the Emperor's artifact"

*[He pauses, struggling to breathe.]*

**Emperor:** We may be witnessing the end of an age. But it does not have to be the end of our kind.

*[He dies.]*

---

## Ending

*[Fade to black.]*

**Title card:** *End of Act I* · *The End of an Age*
