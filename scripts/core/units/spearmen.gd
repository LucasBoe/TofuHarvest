class_name Spearmen
extends Node3D
## Spearmen: guards with a spear. Each has a charge - a building or a unit
## (the player, a villager, another spearman) - and keeps close to it, each
## at his own spot around it, walking the player's path grid. Whenever a
## monster dives near one, he runs at it and stabs: speared before its sting
## lands, the monster flashes, is knocked back, recoils and bursts
## (Monsters.spear). They are people the monsters go for too: they have
## health (a bar while hurt; healing faster in the fire's warmth; at 0 a
## spearman dies) and carry a torch at night in the other hand, lighting a
## small circle like a villager's. The village feeds them
## (Villagers.house_guard); they take no bed and are not in its population. STARTING of them guard the player at
## first; select one (left click) and right-click a building or someone to
## give him a new charge (assign; Shift: all of them).
##
## Sent at a monster nest (Nests) instead, he takes a spot around it and
## pokes it with his spear, over and over (still going for monsters diving
## close by first). Once it is destroyed he goes back to whom he guarded.
## Sent at a monster (hunt: a right click on it), he runs after it until it
## is speared or gone; within PROVOKE it turns on him (Monsters.provoke)
## and dives - he stabs it as it comes. Then back to his charge.
##
## He sleeps when he can: standing at his spot REST_AFTER seconds (and a
## bit of his own), with nothing to go for, he lies down there (_asleep) -
## his spear laid before him, his torch planted at his head (still burning,
## still keeping the monsters off). Up the moment his charge moves on, he is
## sent somewhere, a monster dives near or one hits him.
##
## Given work (work(): a story's companions making camp), he sets his spear
## aside and goes through its steps - walk somewhere, bend to a task there
## for a while (gathering, putting a load down, building), take up a load
## (carried on his head) or set it down - then back to his charge
## (task_done). A monster diving close by still comes first; the work goes
## on after.
##
## Outlaws (Outlaws: men, not monsters) he fights too: one fighting within
## FOE_REACT of him he goes for on his own, and whoever hits him from
## however far (an archer: _answer_hit), unless he has a man at hand; sent at one (attack: a right
## click on him) he runs at him, asleep or not. Each thrust that lands takes
## FOE_DAMAGE (Outlaws.hurt), FOE_COOLDOWN between them. Once the man he
## was sent at is down or runs off, he goes on to the next of the band near
## him (FOLLOW_ON) - else back to his charge.
##
## Trainers: any spearman given a training camp as his charge (the player's
## right-click; a man trained there comes out with it as his) takes his
## place in front of one of its dummies (_drill_spot - one man a dummy; any
## more keep close by and step in when one falls free) and, while recruits
## drill there, shows them the thrust at it, again and again (DRILL) -
## trains_at(camp) then holds (Villagers.drill_rate, set by the level). All
## led away, training there waits; one sent back, it goes on. A story calls
## a man over for a word (call_over / come_over: he keeps by the lord) and
## sends him back to where he was (send_back).
##
## Archers (Spearman.archer) are of the same band, with a bow: they guard,
## follow, sleep and take orders alike, but shoot (_loose, Arrows) from up
## to BOW_RANGE off - a monster on the wing too, without it diving at them.
## Veterans (Spearman.veteran): a man who fought on VETERAN_NIGHTS nights -
## struck at an enemy or was hurt by one (_fought; a night runs from noon to
## noon, _night) - is battle-proven. Only a veteran teaches at a training
## camp, and only men of his own arm (trains_at: Villagers.drill_rate,
## arm_rate). The lord's companions start as veterans. Men of an arm nobody
## has yet train without one (the level's call: no dead end). His nights show
## as a badge (badge_texture) on his card.
##
## Each arm has its own trait. Spearmen reach farther (SPEAR_REACH), no more.
## Shield-bearers (Spearman.shield; a sword and a big shield) march with the
## shield slung on their back, as fast as a spearman; near a fight they raise
## it (Spearman.raised, _ready_shield) and are very slow (PACE). They feel little of an arrow (RANGED_ARMOR) and catch those flying past
## them at others (catch_arrow). Axemen (Spearman.axe) are fast, break
## shields (MATCH) and swing all round: every enemy within SWING takes the
## blow (swept). Archers hit hard from afar, are hurt more hand to hand
## (MELEE_ARMOR) and less by other archers.
## Together: shields front, spears behind
## (SHIELD_CALL) - shield-bearers answer first, spearmen strike past them from
## the second row.
##
## The player's orders stick (Spearman.hold, HOLD_STEP): sent somewhere, or
## to someone or a building, he fights there only what comes within his own
## reach, till the next order.
##
## Sprites: SHEET's walk row and its spear-attack row, each frame with
## a spear from sprites/weapons/spear_spritesheet.png laid in at the front
## hand - upright while walking, lowered step by step through the attack, and
## the thrust aimed at the monster: one of the art's angles, or one of them
## mirrored downward. The art faces right. At rest: his sleeping pose
## (spearman_sleep.png, Villagers.sleep_art), head to the right.

## A hit that took health, including a lethal hit.
signal damaged(pos: Vector2)
## A spared man (Spearman.spared: a story's own) took a hit that would have
## killed him: he stands at 0 health, the story takes it from there. (A
## character of his own - kind_of: Harl, Odo, Neskon - goes down: _go_down.)
signal felled(index: int)
## One who went down is on his feet again (_come_to).
signal came_to(index: int)

signal selected_changed(index: int)
## Spearman `index` finished the work he was given (work(); `tag`: its).
signal task_done(index: int, tag: String)
## A down-beat of his work at map position `at`: `kind` the work step's
## sound ("hammer", "snap", "put" - see work()).
signal struck(kind: String, at: Vector2)

## His body: the lord on foot (sprites/characters/player_on_foot.png, as
## the specialists', Villagers.SPECIALIST_SHEET) in a steel cap, a tabard
## in the clan's colour (Villagers.CLAN_TUNIC, drawn so) and mail - the
## villagers' rows (Villagers.SHEET: walk, bend, stab).
const SHEET := "res://sprites/characters/spearman_spritesheet.png"
## A man of his own (dress(): the lord's own men, Harl and Odo - in the
## lord's navy, no mail, each his head and build): his body, drawn in
## SHEET's cells with the hands where SHEET has them (and <look>_sleep.png
## beside it); his face.
const LOOK := "res://sprites/characters/%s_spritesheet.png"
const LOOK_PORTRAIT := "res://sprites/characters/portraits/%s.png"
const SPEAR := "res://sprites/weapons/spear_spritesheet.png"
## Body frame size (SHEET's), frames per row, and the rows used.
const CELL := Vector2i(Villagers.SPEC_W, Villagers.SPEC_H)
const FRAMES := 4
const ROW_WALK := 0
const ROW_STAB := 2
## Spear frame size; the spear frames held through the stab's first three
## frames (the fourth, the thrust, is aimed).
const SPEAR_PX := 11
const WINDUP := [1, 2, 3]
## The front hand in each frame (pixels from the frame's top-left), where the
## spear is held: walk row, spear-attack row.
const WALK_HAND := [Vector2i(9, 8), Vector2i(10, 9), Vector2i(9, 8), Vector2i(9, 9)]
const STAB_HAND := [Vector2i(9, 7), Vector2i(9, 5), Vector2i(9, 3), Vector2i(10, 6)]
## Where along the shaft (from its butt) the hand grips it.
const GRIP := 0.3
## The soldiers' own weapons, drawn here (_long_spear, _axe_pose, _war_bow;
## the user's pick, 2026-12-23: a longer spear held slanted before him, a
## short axe upright by his face, a big bow and a quiver): image size, its
## middle the grip; the slant; the room a cell leaves for every arm from the
## body frame's top-left (one canvas for all of them).
const ARM_PX := 31
const ARM_MID := Vector2i(15, 15)
const SPEAR_CARRY := 32.0
const ROOM_LO := Vector2i(-4, -8)
const ROOM_HI := Vector2i(24, 20)
## The axe upright, its edge forward: H haft, I iron, E edge (the hand's
## place on the haft: 8 rows below the first).
const AXE_ART := ["H..E", "HIIE", "HIIE", "H.IE", "H..E", "H", "H", "H", "H", "H", "H", "H"]
const AXE_HAND := 8
const BOW_HALF := 7
const BOW_LEAN := 24.0
const BOW_LIMB := Color("de946a")
const QUIVER := Color("3e2c1e")
const QUIVER_SHADE := Color("604834")

## The archers' bodies (LOOK, LOOK_PORTRAIT), held in SHEET's cells with a
## bow for the spear.
const ARCHER_LOOK := "archer"
## The shield-bearers' and axemen's bodies; which looks carry what
## (Spearman.arm).
const SHIELD_LOOK := "shieldbearer"
const BARE_LOOK := "shieldbearer_bare" # (its body is SHIELD_LOOK's)
const AXE_LOOK := "axeman"
const LOOK_ARMS := {ARCHER_LOOK: "bow", SHIELD_LOOK: "shield", BARE_LOOK: "sword", AXE_LOOK: "axe"}
## Shield-bearers: their pace (of a spearman's), what a blow of the axe takes
## (twice a spear's thrust), how much farther one counts for an archer
## choosing whom to shoot. Their shield: its size, its corner in the frame.
const SHIELD_SHY := 8.0
## An axe smashes a shield with its blow number SMASH (both sides); then the
## man has only his sword: no slower than others, arrows hurt him, he catches none.
const SMASH := 2
const SHIELD_PX := Vector2i(6, 10)
const SHIELD_AT := Vector2i(7, 3)
## Slung on his back (_slung_image): its corner in the frame. Raised with a
## foe this near (farther than any archer shoots), till CALM_AFTER seconds
## without one. Both sides'.
const SLUNG_AT := Vector2i(0, 5)
## Behind him, in his shadow: each colour of the shield -> its shade, only
## colours the characters wear (the user, 2026-12-23): his own, the deep
## violet of Harl's cloak and the archers' dark leather for the lowest.
const SLUNG_SHADES := {"b8296d": "842178", "842178": "3a2e68", "5c5e6e": "3e404c", "ccd0dc": "8a8c9a", "8a8c9a": "5c5e6e",
	"c8962c": "8a5a1c", "8a5a1c": "54341e", "3c3840": "33303a", "a09aa4": "6a6470", "6a6470": "3c3840"}
const RAISE_NEAR := 14.0
const CALM_AFTER := 3.0
## The pace of each arm (of a spearman's; unlisted: the same), and what its
## blows or arrows do to each other arm (times FOE_DAMAGE, ARROW_DAMAGE;
## unlisted: once). Both sides' soldiers - Chapter I's outlaws have no arm.
const PACE := {"shield": 0.45, "axe": 1.6}
const MATCH := {"axe": {"shield": 1.5}}
## How hard an arm strikes another soldier (times FOE_DAMAGE, ARROW_DAMAGE;
## unlisted: once), and the health of its men (unlisted: MAX_HEALTH).
const MIGHT := {"spear": 0.75, "axe": 1.5}
const HEALTH := {"axe": 26.0, "bow": 16.0}
## How much an arm feels of a blow hand to hand, and of an arrow (unlisted:
## all of it).
const MELEE_ARMOR := {"bow": 1.5}
const RANGED_ARMOR := {"shield": 0.1, "bow": 0.6}
## A shield-bearer catches arrows at others passing this near him (map
## distance) and no higher over his feet.
const CATCH_NEAR := 1.3
const CATCH_HIGH := 2.0
## Against soldiers a spear lands from farther off than the rest (REACH), and
## its man keeps that much more room (FOE_ROOM).
const SPEAR_REACH := 2.3
const SPEAR_ROOM := 1.9
## Two soldiers: a blow begins within START (a spear's: this much sooner), the
## pause after one varies by up to SOLDIER_JITTER s - both sides alike.
const SPEAR_SOONER := 0.8
const SOLDIER_JITTER := 0.15
## How far round him an axeman's swing reaches.
const SWING := 2.0
## A spear's shaft on a climbing man's back (darker than his breeches).
const SLUNG_SHAFT := Color("3f2818")
const AXE_SHAFT := Color("82684a")
const AXE_IRON := Color("8a8c9a")
const AXE_EDGE := Color("ccd0dc")
## Archers: how far they shoot, how near a monster diving or an outlaw
## fighting has them shoot on their own, the shot's frames per second
## (raised, nocked, drawn, loosed) and the pause after one; what an arrow
## takes off an outlaw and a nest; how far from a nest they stand.
const BOW_RANGE := 10.5
const BOW_REACT := 13.5
## Up on a huge rock (a charge like a building: they climb it and keep watch
## from its top): an archer shoots this much farther, everyone sees this much
## farther, and a blow struck up from its foot does this much of its harm.
const HUGE_ROCK := preload("res://scripts/core/land/huge_rock.gd")
const HIGH_BOW := 3.0
const HIGH_SIGHT := 8.0
const HIGH_GUARD := 0.25
## Metres a second up it and down again; a man climbing is drawn this much
## nearer the viewer (the same place on screen), clear of the face.
const CLIMB := 1.7
const CLIMB_DOWN := 2.6
const CLIMB_CLEAR := 4.5
## Hand over hand on his rope (ClimbRopes): the sheet's climbing row where the
## way is steeper than this (its rise to its length, over CLIMB_LOOK to both
## sides), a frame every CLIMB_PULL; along the ledges he walks.
const CLIMB_STEEP := 0.3
const CLIMB_LOOK := 0.35
const CLIMB_PULL := 0.23
## Two whose ways start this close share a line up the face: the second keeps
## this much below (above, going down) the first.
const CLIMB_BESIDE := 0.7
const CLIMB_GAP := 1.5
const TOP_CLEAR := 1.2
const BOW_FPS := 5.0
const BOW_COOLDOWN := 1.2
const ARROW_DAMAGE := 5.5
const ARROW_NEST := 1.75
const BOW_NEST_STAND := 7.5
## A veteran archer's place at a training camp: this far in front of a dummy,
## off to its inner side (model units).
const BOW_FRONT := 1.2
const BOW_SIDE := 0.12
## Nights fought (Spearman.nights) that make a veteran.
const VETERAN_NIGHTS := 3
const ARM_PLURAL := {"spear": "spearmen", "shield": "shield-bearers", "axe": "axemen", "bow": "archers"}

const STARTING := 2
## Men sent to a spot on the ground (send) stand in rows facing the way they
## came from it: this many in one, this far apart (m).
const ROW_MOST := 5
const ROW_GAP := 1.4
## Round someone or something they stand in rings, each man this far from the
## next, each ring this much wider (m): every one of them can be made out.
const RING_GAP := 1.4
const RING_OUT := 1.4
## Out of a fight too they step aside from one another: this far apart (on
## the screen: FightMotion.apart) standing and walking, at most this fast (m/s).
const ASIDE := 1.05
const ASIDE_WALK := 0.85
const ASIDE_PUSH := 1.6
## Ordered to someone he already stands by, he holds back this long (s): they
## may only now be setting off, with him.
const FIRM_WAIT := 1.0
const SPEED := 3.2
## How far from his charge he keeps: around a unit, beyond the farthest
## corner of a building's footprint. He stands still at his spot until it is
## more than LEAVE away (the charge moved on); a walk goes to its end, re-
## planned only when its goal moved more than REPLAN (following someone).
## After STUCK seconds without getting anywhere he gives up and stands.
const GUARD_DIST := 1.6
const GUARD_MARGIN := 1.0
const LEAVE := 1.4
const REPLAN := 1.0
const STUCK := 1.0
## A unit he guards on the move (the lord riding on): he walks its way after
## it - its road, its bridges - in file behind it (WalkPaths.file_room), and
## takes his spot round it once it has stood STILL seconds. Far behind he
## plans the walk again less often (once it moved TRAIL_REPLAN of the way
## between them, at least REPLAN).
const STILL := 0.5
const TRAIL_REPLAN := 0.15
## A monster diving within REACT of him: he runs at it (RUN) and starts his
## stab within START of it; the thrust (last frame) spears it if it is still
## within REACH (map distance).
const REACT := 5.0
## Beasts raiding the village (Beasts.raider_near) he hears from farther off:
## nobody stands by while people die across the yard.
const RAID_REACT := 18.0
## Held (Spearman.hold: sent somewhere by the player, or to someone or a
## building): there he goes for nothing beyond his own reach of his spot
## (start_of; an archer's BOW_RANGE) or of the one or the building he guards,
## HOLD_STEP of slack, and lets a foe go once it is farther - till the
## player's next order. (The user, 2026-12-21: "even if I order them back
## they happily run to their death a second after again".)
const HOLD_STEP := 0.6
## Shields front, spears behind (the user's pick, 2026-12-21): a foe on foot
## (a beast, a man) one of ours goes for unasked, the free shield-bearers
## within SHIELD_CALL of him or of it answer first (_call_shields). A
## spearman whose foe a shield-bearer goes for (from no farther than
## SHIELD_FAR) keeps BEHIND him (BESIDE to one side) till a shield holds it -
## in his reach - and then strikes past him from the second row, SECOND_ROW
## short of his reach, on the shield's side (ROW_TURN off his line). At most
## WAIT_MOST s behind one that doesn't get there.
const SHIELD_CALL := 7.0
const SHIELD_FAR := 25.0
const BEHIND := 1.4
const BESIDE := 0.8
const SECOND_ROW := 0.2
const ROW_TURN := 0.6
const WAIT_MOST := 10.0
const RUN := 4.5
const START := 2.2
const REACH := 1.6
const STAB_FPS := 10.0
const STAB_HOLD := 0.2
const COOLDOWN := 0.4
## The body's middle above the feet (pixels): aiming, picking, the marker.
const BODY_PX := 6.5
## Health: between a villager's (10) and the player's (40); per second out in
## the cold / in the fire's warmth (heated cells).
const MAX_HEALTH := 20.0
## The characters' (Harl, Odo, Neskon): three times a soldier's (the user,
## 2026-12-22: "significantly more hp").
const SPARED_HEALTH := 60.0
## They don't die: at 0 health they go down, unconscious, and lie there until
## the lord carries them back (the user, 2026-12-22) - to the nearest burning
## fire, where he mends at DOWN_REGEN a second and are up again at UP_AT of
## their health. Or friends look after them where they lie (TEND_SECS).
const DOWN_REGEN := 0.6
const UP_AT := 0.5
## Where the lord lays him down: this far from the fire.
const BY_FIRE := 1.7
## Or friends look after him where he lies (the user, 2026-12-22: "idle
## friendly units next to the fallen hero recover them over a days time"):
## with anyone idle this near him, however many, he is up after TEND_SECS (a
## day, DayNightCycle.day_length). Nobody there: it waits, nothing is lost.
const TEND_REACH := 2.6
const TEND_SECS := 240.0
const REGEN := 0.04
const REGEN_WARM := 0.5
## Hungry (Villagers.hungry) his health sinks to this share at the lowest.
const HUNGER_FLOOR := 0.25
## The health bar's bottom above his feet (pixels; clear of the spear tip).
const BAR_LIFT_PX := 14.0
## The badge of nights fought (badge_texture): VETERAN_NIGHTS chevrons, each
## BADGE_STEP wide, BADGE_H tall with their dark rim.
const BADGE_STEP := 6
const BADGE_H := 5
const BADGE_W := BADGE_STEP * VETERAN_NIGHTS + 1
## The torch stick in the back hand: its color and length (pixels).
const STICK := Color(0.28, 0.19, 0.12)
const STICK_PX := 4
## At a nest: seconds between his pokes (plus up to POKE_JITTER, so a ring
## of them doesn't poke in step).
const POKE_COOLDOWN := 0.35
const POKE_JITTER := 0.3
## Hunting a monster (hunt): this close (map units) it turns on him.
const PROVOKE := 6.0
## Work (work()): the bend row's frames for gathering (reach down, gather,
## gather, up), for setting a load down and for building (the villagers'
## hammering), frames per second of each; a load on his head (a resource
## icon) sits this many pixels above his feet.
const GATHER_FRAMES := [1, 2, 2, 1]
const GATHER_FPS := 3.5
const PUT_FRAMES := [1, 2, 2, 1]
const PUT_FPS := 6.0
const BUILD_FRAMES := [2, 1, 2, 3]
const BUILD_FPS := 11.0
const LOAD_PX := 14.0
## At rest: seconds standing at his spot before he lies down to sleep, plus
## up to REST_SPREAD of his own (not all at once).
const REST_AFTER := 30.0
const REST_SPREAD := 10.0
## Badly hurt - below this share of his health - he no longer runs at
## monsters or outlaws on his own: he keeps by his charge and only fights
## back one right at him (within START). Sent at one, he still goes.
const WOUNDED := 0.35
## A story's spared man (Harl, Odo, Neskon) badly hurt - at this share -
## pulls back out of the fight, even sent at one: away from any outlaw fighting within FALL_BACK of him, at a run
## (faster than theirs), until none is (the user, 2026-12-15) - and holds
## there, not back to his charge in the thick of it, while one still fights
## within HOLD_BACK.
const SPARED_WOUNDED := 0.25
const FALL_BACK := 7.0
const HOLD_BACK := 14.0
## In a fight the men keep room: this far from the man they fight, and from
## one another (as the screen shows it: FightMotion.apart), stepping apart at
## most at ROOM_PUSH a second, PART of the way that is missing. Of the
## rivals' soldiers, one others of them already go for counts SPREAD farther.
const FOE_ROOM := 1.25
const ROOM := 1.3
## ...and from any enemy, as the screen shows it.
const FOE_APART := 1.1
const ROOM_PUSH := 3.2
const PART := 8.0
## Running in, held up by those before him (less than HELD_UP of his way for
## HELD_FOR s), a man stands and waits for so long (s) instead of shoving.
const HELD_UP := 0.55
const HELD_FOR := 0.12
const HELD_WAIT := Vector2(0.4, 0.8)
## Pushed by others more than this (m) he does not step up to his man any
## closer than his blow needs (REACH_SLACK short of his reach).
const PRESSED := 0.1
const REACH_SLACK := 0.15
const SPREAD := 2.0
## An enemy this near is at hand: he is fought first, before an archer
## shooting from afar (both sides).
const AT_HAND := 2.5
## An archer's shots come this much apart from the next man's (s).
const BOW_JITTER := 0.5
## The rivals' cloth (rival_sheet): the clan's tunic colours and the caps'
## recoloured, mustard over black.
const RIVAL := {"b8296d": "c8962c", "842178": "8a5a1c", "4e5830": "33303a", "68723e": "454150", "848c50": "5c5768",
	"585a68": "4a444c", "5c5e6e": "3c3840", "8a8c9a": "6a6470", "ccd0dc": "a09aa4"}
