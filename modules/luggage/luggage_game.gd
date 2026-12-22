class_name LuggageGame
extends RefCounted
## Regeln der Kofferauktion. Gäste vergessen Koffer, und die werden blind versteigert: Man hebt
## sie an, schüttelt sie und bietet verdeckt gegen Fuchs und Krähe. Das höchste Gebot zahlt und
## bekommt den Koffer. Mehr als das eigene Gebot kann niemand verlieren.
## Alle Werte sind Vielfache von base, damit die drei Größen gleich gespielt werden.

const SIZES: Array[Dictionary] = [
	{"name": "Handkoffer", "base": 400},
	{"name": "Schrankkoffer", "base": 5000},
	{"name": "Überseekoffer", "base": 40000},
]

const BIDS: Array[float] = [0.4, 0.8, 1.5, 2.5]
const BID_NAMES: Array[String] = ["Vorsichtig", "Fair", "Mutig", "Unbedingt"]

const WEIGHTS: Array[String] = ["leicht", "mittelschwer", "schwer"]
const SOUNDS: Array[String] = ["bleibt still", "raschelt", "klimpert"]

## value: Vielfaches von base, chance und Hinweise in Prozent, words: was man darin findet.
const LOADS: Array[Dictionary] = [
	{"value": 0.0, "chance": 27, "weights": [62, 30, 8], "sounds": [60, 35, 5],
		"words": ["Mottenkugeln, sonst nichts", "Ziegelsteine in Zeitungspapier", "Ein einzelner Handschuh"]},
	{"value": 0.4, "chance": 28, "weights": [38, 44, 18], "sounds": [25, 35, 40],
		"words": ["Getragene Socken und Kleingeld", "Eine Dose Schrauben", "Ein Regenschirm ohne Stoff"]},
	{"value": 1.1, "chance": 25, "weights": [20, 50, 30], "sounds": [35, 53, 12],
		"words": ["Ein guter Mantel", "Tanzschuhe, kaum getragen", "Drei Flaschen Kellerbestand"]},
	{"value": 2.6, "chance": 13, "weights": [6, 29, 65], "sounds": [8, 14, 78],
		"words": ["Silberbesteck für zwölf", "Eine Kiste Pokale vom Kegelverein", "Ein Kronleuchter, zerlegt"]},
	{"value": 7.0, "chance": 7, "weights": [22, 36, 42], "sounds": [12, 48, 40],
		"words": ["Knöpfe, gebündelt und gezählt", "Die Kasse einer anderen Bahn", "Ein Schmuckkasten mit doppeltem Boden"]},
]

const RIVALS: Array[String] = ["Fuchs", "Krähe"]
## Die beiden schätzen wie du und bieten einen Teil davon.
const RIVAL_LOW := 0.3
const RIVAL_HIGH := 0.95


static func draw_load(rng: RandomNumberGenerator) -> int:
	return _draw(LOADS.map(func(entry: Dictionary) -> int: return entry["chance"]), rng)


static func draw_hint(load: int, kind: String, rng: RandomNumberGenerator) -> int:
	return _draw(LOADS[load][kind], rng)


static func _draw(chances: Array, rng: RandomNumberGenerator) -> int:
	var roll := rng.randi_range(0, 99)
	for i in chances.size():
		roll -= chances[i]
		if roll < 0:
			return i
	return chances.size() - 1


## Was ein Koffer mit diesen Hinweisen im Schnitt wert ist, in Vielfachen von base.
static func estimate(weight: int, sound: int) -> float:
	var sum := 0.0
	var total := 0.0
	for entry in LOADS:
		var share: float = entry["chance"] * entry["weights"][weight] * entry["sounds"][sound]
		total += share
		sum += share * entry["value"]
	return sum / total


static func bid(size: int, level: int) -> int:
	return roundi(SIZES[size]["base"] * BIDS[level])


static func value(size: int, load: int) -> int:
	return roundi(SIZES[size]["base"] * LOADS[load]["value"])


static func rival_bid(size: int, weight: int, sound: int, rng: RandomNumberGenerator) -> int:
	return roundi(SIZES[size]["base"] * estimate(weight, sound) * rng.randf_range(RIVAL_LOW, RIVAL_HIGH) / 10.0) * 10
