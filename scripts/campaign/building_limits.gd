extends RefCounted
## What the campaign holds back of the buildings, and until when - here and
## nowhere else (the user, 2026-12-27: "All buildings for all maps by default.
## The campaign limits which we show at what point though!"). A map without a
## chapter's story (Sandbox, Aremol, the free play of a chapter's map) has all
## of them from the start; a chapter's too, but for those listed below.
##
## Per chapter (Campaign.CHAPTERS' ids): building -> the point of its story it
## shows from (the level's limit_reached), or NEVER in this chapter. Until then
## no menu lists it; once it shows, a note says so (Zones._watch_limits).
## ARMS: all but spears and tools - bows, shields, battle-axes and the weapon
## smithy. "town_house": a hut's upgrade; "sawing": a woodcamp's.

const NEVER := ""
const ARMS := "arms"

const LIMITS := {
	# Only what its story needs: no mason, nobody who teaches an arm.
	&"chapter_1": {
		"quarry": NEVER,
		"palisade": NEVER,
		"stone_wall": NEVER,
		"stone_tower": NEVER,
		"lookout": NEVER,
		"ox_station": NEVER,
		"charcoal": NEVER,
		"ropewalk": NEVER,
		"town_house": NEVER,
		"sawing": NEVER,
		"sawmill": NEVER,
		ARMS: NEVER,
	},
	# Points: "home" (the old tower is his), "refuge", "quarry" (that place is).
	&"splintered_bog": {
		"stone_wall": "quarry",
		"ox_station": "quarry",
		"charcoal": NEVER, # (no charburner in the story yet: battle-axes take peat)
		"ropewalk": NEVER, # (nor a ropemaker: boats take reed instead)
		# (Tried out in the free game first; the user, 2026-12-27: "We use the
		# sandbox mode as base before we continue with the campaign".)
		"town_house": NEVER,
		"sawing": NEVER,
		"sawmill": NEVER,
	},
}
## Goods only one building makes: out of play while it is held back.
const GOODS := {"quarry": ["stone"], "charcoal": ["coal"], "ropewalk": ["rope", "nets"]}
