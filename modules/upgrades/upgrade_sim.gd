class_name UpgradeSim
extends SimModule
## Dauerhafte Verbesserungen gegen Knöpfe. Hier hilft kein Glück und schadet kein Pech.

## price: erste Stufe, growth: Faktor je Stufe, needs: muss vorher da sein. Die Wirkung steht im jeweiligen Modul.
## at_shelf: gibt es am Vorratsregal statt an der Bar, zählt nicht zum Glanz.
## staff: Personal, das erst nach der ersten Abfahrt zu haben ist und den Zug nicht glänzender macht.
const ALL: Dictionary[StringName, Dictionary] = {
	&"mouse": {"name": "Flinke Ratte", "levels": 8, "price": 150, "growth": 1.75},
	&"speed": {"name": "Geölte Walzen", "levels": 4, "price": 300, "growth": 2.4},
	&"pressure": {"name": "Heißer Kessel", "levels": 5, "price": 400, "growth": 2.0},
	&"stake": {"name": "Höhere Einsätze", "levels": 4, "price": 900, "growth": 2.3},
	&"tickets": {"name": "Mehr Freispiele", "levels": 2, "price": 700, "growth": 2.2},
	&"seats": {"name": "Samtsessel", "levels": 8, "price": 800, "growth": 1.8},
	&"wagon": {"name": "Zweiter Waggon", "levels": 1, "price": 3000, "growth": 1.0},
	&"spots": {"name": "Mehr Stellplätze", "levels": 2, "price": 2500, "growth": 2.0, "needs": &"wagon"},
	&"chips": {"name": "Größere Chips", "levels": 2, "price": 1500, "growth": 2.4, "needs": &"wagon"},
	&"pantry": {"name": "Tiefes Regal", "levels": 3, "price": 1200, "growth": 2.5, "at_shelf": true},
	&"winder": {"name": "Aufzieher", "levels": 1, "price": 1500, "growth": 1.0, "staff": true},
}

## So viele Stufen machen aus der Bruchbude den Luxuszug, egal welche.
const FULL_SHINE := 31

var levels: Dictionary[StringName, int] = {}


static func level_of(simulation: Simulation, id: StringName) -> int:
	var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
	return upgrades.levels.get(id, 0) if upgrades else 0


## Wie viel Glanz der Zug schon hat, 0 bis 1.
func progress() -> float:
	var bought := 0
	for id in ALL:
		if not ALL[id].has("staff") and not ALL[id].has("at_shelf"):
			bought += levels.get(id, 0)
	return minf(1.0, float(bought) / FULL_SHINE)


func is_full(id: StringName) -> bool:
	return levels.get(id, 0) >= ALL[id]["levels"]


## Auf volle Zehner gerundet.
func price(id: StringName) -> int:
	return roundi(ALL[id]["price"] * pow(ALL[id]["growth"], levels.get(id, 0)) / 10.0) * 10


func is_open(id: StringName) -> bool:
	return not ALL[id].has("needs") or levels.get(ALL[id]["needs"], 0) > 0


func can_buy(simulation: Simulation, id: StringName) -> bool:
	if ALL.has(id) and ALL[id].has("staff") and not (simulation.get_module(&"trip") as TripSim).unlocked:
		return false
	return ALL.has(id) and is_open(id) and not is_full(id) and simulation.buttons >= price(id)


## Befehl "buy" mit {"id": eine aus ALL}.
func handle(simulation: Simulation, action: StringName, args: Dictionary) -> bool:
	var id := StringName(str(args.get("id")))
	if action != &"buy" or not can_buy(simulation, id):
		return false
	if id == &"mouse":
		# Bis hierher gilt noch das alte Tempo.
		(simulation.get_module(&"mouse") as MouseSim).settle(simulation)
	simulation.buttons -= price(id)
	levels[id] = levels.get(id, 0) + 1
	if id == &"winder":
		(simulation.get_module(&"trip") as TripSim).start_winding(simulation)
	return true


func save_state() -> Dictionary:
	var saved := {}
	for id in levels:
		saved[String(id)] = levels[id]
	return {"levels": saved}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	levels.clear()
	for id: String in data["levels"]:
		if ALL.has(StringName(id)):
			levels[StringName(id)] = int(data["levels"][id])
