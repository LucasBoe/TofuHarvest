class_name PackLesson
extends Node
## Chapter I (RoadHome): learning to load the horse and pay. Once someone
## has named a price (the smiths' master: Smiths.price - goods brought on
## the horse), it teaches the pack:
## the first time as a click tutorial (ClickGuide, lesson LESSON) - the
## storage that holds the good pulses ("[RMB] Ride here"), then, its list
## open, the good's row ("[LMB] Onto your horse", counting up) until the
## price is on the horse; the times after as the hint (a storage, then the
## good in its list). Once the price is on the horse, the hint says to ride
## to them: they are paid in the talk. Its hint is its own (StoryHud.hint,
## owner OWNER), and goes once they are paid. (Two waiting at once: the one
## whose goods are on the horse, else the first.) No storage keeps the good
## yet: the hint says to build one.

const LOAD := "[RMB] A storage [SEP] [LMB] %s in its list: onto your horse (%d/%d)"
const PAY := "[RMB] Ride to %s: pay him"
const NO_STORE := "%s is loaded from a storage: build one"
const OWNER := "pack"
## The click tutorial's steps.
const LESSON := "load"
const STEP_RIDE := "[RMB] Ride here"
const STEP_TAKE := "[LMB] Onto your horse (%d/%d)"
## Over a storage (m).
const STORE_LIFT := 1.5
## How often it looks (s).
const EVERY := 0.25

var story: RoadHome
var _wait := 0.0
## The click tutorial is showing.
var _teaching := false


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or story == null or not is_instance_valid(story.hud):
		return
	_wait = EVERY
	var want := _want()
	var talking := story.talk.active
	var text := "" if talking else _hint(want)
	if _teach(want):
		text = "" # (the steps instead)
	if story.hud.hint_of(OWNER) != text:
		story.hud.hint(text, OWNER)


## What is wanted now: {res, need, have, who}, empty while nobody waits for
## a price.
func _want() -> Dictionary:
	var payees: Array = []
	if story.smiths:
		payees.append([story.smiths.price(), story.smiths.payee()])
	var first := {}
	for p: Array in payees:
		var want: Dictionary = p[0]
		if want.is_empty():
			continue
		var res: String = want.keys()[0]
		var w := {"res": res, "need": int(want[res]), "have": int(story.level.player.cargo.get(res, 0)), "who": p[1]}
		if w.have > 0:
			return w # (their goods on the horse: theirs)
		if first.is_empty():
			first = w
	return first


## The hint for now ("" none).
func _hint(want: Dictionary) -> String:
	if want.is_empty():
		return ""
	if want.have >= want.need:
		return PAY % want.who
	if _store_for(want.res) == null:
		return NO_STORE % String(want.res).capitalize()
	return LOAD % [String(want.res).capitalize(), want.have, want.need]


## The click tutorial (the first time only): the storage, then the good's
## row in its list, until the price is on the horse. True while it shows
## (not while another lesson has the guide: the hint meanwhile).
func _teach(want: Dictionary) -> bool:
	var guide := story.guide
	if guide == null or ClickGuide.learned(LESSON):
		return false
	if want.is_empty() or want.have >= want.need:
		if _teaching:
			guide.release(LESSON)
			_teaching = false
			if not want.is_empty():
				ClickGuide.learn(LESSON) # (the price is on the horse)
		return false
	if not guide.take(LESSON):
		return false
	_teaching = true
	var res: String = want.res
	var visit := story.level.storage_visit
	var open := visit.open_storage()
	if open and int(story.level.storage.contents(open).get(res, 0)) > 0:
		guide.point_ui(STEP_TAKE % [want.have, want.need], func() -> Rect2: return visit.row_rect(res))
		return true
	var store := _store_for(res)
	if store == null or not is_instance_valid(store.node):
		guide.release(LESSON)
		_teaching = false
		return false # (no storage for it: the hint)
	guide.point(STEP_RIDE, store.node, STORE_LIFT)
	return true


## The storage to load `res` at: the nearest that holds some, else the
## nearest that keeps it (Storage.storage_for: it may fill meanwhile).
func _store_for(res: String) -> PlacedBuilding:
	var st := story.level.storage
	var me := story.level.player.map_position()
	var best: PlacedBuilding = null
	var best_d := INF
	for b: PlacedBuilding in st.storages():
		if int(st.contents(b).get(res, 0)) <= 0:
			continue
		var d := me.distance_to(Storage.door(b))
		if d < best_d:
			best_d = d
			best = b
	return best if best else st.storage_for(me, res)