## Friendly men not the lord's (arm_look): the clan's colours gone dusty, as on
## their card (REEDFOLK_FRIEND_FACE).
const FRIEND := {"b8296d": "8a5866", "842178": "5e3a48", "d4488c": "a6727e"}
## Outlaws: one fighting within FOE_REACT he goes for; a thrust that lands
## takes FOE_DAMAGE, then FOE_COOLDOWN s before the next. His man down or
## run off (sent at him: attack), the next of the band within FOLLOW_ON.
const FOE_REACT := 6.0
const FOE_DAMAGE := 4.0
const FOE_COOLDOWN := 0.5
const FOLLOW_ON := 7.0
## A trainer at a training camp: his place TRAIN_FRONT (model units) in
## front of a dummy; there within TRAIN_NEAR (map units) he trains. Showing
## the thrust: one every DEMO_EVERY s (plus up to DEMO_JITTER).
const TRAIN_FRONT := 0.42
const TRAIN_NEAR := 1.2
const DEMO_EVERY := 1.1
const DEMO_JITTER := 0.6
## Called over (come_over): there within CALL_NEAR of whom he was called to;
## waited for at most CALL_WAIT s.
const CALL_NEAR := 3.0
const CALL_WAIT := 25.0

## POKE: a stab at the nest he was sent at. TASK: at his work (work()).
## DRILL: a trainer showing the thrust at a training camp's dummy.
enum St { GUARD, WALK, CHASE, STAB, POKE, TASK, DRILL }

var gen: LandGenerator
var paths: WalkPaths
var monsters: Monsters
## The beasts on foot (beasts.gd; set by Land).
var beasts: Node
var villagers: Villagers
## The people a building belongs to: (PlacedBuilding) -> Villagers
## (Land.folk_at; unset: `villagers`).
var folk_at: Callable
## The monster nests (set by Land): what he pokes when sent at one.
var nests: Nests
## The archers' arrows in the air.
var arrows: Arrows
## Blood, dust, the fallen (the outlaws' too).
var fx: FightFx
## The outlaws (set by a level that has them: Chapter1): men he fights.
var outlaws: Outlaws
## The battering rams (set by the level; null: none).
var rams: Rams
## The trebuchets (likewise).
var trebuchets: Trebuchets
## What a soldier's own weapon takes off a building at a blow (a ram's: 9,
## Rams.BLOW), and how much more off a palisade's stake (the user, 2026-12-23:
## "Any soldier can strike buildings, weakly; rams stay the fast way").
const BATTER := {"axe": 0.2, "bow": 0.05}
const BATTER_ELSE := 0.1
const BATTER_STAKE := 12.0
## An enemy so near and he leaves the building for him.
const WORK_REACT := 4.0
## Buildings' damage, the palisades (set by Outlaws.setup): what soldiers go
## at with their own weapons - ours when sent (batter), the rivals' by
## themselves (Outlaws._raze).
var damage: Node
var walls: Palisades
## Ground speed factor at a map point (like the player's).
var slow: Callable
## Firelight / night amount (0..1, from the day / night cycle): torches burn
## above Villagers.TORCH_ON.
var night := 0.0
## While this says so (a Callable returning bool - a level's talk on), none
## lies down to sleep, and the sleeping get up.
var awake_while := Callable()
## Men who are not the player's to order (a story's: Chapter II's Last Watch
## until it is his): never picked, by click or box (MapControls).
var not_ours: Array[Spearman] = []
var _men: Array[Spearman] = []
## The sheet, and the same with the torch stick in the back hand; the stick's
## tip per sheet frame (pixels from the frame's top-left, unflipped).
var _sheet: Texture2D
var _sheet_torch: Texture2D
var _tips: Array[Vector2i] = []
## The looks of men dressed in their own (dress()): look -> [sheet, torch
## sheet, tips], each built once like the one above.
var _looks := {}
## Sheet layout: frame size, pixel rows below the feet, and the thrust angle
## (degrees above level) of each stab row (sheet rows 1..).
var _fw := 0
var _fh := 0
var _feet := 0
var _aims := PackedFloat32Array()
## The sheet row of the work poses (the body's bend row, no spear), and of
## the one at rest (lying; _lie_h: its height in pixels).
var _bend_row := 0
## The walk with his hands free, a shield on his back (marching; Rams).
var _march_row := 0
var _lie_row := 0
var _climb_row := 0
var ropes: ClimbRopes
var _lie_h := 0
## The selected spearmen (box / Shift+click select several); the first is
## the one the details panel shows (selected()).
var _sel: Array[Spearman] = []
## Gold arrows over the selected, one each (pooled).
var _markers: Array[Sprite3D] = []
var _rng := RandomNumberGenerator.new()
## The night it is (counted up at each noon: a night and the day after it
## are one), and the clock when last looked at (-1: not yet).
var _night := 0
var _last_tod := -1.0


## What a soldier breaks down: his place at a building's wall (`at`), or in a
## palisade; `through`: the palisade in his way, broken first.
class Work:
	var building: PlacedBuilding
	var at := Vector2.INF
	var out := Vector2.ZERO
	var through := Vector2.INF
	var lost := 0.0


class Spearman:
	var sprite: Sprite3D
	## Aboard a boat (Boats): where he stands on it now (world, his feet);
	## while valid he goes where the boat goes and does nothing else.
	var ride: Callable
	## The building or palisade he was sent to break (batter); he comes back to
	## it after a fight.
	var work: Work
	## The battering ram he helps carry (Rams: it moves him, he does nothing
	## else); null: none. Any order to him alone and it is laid down. Or the
	## trebuchet he is at (Trebuchets.Thrower), likewise.
	var haul: Object
	var name := ""
	## What he guards: a PlacedBuilding, the PlayerRider, a
	## Villagers.Worker or another Spearman - or the Nests.Nest he
	## attacks (then `before`: whom he guarded before, to go back to).
	var charge: Object
	var before: Object
	## The settlement's people he is housed with: his food and torches.
	var folk: Villagers
	## His spot's direction around the charge.
	var angle := 0.0
	var state: int = St.GUARD
	var path := PackedVector2Array()
	var path_i := 0
	## Where he last set out for (his walk's goal), seconds without getting
	## anywhere on it, and whether he moved this frame (walk animation).
	var goal := Vector2.INF
	var stuck_t := 0.0
	var moving := false
	## Walking after his charge on the move (_trail); where the charge stood
	## last frame, and how long it has stood still.
	var trailing := false
	var charge_last := Vector2.INF
	var charge_still := 0.0
	var walk_t := 0.0
	var stab_t := 0.0
	## The stab's sheet row (its aim), the monster he goes for, thrust done.
	var aim_row := 1
	var prey: Object
	## Who struck him last, still to be answered (_answer_hit).
	var hit_by: Outlaws.Outlaw
	## Under way on an order of the player's (assign's `firm`): no enemy turns
	## him aside.
	var firm := false
	var firm_t := 0.0 # (FIRM_WAIT, what is left of it)
	## Holding where the player put him, once there (HOLD_STEP): set by his
	## orders (assign's `firm`, send's `hold`), kept through an attack he is
	## sent on, let go by a story's.
	var hold := false
	## Seconds he has kept behind a shield-bearer for this foe (WAIT_MOST).
	var wait_t := 0.0
	## Held up running in (HELD_UP): for how long, how long he waits yet, and
	## where he stood before this frame's step.
	var held_t := 0.0
	var held_wait := 0.0
	var step_from := Vector2.ZERO
	## The others are too close (PRESSED).
	var pressed := false
	## `prey` was given him (hunt): chased while it lives, diving or not.
	var hunted := false
	var struck := false
	var cooldown := 0.0
	var health := MAX_HEALTH
	## His full health (MAX_HEALTH; a spared man's SPARED_HEALTH: set by the
	## story, RoadHome._meet_companions).
	var max_health := MAX_HEALTH
	var bar: Sprite3D
	var flame: CPUParticles3D
	var light: OmniLight3D
	## His work (work()): its steps, the one under way and how long it has
	## run; its tag; what he carries (a resource icon on his head).
	var task: Array = []
	var task_i := 0
	var task_t := 0.0
	var task_tag := ""
	var load: Sprite3D
	## Seconds he has stood at his spot with nothing to do (asleep from
	## REST_AFTER + drowse: _asleep); the "z" over him then (sleep_mark).
	var rest_t := 0.0
	## The huge rock he is up on or climbing (null: on the ground), his way up
	## (HugeRock.ways), how far along it he is and whether he is to come down.
	var perch: HUGE_ROCK
	var way := PackedVector3Array()
	var way_len := 0.0
	var way_pos := Vector3.ZERO # (where he is on it)
	var way_at := 0.0
	var leaving := false
	var drowse := 0.0
	var zz: Sprite3D
	## His place round his charge (assign: angle's; at a training camp the
	## dummy he holds, see the top); the charge he was called away from
	## (call_over: send_back's).
	var slot := 0
	var called_from: Object
	## A story's own man (Chapter I: Harl and Odo): never dies - at 0 health
	## he is felled instead (the signal), and the story decides what then.
	var spared := false
	## Unconscious (_go_down): lying there; the lord has him up on his horse
	## (sprite hidden); laid down and mending.
	var down := false
	var carried := false
	var mending := false
	## Unconscious: who looks after him (_find_tenders; the nearest first), the
	## seconds to the next look round - and whom he himself looks after.
	var tenders: Array[Object] = []
	var tend_in := 0.0
	var tends: Spearman
	## His own look (dress(): LOOK's body, LOOK_PORTRAIT's face) - "": the
	## spearmen's.
	var look := ""
	## What he carries (Villagers.KITS): "spear", "shield" (and a sword), "axe", "bow".
	var arm := "spear"
	## He came with his weapon, trained elsewhere (Guests): no veteran yet, he
	## doesn't count as the arm's first man (arm_count).
	var came_armed := false
	var archer: bool:
		get: return arm == "bow"
	## (A shield-bearer who still has his shield.)
	var shield: bool:
		get: return arm == "shield" and not bare
	## A shield-bearer without his shield (lose_shield): only a sword - until he
	## takes a new one at a training camp (_rearm). Blows of an axe it has had.
	var bare := false
	var dents := 0
	## His shield is up (_ready_shield) for so many seconds more; at 0 on his back.
	var raise_t := 0.0
	var raised: bool:
		get: return raise_t > 0.0
	var axe: bool:
		get: return arm == "axe"
	## On how many nights he fought (_fought), and the last of them.
	var nights := 0
	var fought_on := -1
	## Battle-proven: he can teach his arm at a training camp.
	var veteran: bool:
		get: return nights >= VETERAN_NIGHTS
	## One of the men the lord started with (spawn_defaults): a veteran.
	var companion := false:
		set(v):
			companion = v
			if v:
				nights = maxi(nights, VETERAN_NIGHTS)
	## Showing the thrust: seconds to the next one; the dummy he shows it at
	## (map position).
	var demo_wait := 0.0
	var dummy := Vector2.INF
	## The thrust's lean, the knock of a hit.
	var motion: FightMotion
	var pos: Vector2:
		get: return Vector2(way_pos.x, way_pos.z) if perch != null else Vector2(sprite.position.x, sprite.position.z)


func build(p_gen: LandGenerator, p_paths: WalkPaths, p_monsters: Monsters, p_villagers: Villagers) -> void:
	gen = p_gen
	paths = p_paths
	monsters = p_monsters
	villagers = p_villagers
	for c in get_children():
		c.queue_free()
	_men.clear()
	_markers.clear() # freed with the other children
	arrows = Arrows.new()
	arrows.name = "Arrows"
	add_child(arrows)
	ropes = ClimbRopes.new()
	ropes.name = "ClimbRopes"
	add_child(ropes)
	fx = FightFx.new()
	fx.name = "FightFx"
	fx.gen = gen
	add_child(fx)
	if not _sel.is_empty():
		_sel.clear()
		selected_changed.emit(-1)
	_rng.seed = gen.settings.world_seed + 77
	if _sheet == null:
		_make_sheet()


## The starting spearmen, next to `at`, guarding `charge`.
func spawn_defaults(charge: Object, at: Vector2) -> void:
	for i in STARTING:
		var a := i * TAU / STARTING + 0.6
		_spawn(charge, at + Vector2.from_angle(a) * GUARD_DIST, a).companion = true


## Dev: a man of `arm` standing at `at`, guarding nobody.
func post(at: Vector2, arm := "spear") -> Spearman:
	return _spawn(null, at, 0.0, "", arm)


## Dev: one more spearman next to `at`, guarding `charge` beside the others
## there.
func recruit(charge: Object, at: Vector2) -> void:
	var s := _spawn(charge, at + Vector2.from_angle(_rng.randf() * TAU) * GUARD_DIST, 0.0)
	assign(_men.find(s), charge)


## Dev: one more man of `arm` next to `at`, guarding `charge`.
func recruit_arm(charge: Object, at: Vector2, arm: String) -> void:
	var s := _spawn(charge, at + Vector2.from_angle(_rng.randf() * TAU) * GUARD_DIST, 0.0, "", arm)
	assign(_men.find(s), charge)


## One more archer next to `at`, guarding `charge` beside the others there.
func recruit_archer(charge: Object, at: Vector2) -> void:
	var s := _spawn(charge, at + Vector2.from_angle(_rng.randf() * TAU) * GUARD_DIST, 0.0, "", "bow")
	assign(_men.find(s), charge)


## The people whose building `o` is - else the home village's.
func _folk_for(o: Object) -> Villagers:
	return folk_at.call(o) if folk_at.is_valid() and o is PlacedBuilding else villagers


## A villager trained at a training camp joins (Villagers.trained): a
## new man of `arm` (Villagers.KITS) with their name at `at`, guarding the camp
## beside any others there.
func enlist(person: String, at: Vector2, camp: Object, arm := "spear") -> void:
	var s := _spawn(camp, at, 0.0, person, arm)
	assign(_men.find(s), camp)


## A new spearman at `at` (named `person`, else a new name).
func _spawn(charge: Object, at: Vector2, angle: float, person := "",
		arm := "spear") -> Spearman:
	var s := Spearman.new()
	s.arm = arm
	s.max_health = float(HEALTH.get(arm, MAX_HEALTH))
	s.health = s.max_health
	s.name = person if person != "" else _new_name()
	s.charge = charge
	s.angle = angle
	s.slot = _free_slot(charge, s)
	s.drowse = _rng.randf() * REST_SPREAD
	s.sprite = _make_sprite()
	s.motion = FightMotion.new(s.sprite)
	add_child(s.sprite)
	s.bar = Villagers.health_bar()
	add_child(s.bar)
	s.flame = Villagers.torch_flame()
	add_child(s.flame)
	s.light = Villagers.torch_light()
	add_child(s.light)
	_place(s, paths.walkable_position(at) if paths else at)
	_men.append(s)
	if arm != "spear":
		dress(_men.size() - 1, SHIELD_LOOK if s.shield else AXE_LOOK if s.axe else ARCHER_LOOK)
	s.folk = _folk_for(charge)
	if s.folk:
		s.folk.house_guard(s)
	return s


func count() -> int:
	return _men.size()


## Those of them with a spear.
func spear_count(folk: Villagers = null) -> int:
	return _men.filter(func(s: Spearman) -> bool: return s.arm == "spear" and (folk == null or s.folk == folk)).size()


## An arm's first men train without a veteran; false (a game with others): not
## even those (MercenaryCamps).
var first_alone := true


## Those of them of `arm` (Villagers.KITS) who learned it here or are veterans:
## while there are none, the arm's first men train without one. (A guest who
## came with his weapon doesn't end that: taking him in would shut the camp.)
func arm_count(arm: String, folk: Villagers = null) -> int:
	return _men.filter(func(s: Spearman) -> bool: return s.arm == arm and (not s.came_armed or s.veteran) and (folk == null or s.folk == folk)).size()


## The veterans of `arm` sent to `camp` (there, or on their way).
func veterans_at(camp: Object, arm: String) -> Array[Spearman]:
	return _men.filter(func(s: Spearman) -> bool: return s.veteran and s.arm == arm and s.charge == camp)


## He fought now (struck at an enemy, or was hurt): tonight counts.
func _fought(s: Spearman) -> void:
	if s.fought_on != _night:
		s.fought_on = _night
		s.nights += 1


## The night counts on at noon (the home folk's clock; a jump of the clock
## set by hand counts nothing).
func _tick_night() -> void:
	if villagers == null:
		return
	var t := villagers.time_of_day
	if _last_tod >= 0.0:
		var d := fposmod(t - _last_tod, 1.0)
		if d < 0.5 and fposmod(_last_tod - 0.5, 1.0) + d >= 1.0:
			_night += 1
	_last_tod = t


## Spearman s's index (-1: not one of them, e.g. dead).
func index_of(s: Spearman) -> int:
	return _men.find(s)


func has(s: Spearman) -> bool:
	return _men.has(s)


func man(index: int) -> Spearman:
	return _men[index] if index >= 0 and index < _men.size() else null


## The first place round `charge` no man but `s` has.
func _free_slot(charge: Object, s: Spearman) -> int:
	var taken := {}
	for o in _men:
		if o != s and o.charge == charge:
			taken[o.slot] = true
	var slot := 0
	while taken.has(slot):
		slot += 1
	return slot


## Place `slot` in the rings round something, the innermost `r` wide: from
## its middle. (A ring's places are taken far from one another first.)
static func _ring_place(slot: int, r: float) -> Vector2:
	var ring := 0
	var most := maxi(int(TAU * r / RING_GAP), 1)
	while slot >= most:
		slot -= most
		ring += 1
		r += RING_OUT
		most = maxi(int(TAU * r / RING_GAP), 1)
	var step := maxi(roundi(most * 0.382), 1)
	while _shared(step, most) > 1:
		step += 1
	return Vector2.from_angle(0.6 + ring * 0.45 + float(slot * step % most) * TAU / most) * r


## The greatest number both can be divided by.
static func _shared(a: int, b: int) -> int:
	return a if b == 0 else _shared(b, a % b)


## A spot on the ground to hold (a charge of his own: send).
class Post:
	extends RefCounted
	var at := Vector2.ZERO


## Sends these men to ground point `to`, each to his place there: rows
## across their way, the archers behind. They hold it (Post), and turn to no
## enemy before they are there (assign's `firm`). `hold` (the player's
## order): there too, nothing beyond their reach (Spearman.hold).
func send(indices: Array, to: Vector2, hold := false) -> void:
	var men: Array = indices.map(man).filter(func(s: Spearman) -> bool: return s != null and not s.down)
	if men.is_empty():
		return
	var mid := Vector2.ZERO
	for s: Spearman in men:
		mid += s.pos / men.size()
	var ahead := (to - mid).normalized() if to.distance_to(mid) > 0.5 else Vector2.DOWN
	var across := ahead.orthogonal()
	var front: Array = men.filter(func(s: Spearman) -> bool: return not s.archer)
	men = front + men.filter(func(s: Spearman) -> bool: return s.archer)
	var rows := ceili(men.size() / float(ROW_MOST))
	# (Up the screen men need more ground between them to be told apart.)
	var cam := get_viewport().get_camera_3d()
	var wide := maxf(ROW_GAP, FightMotion.ground_for(across, ASIDE, cam))
	var deep := maxf(ROW_GAP, FightMotion.ground_for(ahead, ASIDE, cam))
	var placed := {}
	for r in rows:
		var row: Array = men.slice(r * ROW_MOST, (r + 1) * ROW_MOST)
		# (Side by side as they are now: they don't cross each other.)
		row.sort_custom(func(a: Spearman, b: Spearman) -> bool: return a.pos.dot(across) < b.pos.dot(across))
		for k in row.size():
			var post := Post.new()
			post.at = to + across * (k - (row.size() - 1) * 0.5) * wide + ahead * ((rows - 1) * 0.5 - r) * deep
			if paths:
				post.at = paths.walkable_position(post.at)
			for back in 6: # (others hold that spot already: behind them)
				if not _men.any(func(o: Spearman) -> bool: return o != row[k] and o.charge is Post \
						and (not men.has(o) or placed.has(o)) and (o.charge as Post).at.distance_to(post.at) < ROW_GAP * 0.7):
					break
				post.at -= ahead * deep
				if paths:
					post.at = paths.walkable_position(post.at)
			if paths:
				post.at = _short_way(to, post.at)
			placed[row[k]] = true
			assign(_men.find(row[k]), post, true)
			(row[k] as Spearman).hold = hold


## The ground in `area` changed (a site laid out, a building done): whoever
## holds a spot there that is built over or shut in now steps aside.
func make_room(area: Rect2) -> void:
	if paths == null:
		return
	for s in _men:
		if s.charge is Post and area.grow(1.0).has_point((s.charge as Post).at):
			var post := s.charge as Post
			post.at = paths.clear_position(post.at)
			# (Right off it, however short the step: he doesn't stand in it.)
			if s.state == St.GUARD and not s.down and s.perch == null and s.pos.distance_to(post.at) > 0.1 \
					and paths.clear_position(s.pos) != s.pos:
				_set_out(s, post.at)
				s.state = St.WALK


## A man's place in a row sent to `to` (send), moved in toward `to` while the
## walk between them goes a long way round (down a cliff's edge, round water):
## he stands up there by the others, not below it.
func _short_way(to: Vector2, at: Vector2) -> Vector2:
	var from := paths.walkable_position(to)
	for k in 3:
		var p := paths.walkable_position(at.lerp(from, k * 0.5))
		var way := paths.path(from, p)
		var long := 0.0
		for i in range(1, way.size()):
			long += way[i].distance_to(way[i - 1])
		if way.is_empty() or way[way.size() - 1].distance_to(p) > 1.0:
			continue
		if long <= from.distance_to(p) * 1.5 + 1.5:
			return p
	return from


## Give spearman `index` a new charge (a building or a unit, not himself);
## he takes a spot around it beside those already guarding it. `firm` (the
## player's own orders): he breaks off any fight at once and turns to no
## enemy until he is there - or, with someone on the move, until they stop -
## and there holds (Spearman.hold). A nest (an attack) leaves his hold as
## it was, for when he is back.
func assign(index: int, charge: Object, firm := false) -> void:
	var s := man(index)
	if s == null or charge == null or charge == s or (firm and s.down): # (no order reaches him)
		return
	_let_go(s)
	# The first spot round it no other guard of it holds (again ordered to
	# a charge he guards: he keeps his).
	var slot := _free_slot(charge, s)
	if charge is Nests.Nest:
		if not (s.charge is Nests.Nest):
			s.before = s.charge
	else:
		s.before = null
	s.charge = charge
	s.called_from = null # (a new order: nothing to send him back to)
	s.slot = slot
	s.angle = 0.6 + slot * 2.4 # the golden angle spreads them round
	s.goal = Vector2.INF
	s.charge_last = Vector2.INF # (a new charge: not on the move yet)
	if s.state == St.DRILL:
		_stand(s)
	s.firm = firm
	s.firm_t = 0.0 if charge is Post or charge is PlacedBuilding or charge is HUGE_ROCK else FIRM_WAIT
	if not (charge is Nests.Nest):
		s.hold = firm
	if firm:
		s.prey = null
		s.hunted = false
		s.hit_by = null
		if s.state in [St.CHASE, St.STAB, St.POKE]:
			_stand(s)
	elif s.hunted:
		s.hunted = false
		if s.state == St.CHASE:
			s.prey = null
			_stand(s)


