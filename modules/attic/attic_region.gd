class_name AtticRegion
extends Region
## Dachboden: drei Rundstrecken mit je drei Bahnsteigen. Eine Fahrt dauert 20 Minuten,
## der Zug kommt dabei LAPS-mal an jedem Bahnsteig vorbei und hält dort.
## Krähe, Schwein und Ziege wollen Automaten, Fuchs und Eule lieber Kurvenroulette.
## Wer wo wartet, macht den Unterschied zwischen den Strecken, auch beim Essen und Trinken.
## Alle Zahlen und Namen sind Startwerte für die Testwoche.

const GAMBLERS := {&"crow": 5, &"pig": 5, &"goat": 5, &"fox": 1, &"owl": 1}
const MIXED := {&"crow": 2, &"pig": 2, &"goat": 2, &"fox": 3, &"owl": 3}
const NIGHT_OWLS := {&"crow": 1, &"pig": 1, &"goat": 1, &"fox": 8, &"owl": 9}


const LAPS := 6
const TRIP_SECONDS := 1200
const DWELL_SECONDS := 14

## Wo die Lok an jedem Bahnsteig hält, als Bogenlänge. Reihenfolge wie auf dem Gleis.
const PLATFORMS: Dictionary[String, float] = {
	"Reisekoffer": 53.0, "Flaschenecke": 91.8, "Rostfass": 105.6, "Alter Ofen": 141.0, "Dachluke": 30.8,
}


func _init() -> void:
	routes = [
		_route(&"stove", "Ofenrunde", [["Reisekoffer", 0, 2, GAMBLERS], ["Rostfass", 0, 2, GAMBLERS], ["Alter Ofen", 0, 1, GAMBLERS]]),
		_route(&"grand", "Große Runde", [["Reisekoffer", 0, 1, MIXED], ["Alter Ofen", 0, 2, GAMBLERS], ["Dachluke", 0, 2, NIGHT_OWLS]]),
		_route(&"moon", "Mondscheinrunde", [["Reisekoffer", 0, 2, NIGHT_OWLS], ["Flaschenecke", 0, 1, NIGHT_OWLS], ["Dachluke", 0, 2, NIGHT_OWLS]]),
	]
	guest_types = {
		&"crow": _gambler("Krähe", {&"drink": 6, &"food": 3, &"cards": 1}),
		&"pig": _gambler("Schwein", {&"drink": 3, &"food": 7}),
		&"goat": _gambler("Ziege", {&"drink": 3, &"food": 6, &"cards": 1}),
		&"fox": _roulette_fan("Fuchs", {&"drink": 3, &"cards": 7}),
		&"owl": _roulette_fan("Eule", {&"drink": 5, &"food": 1, &"cards": 4}),
	}


## Eine Fahrt sind LAPS Runden mit denselben Halten. Zu Beginn warten mehr Gäste. Was an
## TRIP_SECONDS fehlt, steht der Zug zusätzlich an den letzten Halten.
static func _route(id: StringName, name: String, plan: Array) -> Route:
	var stops: Array[Stop] = []
	var spare := TRIP_SECONDS
	for i in LAPS * plan.size():
		var here: Array = plan[i % plan.size()]
		var next: Array = plan[(i + 1) % plan.size()]
		var way := fposmod(PLATFORMS[next[0]] - PLATFORMS[here[0]], TrackPath.LENGTH)
		var stop := Stop.new({
			"name": here[0], "track_position": PLATFORMS[here[0]],
			"dwell_seconds": 0 if i == 0 else DWELL_SECONDS, "leg_seconds": roundi(way / TrainSim.SPEED + TrainSim.RAMP_SECONDS + (TrainSim.BOARDING_SECONDS if i == 0 else 0.0)),
			"guests_min": 2 if i == 0 else here[1], "guests_max": 4 if i == 0 else here[2], "guest_weights": here[3],
		})
		spare -= stop.leg_seconds + stop.dwell_seconds
		stops.append(stop)
	assert(spare >= 0)
	for i in spare:
		stops[stops.size() - 1 - i % (stops.size() - 1)].dwell_seconds += 1
	return Route.new(id, name, stops, plan.size())


static func _gambler(name: String, tastes: Dictionary) -> GuestType:
	return GuestType.new({
		"name": name, "favorite": &"slot", "stake": 20, "round_seconds": 8.0,
		"purse": 600, "legs_happy": 12, "legs_bored": 3, "bored_pace": 0.15, "tastes": tastes,
	})


## Roulette hat den kleineren Hausvorteil, dafür setzen die Gäste mehr.
static func _roulette_fan(name: String, tastes: Dictionary) -> GuestType:
	return GuestType.new({
		"name": name, "favorite": &"curve_roulette", "stake": 40, "round_seconds": 6.0,
		"purse": 900, "legs_happy": 12, "legs_bored": 3, "bored_pace": 0.15, "tastes": tastes,
	})
