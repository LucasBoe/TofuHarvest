class_name FollowLesson
extends RefCounted
## Teaching Space: the camera back onto the player, locked on him (following
## him; it selects him too). How often he has used it, over the session: the
## hints that teach it (PlayerPortrait's line, FocusMarker's words) step back
## once he has LEARNED_AFTER times.

const LEARNED_AFTER := 3
## Several things may see the same press (the portrait, the pin): one use.
const SAME_USE_MS := 250

static var uses := 0
static var _last_ms := -100000


## The camera was brought back onto him by hand: Space, a click on his
## portrait or on the pin.
static func used() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_ms > SAME_USE_MS:
		uses += 1
	_last_ms = now


static func learned() -> bool:
	return uses >= LEARNED_AFTER