## Gives spearman `index` work: steps done one after another -
##   ["walk", to: Vector2]                  walks there (the path grid)
##   ["act", secs, frames, fps, face: Vector2, sound]
##                                          bends to a task there for
##                                          `secs` (frames of the bend row:
##                                          GATHER_FRAMES, PUT_FRAMES,
##                                          BUILD_FRAMES), facing `face`;
##                                          with a sound ("hammer", "snap",
##                                          "put"; optional) struck() on
##                                          each down-beat (the bend's
##                                          deepest frame)
##   ["carry", resource]                    takes up a load ("" sets it down)
## then task_done(index, tag) and back to his charge. Replaces any work he
## had; an empty list just stops it.
func work(index: int, steps: Array, tag := "") -> void:
	var s := man(index)
	if s == null:
		return
	_let_go(s)
	s.task = steps
	s.task_i = 0
	s.task_t = 0.0
	s.task_tag = tag
	s.goal = Vector2.INF
	if steps.is_empty():
		_carry(s, "")
		if s.state == St.TASK:
			_stand(s)
	elif s.state in [St.GUARD, St.WALK]:
		s.state = St.TASK


## Work steps (work()): gather a load at `from` (facing `face`, e.g. the
## tree) and bring it to `to`, putting it down there.
static func gather_steps(from: Vector2, face: Vector2, to: Vector2, secs: float, resource := "wood",
		put_face := Vector2.INF) -> Array:
	return [["walk", from], ["act", secs, GATHER_FRAMES, GATHER_FPS, face, "snap"], ["carry", resource],
		["walk", to], ["act", 0.6, PUT_FRAMES, PUT_FPS, to if put_face == Vector2.INF else put_face, "put"], ["carry", ""]]


## Work steps: build at `at` for `secs`, facing `face`.
static func build_steps(at: Vector2, face: Vector2, secs: float) -> Array:
	return [["walk", at], ["act", secs, BUILD_FRAMES, BUILD_FPS, face, "hammer"]]


## Whether spearman `index` has work on hand.
func working(index: int) -> bool:
	var s := man(index)
	return s != null and not s.task.is_empty()


## Sends spearman `index` after monster `m` (a right click on it): he runs
## at it until it is speared or gone, then goes back to his charge.
func hunt(index: int, m: Object) -> void:
	var s := man(index)
	if s == null or m == null or not (_is_beast(m) or (monsters != null and monsters.alive(m))):
		return
	_go_for(s, m)


## Sends spearman `index` at enemy `foe` (a right click on it): a monster
## (hunt) or an outlaw (Outlaws.Outlaw) - him he runs at, asleep or not,
## until he is down or runs off; then at the next of the band near him
## (FOLLOW_ON), else back to his charge.
func attack(index: int, foe: Object) -> void:
	if foe is Outlaws.Outlaw:
		var s := man(index)
		if s != null and outlaws != null and outlaws.targetable(foe):
			_go_for(s, foe)
	else:
		hunt(index, foe)


func _go_for(s: Spearman, foe: Object) -> void:
	if s.down:
		return
	_let_go(s)
	s.firm = false
	s.prey = foe
	s.hunted = true
	s.cooldown = 0.0
	s.wait_t = 0.0
	if s.state != St.STAB: # (a stab under way ends first, then the chase)
		s.state = St.CHASE
		s.goal = Vector2.INF
		s.path = PackedVector2Array()


# ---------------------------------------------------------------------------
# Trainers (any spearman at a training camp: see the top)
# ---------------------------------------------------------------------------

## Whether `b` is a training camp (built or not).
static func is_camp(b: Object) -> bool:
	return b is PlacedBuilding and (b as PlacedBuilding).def_id == "training_camp"


## Whether a veteran of `arm` trains at `camp` now: sent there (his charge)
## and at his place by one of its dummies (the level's Villagers.drill_rate,
## arm_rate).
func trains_at(camp: Object, arm := "spear") -> bool:
	for s in _men:
		if s.arm == arm and s.veteran and not s.down and s.charge == camp and _training(s):
			return true
	return false


## Spearman s at his training camp, at his dummy (not off after a monster
## or an outlaw, nor walking up, nor one too many for its dummies).
func _training(s: Spearman) -> bool:
	if s.state not in [St.GUARD, St.DRILL] or not _camp_trainer(s):
		return false
	var spot: Variant = _spot(s)
	return spot != null and s.pos.distance_to(spot) <= TRAIN_NEAR


## Recruits drill at the camp spearman s trains at.
func _recruits_at(s: Spearman) -> bool:
	if villagers == null:
		return false
	for arm: String in (["bow"] if s.archer else ["spear", "shield", "axe"]):
		if not (_folk_for(s.charge).training_info(s.charge, arm).recruits as Array).is_empty():
			return true
	return false


## Calls spearman `index` over to `who` (the lord - a unit he then keeps
## by, as his charge) for a word; send_back sends him back to where he was
## (his training camp). The last man there leaving: its training waits.
func call_over(index: int, who: Object) -> void:
	var s := man(index)
	if s == null or who == null:
		return
	var was := s.charge
	if was != who:
		assign(index, who)
		s.called_from = was
	s.rest_t = 0.0


## Calls them over (call_over) and waits until each is within CALL_NEAR of
## `who` (or gone, or CALL_WAIT s passed): `await` it.
func come_over(indices: Array, who: Object) -> void:
	var called: Array[Spearman] = []
	for i: int in indices:
		call_over(i, who)
		if man(i):
			called.append(man(i))
	var waited := 0.0
	while waited < CALL_WAIT:
		var at: Variant = _charge_pos(who)
		if at == null:
			return
		var there := true
		for s in called:
			if _men.has(s) and not s.down and s.charge == who and s.pos.distance_to(at) > CALL_NEAR:
				there = false
		if there:
			return
		await get_tree().process_frame
		waited += get_process_delta_time()


## Whether spearman `index` stands within CALL_NEAR of `who`.
func is_near(index: int, who: Object) -> bool:
	var s := man(index)
	var at: Variant = _charge_pos(who)
	return s != null and at != null and s.pos.distance_to(at) <= CALL_NEAR


## Sends spearman `index` back to where he was called away from
## (call_over) - his training camp: there training goes on. False if he
## wasn't called (or was given another charge since, or it is gone).
func send_back(index: int) -> bool:
	var s := man(index)
	if s == null or s.called_from == null or _charge_pos(s.called_from) == null:
		return false
	var to := s.called_from
	assign(index, to)
	return true


## Puts spearman `index` at `at` at once (a story's cut: carried home after
## a fall), standing, whatever he was after let go; his charge stays.
## One unconscious comes to there.
func put(index: int, at: Vector2) -> void:
	var s := man(index)
	if s == null:
		return
	if s.down:
		_come_to(s)
	_let_go(s)
	s.sprite.visible = true
	s.perch = null
	s.leaving = false
	s.prey = null
	s.hunted = false
	s.trailing = false
	s.path = PackedVector2Array()
	s.path_i = 0
	s.goal = Vector2.INF
	s.charge_last = Vector2.INF
	_carry(s, "")
	s.task = []
	_stand(s)
	_place(s, paths.walkable_position(at) if paths else at)


## Spearman `index` steps aboard a boat: `at` gives where he stands on it
## (world, called each frame). What he guarded and was after is let go of.
func board(index: int, at: Callable) -> void:
	var s := man(index)
	if s == null:
		return
	put(index, s.pos)
	s.charge = null
	s.before = null
	s.ride = at


## Off the boat at `at` (the bank): he stands there for the next order.
func step_off(index: int, at: Vector2) -> void:
	var s := man(index)
	if s == null:
		return
	s.ride = Callable()
	put(index, at)


## `s` lends a hand with ram or trebuchet `r`: what he was at is let go.
func hitch(s: Spearman, r: Object) -> void:
	put(index_of(s), s.pos)
	s.firm = false
	s.hold = false
	s.charge = null
	s.before = null
	s.called_from = null
	s.haul = r
	if not _sel.has(s) and r.men.any(func(m: Object) -> bool: return _sel.has(m)):
		_sel.append(s) # (one of a crew that is selected)


## His hands free again: he holds where he stands.
func unhitch(s: Spearman) -> void:
	s.haul = null
	s.moving = false
	s.goal = Vector2.INF
	if _sel.has(s):
		selected_changed.emit(selected()) # (a soldier on his own again)
	if s.down or not _men.has(s):
		return
	var post := Post.new()
	post.at = paths.walkable_position(s.pos) if paths else s.pos
	assign(index_of(s), post)


func _let_go(s: Spearman) -> void:
	s.work = null
	if s.haul is Trebuchets.Thrower:
		trebuchets.lose(s.haul, s)
	elif s.haul != null and rams != null:
		rams.lose(s.haul, s)


## On his way to his place at the ram; true once he gets no nearer.
func haul_walk(s: Spearman, to: Vector2, delta: float) -> bool:
	if to.distance_to(s.goal) > 0.01:
		_set_out(s, to)
	return _follow(s, SPEED, delta)


func haul_put(s: Spearman, at: Vector2) -> void:
	_place(s, at)


func riding(index: int) -> bool:
	var s := man(index)
	return s != null and s.ride.is_valid()


## The training camp spearman `index` trains at - sent there, or called
## away from it (null: none).
func camp_of(index: int) -> PlacedBuilding:
	var s := man(index)
	if s == null:
		return null
	for c: Object in [s.charge, s.called_from]:
		if is_camp(c):
			return c as PlacedBuilding
	return null


# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if gen == null:
		return
	var cam := get_viewport().get_camera_3d()
	_tick_night()
	_carry_errand()
	for s in _men.duplicate():
		if s.down:
			_lie(s, delta)
		elif s.haul != null:
			s.rest_t = 0.0 # (Rams, Trebuchets move him; asleep before, he is up now)
		elif s.ride.is_valid():
			s.sprite.position = s.ride.call()
			s.moving = false
			if s.archer:
				_shoot_aboard(s, delta, cam)
		else:
			_ready_shield(s, delta)
			s.step_from = s.pos
			_think(s, delta, cam)
			_keep_room(s, delta)
			if s.tends != null: # (he sits up with him: no sleep)
				s.rest_t = 0.0
				if s.state == St.GUARD and not s.moving:
					_face(s, s.tends.pos - s.pos)
		_animate(s, delta, cam)
		_move_figure(s, delta, cam)
		_update_torch(s, cam)
		if not s.down and not (s.state in [St.CHASE, St.STAB] and arm_of(s.prey) != ""): # (not amid a fight of soldiers)
			_heal(s, delta)
		_update_bar(s, cam)
	_update_marker(cam)


func _think(s: Spearman, delta: float, cam: Camera3D) -> void:
	s.cooldown -= delta
	s.moving = false
	var rested := s.rest_t if not (awake_while.is_valid() and awake_while.call()) else 0.0
	s.rest_t = 0.0 # (awake - unless he stands at rest, below)
	if s.charge is Nests.Nest and not (s.charge as Nests.Nest).alive:
		# The nest is done for: back to whom he guarded.
		s.charge = s.before
		s.before = null
		s.goal = Vector2.INF
	if s.state == St.STAB and not (s.spared and _wounded(s) and s.prey is Outlaws.Outlaw):
		_stab(s, delta, cam)
		return
	if s.state == St.POKE:
		_poke(s, delta, cam)
		return
	if s.state == St.DRILL:
		_drill(s, delta, cam)
		return
	if s.perch != null and _climb(s, delta, cam):
		return
	if s.state == St.STAB:
		_stand(s) # (his thrust broken off: badly hurt, out of the fight)
	if _pulls_back(s):
		_fall_back(s, delta) # (Harl, Odo badly hurt: out of the fight)
		return
	if s.spared and outlaws and _wounded(s) and outlaws.fighter_near(s.pos, HOLD_BACK) != null \
			and not (s.prey is Monsters.Monster or (monsters and _diver_near(s, START) != null)):
		# Clear of it: he waits there till the fighting is over (a beast
		# diving right at him he still spears).
		s.prey = null
		s.hunted = false
		if s.state != St.GUARD:
			_stand(s)
		return
	_answer_hit(s)
	if s.work != null and _batter_on(s, delta, cam):
		return
	# A monster diving close by - else an outlaw fighting: go for it
	# (badly hurt: only one right at him).
	# Not while an order of the player's takes him elsewhere.
	if s.cooldown <= 0.0 and s.state != St.CHASE and not s.firm:
		var hurt_bad := _wounded(s)
		var m: Object = _diver_near(s, START if hurt_bad else (BOW_REACT + _high(s) if s.archer else REACT)) if monsters else null
		if m == null and outlaws:
			m = _foe_for(s, START if hurt_bad else (BOW_REACT + _high(s) if s.archer else FOE_REACT))
		if m == null and beasts:
			m = beasts.fighter_near(s.pos, START if hurt_bad else (BOW_REACT + _high(s) if s.archer else FOE_REACT))
			if m == null and not hurt_bad and s.perch == null:
				m = beasts.raider_near(s.pos, RAID_REACT)
		if m == null and s.archer and on_top(s):
			m = _from_above(s)
		if m != null and s.hold and not _in_hold(s, m):
			m = null # (held: nothing beyond his reach there)
		if m != null:
			s.prey = m
			s.state = St.CHASE
			s.goal = Vector2.INF
			s.wait_t = 0.0
			_call_shields(s, m)
	if s.state != St.CHASE and not s.task.is_empty():
		_do_task(s, delta)
		return
	if s.state == St.CHASE:
		if not _still_after(s) or _falls_back(s) or (s.hold and not s.hunted and not _in_hold(s, s.prey)):
			# His man down or run off (sent at him): the next of the band.
			# (Held: one gone out of his reach there he lets go.)
			var next: Object = s.hit_by if s.hunted and outlaws and outlaws.targetable(s.hit_by) \
				else outlaws.next_near(s.prey, s.pos, BOW_RANGE + _high(s) if s.archer else FOLLOW_ON, _gone_for.bind(s)) \
				if s.hunted and outlaws and s.prey is Outlaws.Outlaw else null
			if next != null:
				s.prey = next
				s.goal = Vector2.INF
			else:
				s.prey = null
				s.hunted = false
				_stand(s)
				s.goal = Vector2.INF # back to his spot (or his work)
		if s.state == St.CHASE:
			var at := _ground(_prey_body(s.prey, s.pos))
			if s.hunted and not s.archer and s.prey is Monsters.Monster and s.pos.distance_to(at) <= PROVOKE:
				monsters.provoke(s.prey, s, s.pos)
			var cover := _shield_for(s)
			if cover != null and not _holds(cover) and s.wait_t < WAIT_MOST and not (_after_me(s, s.prey) \
					and s.pos.distance_to(at) - _girth(s.prey) <= start_of(s.arm, _foe_arm(s.prey))):
				# Shields front: behind the shield-bearer coming for it till
				# he holds it (one at him he still strikes, below).
				s.wait_t += delta
				_keep_behind(s, cover, at, delta)
				return
			if s.pos.distance_to(at) - _girth(s.prey) <= (BOW_RANGE + _high(s) if s.archer else start_of(s.arm, _arm_vs(s))):
				if s.cooldown <= 0.0 or not (s.archer or s.prey is Outlaws.Outlaw or _is_beast(s.prey)):
					_start_stab(s, cam)
				else:
					_face(s, at - s.pos) # (squared up, his next thrust coming)
			elif s.perch != null and s.archer and not s.hunted:
				# Out of his reach: he keeps his high place.
				s.prey = null
				s.cooldown = 0.4
				_stand(s)
			else:
				var to := _second_row(s, cover, at) if cover != null and _holds(cover) else at
				to = paths.walkable_position(to) if paths else to
				if to.distance_to(s.goal) > REPLAN:
					_set_out(s, to)
				s.held_wait -= delta
				if s.held_wait > 0.0:
					_face(s, at - s.pos) # (no room up there yet)
				else:
					_follow(s, RUN, delta)
			return
	# Guarding: stand at his spot; set out only when it moved away.
	var spot: Variant = _spot(s)
	if spot == null:
		s.firm = false
		_stand(s)
		s.rest_t = rested + delta
		return
	if _on_the_move(s, delta):
		_trail(s, delta)
		return
	if s.trailing:
		# His charge stopped: to his spot round it.
		s.trailing = false
		_stand(s)
		s.goal = Vector2.INF
	if s.state == St.GUARD:
		if s.perch == null and s.charge is HUGE_ROCK and _start_climb(s):
			return
		var trainer := _camp_trainer(s)
		var leave := TRAIN_NEAR * 0.5 if trainer else LEAVE
		if s.pos.distance_to(spot) > leave and (spot as Vector2).distance_to(s.goal) > REPLAN:
			_set_out(s, spot)
			s.state = St.WALK
			return
		s.firm_t -= delta
		if s.firm_t <= 0.0:
			s.firm = false # (there, or no way on: free to fight again)
		_rearm(s)
		if _can_poke(s):
			_start_poke(s, cam)
		elif trainer and _recruits_at(s):
			# Recruits at the dummies: he shows them the thrust, again and
			# again (and stays up).
			_face(s, s.dummy - s.pos)
			s.demo_wait -= delta
			if s.demo_wait <= 0.0:
				_start_drill(s, cam)
		else:
			s.rest_t = rested + delta # (at his spot, nothing to do: soon asleep)
		return
	if (spot as Vector2).distance_to(s.goal) > REPLAN:
		_set_out(s, spot) # the charge moved on
	if _follow(s, SPEED, delta):
		_stand(s)


## The step of his work under way (work()); the next once it is done.
func _do_task(s: Spearman, delta: float) -> void:
	s.state = St.TASK
	var step: Array = s.task[s.task_i]
	var done := false
	match String(step[0]):
		"walk":
			var to: Vector2 = paths.walkable_position(step[1]) if paths else step[1]
			if to.distance_to(s.goal) > 0.01:
				_set_out(s, to)
			done = _follow(s, SPEED, delta)
		"act":
			var was := _act_beat(step, s.task_t)
			s.task_t += delta
			var beat := _act_beat(step, s.task_t)
			if beat != was and step.size() > 5 and String(step[5]) != "" and beat == _down_beat(step[2]):
				var at: Vector2 = step[4]
				struck.emit(String(step[5]), s.pos + (at - s.pos).limit_length(0.3))
			_face(s, (step[4] as Vector2) - s.pos)
			done = s.task_t >= float(step[1])
		"carry":
			_carry(s, String(step[1]))
			done = true
	if not done:
		return
	s.task_i += 1
	s.task_t = 0.0
	s.goal = Vector2.INF
	if s.task_i < s.task.size():
		return
	s.task = []
	_stand(s)
	task_done.emit(_men.find(s), s.task_tag)


## Where in its frames an "act" step is after t seconds.
static func _act_beat(step: Array, t: float) -> int:
	return int(t * float(step[3])) % (step[2] as Array).size()


## The down-beat of a bend's frames: its deepest (highest) frame, the first
## time it comes.
static func _down_beat(frames: Array) -> int:
	var best := 0
	for i in frames.size():
		if int(frames[i]) > int(frames[best]):
			best = i
	return best


## Takes up a load (a resource icon on his head; "" sets it down).
func _carry(s: Spearman, resource: String) -> void:
	if resource == "":
		if s.load:
			s.load.visible = false
		return
	if s.load == null:
		s.load = Sprite3D.new()
		s.load.pixel_size = CameraController.SPRITE_PIXEL
		s.load.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.load.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.load.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.load.shaded = true
		s.load.double_sided = true
		Villagers.lit(s.load).set_shader_parameter("ahead", 0.06)
		s.load.position = Vector3(0, LOAD_PX * CameraController.SPRITE_PIXEL, 0)
		s.sprite.add_child(s.load)
	s.load.texture = _load_icon(resource)
	s.load.visible = true


## A resource's icon as a carried load (cropped, outlined; cached).
var _load_icons := {}
func _load_icon(resource: String) -> Texture2D:
	if not _load_icons.has(resource):
		var icon_name: String = Villagers.CARRY_ICON.get(resource, resource)
		var icon := Villagers.rgba(load(icon_name if icon_name.begins_with("res://") else Villagers.ICON % icon_name))
		icon = icon.get_region(icon.get_used_rect())
		var img := Image.create_empty(icon.get_width() + 2, icon.get_height() + 2, false, Image.FORMAT_RGBA8)
		img.blit_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), Vector2i.ONE)
		_load_icons[resource] = ImageTexture.create_from_image(Villagers.outlined(img, img.get_width(), img.get_height()))
	return _load_icons[resource]


## Plans a walk to `to`. A path starts at the center of his grid cell: if
## that is right here he skips it (no stepping back on every re-plan).
func _set_out(s: Spearman, to: Vector2) -> void:
	s.goal = to
	s.path = paths.path(s.pos, to) if paths else PackedVector2Array([to])
	s.path_i = 1 if s.path.size() > 1 and s.path[0].distance_to(s.pos) < 0.5 else 0
	s.stuck_t = 0.0


func _stand(s: Spearman) -> void:
	s.state = St.GUARD
	s.path = PackedVector2Array()
	s.path_i = 0


## Asleep at his spot (rest_t past REST_AFTER and his drowse).
func _asleep(s: Spearman) -> bool:
	return s.rest_t >= REST_AFTER + s.drowse


## Whether his charge is a unit on the move (moved within STILL seconds).
## (A unit standing: he keeps his place in its file.)
func _on_the_move(s: Spearman, delta: float) -> bool:
	if s.charge is PlacedBuilding or s.charge is Nests.Nest or s.charge is HUGE_ROCK or s.charge is Post:
		return false
	var c: Variant = _charge_pos(s.charge)
	if c == null:
		return false
	if s.charge_last == Vector2.INF:
		s.charge_still = STILL
	elif (c as Vector2).distance_to(s.charge_last) > 0.001:
		s.charge_still = 0.0
	else:
		s.charge_still += delta
	s.charge_last = c
	if s.charge_still < STILL:
		return true
	WalkPaths.file_room(s.charge, s, s.pos, s.pos.distance_to(c))
	return false


## After his charge on the move, its way: the walk to it (planned again as
## it goes on), no closer than his place in its file - he holds there while
## it is nearer.
func _trail(s: Spearman, delta: float) -> void:
	var c: Vector2 = s.charge_last
	s.state = St.WALK
	if not s.trailing or c.distance_to(s.goal) > maxf(REPLAN, s.pos.distance_to(c) * TRAIL_REPLAN):
		s.trailing = true
		_set_out(s, c)
	var room := WalkPaths.file_room(s.charge, s, s.pos,
		WalkPaths.distance_along(s.pos, s.path, s.path_i, c))
	if room > 0.0 and _follow(s, SPEED, delta, room) and not s.path.is_empty():
		s.goal = Vector2.INF # at the walk's end, or stuck: plan it again


