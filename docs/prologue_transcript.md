# Prologue - The End of an Age — Transcript

Everything said and shown in the prologue, in order.

**How to read it**
- **Player** lines are the answer choices; the picked one stays in the player's bubble for a moment.
- `~word~` is a highlight: gold and waving in the speech bubble. One per line at most (two for a contrast), on what carries the line: a name or place that matters, the thing to do, the punchline. Not in the player's answers.
- A line with nothing to answer ends with a little gold arrow pointing down: a click anywhere, Enter or Space goes on (while it is still typing, the same shows it all at once). Space only goes on while the camera frames the talk; panned away, it brings the camera back.
- Where "…" is offered among the answers, saying nothing is a choice: the player stays silent and the talk goes on.
- *[Italic brackets]* are stage directions: what happens on screen.

**Where it lives**
- **Story lines, prompts and hints, objectives, title cards and the artifact's name (`RELIC`):** [scripts/levels/prologue/prologue_flow.gd](../scripts/levels/prologue/prologue_flow.gd).
- **Courtier lines:** each courtier's `lines` metadata under `Flow/Courtiers` in [scenes/levels/prologue.tscn](../scenes/levels/prologue.tscn), editable in the Godot editor.
- **Harl and Odo** (the lord's own men, the same two as in Chapter I): under `Flow/Men` in the scene. Where they keep watch in the garden is where the scene puts them. Their lines when clicked are their `lines` metadata, and `Flow/Men/Door` marks where they wait at the library's door. Odo's call after a good throw (`CHEER`) is in prologue_flow.gd.
- **Speech bubble tints:** each speaker's `bubble` metadata (a Color) in [scenes/levels/prologue.tscn](../scenes/levels/prologue.tscn), taken from their clothes and kept as dark as the old bubble so the text reads: Barrek moss green, the Emperor purple, the servant brown, the lady wine red, the scholar blue, the guard iron grey. Harl and Odo keep their Chapter I tints, Harl dark red and Odo dark teal. Their "?" and "!" bubbles use it too. The player's stays night blue.
- **Barrek's way through the palace:** the markers under `Flow/Route` (R1–R8), in order. Move them in the editor to change his route.
- **Keep this file in step** when you change the lines.

---

## Opening

*[Fade in from black.]*

*[Cutscenes, throughout, all alike: whenever the story drives, the bars slide in, the controls rest, the player is let go of, his health bar hides and the mouse cursor hides while no one talks. Talks inside a cutscene keep it going. Outside cutscenes the player is free: no bars, the controls on, and he is selected, so a right click acts at once. A talk outside a cutscene only rests the controls while it runs.]*

**Title card:** *Prologue - The End of an Age* *(a cutscene; the player is free once it fades)*

---

## 1. The Garden

*[The player stands by the pond.]*

*[Harl and Odo, the lord's own men, keep watch a few steps off at the edge of the glade, spears in hand. They wear his colours (navy and magenta, no mail): Harl is lean and tall in a hood with a grey beard, Odo broad and bare-headed with red hair and beard. The palace's other soldiers wear grey mail.]*

*[Input prompts appear where they apply and only while they make sense: a short line on a soft dark band over the thing it is about, with a little point aimed at it (or beside the mouse cursor), with pictures of the mouse (the button to press lit gold) and of keys. They hide in cutscenes and talks. Only the camera hint, which is about the whole view, sits at the bottom of the screen. Below, (LMB) (RMB) (MMB) stand for the mouse and [W] for a key. The objective sits top left, in the header face, after a gold diamond.]*

*[Mouse buttons, throughout: the left button only selects; the right button does everything else (walk, talk, skip a stone, follow, attack). The pixel cursor shows what a right click would do under it: a speech bubble over someone with something to say, a little figure with a chevron over anyone else (follow), a sword over a foe, a thrown stone over the pond's water, a boot over ground he would walk to; else the plain arrow (over the player himself, and while he isn't selected). Buttons and the "back to you" pin show a pixel hand. In cutscenes the cursor is hidden while no one is talking; it comes back for every talk (its bubbles are clicked) and in the pause menu.]*

**Prompt over the pond:** "(RMB) Skip a stone" *(only while the cursor is on the water, and not on someone in front of it)*

**After each throw**, a line in the middle of the screen:
- "3 skips!" (from the second throw on, with "(best 5)" added), or
- "Plop. It sank."

**Odo** *(shouts, once, at the first throw of 3 skips or more):* Ha! Nice one, my lord.

