class_name Region
extends RefCounted
## Basis für eine Region: Strecken, Halte und Gäste. Reine Daten.

var routes: Array[Route] = []
var guest_types: Dictionary[StringName, GuestType] = {}


func route(id: StringName) -> Route:
	for candidate in routes:
		if candidate.id == id:
			return candidate
	return null


class Route:
	extends RefCounted
	var id: StringName
	var name: String
	var stops: Array[Stop] = []  ## der erste ist Start und Ziel der Rundstrecke
	var per_lap: int  ## so viele davon je Runde, danach wiederholen sie sich

	func _init(new_id: StringName, new_name: String, new_stops: Array[Stop], stops_per_lap: int) -> void:
		id = new_id
		name = new_name
		stops = new_stops
		per_lap = stops_per_lap


class Stop:
	extends RefCounted
	var name: String
	var dwell_seconds: int  ## Aufenthalt, am Start ohne Bedeutung
	var track_position: float  ## hier hält die Lok, Bogenlänge auf dem Gleis
	var leg_seconds: int  ## Fahrzeit bis zum nächsten Halt
	var guests_min: int  ## so viele warten auf einen Zug mit zwei Stellplätzen, mehr Plätze locken mehr an
	var guests_max: int
	var guest_weights: Dictionary:  ## Gastart -> Gewicht
		set(value):
			guest_weights = value
			pool.clear()
			for id: StringName in value:
				for i: int in value[id]:
					pool.append(id)
	var pool: Array[StringName] = []  ## jede Gastart so oft wie ihr Gewicht, zum schnellen Ziehen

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
	var tastes: Dictionary:  ## Ware -> Gewicht, siehe PantrySim.GOODS
		set(value):
			tastes = value
			taste_pool.clear()
			for good: StringName in value:
				for i: int in value[good]:
					taste_pool.append(good)
	var taste_pool: Array[StringName] = []

	func _init(values: Dictionary) -> void:
		for key: String in values:
			set(key, values[key])