## Walks his path (at most `limit` this frame); true once at its end - or
## when there is none (his goal is where he stands, or out of reach) or he
## got nowhere for STUCK seconds.
func _follow(s: Spearman, speed: float, delta: float, limit := INF) -> bool:
	if s.perch != null:
		s.leaving = true # (down first: _climb)
		return false
	if s.path_i >= s.path.size():
		return true
	var here := s.pos
	var start := here
	var step := minf(speed * pace_of(s) * delta * (slow.call(here) as float if slow.is_valid() else 1.0), limit)
	var allowed := step
	while s.path_i < s.path.size():
		var d := s.path[s.path_i] - here
		if d.length() > step:
			here += d.normalized() * step
			_face(s, d)
			break
		here = s.path[s.path_i]
		step -= d.length()
		s.path_i += 1
	_place(s, here)
	var moved := here.distance_to(start)
	s.moving = moved > 0.0001
	s.stuck_t = s.stuck_t + delta if moved < allowed * 0.1 else 0.0
	return s.path_i >= s.path.size() or s.stuck_t > STUCK


## The nearest monster diving within `reach` of him (null if none).
func _diver_near(s: Spearman, reach := REACT) -> Object:
	var best: Object = null
	var best_d := reach
	for m in monsters.diving():
		var d := s.pos.distance_to(_ground(monsters.body_position(m)))
		if d < best_d:
			best = m
			best_d = d
	return best


func _diving(m: Object) -> bool:
	return m is Monsters.Monster and monsters.alive(m) and monsters.diving().has(m)


## Badly hurt (WOUNDED share of his health or less).
func _wounded(s: Spearman) -> bool:
	return s.health <= s.max_health * (SPARED_WOUNDED if s.spared else WOUNDED)


## Out of the fight (Outlaws leave him be: not among their foes): a spared
## man badly hurt (SPARED_WOUNDED) - pulling back or holding back.
func out_of_fight(s: Spearman) -> bool:
	return s.spared and _wounded(s)


## A spared man badly hurt with an outlaw fighting near (SPARED_WOUNDED):
## he pulls back (_fall_back).
func _pulls_back(s: Spearman) -> bool:
	return s.spared and outlaws != null and _wounded(s) and not (s.prey is Monsters.Monster) \
		and outlaws.fighter_near(s.pos, FALL_BACK) != null


## Out of the fight: his prey let go (sent or not), away from the nearest
## outlaw fighting, at a run.
func _fall_back(s: Spearman, delta: float) -> void:
	s.prey = null
	s.hunted = false
	var o := outlaws.fighter_near(s.pos, FALL_BACK)
	var away := s.pos - o.pos
	if away.length() < 0.01:
		away = Vector2.RIGHT
	var to := s.pos + away.normalized() * FALL_BACK
	to = paths.walkable_position(to) if paths else to
	if to.distance_to(s.goal) > REPLAN or s.path_i >= s.path.size():
		_set_out(s, to)
	s.state = St.WALK
	_follow(s, RUN, delta)


## Gone after his prey on his own and badly hurt now: he lets it go unless
## it is right at him (WOUNDED).
func _falls_back(s: Spearman) -> bool:
	if s.hunted or not _wounded(s) or not _prey_alive(s.prey):
		return false
	if not s.spared and s.prey is Outlaws.Outlaw and (s.prey as Outlaws.Outlaw).archer:
		return false # (an archer shoots him down wherever he stands)
	return s.pos.distance_to(_ground(_prey_body(s.prey, s.pos))) > START


## Whether he keeps after his prey: a monster still diving (or hunted, alive);
## an outlaw still to be gone for and fighting (or sent at him).
func _still_after(s: Spearman) -> bool:
	if s.archer and on_top(s) and (_is_beast(s.prey) and beasts.alive(s.prey) or _prey_alive(s.prey)) \
			and s.pos.distance_to(_ground(_prey_body(s.prey, s.pos))) <= BOW_RANGE + _high(s) + 1.0:
		return true # (up high: what he can reach, whatever it is doing)
	if s.prey is Outlaws.Outlaw:
		return outlaws != null and outlaws.targetable(s.prey) and (s.hunted or outlaws.fighting(s.prey))
	if _is_beast(s.prey):
		return s.hunted or beasts.fighting(s.prey)
	return _diving(s.prey) or (s.hunted and s.prey is Monsters.Monster and monsters.alive(s.prey))


## Whether `o` (a monster or an outlaw) is still there to strike.
func _prey_alive(o: Object) -> bool:
	if o is Outlaws.Outlaw:
		return outlaws != null and outlaws.targetable(o)
	if o is Work:
		return _stands(o)
	if _is_beast(o):
		return true
	return o is Monsters.Monster and monsters != null and monsters.alive(o)


## `o`'s body (world: aiming at it) - a monster's, an outlaw's. (`from`: of a
## long beast the part nearest to him.)
func _prey_body(o: Object, from := Vector2.INF) -> Vector3:
	if o is Outlaws.Outlaw:
		return outlaws.body_position(o)
	if o is Work:
		var p := _work_point(o)
		return Vector3(p.x, gen.walk_at(p) + 0.6, p.y)
	if not (o is Monsters.Monster):
		return beasts.body_position(o, from)
	return monsters.body_position(o)


## What `o` carries (arm_of) - "beast": a big one the spear's longer reach
## counts against (Beasts.long_reach).
func _foe_arm(o: Object) -> String:
	return "beast" if _is_beast(o) and beasts.long_reach(o) else arm_of(o)


## Where an arrow at `o` goes (a beast that rears up: its head).
func _arrow_mark(o: Object) -> Vector3:
	return beasts.arrow_mark(o) if _is_beast(o) else _prey_body(o)


## Whether `o` is a beast on foot (Beasts) that can be struck.
func _is_beast(o: Object) -> bool:
	return beasts != null and beasts.alive(o)


## How much farther off a big beast's body is reached (Beasts.girth).
func _girth(o: Object) -> float:
	return beasts.girth(o) if _is_beast(o) else 0.0


## Turns to the monster and starts the stab.
func _start_stab(s: Spearman, cam: Camera3D) -> void:
	s.state = St.STAB
	s.stab_t = 0.0
	s.struck = false
	s.path = PackedVector2Array()
	_aim(s, cam)


## Faces the monster and picks the stab row whose thrust points nearest to
## it on screen (from his hand).
func _aim(s: Spearman, cam: Camera3D) -> void:
	if cam == null or s.prey == null or not _prey_alive(s.prey):
		return
	_aim_at(s, cam, _prey_body(s.prey, s.pos))


## The same for any point (world space).
func _aim_at(s: Spearman, cam: Camera3D, target: Vector3) -> void:
	if cam == null:
		return
	var px := CameraController.SPRITE_PIXEL
	var hand := s.sprite.position + cam.global_basis.y * BODY_PX * px
	var d := target - hand
	var sx := d.dot(cam.global_basis.x)
	var sy := d.dot(cam.global_basis.y)
	s.sprite.flip_h = sx < 0.0
	var angle := rad_to_deg(atan2(sy, absf(sx)))
	s.aim_row = 1
	for i in _aims.size():
		if absf(_aims[i] - angle) < absf(_aims[s.aim_row - 1] - angle):
			s.aim_row = i + 1


## The stab: closing the last bit and keeping it in his aim while winding
## up; the thrust spears the monster if it is still within REACH.
func _stab(s: Spearman, delta: float, cam: Camera3D) -> void:
	s.stab_t += delta
	var alive := s.prey != null and _prey_alive(s.prey)
	if alive and not s.struck:
		_aim(s, cam)
		var at := _ground(_prey_body(s.prey, s.pos))
		var room := room_of(s.arm, arm_of(s.prey)) if s.prey is Outlaws.Outlaw else REACH * 0.7 + (SPEAR_REACH - REACH if s.arm == "spear" and _foe_arm(s.prey) != "" else 0.0) + _girth(s.prey)
		if s.arm == "spear" and _backed(s):
			room = maxf(room, SPEAR_REACH - SECOND_ROW + _girth(s.prey)) # (the second row: past the shield)
		if s.pressed:
			room = maxf(room, reach_of(s.arm, _arm_vs(s)) + _girth(s.prey) - REACH_SLACK)
		if not s.archer and s.pos.distance_to(at) > room:
			# The last step in - never off walkable ground (water, a building).
			var next := s.pos + (at - s.pos).limit_length(RUN * pace_of(s) * delta)
			if paths == null or paths.walkable_position(next) == next:
				_place(s, next)
	if not s.struck and int(s.stab_t * _fps(s)) >= FRAMES - 1:
		s.struck = true
		if s.arm == "spear" and alive:
			fx.jab(s.sprite, _aims[s.aim_row - 1])
		if s.archer:
			if alive:
				_shoot(s, cam)
		elif alive and s.pos.distance_to(_ground(_prey_body(s.prey, s.pos))) - _girth(s.prey) <= reach_of(s.arm, _arm_vs(s)):
			if s.prey is Work:
				_batter_blow(s, s.prey)
			else:
				_fought(s)
			if s.prey is Work:
				pass
			elif s.prey is Outlaws.Outlaw:
				if s.axe:
					s.motion.spin()
					fx.swing(s.sprite.position, SWING, s.sprite.flip_h)
					outlaws.swept(s, SWING)
				else:
					outlaws.hurt(s.prey, FOE_DAMAGE, s.pos, s)
			elif _is_beast(s.prey):
				if s.axe:
					s.motion.spin()
					fx.swing(s.sprite.position, SWING, s.sprite.flip_h)
				beasts.hurt(s.prey, FOE_DAMAGE, s.pos, s)
			else:
				monsters.spear(s.prey, s.pos)
	if s.stab_t >= FRAMES / _fps(s) + STAB_HOLD:
		_stand(s)
		s.goal = Vector2.INF # back to his spot
		if s.prey is Outlaws.Outlaw:
			# A man fights back: at him again after a moment (or on to the
			# next of the band, sent at them: the chase picks him).
			s.cooldown = BOW_COOLDOWN + (_rng.randf() - 0.5) * BOW_JITTER if s.archer \
				else FOE_COOLDOWN + (_rng.randf() * SOLDIER_JITTER if arm_of(s.prey) != "" else 0.0)
			if s.hunted or _still_after(s):
				s.state = St.CHASE
			else:
				s.prey = null
		elif s.hunted and _prey_alive(s.prey):
			s.cooldown = BOW_COOLDOWN if s.archer else COOLDOWN
			s.state = St.CHASE # missed: after it again
		else:
			s.cooldown = BOW_COOLDOWN if s.archer else COOLDOWN
			s.prey = null
			s.hunted = false


# ---------------------------------------------------------------------------
# Breaking down buildings and palisades with their own weapons (a ram is the
# fast way: Rams)
# ---------------------------------------------------------------------------

## Sends these men at building `b` (null: at the palisade at `p`), each to his
## own place along its walls; done, they stay there.
func batter(indices: Array, b: PlacedBuilding, p := Vector2.INF) -> void:
	var men: Array = indices.map(man).filter(func(s: Spearman) -> bool:
		return s != null and not s.down and s.haul == null and not s.ride.is_valid())
	if men.is_empty() or damage == null or walls == null:
		return
	var spots := _work_spots(b, p)
	if spots.is_empty():
		return
	var mid := Vector2.ZERO
	for s: Spearman in men:
		mid += s.pos / men.size()
	spots.sort_custom(func(x: Array, y: Array) -> bool:
		return mid.distance_squared_to(x[0]) < mid.distance_squared_to(y[0]))
	send(men.map(index_of), spots[0][0] + spots[0][1] * 3.0, true)
	for i in men.size():
		var s: Spearman = men[i]
		var w := Work.new()
		w.building = b
		w.at = spots[i % spots.size()][0]
		w.out = spots[i % spots.size()][1]
		s.firm = false
		s.work = w


## The places for a man each: [point on the wall, the way out from it].
func _work_spots(b: PlacedBuilding, p: Vector2) -> Array:
	var out := []
	if b == null:
		for loop: Array in walls._loops:
			for s: Palisades.Stake in loop:
				if not s.gate and not s.down and s.p.distance_to(p) < 2.5 \
						and out.all(func(x: Array) -> bool: return (x[0] as Vector2).distance_to(s.p) > 0.7):
					out.append([s.p, -s.inward])
		return out
	var foot := b.footprint
	for i in foot.size():
		var from := foot[i]
		var to := foot[(i + 1) % foot.size()]
		var n := int(from.distance_to(to) / 0.8)
		var off := (to - from).normalized().orthogonal()
		if Geometry2D.is_point_in_polygon((from + to) * 0.5 + off * 0.1, foot):
			off = -off
		for k in n:
			var at := from.lerp(to, (k + 0.5) / n)
			if paths == null or paths.walkable_position(at + off * 0.9).distance_to(at) < REACH:
				out.append([at, off])
	return out


## Whether there is something left to break.
func _stands(w: Work) -> bool:
	if damage == null or walls == null:
		return false
	return damage.can_strike(w.building, true) if w.building != null else walls.stake_near(w.at, Rams.GAP) != null


## Where he strikes now.
func _work_point(w: Work) -> Vector2:
	var p := w.through if w.through.is_finite() else w.at
	if w.building != null and not w.through.is_finite():
		return p
	var s := walls.stake_near(p, Rams.GAP)
	return s.p if s != null else p


## Sent at a building: he goes there and strikes, a palisade in the way first.
## False: he is in a fight (or it is over).
func _batter_on(s: Spearman, delta: float, cam: Camera3D) -> bool:
	var w := s.work
	if s.prey != null and s.prey != w and s.state == St.CHASE:
		return false # (first the man who came at him)
	if not _stands(w):
		s.work = null
		s.prey = null
		s.hunted = false
		s.goal = Vector2.INF
		_stand(s)
		return false
	var foe: Object = _foe_for(s, WORK_REACT) if outlaws else null
	if foe == null and monsters:
		foe = _diver_near(s, START)
	if foe != null and s.cooldown <= 0.0 and _in_hold(s, foe):
		s.prey = foe
		s.hunted = false
		s.state = St.CHASE
		s.goal = Vector2.INF
		return false
	if s.prey != w:
		s.prey = w
		s.goal = Vector2.INF
	s.hunted = true
	s.state = St.CHASE
	if w.through.is_finite() and walls.stake_near(w.through, Rams.GAP) == null:
		w.through = Vector2.INF
		s.goal = Vector2.INF
	var at := _work_point(w)
	if s.pos.distance_to(at) <= (BOW_RANGE * 0.8 if s.archer else REACH * 0.95):
		w.lost = 0.0
		if s.cooldown <= 0.0:
			_start_stab(s, cam)
		else:
			_face(s, at - s.pos)
		return true
	var to := at if w.through.is_finite() else at + w.out * 0.9
	to = paths.walkable_position(to) if paths else to
	if to.distance_to(s.goal) > 0.3:
		_set_out(s, to)
	if not _follow(s, RUN, delta):
		return true
	# No nearer on foot: the palisade between, else he gives it up.
	w.lost += delta
	if w.lost > 0.5 and not w.through.is_finite():
		var n := maxi(1, ceili(s.pos.distance_to(at) / 0.2))
		for k in n + 1:
			var st := walls.stake_near(s.pos.lerp(at, float(k) / n), 0.4)
			if st != null:
				w.through = st.p
				w.lost = 0.0
				s.goal = Vector2.INF
				return true
	if w.lost > 4.0:
		s.work = null
	elif s.stuck_t > STUCK:
		s.goal = Vector2.INF # (held up: another way)
	return true


## The blow of s (one of ours, or a rival: Outlaws.Outlaw) lands on it, or
## his arrow.
func _batter_blow(s: Object, w: Work) -> void:
	if not _stands(w):
		return
	var much: float = BATTER.get(arm_of(s), BATTER_ELSE)
	var at := _work_point(w)
	var from: Vector2 = s.pos
	if w.building != null and not w.through.is_finite():
		damage.strike(w.building, much, from, true)
	else:
		walls.butt(at, much * BATTER_STAKE, from)
	fx.splinters(Vector3(at.x, gen.walk_at(at) + 0.5, at.y), from - at)
	struck.emit("put" if s.archer else "hammer", at)


## Hit, he goes for whoever did it, however far off: an archer's arrows
## don't find him standing there. Not while he has a man at hand (AT_HAND) or
## one he was sent at (then next), nor badly hurt (WOUNDED) - unless it is
## an archer: standing there would be the end of him. An archer shoots at
## whom he likes.
func _answer_hit(s: Spearman) -> void:
	if s.hit_by != null and (outlaws == null or not outlaws.targetable(s.hit_by)):
		s.hit_by = null # (fallen or gone since)
	if s.firm or (s.hold and s.hit_by != null and not _in_hold(s, s.hit_by)):
		s.hit_by = null # (on his way, or held: not after one beyond his reach)
	if s.hit_by == null:
		return
	if s.archer or outlaws == null or not outlaws.targetable(s.hit_by) \
			or (_wounded(s) and (s.spared or not s.hit_by.archer)):
		s.hit_by = null
		return
	if (s.hunted and not s.prey is Work) or (s.state == St.CHASE and not s.prey is Work and _prey_alive(s.prey) \
			and s.pos.distance_to(_ground(_prey_body(s.prey, s.pos))) <= AT_HAND):
		return
	s.prey = s.hit_by
	s.hunted = false
	s.hit_by = null
	s.state = St.CHASE
	s.goal = Vector2.INF


## The outlaw fighting within `r` of him to go for: the nearest, those the
## other men already go for counting SPREAD farther each (a line, not a
## heap).
func _foe_for(s: Spearman, r: float) -> Outlaws.Outlaw:
	var best: Outlaws.Outlaw = null
	var best_d := INF
	for o in outlaws.fighters():
		var d := s.pos.distance_to(o.pos)
		if d >= r:
			continue
		d += _gone_for(o, s)
		if d < best_d:
			best = o
			best_d = d
	return best


## How much farther `o` counts for s: SPREAD for each man like him who
## already goes for him. (Soldiers only: outlaws are ganged up on, as
## Chapter I's fight is balanced.)
func _gone_for(o: Outlaws.Outlaw, s: Spearman) -> float:
	var out := 0.0
	if not o.soldier:
		return out
	if o.shield and s.archer:
		out += SHIELD_SHY # (the arrow would do little)
	for x in _men:
		if x != s and x.prey == o and x.archer == s.archer:
			out += SPREAD
	return out


## Held (Spearman.hold): whether `foe` is within his reach of his spot - or of
## the one or the building he guards (HOLD_STEP of slack). Not held: true.
func _in_hold(s: Spearman, foe: Object) -> bool:
	if not s.hold:
		return true
	if foe == null or not is_instance_valid(foe):
		return false
	var at := _ground(_prey_body(foe, s.pos))
	var reach := (BOW_RANGE + _high(s) if s.archer else start_of(s.arm, _foe_arm(foe))) + _girth(foe) + HOLD_STEP
	var spot: Variant = _spot(s)
	if (spot if spot != null else s.pos).distance_to(at) <= reach:
		return true
	if s.charge is PlacedBuilding or s.charge is PlayerRider or s.charge is Spearman or s.charge is Villagers.Worker:
		var c: Variant = _charge_pos(s.charge)
		return c != null and (c as Vector2).distance_to(at) <= _charge_radius(s.charge) + reach
	return false


## Whether foe `o` is at s himself: s is its man (an outlaw's target, a
## beast's prey or victim), or it is right at him (FOE_ROOM).
func _after_me(s: Spearman, o: Object) -> bool:
	for k: String in ["target", "prey", "victim"]:
		if o.get(k) == s:
			return true
	return s.pos.distance_to(_ground(_prey_body(o, s.pos))) - _girth(o) <= FOE_ROOM


## A foe on foot (a man, a beast - no Stinger on the wing): shields front -
## not before an axeman, who breaks shields (MATCH).
func _on_foot(o: Object) -> bool:
	return (o is Outlaws.Outlaw and arm_of(o) != "axe") or _is_beast(o)


## Shields front: `foe` (on foot) is gone for unasked by s (not an archer, nor
## a shield-bearer himself) - the free shield-bearers within SHIELD_CALL of
## him or of it answer first: none under way on an order, held where it is
## out of his reach, in a fight already, at work, up high or badly hurt.
func _call_shields(s: Spearman, foe: Object) -> void:
	if s.archer or s.shield or not _on_foot(foe):
		return
	var at := _ground(_prey_body(foe, s.pos))
	for x in _men:
		if x == s or not x.shield or x.prey != null or x.firm or x.state not in [St.GUARD, St.WALK] \
				or not x.task.is_empty() or x.perch != null or x.ride.is_valid() or _wounded(x):
			continue
		if (x.pos.distance_to(at) - _girth(foe) > SHIELD_CALL and x.pos.distance_to(s.pos) > SHIELD_CALL) \
				or not _in_hold(x, foe):
			continue
		x.prey = foe
		x.state = St.CHASE
		x.goal = Vector2.INF


## The shield-bearer of ours going for spearman s's foe (on foot), the nearest
## to it within SHIELD_FAR - null if none (or s carries no spear).
func _shield_for(s: Spearman) -> Spearman:
	if s.arm != "spear" or not _on_foot(s.prey):
		return null
	var at := _ground(_prey_body(s.prey, s.pos))
	var best: Spearman = null
	var best_d := SHIELD_FAR + _girth(s.prey)
	for x in _men:
		if x.shield and x.prey == s.prey and x.state in [St.CHASE, St.STAB] and x.perch == null:
			var d := x.pos.distance_to(at)
			if d < best_d:
				best = x
				best_d = d
	return best


## Whether shield-bearer x holds his foe: it is within his reach.
func _holds(x: Spearman) -> bool:
	return _prey_alive(x.prey) and x.pos.distance_to(_ground(_prey_body(x.prey, x.pos))) - _girth(x.prey) \
		<= start_of(x.arm, _foe_arm(x.prey))


## A shield-bearer holds spearman s's foe: he strikes past him.
func _backed(s: Spearman) -> bool:
	var x := _shield_for(s)
	return x != null and _holds(x)


## What s's blow at his foe is reckoned against (reach_of, start_of): from the
## second row (_backed) a spear reaches any foe on foot as it does a soldier.
func _arm_vs(s: Spearman) -> String:
	var foe := _foe_arm(s.prey)
	return "beast" if foe == "" and s.arm == "spear" and _on_foot(s.prey) and _backed(s) else foe


## Shields front: spearman s keeps behind shield-bearer x coming for their foe
## at `at` (to one side: each his own), facing it; held (Spearman.hold), he
## stays where he is.
func _keep_behind(s: Spearman, x: Spearman, at: Vector2, delta: float) -> void:
	if s.hold:
		_face(s, at - s.pos)
		return
	var back := x.pos - at
	back = back.normalized() if back.length() > 0.01 else Vector2.from_angle(_men.find(s) * 2.4)
	var side := 1.0 if _men.find(s) % 2 == 0 else -1.0
	var to := x.pos + back * BEHIND + back.orthogonal() * BESIDE * side
	to = paths.walkable_position(to) if paths else to
	if to.distance_to(s.goal) > REPLAN * 0.5:
		_set_out(s, to)
	if _follow(s, RUN, delta):
		_face(s, at - s.pos)


