extends Node
## Dev (tools/tests/mp_outage.py, which cuts the line): how long the others'
## news stays away when the line is dead for a moment, right as the game begins
## and again 15 s later.
##   --outage-file=...  written by the host at each of the two moments
##   --no-settle        without Net's small messages before the start (SETTLE)
## At the end "OUT <slot> ...": how late the words of the other came (ms).

var args := Level.user_args()
var _began := 0
var _next := 0
var _cuts := 0
var _late := [] # [s after the start when sent, ms late]


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Net.settling = not args.has("no-settle")
	Net.go.connect(func() -> void:
		if _began == 0:
			_began = Time.get_ticks_msec()
			_cut())
	Net.told.connect(func(_slot: int, kind: StringName, d: Array) -> void:
		if kind == &"outage":
			_late.append([d[0], roundi((Time.get_unix_time_from_system() - float(d[1])) * 1000.0)]))


func _cut() -> void:
	_cuts += 1
	if Net.hosting():
		var f := FileAccess.open(str(args["outage-file"]), FileAccess.WRITE)
		f.store_string(str(_cuts))


func _process(_d: float) -> void:
	if _began == 0:
		return
	var t := (Time.get_ticks_msec() - _began) / 1000.0
	if _cuts == 1 and t > 15.0:
		_cut()
	if t < 25.0 and Time.get_ticks_msec() >= _next:
		_next = Time.get_ticks_msec() + 500
		Net.tell(&"outage", [t, Time.get_unix_time_from_system()])
	if t > 40.0:
		var first := _late.filter(func(l: Array) -> bool: return l[0] < 10.0).map(func(l: Array) -> int: return l[1])
		var then := _late.filter(func(l: Array) -> bool: return l[0] >= 14.0).map(func(l: Array) -> int: return l[1])
		print("OUT slot %d settle %s: words %d of 50; worst after the start %s ms, after the second cut %s ms" % [
			Net.my_slot, Net.settling, _late.size(), first.max(), then.max()])
		get_tree().quit()
