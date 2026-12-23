class_name GuestSpot
extends RefCounted
## Ein Ort, an dem ein Gast bleiben kann. Wer Möbel in einen Waggon stellt, meldet die Plätze
## über Stage.guest_spots an. Die Plätze der Spieltische trägt WagonGuests selbst ein.
## Alle Orte in Koordinaten des Innenraums.

enum Kind { GAME, SIT, STAND }

var kind := Kind.SIT
var back := false  ## im zweiten Waggon
var place := Vector3.ZERO  ## Sitz oder Standort auf dem Boden
var turn := 0.0  ## Blickrichtung in Grad, 0 = zur Kamera
var look := Vector3.INF  ## worauf man schaut, etwa die Tischmitte
var ledge := Vector2.ZERO  ## Tischkante, siehe Figure.ledge
var group := -1  ## Nummer des Tischs, wer dieselbe hat, sitzt zusammen
var way: Array[Vector3] = []  ## Umweg vom Gang bis hierher, meist leer

var table: GuestTable  ## nur an Spieltischen
var number := 0  ## Platz am Spieltisch
var stool := true  ## man sitzt, statt zu stehen
var user: Figure  ## wer hier ist oder gerade hierher geht


## Aus einem Eintrag mit denselben Namen: kind, back, place, turn, look, ledge, group.
static func from(data: Dictionary) -> GuestSpot:
	var spot := GuestSpot.new()
	for key: StringName in [&"kind", &"back", &"place", &"turn", &"look", &"ledge", &"group"]:
		if not data.has(key):
			continue
		var value: Variant = data[key]
		if key == &"kind" and (value is String or value is StringName):
			value = Kind[String(value).to_upper()]
		spot.set(key, value)
	spot.stool = spot.kind != Kind.STAND
	return spot


static func sit(in_back: bool, at: Vector3, facing: float, looks_at: Vector3, table_group := -1, edge := Vector2.ZERO) -> GuestSpot:
	var spot := GuestSpot.new()
	spot.back = in_back
	spot.place = at
	spot.turn = facing
	spot.look = looks_at
	spot.group = table_group
	spot.ledge = edge
	return spot


static func stand(in_back: bool, at: Vector3, facing: float, looks_at: Vector3, table_group := -1, edge := Vector2.ZERO) -> GuestSpot:
	var spot := sit(in_back, at, facing, looks_at, table_group, edge)
	spot.kind = Kind.STAND
	spot.stool = false
	return spot


func is_free() -> bool:
	return not is_instance_valid(user)
