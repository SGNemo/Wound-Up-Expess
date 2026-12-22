class_name UpgradeSim
extends SimModule
## Dauerhafte Verbesserungen gegen Knöpfe. Hier hilft kein Glück und schadet kein Pech.

## price: erste Stufe, growth: Faktor je Stufe. Die Wirkung steht im jeweiligen Modul.
const ALL: Dictionary[StringName, Dictionary] = {
	&"mouse": {"name": "Flinke Ratte", "levels": 8, "price": 150, "growth": 1.75},
	&"speed": {"name": "Geölte Walzen", "levels": 4, "price": 300, "growth": 2.4},
	&"pressure": {"name": "Heißer Kessel", "levels": 5, "price": 400, "growth": 2.0},
	&"stake": {"name": "Höhere Einsätze", "levels": 4, "price": 900, "growth": 2.3},
	&"tickets": {"name": "Mehr Freispiele", "levels": 2, "price": 700, "growth": 2.2},
	&"seats": {"name": "Samtsessel", "levels": 8, "price": 800, "growth": 1.8},
}

var levels: Dictionary[StringName, int] = {}


static func level_of(simulation: Simulation, id: StringName) -> int:
	var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
	return upgrades.levels.get(id, 0) if upgrades else 0


## Wie weit der Zug ausgebaut ist, 0 bis 1.
func progress() -> float:
	var bought := 0
	var all := 0
	for id in ALL:
		bought += levels.get(id, 0)
		all += int(ALL[id]["levels"])
	return float(bought) / all


func is_full(id: StringName) -> bool:
	return levels.get(id, 0) >= ALL[id]["levels"]


## Auf volle Zehner gerundet.
func price(id: StringName) -> int:
	return roundi(ALL[id]["price"] * pow(ALL[id]["growth"], levels.get(id, 0)) / 10.0) * 10


func can_buy(simulation: Simulation, id: StringName) -> bool:
	return ALL.has(id) and not is_full(id) and simulation.buttons >= price(id)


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
