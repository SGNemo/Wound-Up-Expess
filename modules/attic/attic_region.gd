class_name AtticRegion
extends Region
## Dachboden: eine Rundstrecke mit drei Halten, zusammen 20 Minuten.
## Krähe, Schwein und Ziege wollen Automaten, Fuchs und Eule lieber Kurvenroulette.
## Alle Zahlen und Namen sind Startwerte für die Testwoche.


func _init() -> void:
	stops = [
		Stop.new({
			"name": "Reisekoffer", "track_position": 51.6, "leg_seconds": 380,
			"guests_min": 2, "guests_max": 4, "guest_weights": {&"crow": 2, &"pig": 2, &"goat": 2, &"fox": 1, &"owl": 1},
		}),
		Stop.new({
			"name": "Alter Ofen", "track_position": 139.3, "dwell_seconds": 30, "leg_seconds": 400,
			"guests_min": 1, "guests_max": 4, "guest_weights": {&"crow": 2, &"pig": 2, &"goat": 2, &"fox": 3, &"owl": 3},
		}),
		Stop.new({
			"name": "Dachluke", "track_position": 29.3, "dwell_seconds": 30, "leg_seconds": 360,
			"guests_min": 1, "guests_max": 3, "guest_weights": {&"crow": 1, &"pig": 1, &"goat": 1, &"fox": 4, &"owl": 5},
		}),
	]
	guest_types = {
		&"crow": _gambler("Krähe"),
		&"pig": _gambler("Schwein"),
		&"goat": _gambler("Ziege"),
		&"fox": _roulette_fan("Fuchs"),
		&"owl": _roulette_fan("Eule"),
	}


static func _gambler(name: String) -> GuestType:
	return GuestType.new({
		"name": name, "favorite": &"slot", "stake": 20, "round_seconds": 8.0,
		"purse": 600, "legs_happy": 3, "legs_bored": 1, "bored_pace": 0.4,
	})


static func _roulette_fan(name: String) -> GuestType:
	return GuestType.new({
		"name": name, "favorite": &"curve_roulette", "stake": 30, "round_seconds": 12.0,
		"purse": 800, "legs_happy": 3, "legs_bored": 1, "bored_pace": 0.4,
	})
