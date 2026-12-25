class_name NewsLine
extends RefCounted
## What is told to one other player and what comes from them (Net.tell): in
## order, nothing twice and nothing lost, over a line that loses packets. A row
## of bytes each way, counted from the start of the game. Every piece says
## where in the row its bytes belong and how much of the other's row has come;
## what the other side has not confirmed soon goes out again.
##
## (ENet's reliable messages would do the same, but it waits for an answer as
## long as the slowest answers so far let it expect, and looks at no other
## message before the oldest has waited that long. A machine making its map
## answers nobody: after that one lost message held up all news for 20 to 35 s.)
## Test: tools/tests/net_news.gd.

## Not confirmed after so long (ms): once more ...
const AGAIN := 100
## ... and after so many times without a word from there (it hangs, or sleeps)
## only so often, and only the first piece.
const TRIES := 10
const AGAIN_SILENT := 500
## Bytes in a piece (with everything around them they fit into one packet), and
## pieces at a time.
const PIECE := 1100
const PIECES := 24
## Pieces that came before their turn (one before them is late or lost): so
## many are kept.
const EARLY := 256
## No message is bigger than this. If one is, the program over there is broken,
## and nobody listens to it any more.
const TOO_BIG := 1 << 20

var broken := false
var _out := PackedByteArray() # told, not confirmed yet
var _out_at := 0 # where in the row _out begins
var _said := 0 # so much of _out has gone out, this time round
var _again_at := 0
var _tries := 0
var _in := PackedByteArray() # has come, but is no whole message yet
var _in_at := 0 # so much of their row has come, without gaps
var _early := {} # beyond a gap: where it belongs -> the bytes
var _answer := false # they are to be told so


func tell(message: PackedByteArray) -> void:
	if message.size() > TOO_BIG:
		push_error("NewsLine: a message of %d bytes is not sent" % message.size())
		return
	var size := PackedByteArray([0, 0, 0, 0])
	size.encode_u32(0, message.size())
	_out.append_array(size)
	_out.append_array(message)


## The pieces to send now, each [where its bytes belong, the bytes, how much of
## theirs has come]. Ask every frame.
func due(now: int) -> Array:
	if _said > 0 and now >= _again_at:
		_said = 0
		_tries += 1
	var silent := _tries >= TRIES
	if _said == 0:
		_again_at = now + (AGAIN_SILENT if silent else AGAIN)
	var till := mini(_out.size(), PIECE) if silent else _out.size()
	var pieces := []
	while _said < till and pieces.size() < PIECES:
		var bytes := _out.slice(_said, mini(_said + PIECE, till))
		pieces.append([_out_at + _said, bytes, _in_at])
		_said += bytes.size()
	if pieces.is_empty() and _answer:
		pieces.append([_out_at, PackedByteArray(), _in_at])
	_answer = false
	return pieces


## A piece has come; `confirmed`: how much of our row they have. The messages
## that are whole now, in order.
func hear(at: int, bytes: PackedByteArray, confirmed: int, now: int) -> Array[PackedByteArray]:
	var whole: Array[PackedByteArray] = []
	_tries = 0
	var more := confirmed - _out_at
	if more > 0 and more <= _out.size():
		_out = _out.slice(more)
		_out_at = confirmed
		_said = maxi(_said - more, 0)
		_again_at = now + AGAIN
	if bytes.is_empty() or bytes.size() > PIECE or broken:
		return whole
	_answer = true
	if at > _in_at:
		if _early.size() < EARLY:
			_early[at] = bytes
		return whole
	if not _take(at, bytes):
		return whole # (it has come before)
	var more_fits := not _early.is_empty()
	while more_fits:
		more_fits = false
		for k: int in _early.keys():
			if k <= _in_at:
				more_fits = _take(k, _early[k]) or more_fits
				_early.erase(k)
	var i := 0
	while _in.size() - i >= 4:
		var size := _in.decode_u32(i)
		if size > TOO_BIG:
			broken = true
			_in.clear()
			_early.clear()
			return whole
		if _in.size() - i - 4 < size:
			break
		whole.append(_in.slice(i + 4, i + 4 + size))
		i += 4 + size
	if i > 0:
		_in = _in.slice(i)
	return whole


## Adds what is new in a piece that begins at or before the end of what has
## come; false: nothing is.
func _take(at: int, bytes: PackedByteArray) -> bool:
	var known := _in_at - at
	if known >= bytes.size():
		return false
	_in.append_array(bytes.slice(known))
	_in_at += bytes.size() - known
	return true


## Nothing is on its way there any more.
func all_come() -> bool:
	return _out.is_empty()