*[Barrek comes in through the garden gate: after 8 s at the latest, about 6 s after a throw, or at once if the player walks away from the pond.]*

**Barrek:** I knew I would find you here. What is it about this place?
> **Player:** It reminds me of home. / It helps me forget the war. / I'm hiding from the Emperor.

**Barrek:**
- *(It reminds me of home.)* Wild nature like the ~swamplands~ is hard to find between these walls.
- *(It helps me forget the war.)* Strange, isn't it? The world is ~falling apart~ around us, yet it's so peaceful here.
- *(I'm hiding from the Emperor.)* Funny. The ~old man~ used to hide here himself, back when his legs still allowed it.

**Barrek:** Anyway, the ~Emperor~ has asked to see you.

**Barrek:** He hasn't slept since the news arrived. He walks the terrace at night and watches the ~city burn~.

**Barrek:** Take your time. I'll be waiting in the ~courtyard~.

### Movement tutorial

*[Barrek walks ahead to the rune circle in the courtyard.]*

*[Harl and Odo keep their posts until the player walks off, then fall in behind him. From there to the library they walk at his heels, in his footsteps.]*

**Objective:** "Meet Barrek in the courtyard"

**Prompts, one after another:**
1. Beside the cursor: "(RMB) Walk here" *(while the player is selected, until he has walked 4 m)*
2. At the bottom: "[W][A][S][D] or (MMB) drag to look around · (MMB) zoom" *(while Barrek is out of view, 8 s at most in all, until the player meets him)*

*[The camera turns only so far, throughout the prologue, that the world's end stays out of view: 15° to either side of the opening view, 5° on the terrace, less the farther it is zoomed out. How far it tilts is limited too.]*

*[From here on, whenever the player is not selected (Esc) and no cutscene or talk is running: "(LMB) Select" over him.]*

*[Once Barrek stands on the circle and the player is beside him:]*

**Barrek:** There you are. ~Follow me~.

---

## 2. Through the palace and the library

**Objective:** "Follow Barrek"

**Prompts** *(until the cutscene below begins)*:
- Over people: "(RMB) Talk" while the cursor is on them; and once without it, over the first person the player comes within 4.5 m of *(until he has talked to someone, 40 s at most)*.
- Over Barrek, whenever the player isn't following him: "(RMB) Follow" *(gone once the player follows him)*.

*[Barrek leads through the court and into the rotunda, but walks only while the player follows him (right click). Until then he stands where he is, on the circle at first, turned to the player, with "(RMB) Follow" over him. He stops the same way whenever the player breaks off, to talk to someone or to walk elsewhere. Should the player fall more than 7 m behind while following, Barrek waits until he is back within 4 m.]*

*[Once the player follows Barrek and is in the rotunda, it is a cutscene until the fight: the bars slide in, the controls rest, and the player walks behind Barrek through the library and over the bridge to the terrace. In every cutscene the camera can still be panned, and Space brings it back onto the player.]*

*[As the cutscene begins, Harl and Odo stop following. They take their places on either side of the library's door and stay there without a word.]*

*[Throughout the prologue: whenever the camera has lost the player for half a second, a round pin with his portrait sits on the edge of the screen, its tip pointing at him, with the key [SPACE] and the words "back to you". Clicking it works like Space. Once he has used it twice, only the pin and the key show.]*

*[In the library the light grows ominous, from the rotunda to the gallery.]*

### Courtiers (optional)

Each says their lines when right-clicked (the player rides up to them first), any number of times. Right-clicking Barrek, who has nothing to add, makes the player follow him until he is sent elsewhere.

**Servant:**
- Mind the floors, my lord. Half the servants ~left~ this week.
- The other half are packing. Quietly, so the steward won't notice.
- ~I am the steward~.

**Lady of the court:**
- They say the ~harbour~ is burning. My cousin's ships were in the harbour.
- He'll be fine. He always is. ~Isn't he?~

**Scholar:**
- Three hundred years of records up there, and not one tells us how to win a war already ~lost~.

**Palace guard:**
- The ~Emperor~ is expecting you, my lord.
- Through the library and up the bridge. He's on the ~terrace~.

**The lord's men** (right-clicked, from the garden to the library; only while the cursor is on them do they show "(RMB) Talk"):
- **Harl:** Stay close, my lord.
- **Odo:** Say the word, my lord.

---

## 3. The Emperor's Terrace

*[Still in the cutscene. The Emperor stands at the parapet. The player walks up to him on his own.]*

**Emperor:** Thank you, Barrek. You may leave us.

*[Barrek leaves through the arch.]*

*[The Emperor looks over the burning capital.]*

**Emperor:** This city stood long before our oldest histories were written. And here I stand, watching it ~burn~.

**Emperor:** All my life, I believed we had banished the ~ancient demons~. But somewhere along the road, we ~became them~ ourselves.
> **Player:** There is still time to leave. / …

*If "There is still time to leave.":*

**Emperor:** An emperor who runs is only a man with a ~fancy hat~.

*[He shakes his head.]*

**Emperor:** I need to sit down. Be so kind and fetch me a ~drink~. Pour yourself one while you're at it.

### The drink (cutscene)

*[Still in the cutscene: the bars stay; the player can't control anything until they go.]*

*[The Emperor walks over, climbs the step and sits on his throne. The player goes to the side table, pours two cups, takes one in each hand and carries them over.]*

### The ambush (cutscene)

*[Some way back, iron clanks on the parapet, first to the left, then to the right: grappling hooks. The camera pulls over to take in the whole terrace. The player stops and turns toward the noise, and the Emperor holds still on his throne. A small "?" bubble pops up over each of them.]*

*[Two assassins climb up the outer wall and vault over the balustrade onto the terrace, one on each side.]*

*[They land. "!" over the player: the cups fall from his hands and land before him, one on its side, its wine spreading over the floor. "!" over the Emperor: he rises from his throne and steps down, facing the assassin on his side.]*

*[The assassins draw their blades with a glint, one turned on the player, the other on the Emperor. A beat, then the camera returns to the player, their health bars appear, the bars slide out and "Assassins!" shows.]*

### The assassination (combat tutorial)

**On screen:** "Assassins!"

**Prompt over each assassin one can go at:** "(RMB) Attack" *(until the player goes at one; again after 2.5 s of not going at anyone)*

- The player fights both assassins. Either can be right-clicked. Only one attacks at a time; the other keeps his distance, prowling round, and after each lunge they take turns. The player can't lose: stabs stop short of the end.
  - On guard, the assassin parries the player's blows (the blade bounces off, he holds his guard a moment), then steps in and winds up (blade raised, a red glow). The first wind-up plays in slow motion.
  - **Prompt** on the floor behind the player, away from the blade (at every wind-up while he is in reach, until he has stepped back once): "(RMB) Step back!"
  - A player still in reach takes the stab. A player who stepped back makes him miss; he stumbles, off balance (stars over his head), and blows land twice as hard. Having stepped aside, the player goes back at him by himself.
  - **Prompt** over the assassin off balance (until the first hard blow): "(RMB) Strike now!"
  - **Prompt** there after the first hard blow (3 s, while he is still off balance): "Hard blows land!"
- The other goes for the Emperor first. The player can go at him, but he turns every blow aside without stopping. The Emperor, already risen, faces him. The assassin strikes from his side as the camera sees them; the camera takes in the Emperor with the player until he lies. A held wind-up; the Emperor sees it coming ("!" over him) and shrinks back, his hands up. The lunge's swish, then the blade goes in: a hit sound and a short cry in the Emperor's own voice, a hit-stop, the view jolts, the game slows for a second, and "!" pops over the player. The Emperor flashes red and is thrown back off his feet, arms flung wide, his crown jolted off his head; his arms whip up over his head; he doubles over the wound, shaking, as the assassin draws back; he reels back, a hand held out; he drops to his knees with a thud and a moan, an arm thrust at the sky; he sags, shaking; he goes over backwards and hits the floor with a heavy thud, his arms and legs flung up, then lies still, arms out (about five seconds from the blow). He lies dying; a pool of blood spreads under him while he speaks. The assassin then turns on the player and joins the fight.
- Once both are down, the Emperor speaks.

---

## 4. The Death of the Emperor

*[A cutscene from here to the end: the bars slide in and the controls rest.]*

**Emperor:** Come here, ~son~.

*[The player goes to his side (beside him as the camera sees them, not in front of him). They face each other; the camera stays on the two of them until the end.]*

**Emperor:** We have failed. ~I have failed you~.

**Emperor:** Your people still keep the ~old gods~, don't they?

*[He raises the artifact.]*

**Emperor:** Take this. Go back to the ~swamplands~. Go home. There may still be time.

**On screen:** "Received the Emperor's artifact"

*[He pauses, struggling to breathe.]*

**Emperor:** We may be witnessing the ~end of an age~. But it does not have to be the end of ~our kind~.

*[He dies.]*

---

## Ending

*[Fade to black.]*

**Title card:** *The End of an Age*