## Where spearman s strikes from past shield-bearer x holding their foe at
## `at`: the second row, on x's side (ROW_TURN off his line, each to his own
## side).
func _second_row(s: Spearman, x: Spearman, at: Vector2) -> Vector2:
	var back := x.pos - at
	back = back.normalized() if back.length() > 0.01 else Vector2.from_angle(_men.find(s) * 2.4)
	var side := 1.0 if _men.find(s) % 2 == 0 else -1.0
	return at + back.rotated(ROW_TURN * side) * (SPEAR_REACH - SECOND_ROW + _girth(s.prey))


## Everyone about this frame, our men and the outlaws' (FightMotion.Crowd).
var _crowd := FightMotion.Crowd.new()
func crowd() -> FightMotion.Crowd:
	if _crowd.frame == Engine.get_process_frames():
		return _crowd
	_crowd.start(get_viewport().get_camera_3d())
	for x in _men:
		if x.perch == null and not x.ride.is_valid() and not x.carried:
			_crowd.add(x, x.pos, true, x.moving)
	if outlaws:
		for o in outlaws.about():
			_crowd.add(o, o.pos, false, o.moving)
	return _crowd


## In a fight with men: apart from the others and from the man he fights
## where they are too close (never off walkable ground). Running in he only
## minds his own side: he goes round those who stand, and held up by them he
## waits (HELD_UP).
func _keep_room(s: Spearman, delta: float) -> void:
	s.pressed = false
	if s.state not in [St.CHASE, St.STAB] or not (s.prey is Outlaws.Outlaw):
		s.held_t = 0.0
		_step_aside(s, delta)
		return
	if s.perch != null:
		return
	var going := s.moving
	# (From soldiers, that is: outlaws are fought close up, as Chapter I's fight is balanced.)
	var foes := FOE_APART if not going and (s.prey as Outlaws.Outlaw).soldier else 0.0
	var push := crowd().part(s, s.pos, true, going, ROOM, foes, s.prey)
	s.pressed = push.length() > PRESSED
	if s.state == St.STAB and not s.struck and _prey_alive(s.prey):
		push = not_back(push, s.pos - (s.prey as Outlaws.Outlaw).pos)
	if not going and _prey_alive(s.prey):
		var d := s.pos - (s.prey as Outlaws.Outlaw).pos
		if d.length() < FOE_ROOM * 0.85: # (a spearman too: he can't hold a man off for good)
			push += d.normalized() * (FOE_ROOM - d.length())
	var most := RUN * pace_of(s) if going else ROOM_PUSH
	_give(s, push, most, delta)
	if not going:
		return
	s.held_t = held(s.held_t, s.pos.distance_to(s.step_from), RUN * pace_of(s) * delta, delta)
	if s.held_t > HELD_FOR:
		s.held_t = 0.0
		s.held_wait = _rng.randf_range(HELD_WAIT.x, HELD_WAIT.y)


## Of `push`, for a man winding up his blow at one `off` away from him (from
## the other to him): none that takes him out of reach again, only round him.
static func not_back(push: Vector2, off: Vector2) -> Vector2:
	if off.length() < FOE_ROOM * 0.85:
		return push
	var out := off.normalized()
	return push - out * maxf(push.dot(out), 0.0)


## Seconds a man running in has been held up: `went` this frame of `full`.
static func held(t: float, went: float, full: float, delta: float) -> float:
	return t + delta if went < full * HELD_UP else maxf(0.0, t - delta)


## Gives way by `push` (what is missing), at most `most` m/s.
func _give(s: Spearman, push: Vector2, most: float, delta: float) -> void:
	if push.length() < 0.04:
		return
	var to := s.pos + (push * minf(PART * delta, 1.0)).limit_length(most * delta)
	if paths == null or paths.walkable_position(to) == to:
		_place(s, to)


## Not in a fight with men: he gives way to others standing or walking too
## close, the closer the faster - never so far from his own place that he
## would walk back to it, nor off walkable ground.
func _step_aside(s: Spearman, delta: float) -> void:
	if s.perch != null or s.state in [St.POKE, St.DRILL, St.TASK] or _asleep(s) or _camp_trainer(s):
		return
	var push := crowd().part(s, s.pos, true, s.moving, ASIDE_WALK if s.moving else ASIDE)
	if push.length() < 0.04:
		return
	if s.state == St.GUARD and not s.trailing:
		var spot: Variant = _spot(s)
		var to := s.pos + push.limit_length(ASIDE_PUSH * delta)
		if spot != null and to.distance_to(spot) > maxf(LEAVE * 0.9, s.pos.distance_to(spot)):
			return
	_give(s, push, ASIDE_PUSH, delta)


## His figure in the fight (FightMotion): the thrust's lean toward what he
## strikes, the knock of a hit.
func _move_figure(s: Spearman, delta: float, cam: Camera3D) -> void:
	if s.state == St.STAB and s.prey != null and _prey_alive(s.prey):
		s.motion.strike(_ground(_prey_body(s.prey, s.pos)) - s.pos, strike_part(s.stab_t, _fps(s)), cam, s.archer)
	s.motion.tick(delta)


## How far a strike is, `t` s in at `fps` (FightMotion.strike's k).
static func strike_part(t: float, fps: float) -> float:
	var wind := (FRAMES - 1) / fps
	return t / wind if t < wind else 1.0 + (t - wind) / (1.0 / fps + STAB_HOLD)


## Frames per second of his thrust (an archer's shot).
static func _fps(s: Spearman) -> float:
	return BOW_FPS if s.archer else STAB_FPS


## An archer's arrow at his prey: it follows its mark and strikes as it
## gets there - if that is still there to strike.
func _shoot(s: Spearman, cam: Camera3D) -> void:
	var foe := s.prey
	var from := s.pos
	_loose(s, cam, _arrow_mark(foe),
		func() -> Variant: return _arrow_mark(foe) if _prey_alive(foe) else null,
		func() -> void:
			if foe is Work:
				_batter_blow(s, foe)
				return
			_fought(s)
			if foe is Outlaws.Outlaw:
				outlaws.hurt(foe, ARROW_DAMAGE, from, s)
			elif _is_beast(foe):
				beasts.hurt(foe, ARROW_DAMAGE, from, s)
			else:
				monsters.spear(foe, from),
		func(at: Vector3) -> bool: return outlaws != null and outlaws.catch_arrow(at, foe, from, s))


## An archer aboard a boat: he shoots at whatever fights within his range, the
## one he was sent at first. (He never leaves his place on it.)
func _shoot_aboard(s: Spearman, delta: float, cam: Camera3D) -> void:
	s.cooldown -= delta
	if s.state == St.STAB:
		_stab(s, delta, cam)
		return
	if s.cooldown > 0.0:
		return
	var in_range := func() -> bool: return _prey_alive(s.prey) \
		and s.pos.distance_to(_ground(_prey_body(s.prey, s.pos))) - _girth(s.prey) <= BOW_RANGE
	if not in_range.call():
		var m: Object = _diver_near(s, BOW_RANGE) if monsters else null
		if m == null and outlaws:
			m = _foe_for(s, BOW_RANGE)
		if m == null and beasts:
			m = beasts.fighter_near(s.pos, BOW_RANGE)
		if m == null:
			m = _from_above(s)
		s.prey = m
		s.hunted = false
	if in_range.call():
		_start_stab(s, cam)
	else:
		s.prey = null
		s.cooldown = 0.3 # (another look round then)
		_stand(s)


## Looses an arrow from his bow at `to` (world; `mark`, `hit`, `stop`: Arrows.shoot).
func _loose(s: Spearman, cam: Camera3D, to: Vector3, mark := Callable(), hit := Callable(),
		stop := Callable()) -> void:
	var up := cam.global_basis.y if cam else Vector3.UP
	arrows.shoot(s.sprite.position + up * BODY_PX * CameraController.SPRITE_PIXEL, to, mark, hit, stop)
	struck.emit("snap", s.pos)


## Sent at a nest, standing close enough to it, and ready?
func _can_poke(s: Spearman) -> bool:
	if not (s.charge is Nests.Nest) or nests == null or s.cooldown > 0.0:
		return false
	var n := s.charge as Nests.Nest
	return n.alive and s.perch == null and s.pos.distance_to(n.pos) <= (BOW_RANGE if s.archer else Nests.RADIUS + Nests.REACH)


func _start_poke(s: Spearman, cam: Camera3D) -> void:
	s.state = St.POKE
	s.stab_t = 0.0
	s.struck = false
	s.path = PackedVector2Array()
	_aim_at(s, cam, nests.body_point(s.charge))


## A poke: the stab animation at the nest; the thrust hits it (Nests
## .poke). Then a moment before the next.
func _poke(s: Spearman, delta: float, cam: Camera3D) -> void:
	s.stab_t += delta
	var n := s.charge as Nests.Nest
	if not s.struck and int(s.stab_t * _fps(s)) >= FRAMES - 1:
		s.struck = true
		if n and n.alive:
			_fought(s)
			_aim_at(s, cam, nests.body_point(n))
			if s.archer:
				# (It strikes the hive's near side.)
				var side := n.pos + (s.pos - n.pos).normalized() * Nests.RADIUS
				_loose(s, cam, nests.body_point(n), Callable(), func() -> void: nests.poke(n, side, ARROW_NEST))
			else:
				nests.poke(n, s.pos)
	if s.stab_t >= FRAMES / _fps(s) + STAB_HOLD:
		_stand(s)
		s.cooldown = (BOW_COOLDOWN if s.archer else POKE_COOLDOWN) + _rng.randf() * POKE_JITTER


## A spearman sent to a training camp who holds one of its dummies (trains
## there once at his place; the rest keep close by).
func _camp_trainer(s: Spearman) -> bool:
	return _teaches(s) and is_camp(s.charge) and _charge_pos(s.charge) != null and not _drill_spot(s).is_empty()


## Who can train others at a camp: a veteran (men of his own arm).
static func _teaches(s: Spearman) -> bool:
	return s.veteran


func _start_drill(s: Spearman, cam: Camera3D) -> void:
	s.state = St.DRILL
	s.stab_t = 0.0
	s.struck = false
	s.path = PackedVector2Array()
	_aim_at(s, cam, _dummy_point(s))


## Showing the thrust (the stab, at the dummy - it takes no harm); then a
## moment before the next (DEMO_EVERY).
func _drill(s: Spearman, delta: float, cam: Camera3D) -> void:
	s.stab_t += delta
	if s.archer and not s.struck and int(s.stab_t * _fps(s)) >= FRAMES - 1:
		s.struck = true
		_loose(s, cam, _dummy_point(s))
	if s.stab_t >= FRAMES / _fps(s) + STAB_HOLD:
		_stand(s)
		s.demo_wait = DEMO_EVERY + _rng.randf() * DEMO_JITTER


## The middle of the dummy he shows the thrust at (world).
func _dummy_point(s: Spearman) -> Vector3:
	var d := s.dummy if s.dummy.is_finite() else s.pos + Vector2.RIGHT
	return Vector3(d.x, gen.walk_at(d) + 0.25, d.y)


## A trainer's place at his training camp: TRAIN_FRONT in front of the
## dummy he holds (_dummy_of; mesh meta "dummies"), and that dummy -
## [where he stands, the dummy] (map positions); [] if each has its man.
func _drill_spot(s: Spearman) -> Array:
	var b := s.charge as PlacedBuilding
	var c := Vector2(b.node.position.x, b.node.position.z)
	var mi := b.node as MeshInstance3D
	var dummies: PackedVector3Array = mi.mesh.get_meta("dummies", PackedVector3Array()) \
			if mi and mi.mesh else PackedVector3Array()
	if dummies.is_empty():
		var p := c + Vector2.from_angle(s.angle) * _charge_radius(b)
		return [paths.walkable_position(p) if paths else p, c]
	var k := _dummy_of(s, b, dummies.size())
	if k < 0:
		return []
	var d := dummies[k]
	var off := Vector3(0, 0, TRAIN_FRONT)
	if s.archer:
		off = Vector3(BOW_SIDE if d.x < 0.0 else -BOW_SIDE, 0, BOW_FRONT)
	var stand := b.node.transform * (d + off)
	var at := b.node.transform * d
	var p2 := Vector2(stand.x, stand.z)
	return [paths.walkable_position(p2) if paths else p2, Vector2(at.x, at.z)]


## Which of camp b's n dummies spearman s holds (-1: none - each has its
## man). The men sent there hold the one of their slot (assign: the first
## free, so a man sent back takes his again); any more step in, in slot
## order, where a dummy falls free. (Master archers among themselves: they
## stand farther off, a spearman may train at the same dummy.)
func _dummy_of(s: Spearman, b: PlacedBuilding, n: int) -> int:
	var men: Array[Spearman] = []
	for o in _men:
		if o.charge == b and o.archer == s.archer and _teaches(o):
			men.append(o)
	men.sort_custom(func(x: Spearman, y: Spearman) -> bool:
		return x.slot < y.slot or (x.slot == y.slot and _men.find(x) < _men.find(y)))
	var held := {}
	var rest: Array[Spearman] = []
	for o in men:
		if o.slot < n and not held.has(o.slot):
			held[o.slot] = o
			if o == s:
				return o.slot
		else:
			rest.append(o)
	var r := rest.find(s)
	for k in n:
		if not held.has(k):
			if r == 0:
				return k
			r -= 1
	return -1


# ---------------------------------------------------------------------------
# Huge rocks (HugeRock: guarded from their tops)
# ---------------------------------------------------------------------------

## Whether `rock` can be climbed now: room up there, and its foot within
## reach (in a dark forest only once the trees before it are felled).
func climbable(rock: HUGE_ROCK) -> bool:
	if rock.ways.is_empty():
		return false
	var foot := _ground(rock.ways[0][0])
	return paths == null or paths.walkable_position(foot).distance_to(foot) <= LEAVE


## Up on top of a huge rock (not still climbing)?
func on_top(x: Object) -> bool:
	return x is Spearman and (x as Spearman).perch != null and (x as Spearman).way_at >= (x as Spearman).way_len


## The foot of the rock he is on: where his way up begins.
func foot_of(s: Spearman) -> Vector2:
	return _ground(s.way[0]) if s.perch != null else s.pos


## An archer up high shoots any he can reach: a monster on the wing, a beast
## of a night raid, before they are at anyone.
func _from_above(s: Spearman) -> Object:
	var r := BOW_RANGE + _high(s)
	var m: Object = monsters.first_near(s.pos, r) if monsters else null
	if m != null and not monsters.alive(m):
		m = null
	if m == null and beasts:
		m = beasts.raid_beast_near(s.pos, r)
	return m


## How much farther he shoots from where he stands.
func _high(s: Spearman) -> float:
	return HIGH_BOW if on_top(s) else 0.0


## His own way up the rock he guards (empty: no room for him on top).
func _way_up(s: Spearman) -> PackedVector3Array:
	var rock := s.charge as HUGE_ROCK
	return rock.ways[s.slot] if s.slot < rock.ways.size() else PackedVector3Array()


## Arrived at the foot of his rock: up he goes (false: not there, no room).
func _start_climb(s: Spearman) -> bool:
	var up := _way_up(s)
	if up.is_empty() or (s.charge as HUGE_ROCK).taken or s.pos.distance_to(_ground(up[0])) > LEAVE:
		return false
	s.way = PackedVector3Array([s.sprite.position])
	s.way.append_array(up)
	s.perch = s.charge as HUGE_ROCK
	s.way_len = 0.0
	for k in s.way.size() - 1:
		s.way_len += s.way[k].distance_to(s.way[k + 1])
	s.way_at = 0.0
	s.way_pos = s.way[0]
	s.leaving = false
	s.path = PackedVector2Array()
	return true


## Up his rock, or down from it once he guards something else or is to go
## anywhere; true while he climbs (he does nothing else then).
func _climb(s: Spearman, delta: float, cam: Camera3D) -> bool:
	var down := s.leaving or s.charge != s.perch
	var hangs := s.perch.inside or s.perch.ladder or ropes.hold(s, s.way)
	if not down and s.way_at >= s.way_len:
		s.sprite.visible = true
		return false
	if not hangs and not down:
		# At the foot: he throws his rope up first.
		s.moving = false
		return true
	if _climber_ahead(s, down):
		return true # (hanging there till there is room)
	s.way_at = move_toward(s.way_at, 0.0 if down else s.way_len, (CLIMB_DOWN if down else CLIMB) * delta)
	if down and s.way_at <= 0.0:
		var foot := _ground(s.way[0])
		s.sprite.visible = true
		s.perch = null
		s.leaving = false
		s.goal = Vector2.INF
		s.path = PackedVector2Array()
		_place(s, paths.walkable_position(foot) if paths else foot)
		return true
	var at := _way_point(s, s.way_at)
	s.sprite.visible = not _on_stairs(s)
	if s.perch.inside:
		_face(s, _ground(at - s.way_pos))
	s.way_pos = at
	var clear := CLIMB_CLEAR if s.way_at < s.way_len and not s.perch.ladder else TOP_CLEAR
	s.sprite.position = at + Vector3.UP * 0.03 + (cam.global_basis.z * clear if cam else Vector3.ZERO)
	s.moving = true
	return true


## Whether another man is on the rock just ahead of s, on the same line and
## the same way (up, or `down`): he waits.
func _climber_ahead(s: Spearman, down: bool) -> bool:
	for k in _men.size():
		var o := _men[k]
		if o == s or o.perch != s.perch or on_top(o) or (o.leaving or o.charge != o.perch) != down \
				or _ground(o.way[1]).distance_to(_ground(s.way[1])) > CLIMB_BESIDE:
			continue
		var gap := (o.way_pos.y - s.way_pos.y) * (-1.0 if down else 1.0)
		if absf(gap) < 0.05:
			gap = 0.01 if k < _men.find(s) else -0.01 # (side by side: the first goes)
		if gap > 0.0 and gap < CLIMB_GAP:
			return true
	return false


## The point `along` metres up his way.
static func _way_point(s: Spearman, along: float) -> Vector3:
	var left := maxf(along, 0.0)
	for k in s.way.size() - 1:
		var part := s.way[k].distance_to(s.way[k + 1])
		if left < part:
			return s.way[k].lerp(s.way[k + 1], left / part)
		left -= part
	return s.way[s.way.size() - 1]


## On the stairs inside a tower (HugeRock.inside): nobody sees him.
func _on_stairs(s: Spearman) -> bool:
	if not s.perch.inside:
		return false
	var doorway := s.way[0].distance_to(s.way[1]) + s.way[1].distance_to(s.way[2])
	return s.way_at > doorway and s.way_at < doorway + s.way[2].distance_to(s.way[3])


## Hanging on his rope (not walking along a ledge, or up on top)?
func _on_rope(s: Spearman) -> bool:
	if s.perch == null or s.perch.inside or s.way_at < 0.05 or on_top(s):
		return false
	var lo := maxf(s.way_at - CLIMB_LOOK, 0.0)
	var hi := minf(s.way_at + CLIMB_LOOK, s.way_len)
	return _way_point(s, hi).y - _way_point(s, lo).y > (hi - lo) * CLIMB_STEEP


## His spot around the charge (null if the charge is gone) - at a training
## camp, if he holds one of its dummies: his place by it (_drill_spot).
func _spot(s: Spearman) -> Variant:
	var c: Variant = _charge_pos(s.charge)
	if c == null:
		return null
	if is_camp(s.charge) and _teaches(s):
		var ds := _drill_spot(s)
		if not ds.is_empty():
			s.dummy = ds[1]
			return ds[0]
	if s.charge is Post:
		return c
	if s.charge is HUGE_ROCK:
		if s.perch == s.charge:
			return s.pos
		var up := _way_up(s)
		if not up.is_empty():
			var foot := _ground(up[0])
			return paths.walkable_position(foot) if paths else foot
	var p: Vector2 = c
	if s.charge is Nests.Nest: # (one ring: they must reach it)
		p += Vector2.from_angle(s.angle) * (BOW_NEST_STAND if s.archer else _charge_radius(s.charge))
	else:
		p += _ring_place(s.slot, _charge_radius(s.charge))
	return paths.walkable_position(p) if paths else p


## Where a charge is on the map (null if it is gone).
func _charge_pos(t: Object) -> Variant:
	if t == null or not is_instance_valid(t):
		return null
	if t is PlacedBuilding:
		var b := t as PlacedBuilding
		return Vector2(b.node.position.x, b.node.position.z) if is_instance_valid(b.node) else null
	if t is Spearman:
		return (t as Spearman).pos if _men.has(t) else null
	if t is Villagers.Worker:
		return (t as Villagers.Worker).pos if villagers and (t as Villagers.Worker).folk.has_worker(t) else null
	if t is Nests.Nest:
		return (t as Nests.Nest).pos if (t as Nests.Nest).alive else null
	if t is HUGE_ROCK:
		return (t as HUGE_ROCK).pos
	if t is Post:
		return (t as Post).at
	if t is Node3D:
		return Vector2((t as Node3D).position.x, (t as Node3D).position.z)
	return null


## How far around a charge he keeps: a unit's GUARD_DIST, or just beyond the
## farthest corner of a building's footprint.
func _charge_radius(t: Object) -> float:
	if t is PlacedBuilding:
		var b := t as PlacedBuilding
		var c := Vector2(b.node.position.x, b.node.position.z)
		var r := 0.0
		for p in b.footprint:
			r = maxf(r, p.distance_to(c))
		return r + GUARD_MARGIN
	if t is Nests.Nest:
		return Nests.RADIUS + Nests.STAND
	if t is HUGE_ROCK:
		return (t as HUGE_ROCK).radius
	return float(t.get_meta("guard_radius", GUARD_DIST))


