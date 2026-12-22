class_name TripReport
extends RefCounted
## Was seit dem letzten Lesen los war. Fahrten kommen dazu, bis jemand den Bericht liest,
## die nächste danach beginnt einen neuen.

const SHOWN := 12  ## so viele Fahrten stehen einzeln darin

var seen := true
var since_usec := 0  ## Abfahrt der ersten Fahrt darin
var until_usec := 0
var trips := 0
var income := 0
var sales := 0  ## der Teil davon aus den Vorräten
var best := 0
var best_route := &""
var last: Array[int] = []  ## Ertrag der letzten Fahrten, älteste zuerst
var guests: Dictionary[StringName, int] = {}  ## Gastart -> so viele fuhren mit
var missed: Dictionary[StringName, int] = {}  ## Spiel -> so viele fanden dort keinen Platz
var sold: Dictionary[StringName, int] = {}  ## Ware -> verkauft
var short: Dictionary[StringName, int] = {}  ## Ware -> so oft war sie aus
var boni: Dictionary[StringName, int] = {}  ## Bonus -> so oft an Bord


func add(route: StringName, earned: int, now_usec: int) -> void:
	trips += 1
	income += earned
	until_usec = now_usec
	if earned >= best:
		best = earned
		best_route = route
	last.append(earned)
	if last.size() > SHOWN:
		last.pop_front()


static func count(into: Dictionary[StringName, int], more: Dictionary[StringName, int]) -> void:
	for id in more:
		into[id] = into.get(id, 0) + more[id]


static func total(counts: Dictionary[StringName, int]) -> int:
	var sum := 0
	for value: int in counts.values():
		sum += value
	return sum


## Die Art mit den meisten, &"" wenn es keine gibt.
static func most(counts: Dictionary[StringName, int]) -> StringName:
	var result := &""
	for id in counts:
		if counts[id] > counts.get(result, 0):
			result = id
	return result


func save_state() -> Dictionary:
	return {
		"seen": seen, "since_usec": since_usec, "until_usec": until_usec, "trips": trips, "income": income,
		"best": best, "best_route": String(best_route), "last": last,
		"guests": to_text(guests), "missed": to_text(missed), "boni": to_text(boni),
	}.merged(pantry_state())


## Der Teil, der mit den Vorräten dazukam.
func pantry_state() -> Dictionary:
	return {"sales": sales, "sold": to_text(sold), "short": to_text(short)}


func load_state(data: Dictionary) -> void:
	seen = data["seen"]
	since_usec = int(data["since_usec"])
	until_usec = int(data["until_usec"])
	trips = int(data["trips"])
	income = int(data["income"])
	best = int(data["best"])
	best_route = StringName(data["best_route"])
	last.assign(data["last"].map(func(value: float) -> int: return int(value)))
	guests = from_text(data["guests"])
	missed = from_text(data["missed"])
	boni = from_text(data["boni"])
	sales = int(data["sales"])
	sold = from_text(data["sold"])
	short = from_text(data["short"])


## Zähler für JSON, das nur Text als Schlüssel kennt.
static func to_text(counts: Dictionary[StringName, int]) -> Dictionary:
	var result := {}
	for id in counts:
		result[String(id)] = counts[id]
	return result


static func from_text(data: Dictionary) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for id: String in data:
		result[StringName(id)] = int(data[id])
	return result
