extends RefCounted
## Der sichtbare Stand der Fahrt. Der Gastgeber rechnet, alle anderen bekommen nur das hier.
## Die Ansicht liest es überall gleich, egal ob es aus dem eigenen Rechner kommt oder vom Netz.

const NUMBERS: Array[StringName] = [
	&"game", &"phase", &"time", &"till", &"rate", &"mood", &"way", &"speed", &"tilt", &"leg", &"seed",
	&"bet_side", &"stake", &"badger", &"ball_x", &"ball_y", &"ball_rest", &"dark", &"driver", &"piano_x", &"piano_v", &"piano",
	&"reels", &"wish_guest", &"bucket_x", &"bucket_z", &"offer_a", &"offer_b", &"offer_c", &"vote_a", &"vote_b", &"vote_c", &"perks",
	&"choose_rest", &"throws", &"wins", &"lost", &"foxes", &"broken", &"fallen", &"served", &"best_leg", &"bottles", &"total",
]
const FIGURE := 12  ## id, kind, x, y, z, heading, fall, side, load, item, offer, state

enum Thing { CHIP, BOTTLE }

var values: Dictionary[StringName, float] = {}
var figures := PackedFloat32Array()
var things := PackedByteArray()  ## je 14 Bytes: id, Art, Farbe, Ort, Drehung
var fires := PackedFloat32Array()  ## x, z, Größe


func _init() -> void:
	for key in NUMBERS:
		values[key] = 0.0


func pack() -> PackedByteArray:
	var numbers := PackedFloat32Array()
	for key in NUMBERS:
		numbers.append(values[key])
	return var_to_bytes([numbers, figures, things, fires])


## Leeres Ergebnis heißt: Das war kein Stand dieser Version.
static func unpack(bytes: PackedByteArray) -> RefCounted:
	var parts: Variant = bytes_to_var(bytes)
	if not (parts is Array and parts.size() == 4 and parts[0] is PackedFloat32Array and parts[1] is PackedFloat32Array and parts[2] is PackedByteArray and parts[3] is PackedFloat32Array):
		return null
	if parts[0].size() != NUMBERS.size() or parts[1].size() % FIGURE != 0 or parts[2].size() % 14 != 0 or parts[3].size() % 3 != 0:
		return null
	var state := new()
	for i in NUMBERS.size():
		state.values[NUMBERS[i]] = parts[0][i]
	state.figures = parts[1]
	state.things = parts[2]
	state.fires = parts[3]
	return state


func add_thing(id: int, kind: int, color: int, place: Vector3, turn: Quaternion) -> void:
	var at := things.size()
	things.resize(at + 14)
	things.encode_u16(at, id & 0xffff)
	things.encode_u8(at + 2, kind)
	things.encode_u8(at + 3, color)
	for i in 3:
		things.encode_half(at + 4 + i * 2, place[i])
	var parts: Array[float] = [turn.x, turn.y, turn.z, turn.w]
	for i in 4:
		things.encode_s8(at + 10 + i, roundi(parts[i] * 127.0))
