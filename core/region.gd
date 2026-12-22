class_name Region
extends RefCounted
## Basis für eine Region: Halte, Strecke und Gäste. Reine Daten.

var stops: Array[Stop] = []  ## der erste ist Start und Ziel der Rundstrecke
var guest_types: Dictionary[StringName, GuestType] = {}


class Stop:
	extends RefCounted
	var name: String
	var dwell_seconds: int  ## Aufenthalt, am Start ohne Bedeutung
	var track_position: float  ## hier hält die Lok, Bogenlänge auf dem Gleis
	var leg_seconds: int  ## Fahrzeit bis zum nächsten Halt
	var guests_min: int
	var guests_max: int
	var guest_weights: Dictionary  ## Gastart -> Gewicht

	func _init(values: Dictionary) -> void:
		for key: String in values:
			set(key, values[key])


class GuestType:
	extends RefCounted
	var name: String
	var favorite: StringName  ## Lieblingsspiel
	var stake: int
	var round_seconds: float
	var purse: int  ## so viele Knöpfe bringt der Gast mit
	var legs_happy: int  ## bleibt so viele Abschnitte, wenn das Lieblingsspiel da ist
	var legs_bored: int  ## sonst
	var bored_pace: float  ## Spieltempo ohne Lieblingsspiel

	func _init(values: Dictionary) -> void:
		for key: String in values:
			set(key, values[key])