func _ground(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _place(s: Spearman, p: Vector2) -> void:
	s.sprite.position = Vector3(p.x, gen.walk_at(p) + 0.03, p.y)


## Faces the way he goes (on screen; the art faces right).
func _face(s: Spearman, dir: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var sx := dir.x * cam.global_basis.x.x + dir.y * cam.global_basis.x.z
	if absf(sx) > 0.05:
		s.sprite.flip_h = sx < 0.0


func _animate(s: Spearman, delta: float, cam: Camera3D) -> void:
	var asleep := _asleep(s)
	var walk := (_march_row if s.haul != null or (s.shield and not s.raised) else 0) * FRAMES
	if s.zz == null and asleep:
		s.zz = Villagers.sleep_mark()
		s.sprite.add_child(s.zz)
	if s.zz != null:
		Villagers.place_sleep_mark(s.zz, asleep, Vector2(CELL.y * 0.5 - 1.0, _lie_h), s.sprite.flip_h,
			float(_men.find(s)) * 0.43, cam)
	if asleep or s.down:
		s.sprite.frame = _lie_row * FRAMES
	elif _on_rope(s):
		s.sprite.flip_h = false # (seen from behind)
		s.sprite.frame = _climb_row * FRAMES + int(s.way_at / CLIMB_PULL) % FRAMES
	elif s.state in [St.STAB, St.POKE, St.DRILL]:
		s.sprite.frame = s.aim_row * FRAMES + mini(int(s.stab_t * _fps(s)), FRAMES - 1)
	elif s.state == St.TASK and not s.moving and s.task_i < s.task.size() \
			and String(s.task[s.task_i][0]) == "act":
		var step: Array = s.task[s.task_i]
		var frames: Array = step[2]
		s.sprite.frame = _bend_row * FRAMES + int(frames[int(s.task_t * float(step[3])) % frames.size()])
	elif s.moving:
		s.walk_t += delta * (12.0 if s.state == St.CHASE else 8.0)
		s.sprite.frame = walk + int(s.walk_t) % FRAMES
	elif s.state == St.GUARD and _bends_over(s):
		s.walk_t += delta
		s.sprite.frame = _bend_row * FRAMES + int(GATHER_FRAMES[int(s.walk_t * 1.5) % GATHER_FRAMES.size()])
	else:
		s.sprite.frame = walk


# ---------------------------------------------------------------------------
# Health, torches, as people
# ---------------------------------------------------------------------------

## The spearmen as people about (for the monsters): spearman -> map position.
## (Not those lying unconscious: nothing goes for them.)
func people() -> Dictionary:
	var out := {}
	for s in _men:
		if not s.down:
			out[s] = s.pos
	return out


## Lit circles of their torches: [Vector4(x, z, radius, strength)] (like
## Villagers.torch_points).
func torch_points() -> Array:
	var out := []
	if night <= Villagers.TORCH_ON:
		return out
	var k := clampf((night - Villagers.TORCH_ON) / 0.5, 0.0, 1.0) * 0.75
	for s in _men:
		if not s.down:
			out.append(Vector4(s.pos.x, s.pos.y, Villagers.TORCH_RADIUS, k))
	return out


## A spearman takes `amount` damage (anyone else is ignored), struck from map
## point `from` by `by` (if known); at 0 he dies.
func hurt(target: Object, amount: float, from := Vector2.INF, by: Object = null) -> void:
	if amount <= 0.0 or not (target is Spearman) or not _men.has(target):
		return
	var s := target as Spearman
	if s.down:
		return
	if by is Outlaws.Outlaw:
		s.hit_by = by
	var caught := s.shield and arm_of(by) == "bow" and from.is_finite() and not _asleep(s)
	var smashed := s.shield and arm_of(by) == "axe"
	_fought(s)
	s.health -= amount * factor(by, s) * (HIGH_GUARD if s.perch != null and by is Outlaws.Outlaw and not (by as Outlaws.Outlaw).archer else 1.0)
	s.rest_t = 0.0 # (woken: up on his feet)
	s.raise_t = CALM_AFTER
	damaged.emit(s.pos)
	var dir := s.pos - from if from.is_finite() else Vector2.from_angle(_rng.randf() * TAU)
	if caught:
		_stops(s.motion, s.sprite.position, dir)
	else:
		s.motion.hit(dir, get_viewport().get_camera_3d())
	if from.is_finite() and not caught:
		fx.blood(s.sprite.position, dir)
	if from.is_finite():
		_impact(by, s.sprite, s.health <= 0.0)
	if smashed and s.health > 0.0:
		s.dents += 1
		if s.dents >= SMASH:
			lose_shield(s, true, dir)
	if s.health <= 0.0:
		if is_character(s):
			_go_down(s)
			felled.emit(_men.find(s))
			return
		if s.spared:
			s.health = 0.0
			felled.emit(_men.find(s))
			return
		_die(s, dir)


## How `by`'s blow on the man drawn as `sprite` looks (both sides', on beasts too):
## `by` held in it for a moment; an arrow stays in him.
func _impact(by: Object, sprite: Sprite3D, deadly: bool) -> void:
	if not FightMotion.juice:
		return
	var arm := arm_of(by)
	if arm == "bow":
		arrows.into = sprite
	if by is Spearman and not (by as Spearman).archer:
		(by as Spearman).motion.freeze(FightMotion.HOLD_KILL if deadly else FightMotion.HOLD_AXE if arm == "axe" else FightMotion.HOLD)
	elif by is Outlaws.Outlaw and not (by as Outlaws.Outlaw).archer:
		(by as Outlaws.Outlaw).motion.freeze(FightMotion.HOLD_KILL if deadly else FightMotion.HOLD_AXE if arm == "axe" else FightMotion.HOLD)


## What a soldier carries (Villagers.KITS), "" for anyone else.
static func arm_of(x: Object) -> String: # ("sword": a shield-bearer without his shield)
	if x is Spearman:
		return "sword" if (x as Spearman).bare else (x as Spearman).arm
	if x is Outlaws.Outlaw:
		return "sword" if (x as Outlaws.Outlaw).bare else (x as Outlaws.Outlaw).arm
	return ""


static func pace_of(x: Object) -> float:
	if (x is Spearman and (x as Spearman).shield and not (x as Spearman).raised) \
			or (x is Outlaws.Outlaw and (x as Outlaws.Outlaw).shield and not (x as Outlaws.Outlaw).raised):
		return 1.0 # (his shield on his back)
	return float(PACE.get(arm_of(x), 1.0))


## A shield-bearer's shield goes up while he fights, trains, or has a foe
## fighting or his own prey within RAISE_NEAR; CALM_AFTER later on his back.
func _ready_shield(s: Spearman, delta: float) -> void:
	if not s.shield:
		return
	s.raise_t = maxf(0.0, s.raise_t - delta)
	if s.state in [St.STAB, St.POKE, St.DRILL] \
			or (_prey_alive(s.prey) and s.pos.distance_to(_ground(_prey_body(s.prey, s.pos))) - _girth(s.prey) <= RAISE_NEAR) \
			or (outlaws and outlaws.fighter_near(s.pos, RAISE_NEAR) != null) \
			or (beasts and beasts.threat_near(s.pos, RAISE_NEAR)) \
			or (monsters and _diver_near(s, RAISE_NEAR) != null):
		s.raise_t = CALM_AFTER


## Shield-bearer s's shield is gone: swallowed by a beast, or smashed
## (`broken`: its splinters fly along map direction `dir`).
func lose_shield(s: Spearman, broken := false, dir := Vector2.ZERO) -> void:
	if not s.shield:
		return
	s.bare = true
	s.dents = 0
	dress(_men.find(s), BARE_LOOK)
	selected_changed.emit(selected()) # (his face on the card)
	if broken:
		shatter(s.sprite.position, dir)


func shatter(at: Vector3, dir: Vector2) -> void:
	for i in 3:
		fx.splinters(at, -dir.rotated((i - 1) * 0.9) if dir.length() > 0.01 else Vector2.from_angle(i * 2.1))
	struck.emit("put", _ground(at))


## Sent to a training camp without his shield: he takes a new one out of the
## stores there, if there is one.
func _rearm(s: Spearman) -> void:
	if not s.bare or not is_camp(s.charge):
		return
	var folk := _folk_for(s.charge)
	if folk == null or not folk.lacking(Villagers.SHIELD_COST).is_empty():
		return
	folk.pay(Villagers.SHIELD_COST, s.pos, "Shields")
	s.bare = false
	dress(_men.find(s), SHIELD_LOOK)
	selected_changed.emit(selected())


## How close `arm` must be for a blow at a foe with `foe` ("": no soldier) to
## land, and how close its man goes.
static func reach_of(arm: String, foe: String) -> float:
	return SPEAR_REACH if arm == "spear" and foe != "" else REACH


## How close he begins a blow (he steps in while winding up).
static func start_of(arm: String, foe: String) -> float:
	return START + (SPEAR_SOONER if arm == "spear" and foe != "" else 0.0)


static func room_of(arm: String, foe: String) -> float:
	return SPEAR_ROOM if arm == "spear" and foe != "" else FOE_ROOM


## How much of `by`'s blow (an archer's: his arrow) `target` feels: MIGHT, MATCH,
## his MELEE_ARMOR or RANGED_ARMOR.
static func factor(by: Object, target: Object) -> float:
	var foe := arm_of(target)
	if foe == "" or (target is Spearman and (target as Spearman).spared and arm_of(by) == ""):
		return 1.0 # (a story's own man: outlaws hurt him alike, whatever he carries)
	return float(MIGHT.get(arm_of(by), 1.0)) * float((MATCH.get(arm_of(by), {}) as Dictionary).get(foe, 1.0)) \
		* float((RANGED_ARMOR if arm_of(by) == "bow" else MELEE_ARMOR).get(foe, 1.0))


## A rival axeman's swing: every man of ours within `r` of him is hit.
func swept(o: Outlaws.Outlaw, r: float) -> void:
	for s: Spearman in _men.duplicate():
		if foot_of(s).distance_to(o.pos) <= r:
			hurt(s, o.damage, o.pos, o)


## A rival archer's arrow (`o`'s, loosed at `foe` from `from`), now at `at`
## (world): whether one of our shield-bearers catches it - he is the one hit.
func catch_arrow(at: Vector3, foe: Object, from: Vector2, o: Outlaws.Outlaw) -> bool:
	for s in _men:
		if s != foe and s.shield and not _asleep(s) and catches(s.sprite.position, at):
			hurt(s, o.damage, from, o)
			return true
	return false


## Whether an arrow at `at` passes a shield-bearer standing at `feet` near
## and low enough to be caught.
static func catches(feet: Vector3, at: Vector3) -> bool:
	return Vector2(at.x - feet.x, at.z - feet.z).length() <= CATCH_NEAR and at.y - feet.y <= CATCH_HIGH


## An arrow stops in a shield-bearer's shield (our man's or a rival's, his
## figure `motion` at `at`), flying along map direction `dir`: splinters, no blood.
func _stops(motion: FightMotion, at: Vector3, dir: Vector2) -> void:
	motion.block(dir, get_viewport().get_camera_3d())
	fx.splinters(at, dir)
	struck.emit("put", _ground(at))


## A spearman dies, knocked down along `dir`, and lies there a while
## (FightFx.fall; whoever he guarded goes unguarded by him; those
## guarding him stand watch).
func _die(s: Spearman, dir := Vector2.RIGHT) -> void:
	var i := _men.find(s)
	if i < 0:
		return
	for n: Node in [s.bar, s.flame, s.light, s.zz, s.load]:
		if n:
			n.queue_free()
	s.sprite.texture = (_looks.get(s.look, [_sheet]) as Array)[0] # (no torch)
	s.sprite.offset = Vector2(-_fw * 0.5, -_feet)
	fx.fall(s.sprite, _lie_row * FRAMES, dir)
	_men.remove_at(i)
	_sel.erase(s)
	selected_changed.emit(selected()) # (indices after him moved down)
	if is_instance_valid(s.folk):
		s.folk.unhouse_guard(s)


## A soldier leaves for good (Guests: off to another's war, home): he is gone
## from here; who calls has his figure walk off.
func send_off(s: Spearman) -> void:
	var i := _men.find(s)
	if i < 0:
		return
	for n: Node in [s.sprite, s.bar, s.flame, s.light]:
		if n:
			n.queue_free()
	_men.remove_at(i)
	_sel.erase(s)
	selected_changed.emit(selected())
	if is_instance_valid(s.folk):
		s.folk.unhouse_guard(s)


# ---------------------------------------------------------------------------
# Down, not dead: Harl, Odo, Neskon (is_character) - see SPARED_HEALTH
# ---------------------------------------------------------------------------

## s goes down where he stands (from up on a rock: at its foot), out of
## everything, no longer selected. What he guarded, and work a story gave
## him, wait for him.
func _go_down(s: Spearman) -> void:
	if s.perch != null:
		var foot := foot_of(s)
		s.perch = null
		s.leaving = false
		_place(s, paths.walkable_position(foot) if paths else foot)
	s.health = 0.0
	s.down = true
	s.carried = false
	s.mending = false
	s.prey = null
	s.hunted = false
	s.firm = false
	s.hit_by = null
	s.trailing = false
	s.moving = false
	s.goal = Vector2.INF
	s.charge_last = Vector2.INF
	_carry(s, "")
	_stand(s)
	if _sel.has(s):
		_sel.erase(s)
		selected_changed.emit(selected())


## Lying there; once laid down by the lord he mends till he can get up.
func _lie(s: Spearman, delta: float) -> void:
	s.moving = false
	if s.carried:
		return
	s.tend_in -= delta
	if s.tend_in <= 0.0:
		s.tend_in = 0.4
		_find_tenders(s)
	if is_instance_valid(s.folk) and s.folk.treated(s): # (a healer bends over him, wherever he lies)
		s.health += s.folk.with_herbs(DOWN_REGEN * delta)
	elif s.mending:
		s.health += DOWN_REGEN * delta
	elif not s.tenders.is_empty():
		s.health += s.max_health * UP_AT / TEND_SECS * delta
	if s.health >= s.max_health * UP_AT:
		_come_to(s)


## Who looks after the unconscious `s`: soldiers standing with nothing to do,
## idle villagers and the lord at a halt, within TEND_REACH, the nearest first.
func _find_tenders(s: Spearman) -> void:
	for o in s.tenders:
		if o is Spearman and o.tends == s:
			o.tends = null
	var near: Array[Object] = []
	var at := {}
	for o in _men:
		if o != s and not o.down and o.state == St.GUARD and not o.moving and o.prey == null and o.perch == null \
				and o.task.is_empty() and not o.ride.is_valid() and o.pos.distance_to(s.pos) <= TEND_REACH:
			near.append(o)
			at[o] = o.pos
	var land := get_parent() as Land
	if land:
		for vg in land.folks():
			for i in (vg.villager_count() if vg else 0):
				var w := vg.worker(i)
				if w.idle and w.state == Villagers.St.WAIT and w.sprite.visible and w.pos.distance_to(s.pos) <= TEND_REACH:
					near.append(w)
					at[w] = w.pos
	var lord := outlaws.player if outlaws else null
	if lord != null and is_instance_valid(lord) and lord.health > 0.0 and not lord.is_moving() \
			and not lord.is_striking() and lord.map_position().distance_to(s.pos) <= TEND_REACH:
		near.append(lord)
		at[lord] = lord.map_position()
	near.sort_custom(func(a: Object, b: Object) -> bool:
		return (at[a] as Vector2).distance_to(s.pos) < (at[b] as Vector2).distance_to(s.pos))
	s.tenders = near
	for o in near:
		if o is Spearman:
			o.tends = s


## Looking after someone unconscious just now, and the first of them to: he
## bends over him.
func _bends_over(s: Spearman) -> bool:
	if s.tends == null or not s.tends.down or s.tends.mending:
		return false
	for o in s.tends.tenders:
		if o is Spearman:
			return o == s
	return false


## On his feet again: back to whom he guarded.
func _come_to(s: Spearman) -> void:
	if s == _ward:
		_ward_had = false
		_ward = null
		if is_instance_valid(_bearer) and s.carried:
			_bearer.carry_person(null)
	s.down = false
	s.carried = false
	s.mending = false
	for o in s.tenders:
		if o is Spearman and o.tends == s:
			o.tends = null
	s.tenders = []
	s.sprite.visible = true
	s.health = maxf(s.health, s.max_health * UP_AT)
	s.rest_t = 0.0
	came_to.emit(_men.find(s))


## The lord's errand (carry_back): whom he fetches, whether he has him up,
## where he takes him, and his orders as this errand gave them.
var _bearer: PlayerRider
var _ward: Spearman
var _ward_had := false
var _ward_goal := Vector2.INF
var _bearer_orders := 0


## Lies unconscious, waiting for the lord (a right click: carry_back).
func is_down(index: int) -> bool:
	var s := man(index)
	return s != null and s.down and not s.carried and not s.mending


## Sends `lord` to carry the unconscious man `index` back, as
## Villagers.carry_home does a villager: over to him, up across the horse's
## back, and to the nearest burning fire. Any other order on the way ends it:
## he is laid down where they are. False if he is not down.
func carry_back(index: int, lord: PlayerRider) -> bool:
	if not is_down(index) or lord == null:
		return false
	_end_carry()
	_bearer = lord
	_ward = man(index)
	var away := lord.map_position() - _ward.pos
	lord.walk_to(_ward.pos + (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * Villagers.LORD_STAND)
	_bearer_orders = lord.walk_orders
	return true


func _carry_errand() -> void:
	var s := _ward
	if s == null:
		return
	if not is_instance_valid(_bearer) or not _men.has(s) or _bearer.walk_orders != _bearer_orders:
		_end_carry()
		return
	var here := _bearer.map_position()
	var reach := Villagers.LORD_REACH
	if not _ward_had:
		if here.distance_to(s.pos) <= reach:
			if not _bearer.carries_person(): # (a villager he had up is laid down first)
				_take_up(s)
		elif not _bearer.is_moving():
			_end_carry() # (he could not get to him)
		return
	if here.distance_to(s.pos) > reach * 3.0:
		_end_carry() # (the lord fell: he lies where they were)
		return
	_place(s, here)
	var left := here.distance_to(_ward_goal)
	if left <= reach or (not _bearer.is_moving() and left <= reach * 2.5):
		_end_carry()
		_place(s, _ward_goal)
		s.mending = true
	elif not _bearer.is_moving():
		_end_carry()


## Up across the horse's back, and off to the nearest fire - or, with none
## burning anywhere he knows of, he stays and looks after him (_find_tenders).
func _take_up(s: Spearman) -> void:
	var fire := fire_near(s.pos)
	if not fire.is_finite():
		_ward = null
		return
	s.carried = true
	s.sprite.visible = false
	_ward_had = true
	_bearer.carry_person((_looks.get(s.look, [_sheet]) as Array)[0], s.sprite.hframes, s.sprite.vframes, _lie_row * FRAMES)
	var off := s.pos - fire
	_ward_goal = fire + (off.normalized() if off.length() > 0.01 else Vector2.RIGHT) * BY_FIRE
	if paths:
		_ward_goal = paths.walkable_position(_ward_goal)
	_bearer.walk_to(_ward_goal)
	_bearer_orders = _bearer.walk_orders


## The errand ends: one the lord has up is laid down where they are.
func _end_carry() -> void:
	var s := _ward
	var had := _ward_had
	_ward = null
	_ward_had = false
	if not had:
		return
	if is_instance_valid(_bearer):
		_bearer.carry_person(null)
	if s != null:
		s.carried = false
		s.sprite.visible = true


## The burning fire nearest `at` (map position; INF: none): a village's, a
## campfire, the Last Watch's - not a burning ruin, nor one the lord has not
## found yet (the fog of war).
func fire_near(at: Vector2) -> Vector2:
	var land := get_parent() as Land
	var fog := land.fog_of_war()
	var ruins := []
	if villagers and villagers.village:
		ruins = villagers.village.ruins.map(func(r: Dictionary) -> Variant: return r.get("fire"))
	var best := Vector2.INF
	for f: Node3D in land.find_children("*", "CentralFire", true, false) + land.find_children("*", "WatchFire", true, false):
		if ruins.has(f) or not f.is_visible_in_tree() or f.is_queued_for_deletion() \
				or (f is WatchFire and not (f as WatchFire).lit) or (f is CentralFire and (f as CentralFire)._glow < 0.3):
			continue
		var p := Vector2(f.global_position.x, f.global_position.z)
		if fog and fog.enabled and not fog.explored(p):
			continue
		if p.distance_to(at) < best.distance_to(at) or not best.is_finite():
			best = p
	return best


func _heal(s: Spearman, delta: float) -> void:
	if is_instance_valid(s.folk) and s.folk.hungry:
		# Hungry (Villagers.HUNGER_PER_DAY): no healing, weaker by the hour -
		# but never starved to death (HUNGER_FLOOR).
		if s.health > s.max_health * HUNGER_FLOOR:
			s.health = maxf(s.health - s.folk.hunger_step, s.max_health * HUNGER_FLOOR)
		return
	if s.health < s.max_health:
		var warm := gen.cells[gen.cell_at(s.pos)].heat != FireHeat.Level.COLD
		var step := delta * (REGEN_WARM if warm else REGEN)
		# (A healer at it, with herbs: a fire near or not.)
		if is_instance_valid(s.folk) and s.folk.treated(s):
			step = s.folk.with_herbs(delta * REGEN_WARM)
		s.health = minf(s.max_health, s.health + step)


func _update_bar(s: Spearman, cam: Camera3D) -> void:
	s.bar.visible = cam != null and s.health < s.max_health and s.sprite.visible
	if not s.bar.visible:
		return
	s.bar.texture = Villagers.health_bar_texture(s.health, s.max_health)
	var lift := _lie_h + 2.0 if _asleep(s) or s.down else BAR_LIFT_PX
	s.bar.position = s.sprite.position + CameraController.upright(cam) * lift * CameraController.SPRITE_PIXEL


## Torches burn: dark enough, and the village has wood to spare for them
## (Villagers.torches_lit: builds first).
func _torch_on(s: Spearman) -> bool:
	return not s.down and night > Villagers.TORCH_ON and (not is_instance_valid(s.folk) or s.folk.torches_lit)


## At night: the torch sheet, and flame + light at the stick's tip (in
## billboard space, following the sprite's pixels and its flip).
func _update_torch(s: Spearman, cam: Camera3D) -> void:
	var lit := _torch_on(s)
	var own: Array = _looks.get(s.look, [_sheet, _sheet_torch, _tips])
	s.sprite.texture = own[1] if lit else own[0]
	s.flame.emitting = lit
	s.flame.visible = lit
	s.light.visible = lit
	if not lit or cam == null:
		return
	var tip: Vector2i = own[2][s.sprite.frame]
	var px := CameraController.SPRITE_PIXEL
	var x := tip.x + 0.5 - _fw * 0.5
	if s.sprite.flip_h:
		x = -x
	var y := float(_fh - _feet - tip.y) - 0.5
	var b := cam.global_basis
	var p := s.sprite.position + b.x * x * px + b.y * y * px + b.z * 0.08
	s.flame.position = p + (CameraController.upright(cam) - b.y) * y * px
	s.light.position = p + Vector3(0, 0.2, 0)
	s.light.light_energy = lerpf(0.6, 1.6, clampf((night - Villagers.TORCH_ON) / 0.5, 0.0, 1.0))


# ---------------------------------------------------------------------------
# Selection and details
# ---------------------------------------------------------------------------

## The spearman under a ray (world space; `up`: the camera's up), nearest to
## the camera, or -1.
func pick(origin: Vector3, dir: Vector3, up: Vector3) -> int:
	var px := CameraController.SPRITE_PIXEL
	var best := -1
	var best_t := INF
	for i in _men.size():
		var c := _men[i].sprite.position + up * (BODY_PX * px)
		var t := (c - origin).dot(dir)
		var off := (c - origin) - dir * t
		if absf(off.dot(up)) < CELL.y * 0.6 * px and (off - up * off.dot(up)).length() < CELL.x * 0.5 * px \
				and t < best_t:
			best = i
			best_t = t
	return best


## Selects only spearman `index` (-1: none).
func select(index: int) -> void:
	select_many([index] if man(index) else [])


## Whom picking `s` picks: him, or all at the ram or trebuchet he is at.
func with_crew(s: Spearman) -> Array:
	return s.haul.men if s.haul != null else [s]


## Selects the ram or trebuchet `r`: all who are at it, nobody else.
func select_crew(r: Object) -> void:
	_sel.assign(r.men)
	selected_changed.emit(selected())


## Selects these spearmen (indices); with `add` on top of those selected.
func select_many(indices: Array, add := false) -> void:
	var before := _sel.duplicate()
	if not add:
		_sel.clear()
	for i: int in indices:
		var s := man(i)
		if s == null:
			continue
		for m: Spearman in with_crew(s):
			if not _sel.has(m):
				_sel.append(m)
	if _sel != before:
		selected_changed.emit(selected())


## The indices of every man who carries `arm`, `first` before the rest (the
## details panel shows him).
func of_arm(arm: String, first: Spearman = null) -> Array[int]:
	var out: Array[int] = []
	for i in _men.size():
		if _men[i].arm == arm and _men[i] != first and _men[i].haul == null and not not_ours.has(_men[i]):
			out.append(i)
	if first != null and _men.has(first):
		out.push_front(_men.find(first))
	return out


## Shift+click: spearman `index` joins the selection, or leaves it.
func toggle(index: int) -> void:
	var s := man(index)
	if s == null:
		return
	var gone := _sel.has(s)
	for m: Spearman in with_crew(s):
		_sel.erase(m)
		if not gone:
			_sel.append(m)
	selected_changed.emit(selected())


## The first selected spearman (the one the details panel shows), or -1.
func selected() -> int:
	return _men.find(_sel[0]) if not _sel.is_empty() else -1


## Every selected spearman's index.
func selection() -> Array[int]:
	var out: Array[int] = []
	for s in _sel:
		out.append(_men.find(s))
	return out


func is_selected(index: int) -> bool:
	var s := man(index)
	return s != null and _sel.has(s)


func _update_marker(cam: Camera3D) -> void:
	# (A ram or a trebuchet is outlined itself: MapControls.)
	var picked := _sel.filter(func(s: Spearman) -> bool: return s.haul == null)
	for k in _markers.size():
		_markers[k].visible = k < picked.size() and cam != null
	if cam == null:
		return
	var bob := roundf(sin(Time.get_ticks_msec() * 0.006))
	for k in picked.size():
		if k >= _markers.size():
			var m := Villagers.selection_marker()
			add_child(m)
			_markers.append(m)
		var s: Spearman = picked[k]
		var lift := BAR_LIFT_PX + Villagers.BAR_H + 2.0 if s.bar.visible else CELL.y + 4.0
		_markers[k].visible = true
		_markers[k].position = s.sprite.position + CameraController.upright(cam) * (lift + bob) * CameraController.SPRITE_PIXEL


static var _badges: Array[ImageTexture] = []

## The badge for `nights` fought: a chevron for each, gold, on empty slots up
## to VETERAN_NIGHTS - all three: a veteran.
static func badge_texture(nights: int) -> Texture2D:
	if _badges.is_empty():
		var v := [[2, 0], [1, 1], [3, 1], [0, 2], [4, 2]] # (one chevron, in a 5 x 3 cell)
		for n in VETERAN_NIGHTS + 1:
			var img := Image.create(BADGE_W, BADGE_H, false, Image.FORMAT_RGBA8)
			for k in VETERAN_NIGHTS:
				for p: Array in v:
					for dx in [-1, 0, 1]:
						for dy in [-1, 0, 1]:
							img.set_pixel(k * BADGE_STEP + 1 + p[0] + dx, 1 + p[1] + dy, UIPalette.INK)
			for k in VETERAN_NIGHTS:
				for p: Array in v:
					img.set_pixel(k * BADGE_STEP + 1 + p[0], 1 + p[1], UIPalette.GOLD if k < n else UIPalette.SLOT)
			_badges.append(ImageTexture.create_from_image(img))
	return _badges[clampi(nights, 0, VETERAN_NIGHTS)]


## How battle-proven he is, in words (the badge's tooltip).
static func badge_words(nights: int) -> String:
	if nights >= VETERAN_NIGHTS:
		return "Veteran: fought on %d nights. He can train men of his arm at a training camp." % nights
	return "Fought on %d of %d nights. A veteran can train men of his arm at a training camp." % [nights, VETERAN_NIGHTS]


## Name, title and what he is doing, for the HUD (NpcDetails).
func describe(index: int) -> Dictionary:
	var s := man(index)
	if s == null:
		return {}
	if s.haul != null: # (the ram or trebuchet is what is selected)
		return trebuchets.card(s.haul) if s.haul is Trebuchets.Thrower else rams.card(s.haul)
	var text := ""
	if s.down:
		text = "The lord is carrying him back." if s.carried \
			else "Laid down to rest. He will be up again soon." if s.mending \
			else _tended_line(s) if not s.tenders.is_empty() \
			else "Unconscious. Someone must stay by him for a day - or the lord carries him to a fire, where he is up sooner. Right-click him."
	elif s.state in [St.CHASE, St.STAB] and s.prey is Outlaws.Outlaw:
		text = "Fighting an outlaw!"
	elif s.work != null and (s.prey is Work or s.prey == null):
		text = "Breaking down %s." % ("a palisade" if s.work.building == null or s.work.through.is_finite() else "a building")
	elif s.state in [St.CHASE, St.STAB]:
		text = "Shooting at a monster!" if s.archer else "Going for a diving monster with his %s!" % {"shield": "sword", "axe": "axe"}.get(s.arm, "spear")
	elif s.task_tag == SoldierBuilders.TAG and not s.task.is_empty():
		text = "Building where you told him to."
	elif _camp_trainer(s):
		if not _training(s):
			text = "On his way to the training camp, to train %s." % ARM_PLURAL.get(s.arm, "men")
		elif _recruits_at(s):
			text = "Training the archers: showing them the shot." if s.archer \
				else "Training the recruits: showing them the thrust."
		else:
			text = "At the training camp, waiting for recruits."
	elif _charge_pos(s.charge) == null:
		text = "Standing watch. Right-click a building or someone for him to guard, or a monster nest to attack."
	elif s.charge is Nests.Nest:
		text = "Shooting at the monster nest!" if s.archer else "Hacking at the monster nest with his %s!" % ("axe" if s.axe else "sword") if s.arm == "shield" or s.axe else "Poking the monster nest with his spear!"
	elif s.charge is HUGE_ROCK and not _asleep(s):
		text = ("Keeping watch from the %s: he sees%s farther up there." % [s.charge.title, " and shoots" if s.archer else ""]) if on_top(s) \
			else "Climbing the %s." % s.charge.title if s.perch != null \
			else "On his way to the %s." % s.charge.title if s.state == St.WALK else "Guarding the %s from its foot." % s.charge.title
	elif _asleep(s):
		text = "Asleep at his post - up the moment he is needed."
	elif is_camp(s.charge) and not _teaches(s):
		text = "Guarding the training camp. Only veterans teach there: men who fought on %d nights." % VETERAN_NIGHTS
	elif is_camp(s.charge):
		text = "At the training camp. Every dummy has its trainer."
	elif _wounded(s):
		text = "Badly hurt: keeping close to %s, out of the fight." % _charge_name(s.charge)
	else:
		text = "Keeping close to %s." % _charge_name(s.charge) if not (s.charge is Post) \
			else ("On his way where you sent him." if s.firm else "Holding his ground here.")
	var title := {"bow": "Archer", "shield": "Shield-bearer", "axe": "Axeman"}.get(s.arm, "Spearman") as String
	if s.veteran:
		title = "Veteran " + title.to_lower()
	if s.bare:
		text += " His shield is gone: at a training camp he takes a new one%s." % ("" if s.folk == null or s.folk.lacking(Villagers.SHIELD_COST).is_empty() else " (none in store: a carpenter makes them)")
	var job := title + " · right-click to assign (Shift: all)"
	if _sel.size() > 1 and _sel.has(s):
		job = title + " · %d selected · right-click to assign" % _sel.size()
	if s.down:
		job = title + " · unconscious"
	elif s.veteran and not is_camp(s.charge) and not (s.charge is Nests.Nest) and s.state == St.GUARD:
		text += " Right-click a training camp: he trains %s there." % ARM_PLURAL.get(s.arm, "men")
	return {"name": s.name, "job": job, "text": text, "badge": s.nights}


## "Odo looks after him. Up again in about half a day."
func _tended_line(s: Spearman) -> String:
	var first: Object = s.tenders[0]
	var who: String = "The lord" if first is PlayerRider else String(first.name) if String(first.name) != "" else "A soldier"
	if s.tenders.size() > 1:
		who += " and %s" % ("another" if s.tenders.size() == 2 else "others")
	var left := 1.0 - s.health / (s.max_health * UP_AT)
	return "%s %s after him. Up again in %s." % [who, "looks" if s.tenders.size() == 1 else "look",
		"about a day" if left > 0.85 else "less than a day" if left > 0.6 else "about half a day" if left > 0.35 else "a few hours" if left > 0.1 else "a moment"]


func _charge_name(t: Object) -> String:
	if t is PlacedBuilding:
		return "the " + (t as PlacedBuilding).display_name()
	if t is Spearman:
		return (t as Spearman).name
	if t is Villagers.Worker:
		return (t as Villagers.Worker).name
	if t is Nests.Nest:
		return "the monster nest"
	if t is HUGE_ROCK:
		return "the " + (t as HUGE_ROCK).title
	if t is Post:
		return "his post"
	if t.has_meta("charge_name"):
		return t.get_meta("charge_name")
	return "you"


func _new_name() -> String:
	var pool: Array = Villagers.NAMES.filter(func(n: String) -> bool:
		return not _men.any(func(o: Spearman) -> bool: return o.name == n))
	if pool.is_empty():
		pool = Villagers.NAMES
	return pool[_rng.randi() % pool.size()]


# ---------------------------------------------------------------------------
# Sprites
# ---------------------------------------------------------------------------

## Man `index` in a look of his own (LOOK % look: a story's named man), from
## now on - his sheets built once for all who wear it.
func dress(index: int, look: String) -> void:
	var body := LOOK % (SHIELD_LOOK if look == BARE_LOOK else look)
	if index < 0 or index >= _men.size() or not ResourceLoader.exists(body):
		return
	_draw_look(look, body, String(LOOK_ARMS.get(look, _men[index].arm)))
	var s := _men[index]
	s.look = look
	s.sprite.texture = _looks[look][0]


## `s` has a weapon of `arm` from now on, and starts over with it: no veteran of
## it, and not its first man either (Guests: the widow's).
func give_arm(s: Spearman, arm: String) -> void:
	var i := _men.find(s)
	if i < 0 or s.arm == arm:
		return
	s.health *= float(HEALTH.get(arm, MAX_HEALTH)) / s.max_health
	s.max_health = float(HEALTH.get(arm, MAX_HEALTH))
	s.arm = arm
	s.bare = false
	s.dents = 0
	s.nights = 0
	s.fought_on = -1
	s.came_armed = true
	dress(i, {"shield": SHIELD_LOOK, "axe": AXE_LOOK, "bow": ARCHER_LOOK}[arm])


## An "act" step's (work()) frame that lies flat on the ground.
func flat_frame() -> int:
	return (_lie_row - _bend_row) * FRAMES


func _draw_look(look: String, body: String, arm: String) -> void:
	if _looks.has(look):
		return
	var keep := [_sheet, _sheet_torch, _tips]
	_tips = []
	_make_sheet(body, arm)
	_looks[look] = [_sheet, _sheet_torch, _tips]
	_sheet = keep[0]
	_sheet_torch = keep[1]
	_tips = keep[2]


## What a man of `arm` looks like who is not (yet) one of ours (Guests), in
## dusty colours (FRIEND):
## {sheet, rows, lie (its row), walk (the row he walks and stands in: a shield
## on his back), offset, lie_h}.
func arm_look(arm: String) -> Dictionary:
	var look: String = {"shield": SHIELD_LOOK, "axe": AXE_LOOK, "bow": ARCHER_LOOK}.get(arm, "")
	if look != "":
		_draw_look(look, LOOK % look, arm)
	var key := "friend_" + arm
	if not _looks.has(key):
		var ours: Texture2D = _looks[look][0] if look != "" else _sheet
		_looks[key] = [ImageTexture.create_from_image(_recoloured(ours.get_image(), FRIEND)), null, []]
	return {"sheet": _looks[key][0], "rows": _climb_row + 1, "lie": _lie_row, "bend": _bend_row,
		"walk": _march_row if arm == "shield" else ROW_WALK, "offset": Vector2(-_fw * 0.5, -_feet), "lie_h": _lie_h}


## The soldiers' faces on the selection cards (PlayerPortrait) and in talks,
## one per culture - the arm shows only as an icon laid over it (the user,
## 2026-12-21): the reed folk (trained from the folk: reed hat, plain tunic)
## and the lord's own (a look of their own: Harl, Odo; or one he started
## with: steel cap, navy). Shape and dress tell the culture, colour the side
## (the user: "color for team / faction"): reed folk not his to order
## (not_ours) in a dusty kin of his colours, his own in his.
const REEDFOLK_FACE := preload("res://sprites/characters/portraits/reedfolk.png")
const REEDFOLK_FRIEND_FACE := preload("res://sprites/characters/portraits/reedfolk_friend.png")
const MILITARY_FACE := preload("res://sprites/characters/portraits/military.png")
## A character's own face (kind_of), without his weapon as the soldiers'.
const UNIQUE_FACE := "res://sprites/characters/portraits/%s_face.png"
const MILITARY := "military"
const REEDFOLK := "reedfolk"


## Man `index`'s card face: his side's (REEDFOLK_FACE, MILITARY_FACE).
func card_face(index: int) -> Texture2D:
	if index < 0 or index >= _men.size():
		return REEDFOLK_FACE
	return face_of(_men[index])


## One with a name and look of his own (Harl, Odo, Neskon): never dies.
func is_character(s: Spearman) -> bool:
	return kind_of(s) not in [MILITARY, REEDFOLK]


## Who `s` is on the cards and in talks: a character of his own (dress():
## "harl", "odo", "neskon" - never shown as one of the soldiers, the user,
## 2026-12-22), else his culture: MILITARY (the empire's), REEDFOLK.
func kind_of(s: Spearman) -> String:
	if s.look != "" and not LOOK_ARMS.has(s.look): # (an arm's look is anyone's)
		return s.look
	return MILITARY if s.companion else REEDFOLK


## Spearman `s`'s face (card_face): a character's own (UNIQUE_FACE), else
## his culture's, in his side's colours.
func face_of(s: Spearman) -> Texture2D:
	var kind := kind_of(s)
	if kind == MILITARY:
		return MILITARY_FACE
	if kind != REEDFOLK:
		for path: String in [UNIQUE_FACE % kind, LOOK_PORTRAIT % kind]:
			if ResourceLoader.exists(path):
				return load(path) as Texture2D
		return MILITARY_FACE
	return REEDFOLK_FRIEND_FACE if not_ours.has(s) else REEDFOLK_FACE


## His talk face, asked each time (LevelTalk.portrait): it turns to his
## colours once he is the lord's to order.
func talk_face(s: Spearman) -> Callable:
	return func() -> Texture2D: return face_of(s) if is_instance_valid(self) else REEDFOLK_FACE


## Man `index`'s face in talks: the same as on his card (card_face - the
## user, 2026-12-21: "Same faces in talks").
func portrait(index: int) -> Texture2D:
	return card_face(index)


## A spearman's walk (`body`: SHEET or a LOOK, row ROW_WALK) with his spear
## upright in his front hand, as he carries it, on SHEET's cells - not
## outlined: a figure's art on a hand-built level (LevelFigure, cell CELL).
static func carrying(body: Texture2D) -> Texture2D:
	var npc := Villagers.rgba(body)
	var art := Villagers.rgba(load(SPEAR))
	var pose := _spear_pose(art.get_region(Rect2i(0, 0, SPEAR_PX, SPEAR_PX)))
	var img := Image.create_empty(FRAMES * CELL.x, CELL.y, false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		var o := Vector2i(f * CELL.x, 0)
		img.blend_rect(pose.img, Rect2i(0, 0, SPEAR_PX, SPEAR_PX), o + WALK_HAND[f] - pose.grip)
		img.blend_rect(npc, Rect2i(f * CELL.x, ROW_WALK * CELL.y, CELL.x, CELL.y), o)
	return ImageTexture.create_from_image(img)


## Builds the sheet: row 0 walking (spear upright), then one stab row per
## aim (wind-up with the lowering spear, the thrust at that aim). Each frame
## is a body frame with the spear held at the hand (behind the figure), on a
## canvas that fits every frame (figure centered), outlined like the villagers.
## (`sheet`: another body drawn in SHEET's cells, hands where its are - a
## look's, dress().)
## (`arm`: "shield": a sword for the spear, the shield before him, _give_shield;
## "axe": a two-handed axe for it, _give_axe;
## "bow": a bow for the spear - raised, nocked, drawn and loosed at each aim;
## all else, and the layout, the same.)
## (`rival`: in the rivals' cloth, RIVAL.)
func _make_sheet(sheet := SHEET, arm := "spear", rival := false) -> void:
	var npc := Villagers.rgba(load(sheet))
	if rival:
		npc = _recoloured(npc)
	var art := Villagers.rgba(load(SPEAR))
	var stab_row := ROW_STAB if npc.get_height() >= (ROW_STAB + 1) * CELL.y else ROW_WALK
	var poses: Array[Dictionary] = []
	for i in art.get_width() / SPEAR_PX:
		poses.append(_spear_pose(art.get_region(Rect2i(i * SPEAR_PX, 0, SPEAR_PX, SPEAR_PX))))
	# Thrust aims: the lowered poses, then those mirrored downward.
	var aims: Array[Dictionary] = []
	for i in range(1, poses.size()):
		aims.append(poses[i])
	for i in range(1, poses.size()):
		if absf(poses[i].angle) > 1.0:
			aims.append(_mirrored(poses[i]))
	_aims = PackedFloat32Array()
	# (A look's own body - a taller head - has its arms looked for where
	# the spearmen's are: _arms' `ref`.)
	var ref: Image = Villagers.rgba(load(SHEET)) if sheet != SHEET else null
	# Sheet cells: [source row, source frame, hand, spear pose].
	var rows: Array = []
	var walk: Array = []
	for f in FRAMES:
		walk.append([ROW_WALK, f, WALK_HAND[f], poses[0]])
	rows.append(walk)
	for aim in aims:
		_aims.append(aim.angle)
		var row: Array = []
		for f in FRAMES:
			var pose: Dictionary = aim if f == FRAMES - 1 else poses[mini(WINDUP[f], poses.size() - 1)]
			row.append([stab_row, f, STAB_HAND[f], pose])
		rows.append(row)
	# Last, the work poses: the body's bend row, the spear set aside.
	var bend_row := Villagers.ROW_PUT if npc.get_height() >= (Villagers.ROW_PUT + 1) * CELL.y else ROW_WALK
	var no_spear := {"img": null, "grip": Vector2i.ZERO, "angle": 0.0}
	var bend: Array = []
	for f in FRAMES:
		bend.append([bend_row, f, Vector2i.ZERO, no_spear])
	_bend_row = rows.size()
	rows.append(bend)
	_march_row = rows.size()
	rows.append(walk.duplicate(true))
	# Canvas: the room every arm needs, the body centered, 1 px for the outline.
	# (Room too for him lying, his torch planted at his head, and his spear
	# laid before him: 2 rows below the feet.)
	var lo := ROOM_LO
	var hi := ROOM_HI
	if arm == "bow":
		_give_bow(rows, stab_row)
		poses = [_war_bow(0.0)]
		(poses[0].img as Image).rotate_90(COUNTERCLOCKWISE) # (laid flat, the string down)
	elif arm in ["shield", "sword"]: # ("sword": his shield gone)
		_give_shield(rows)
		poses = [_sword_pose(0.0)]
	elif arm == "axe":
		_give_axe(rows)
		poses = [_axe_pose(0.0)]
	else:
		_give_spear(rows)
		poses = [_long_spear(0.0)]
	var shield := _shield_image(rival) if arm == "shield" else null
	if shield == null: # (his hands free: a ram's bearer)
		for f in FRAMES:
			rows[_march_row][f] = [ROW_WALK, f, Vector2i.ZERO, no_spear]
	else:
		for f in FRAMES: # (his hands free, the sword sheathed under it)
			rows[_march_row][f] = [ROW_WALK, f, Vector2i.ZERO, no_spear, SLUNG_AT + Vector2i(0, f % 2)]
	var slung := _slung_image(rival)
	var half := maxi(maxi(CELL.x / 2 - lo.x, hi.x - CELL.x / 2) + 1, CELL.y / 2 + 3)
	_fw = half * 2
	_fh = maxi(hi.y, CELL.y + 2) - lo.y + 2
	var body := Vector2i(half - CELL.x / 2, 1 - lo.y)
	_feet = _fh - (body.y + CELL.y)
	_lie_row = rows.size()
	_climb_row = _lie_row + 1
	var img := Image.create_empty(FRAMES * _fw, (rows.size() + 2) * _fh, false, Image.FORMAT_RGBA8)
	var torch := img.duplicate() as Image
	_tips.clear()
	for r in rows.size():
		for f in FRAMES:
			var c: Array = rows[r][f]
			var o := Vector2i(f * _fw, r * _fh) + body
			# The spear behind the figure: past the hand it shows, its butt
			# end disappears behind the body.
			var pose: Dictionary = c[3]
			for im: Image in [img, torch]:
				if arm == "bow" and c[0] != bend_row:
					_put_quiver(im, npc, c[0], c[1], o)
				if pose.img != null and not pose.has("front"):
					_put_arm(im, pose, o + c[2])
				if shield != null and r == _march_row:
					im.blend_rect(slung, Rect2i(Vector2i.ZERO, slung.get_size()), o + c[4])
				im.blend_rect(npc, Rect2i(c[1] * CELL.x, c[0] * CELL.y, CELL.x, CELL.y), o)
				if pose.img != null and pose.has("front"): # (the hand over it)
					_put_arm(im, pose, o + c[2])
					im.set_pixelv(o + c[2] + (pose.front as Vector2i), npc.get_pixel(c[1] * CELL.x + c[2].x, c[0] * CELL.y + c[2].y))
				if shield != null and c.size() > 4 and r != _march_row:
					im.blend_rect(shield, Rect2i(Vector2i.ZERO, SHIELD_PX), o + c[4])
			# Torch: a stick held up in the back hand (as the villagers do:
			# behind the middle of the widest row, the arms).
			var arms := _arms(npc, c[0], c[1], ref)
			var at := o + Vector2i(arms.x - 3, arms.y)
			for dy in STICK_PX:
				torch.set_pixel(at.x, at.y - dy, STICK)
			_tips.append(at - Vector2i(f * _fw, r * _fh) - Vector2i(0, STICK_PX))
	_lay_row(npc, poses, img, torch, sheet, rival, shield)
	_climb_frames(npc, img, torch, body, arm, shield)
	_sheet = ImageTexture.create_from_image(Villagers.outlined(img, _fw, _fh))
	_sheet_torch = ImageTexture.create_from_image(Villagers.outlined(torch, _fw, _fh))


## `img` in the rivals' cloth (RIVAL), or other colours for ours.
static func _recoloured(img: Image, to := RIVAL) -> Image:
	var out := img.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			var key := c.to_html(false)
			if c.a > 0.5 and to.has(key):
				out.set_pixel(x, y, Color(String(to[key])))
	return out


## The rivals' soldiers (Outlaws.spawn_troop), drawn as our men are, in
## their own cloth: by `arm`. [texture, rows, lying row, frame
## width, frame height, the bar's lift, pixels below the feet, bend row, march row,
## the sheet with a torch, its tips].
func rival_sheet(arm: String) -> Array:
	var key := "rival_" + arm
	if not _looks.has(key):
		var keep := [_sheet, _sheet_torch, _tips]
		_tips = []
		_make_sheet({"bow": LOOK % ARCHER_LOOK, "shield": LOOK % SHIELD_LOOK, "sword": LOOK % SHIELD_LOOK, "axe": LOOK % AXE_LOOK}.get(arm, SHEET), arm, true)
		_looks[key] = [_sheet, _sheet_torch, _tips]
		_sheet = keep[0]
		_sheet_torch = keep[1]
		_tips = keep[2]
	return [_looks[key][0], _climb_row + 1, _lie_row, _fw, _fh, BAR_LIFT_PX, _feet, _bend_row, _march_row,
		_looks[key][1], _looks[key][2]]


## The sheet row whose thrust points nearest to `target` (world) from
## someone standing at `at`.
func aim_row(at: Vector3, target: Vector3, cam: Camera3D) -> int:
	var d := target - (at + cam.global_basis.y * BODY_PX * CameraController.SPRITE_PIXEL)
	var angle := rad_to_deg(atan2(d.dot(cam.global_basis.y), absf(d.dot(cam.global_basis.x))))
	var best := 0
	for i in _aims.size():
		if absf(_aims[i] - angle) < absf(_aims[best] - angle):
			best = i
	return best + 1


## A weapon's pose with its grip at `hand`.
static func _put_arm(im: Image, pose: Dictionary, hand: Vector2i) -> void:
	var img: Image = pose.img
	im.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), hand - (pose.grip as Vector2i))


## An archer's quiver on his back, its feathers over his shoulder: just
## behind body frame (`row`, `frame`), whose cell has its corner at `o`.
static func _put_quiver(im: Image, npc: Image, row: int, frame: int, o: Vector2i) -> void:
	var back := CELL.x
	for y in range(4, 9):
		for x in CELL.x:
			if npc.get_pixel(frame * CELL.x + x, row * CELL.y + y).a > 0.5:
				back = mini(back, x)
				break
	var at := o + Vector2i(back - 1, 0)
	for i in 5:
		im.set_pixelv(at + Vector2i(0, 9 - i), QUIVER)
		im.set_pixelv(at + Vector2i(1, 9 - i), QUIVER_SHADE)
	for p: Vector2i in [Vector2i(-1, 3), Vector2i(0, 4), Vector2i(1, 3), Vector2i(0, 2)]:
		im.set_pixelv(at + p, AXE_EDGE)


## The long spear in a sheet's rows: slanted before him, lowered, thrust.
func _give_spear(rows: Array) -> void:
	for f in FRAMES:
		rows[0][f][3] = _long_spear(SPEAR_CARRY, 5, 6)
	for r in _aims.size():
		for f in FRAMES:
			rows[r + 1][f][3] = _long_spear(float(rows[r + 1][f][3].angle))


## A long spear, `angle` degrees above level: `back` px of shaft behind the
## hand, `fore` before it, then the leaf of its head.
static func _long_spear(angle: float, back := 4, fore := 7) -> Dictionary:
	var img := Image.create_empty(ARM_PX, ARM_PX, false, Image.FORMAT_RGBA8)
	var d := Vector2.from_angle(-deg_to_rad(angle))
	d /= maxf(absf(d.x), absf(d.y))
	var beside := Vector2(1, 0) if absf(d.y) > absf(d.x) else Vector2(0, 1)
	for i in range(-back, fore + 1):
		img.set_pixelv(ARM_MID + Vector2i((d * i).round()), AXE_SHAFT)
	for i in range(fore + 1, fore + 4):
		img.set_pixelv(ARM_MID + Vector2i((d * i).round()), AXE_EDGE)
	for i in range(fore + 1, fore + 3):
		img.set_pixelv(ARM_MID + Vector2i((d * i + beside).round()), AXE_IRON)
	return {"img": img, "grip": ARM_MID, "angle": angle}


## How far above level (degrees) the thrust of sheet row `row` (aim_row) goes.
func aim_angle(row: int) -> float:
	return _aims[clampi(row - 1, 0, _aims.size() - 1)]


## The bow in a sheet's rows (_make_sheet's cells) for the spear: carried
## upright in the walk row, an arrow on the string; in each aim's row held low, raised with an arrow
## nocked, drawn, loosed - the arm out from the second on.
func _give_bow(rows: Array, stab_row: int) -> void:
	for f in FRAMES:
		rows[0][f][3] = _war_bow(0.0, 0, true)
	for r in _aims.size():
		for f in FRAMES:
			var pose := _war_bow(0.0, 0, true) if f == 0 else _war_bow(_aims[r], [0, 1, 3, 0][f], f < FRAMES - 1)
			var k := 0 if f == 0 else FRAMES - 1
			rows[r + 1][f] = [stab_row, k, STAB_HAND[k], pose]


## The sword and the shield in a sheet's rows: the shield before him, the
## sword upright; in each aim's row raised behind him, then brought down
## over the shield's rim, which he draws aside for the blow.
func _give_shield(rows: Array) -> void:
	for f in FRAMES:
		rows[0][f][3] = _sword_pose(100.0)
		rows[0][f].append(SHIELD_AT + Vector2i(0, f % 2))
	for r in _aims.size():
		for f in FRAMES:
			var c: Array = rows[r + 1][f]
			c[3] = _sword_pose([100.0, 115.0, 130.0, clampf(_aims[r], -40.0, 40.0)][f])
			c.append(SHIELD_AT + [Vector2i.ZERO, Vector2i(1, 0), Vector2i(1, 0), Vector2i(-2, 1)][f])


## The axe in a sheet's rows: upright by his face, swung back behind
## him, then round at the height of his waist (the rest of the swing:
## FightMotion.spin, FightFx.swing).
func _give_axe(rows: Array) -> void:
	for f in FRAMES:
		rows[0][f][3] = _axe_pose(90.0)
		rows[0][f][3].front = Vector2i(1, 0)
	for r in _aims.size():
		for f in FRAMES:
			rows[r + 1][f][3] = _axe_pose([125.0, 150.0, 180.0, clampf(_aims[r], -12.0, 12.0)][f])


## A sword as a spear pose (_spear_pose), `angle` degrees above level.
static func _sword_pose(angle: float) -> Dictionary:
	var img := Image.create_empty(SPEAR_PX, SPEAR_PX, false, Image.FORMAT_RGBA8)
	var d := Vector2.from_angle(-deg_to_rad(angle))
	var grip := (Vector2.ONE * (SPEAR_PX / 2) - d * 2.0).round()
	var put := func(p: Vector2, c: Color) -> void:
		var q := Vector2i(p.round())
		if Rect2i(0, 0, SPEAR_PX, SPEAR_PX).has_point(q):
			img.set_pixelv(q, c)
	put.call(grip - d, AXE_IRON)
	put.call(grip, AXE_SHAFT)
	for i in range(1, 8):
		put.call(grip + d * i, AXE_EDGE)
	for k in [-1.0, 1.0]:
		put.call(grip + d + d.orthogonal() * k, AXE_IRON)
	return {"img": img, "grip": Vector2i(grip), "angle": angle}


## The axe (AXE_ART) as a spear pose (_spear_pose), `angle` degrees above
## level: turned about the hand, its edge leading as it comes over and down.
static func _axe_pose(angle: float) -> Dictionary:
	var img := Image.create_empty(ARM_PX, ARM_PX, false, Image.FORMAT_RGBA8)
	var turn := deg_to_rad(90.0 - angle)
	var ink := {"H": AXE_SHAFT, "I": AXE_IRON, "E": AXE_EDGE}
	for y in ARM_PX:
		for x in ARM_PX:
			var p := Vector2i(Vector2(Vector2i(x, y) - ARM_MID).rotated(-turn).round())
			# (Upright he holds it a pixel before his hand: his face stays clear.)
			var at := Vector2i(p.x - (1 if angle == 90.0 else 0), p.y + AXE_HAND)
			if at.y >= 0 and at.y < AXE_ART.size() and at.x >= 0 and at.x < (AXE_ART[at.y] as String).length():
				var c := (AXE_ART[at.y] as String)[at.x]
				if ink.has(c):
					img.set_pixel(x, y, ink[c])
	return {"img": img, "grip": ARM_MID, "angle": angle}


## The shield, SHIELD_PX: an iron rim, the clan's two colours on the boards
## (`rival`: theirs), a bright boss.
static func _shield_image(rival: bool) -> Image:
	var img := Image.create_empty(SHIELD_PX.x, SHIELD_PX.y, false, Image.FORMAT_RGBA8)
	for y in SHIELD_PX.y:
		for x in SHIELD_PX.x:
			var side := x == 0 or x == SHIELD_PX.x - 1
			var end := y == 0 or y == SHIELD_PX.y - 1
			if side and end:
				continue
			var c := "5c5e6e" if side or end else ("b8296d" if x < SHIELD_PX.x / 2 else "842178")
			img.set_pixel(x, y, Color(c))
	for p: Vector2i in [Vector2i(2, 4), Vector2i(3, 4), Vector2i(2, 5), Vector2i(3, 5)]:
		img.set_pixelv(p, Color("ccd0dc" if p.y == 4 else "8a8c9a"))
	return _recoloured(img) if rival else img


## The shield slung on his back: lying across it behind him, in shadow (the
## user, 2026-12-23), its boss lit from above.
static func _slung_image(rival: bool) -> Image:
	var img := _shield_image(rival)
	img.rotate_90(CLOCKWISE)
	for x in [4, 5]:
		img.set_pixel(x, 2, Color("a09aa4" if rival else "ccd0dc"))
		img.set_pixel(x, 3, Color("6a6470" if rival else "8a8c9a"))
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				img.set_pixel(x, y, Color(String(SLUNG_SHADES[c.to_html(false)])))
	return img


## The big bow as a spear pose (_spear_pose), aimed `angle` degrees above
## level, the string drawn `pull` px back; drawn over him, his hand on it.
## It leans no farther than BOW_LEAN (steeper it lay across his face), each
## row pushed sideways, not turned: its limbs stay thin.
static func _war_bow(angle: float, pull := 0, nocked := false) -> Dictionary:
	var img := Image.create_empty(ARM_PX, ARM_PX, false, Image.FORMAT_RGBA8)
	var lean := tan(deg_to_rad(clampf(angle, -BOW_LEAN, BOW_LEAN)))
	var put := func(x: float, y: float, c: Color) -> void:
		img.set_pixelv(ARM_MID + Vector2i(roundi(x + y * lean) + 2, roundi(y)), c)
	for y in range(-BOW_HALF, BOW_HALF + 1):
		var t := absf(y) / BOW_HALF
		var belly := roundf(3.0 * (1.0 - t * t))
		if belly > 0.0 and y != 0:
			put.call(belly - 3.0, y, AXE_SHAFT)
		put.call(belly - 2.0, y, BOW_LIMB if t < 0.8 else AXE_SHAFT)
	for y in range(-BOW_HALF + 1, BOW_HALF):
		put.call(-2.0 - roundf(pull * (1.0 - absf(y) / BOW_HALF)), y, AXE_EDGE)
	if nocked:
		for x in range(-2 - pull, 5):
			img.set_pixelv(ARM_MID + Vector2i(x + 2, roundi(-x * lean)), QUIVER_SHADE if x < 3 else AXE_EDGE)
	return {"img": img, "grip": ARM_MID, "angle": angle, "front": Vector2i(2, 0)}


## The row at rest (_lie_row, every frame alike): his sleeping pose
## (Villagers.sleep_art: on his back, head to the right, a knee up) on the
## feet's line, centered across - else walk frame Villagers.SLEEP_FRAME
## turned on its side; his spear (its flattest pose) laid on the ground
## before him; in `torch` the stick planted upright at his head.
func _lay_row(npc: Image, poses: Array[Dictionary], img: Image, torch: Image, sheet := SHEET, rival := false,
		shield: Image = null) -> void:
	var lie: Image = Villagers.sleep_art(sheet)
	if lie != null and rival:
		lie = _recoloured(lie)
	var low := 0
	if lie == null:
		lie = Image.create_empty(CELL.y, CELL.x, false, Image.FORMAT_RGBA8)
		low = -1
		var high := CELL.x
		for y in CELL.y:
			for x in CELL.x:
				var c := npc.get_pixel(Villagers.SLEEP_FRAME * CELL.x + x, ROW_WALK * CELL.y + y)
				if c.a > 0.5:
					lie.set_pixel(CELL.y - 1 - y, x, c)
					high = mini(high, x)
					low = maxi(low, x)
		lie = lie.get_region(Rect2i(0, high, CELL.y, maxi(1, low - high + 1)))
	_lie_h = lie.get_height()
	var flat: Dictionary = poses[0]
	for p: Dictionary in poses:
		if absf(float(p.angle)) < absf(float(flat.angle)):
			flat = p
	var floor_y := _fh - _feet - 1
	var x0 := (_fw - lie.get_width()) / 2
	for f in FRAMES:
		var o := Vector2i(f * _fw, _lie_row * _fh)
		for im: Image in [img, torch]:
			im.blend_rect(lie, Rect2i(Vector2i.ZERO, lie.get_size()), o + Vector2i(x0, floor_y + 1 - _lie_h))
			# The spear: its shaft's row on the ground, 2 rows before him.
			var spear: Image = flat.img
			var used := spear.get_used_rect()
			im.blend_rect(spear, used, o + Vector2i((_fw - used.size.x) / 2, floor_y + 2 - used.size.y / 2))
			if shield != null:
				# His shield laid over his legs, flat.
				var flat_shield := shield.duplicate() as Image
				flat_shield.rotate_90(CLOCKWISE)
				flat_shield.resize(SHIELD_PX.y, 4, Image.INTERPOLATE_NEAREST)
				im.blend_rect(flat_shield, Rect2i(0, 0, SHIELD_PX.y, 4), o + Vector2i(x0 - 2, floor_y - 2))
		var at := o + Vector2i(x0 + lie.get_width() + 1, floor_y)
		for dy in STICK_PX + 2:
			torch.set_pixel(at.x, at.y - dy, STICK)
		_tips.append(at - o - Vector2i(0, STICK_PX + 2))


## The climbing row (_climb_row): seen from behind, hand over hand up a rope
## before his middle (column 6 of CELL), what he carries slung on his back.
## Drawn out of his walk's first frame: its head from behind (no face), its
## cloth. In `torch` the stick is stuck in his belt. `body`: CELL's corner.
func _climb_frames(npc: Image, img: Image, torch: Image, body: Vector2i, arm: String, shield: Image) -> void:
	const MID := 6
	var at := func(x: int, y: int) -> Color: return npc.get_pixel(x, ROW_WALK * CELL.y + y)
	var top := 0
	while top < 5 and (at.call(MID, top) as Color).a < 0.5:
		top += 1
	var cloth: Color = at.call(MID, 6)
	var shade: Color = at.call(8, 6)
	var coat: Color = at.call(8, 7)
	var skin: Color = at.call(9, 8)
	var legs: Color = at.call(7, 10)
	var boot: Color = at.call(4, 11)
	var back := Image.create_empty(CELL.x + 1, CELL.y, false, Image.FORMAT_RGBA8)
	for x in CELL.x: # (the hat's top as it is, a feather too)
		back.set_pixel(x, top, at.call(x, top))
	for y in range(top + 1, 5):
		for x in [5, 6, 7]:
			back.set_pixel(x, y, at.call(4, y))
		for x in 4:
			back.set_pixel(x, y, at.call(x, y))
	var neck: Color = at.call(4, 5)
	back.set_pixel(MID, 5, neck if neck.a > 0.5 else at.call(5, 5))
	for x in range(4, 9):
		back.set_pixel(x, 6, cloth if x < 8 else shade)
		for y in [7, 8]:
			back.set_pixel(x, y, coat if x in [4, 8] else (cloth if x < 7 else shade))
		back.set_pixel(x, 9, coat)
	# One side's arm and leg: [sleeve, hand, leg, boot], the other mirrored -
	# reaching up (its leg stretched), between, pulled down (its knee up).
	var limbs := [
		[[[3, 6], [3, 5], [3, 4], [3, 3], [4, 2], [4, 1]], [5, 0], [[5, 10], [5, 11]], [5, 12]],
		[[[3, 6], [2, 5], [3, 4], [3, 3]], [4, 2], [[4, 10], [5, 11]], [5, 12]],
		[[[3, 7], [2, 6], [2, 5]], [3, 4], [[4, 10], [3, 10]], [4, 11]]]
	for f in FRAMES:
		var one := back.duplicate() as Image
		for side in 2:
			var l: Array = limbs[[0, 1, 2, 1][(f + side * 2) % FRAMES]]
			var put := func(p: Array, c: Color) -> void:
				one.set_pixel(p[0] if side == 0 else 2 * MID - int(p[0]), p[1], c)
			for p: Array in l[0]:
				put.call(p, cloth if side == 0 else shade)
			put.call(l[1], skin)
			for p: Array in l[2]:
				put.call(p, legs)
			put.call(l[3], boot)
		var o := Vector2i(f * _fw, _climb_row * _fh) + body
		for im: Image in [img, torch]:
			im.blend_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), o)
			if shield != null:
				var small := shield.duplicate() as Image
				small.resize(5, 7, Image.INTERPOLATE_NEAREST)
				im.blend_rect(small, Rect2i(0, 0, 5, 7), o + Vector2i(4, 4))
			else:
				_sling(im, o, arm)
		var tip := o + Vector2i(10, 9)
		for dy in STICK_PX:
			torch.set_pixel(tip.x, tip.y - dy, STICK)
		_tips.append(tip - Vector2i(f * _fw, _climb_row * _fh) - Vector2i(0, STICK_PX))


