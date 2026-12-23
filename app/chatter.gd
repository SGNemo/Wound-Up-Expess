class_name Chatter
extends RefCounted
## Gespräche an einem Tisch: ab und zu reden zwei Nachbarn, höchstens ein Paar zugleich.

var neighbours: Array[Vector2i] = []  ## Plätze, die nah genug für ein Gespräch sind
var is_idle := func(_seat: int) -> bool: return true  ## hat dieser Platz gerade Zeit zum Reden?

var _pair := Vector2i(-1, -1)  ## wer sich gerade unterhält
var _pair_until := 0.0
var _next_pair := randf_range(2.0, 12.0)
var _speaker := 0
var _speaks_until := 0.0


func is_chatting(seat: int) -> bool:
	return _pair.x == seat or _pair.y == seat


## players: ein Eintrag je Platz, null = niemand da.
func mingle(clock: float, players: Array[Figure]) -> void:
	if _pair.x < 0:
		if clock < _next_pair or neighbours.is_empty():
			return
		_next_pair = clock + randf_range(2.0, 6.0)
		var pair: Vector2i = neighbours.pick_random()
		var one := players[pair.x]
		var two := players[pair.y]
		if one == null or two == null or not one.is_settled() or not two.is_settled():
			return
		if one.is_acting() or two.is_acting() or not is_idle.call(pair.x) or not is_idle.call(pair.y):
			return
		if randf() > 0.6 * one.chattiness() * two.chattiness():
			return
		_pair = pair
		_pair_until = clock + randf_range(7.0, 16.0)
		_speaker = randi() % 2
		_speaks_until = clock + randf_range(2.0, 4.5)
	var talkers: Array[Figure] = [players[_pair.x], players[_pair.y]]
	if clock >= _pair_until or null in talkers:
		_pair = Vector2i(-1, -1)
		_next_pair = clock + randf_range(8.0, 26.0)
		return
	if clock >= _speaks_until:
		var listener := talkers[1 - _speaker]
		if not listener.is_acting() and randf() < 0.45:
			listener.perform([&"laugh", &"nod", &"shrug"].pick_random())
		if randf() < 0.12 and not talkers[0].is_acting() and not talkers[1].is_acting():
			for talker in talkers:
				talker.perform(&"toast")
		_speaker = 1 - _speaker
		_speaks_until = clock + randf_range(1.6, 4.5)
	for i in 2:
		talkers[i].chat(talkers[1 - i].face(), i == _speaker)
