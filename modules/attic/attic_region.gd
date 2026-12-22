class_name AtticRegion
extends Region
## Dachboden: eine Rundstrecke mit drei Halten, zusammen 20 Minuten.
## Alle Zahlen und Namen sind Startwerte für die Testwoche.


func _init() -> void:
	stops = [
		Stop.new({
			"name": "Reisekoffer", "track_position": 5.6, "leg_seconds": 380,
			"guests_min": 2, "guests_max": 4, "guest_weights": {&"tin_soldier": 3, &"moth_lady": 1},
		}),
		Stop.new({
			"name": "Schaukelpferd", "track_position": 19.5, "dwell_seconds": 30, "leg_seconds": 400,
			"guests_min": 1, "guests_max": 4, "guest_weights": {&"tin_soldier": 1, &"moth_lady": 1},
		}),
		Stop.new({
			"name": "Dachluke", "track_position": 28.8, "dwell_seconds": 30, "leg_seconds": 360,
			"guests_min": 1, "guests_max": 3, "guest_weights": {&"tin_soldier": 1, &"moth_lady": 3},
		}),
	]
	guest_types = {
		&"tin_soldier": GuestType.new({
			"name": "Zinnsoldat", "favorite": &"slot", "stake": 2, "round_seconds": 8.0,
			"purse": 60, "legs_happy": 3, "legs_bored": 1, "bored_pace": 0.4,
		}),
		&"moth_lady": GuestType.new({
			"name": "Mottendame", "favorite": &"curve_roulette", "stake": 3, "round_seconds": 12.0,
			"purse": 80, "legs_happy": 3, "legs_bored": 1, "bored_pace": 0.4,
		}),
	}