## A spear, an axe or a bow slung across the back of a climbing man whose
## CELL has its corner at `o`.
static func _sling(im: Image, o: Vector2i, arm: String) -> void:
	var dots := []
	match arm:
		"axe": # (head down by his hip, the edge out)
			for i in 6:
				dots.append([4 + i / 2, 5 + i, AXE_SHAFT])
			for y in 3:
				dots.append([8, 9 + y, AXE_IRON])
				dots.append([9, 9 + y, AXE_EDGE])
			dots.append([7, 10, AXE_IRON])
			dots.append([7, 11, AXE_SHAFT])
		"sword": # (point up over his shoulder)
			for i in range(0, 8):
				dots.append([4 + i / 2, 9 - i, AXE_SHAFT if i == 0 else AXE_IRON if i == 1 else AXE_EDGE])
		"bow": # (over one shoulder, the string across his chest)
			for p: Array in [[8, 4], [8, 5], [8, 6], [7, 7], [7, 8], [6, 9], [5, 10], [4, 10], [3, 10]]:
				dots.append([p[0], p[1], Villagers.TOOL_WOOD])
			for p: Array in [[7, 5], [6, 6], [5, 7], [4, 8], [3, 9]]:
				dots.append([p[0], p[1], Villagers.BOW_STRING])
		_: # (point up over his shoulder)
			for i in range(0, 13):
				dots.append([4 + i / 2, 10 - i, SLUNG_SHAFT if i < 10 else AXE_EDGE])
	for d: Array in dots:
		var p := o + Vector2i(d[0], d[1])
		if Rect2i(Vector2i.ZERO, im.get_size()).has_point(p):
			im.set_pixelv(p, d[2])


