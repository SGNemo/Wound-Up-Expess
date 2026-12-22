class_name AtticRegion
extends Region
## Dachboden: drei Rundstrecken mit je drei Halten, jede 20 Minuten.
## Krähe, Schwein und Ziege wollen Automaten, Fuchs und Eule lieber Kurvenroulette.
## Wer wo wartet, macht den Unterschied zwischen den Strecken.
## Alle Zahlen und Namen sind Startwerte für die Testwoche.

const GAMBLERS := {&"crow": 5, &"pig": 5, &"goat": 5, &"fox": 1, &"owl": 1}
const MIXED := {&"crow": 2, &"pig": 2, &"goat": 2, &"fox": 3, &"owl": 3}
const NIGHT_OWLS := {&"crow": 1, &"pig": 1, &"goat": 1, &"fox": 8, &"owl": 9}


func _init() -> void:
	routes = [
		Route.new(&"stove", "Ofenrunde", [
			_stop("Reisekoffer", 6.4, 0, 390, 2, 4, GAMBLERS),
			_stop("Rostfass", 14.4, 30, 380, 2, 3, GAMBLERS),
			_stop("Alter Ofen", 23.0, 30, 370, 1, 2, GAMBLERS),
		]),
		Route.new(&"grand", "Große Runde", [
			_stop("Reisekoffer", 6.4, 0, 380, 2, 4, MIXED),
			_stop("Alter Ofen", 23.0, 30, 400, 1, 3, GAMBLERS),
			_stop("Dachluke", 33.9, 30, 360, 1, 3, NIGHT_OWLS),
		]),
		Route.new(&"moon", "Mondscheinrunde", [
			_stop("Reisekoffer", 6.4, 0, 370, 2, 4, NIGHT_OWLS),
			_stop("Dachluke", 33.9, 30, 400, 2, 3, NIGHT_OWLS),
			_stop("Flaschenecke", 37.0, 30, 370, 1, 2, NIGHT_OWLS),
		]),
	]
	guest_types = {
		&"crow": _gambler("Krähe"),
		&"pig": _gambler("Schwein"),
		&"goat": _gambler("Ziege"),
		&"fox": _roulette_fan("Fuchs"),
		&"owl": _roulette_fan("Eule"),
	}


static func _stop(name: String, track_position: float, dwell: int, leg: int, fewest: int, most: int, weights: Dictionary) -> Stop:
	return Stop.new({
		"name": name, "track_position": track_position, "dwell_seconds": dwell, "leg_seconds": leg,
		"guests_min": fewest, "guests_max": most, "guest_weights": weights,
	})


static func _gambler(name: String) -> GuestType:
	return GuestType.new({
		"name": name, "favorite": &"slot", "stake": 20, "round_seconds": 8.0,
		"purse": 600, "legs_happy": 3, "legs_bored": 1, "bored_pace": 0.15,
	})


## Roulette hat den kleineren Hausvorteil, dafür setzen die Gäste mehr.
static func _roulette_fan(name: String) -> GuestType:
	return GuestType.new({
		"name": name, "favorite": &"curve_roulette", "stake": 40, "round_seconds": 6.0,
		"purse": 900, "legs_happy": 3, "legs_bored": 1, "bored_pace": 0.15,
	})