## The arms in a body frame: (middle x, y) of its widest row of pixels
## among the top Villagers.SPEC_ARMS rows of the figure (the shoulders, not
## a hand swung low). With `ref` (SHEET's art: `npc` a look's, a taller
## head or not) those rows start where ref's figure does.
static func _arms(npc: Image, row: int, frame: int, ref: Image = null) -> Vector2i:
	var best := Vector2i(CELL.x / 2, 7)
	var widest := 0
	var top := -1
	if ref:
		for y in CELL.y:
			if top < 0 and not FigureSheet._empty(ref, Rect2i(frame * CELL.x, row * CELL.y + y, CELL.x, 1)):
				top = y
	for y in CELL.y:
		if top >= 0 and y >= top + Villagers.SPEC_ARMS:
			break
		var lo := CELL.x
		var hi := -1
		for x in CELL.x:
			if npc.get_pixel(frame * CELL.x + x, row * CELL.y + y).a > 0.5:
				lo = mini(lo, x)
				hi = maxi(hi, x)
		if hi >= 0 and top < 0:
			top = y
		if hi - lo + 1 > widest:
			widest = hi - lo + 1
			best = Vector2i((lo + hi) / 2, y)
	return best


## A spear frame: its butt (the lowest-left pixel; the art points up and
## right), its grip GRIP along the shaft from there, its angle above level.
static func _spear_pose(img: Image) -> Dictionary:
	var px: Array[Vector2i] = []
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				px.append(Vector2i(x, y))
	if px.is_empty():
		return {"img": img, "grip": Vector2i(SPEAR_PX / 2, SPEAR_PX / 2), "angle": 0.0}
	var butt := px[0]
	var tip := px[0]
	for p in px:
		if p.y - p.x > butt.y - butt.x:
			butt = p
		if p.x - p.y > tip.x - tip.y:
			tip = p
	px.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a - butt).length() < Vector2(b - butt).length())
	var d := tip - butt
	return {"img": img, "grip": px[roundi(GRIP * (px.size() - 1))], "angle": rad_to_deg(atan2(-d.y, d.x))}


## A spear pose mirrored top to bottom (pointing down and right).
static func _mirrored(pose: Dictionary) -> Dictionary:
	var img := (pose.img as Image).duplicate() as Image
	img.flip_y()
	var g: Vector2i = pose.grip
	return {"img": img, "grip": Vector2i(g.x, SPEAR_PX - 1 - g.y), "angle": -float(pose.angle)}


func _make_sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = _sheet
	s.hframes = FRAMES
	s.vframes = _climb_row + 1
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-_fw * 0.5, -_feet)
	s.modulate = Villagers.SPEC_LIGHT # (the lord's colours in the units' light)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	Villagers.lit(s)
	s.add_child(Villagers.blob_shadow(0.7))
	return s
