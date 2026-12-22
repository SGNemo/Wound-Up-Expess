extends SceneTree
## Zahlen für die Balance: godot --headless --script res://tools/bilanz.gd
## Die Startwerte stehen als Konstanten in den Modulen.

const RUNS := 150


func _init() -> void:
	var first: Array[float] = []
	var lazy: Array[float] = []
	var empty: Array[float] = []
	var built: Array[float] = []
	for game_seed in RUNS:
		first.append(_play_until_departure(game_seed, true))
		lazy.append(_play_until_departure(game_seed, false))
	_report("Minuten bis zur ersten Abfahrt", first)
	_report("... ohne Bar", lazy)
	for game_seed in RUNS / 10:
		_play_on(game_seed, empty, built)
	_report("Minuten, bis der Automat nicht mehr klemmt", empty)
	_report("Minuten bis zum Vollausbau", built)

	for level: int in [0, UpgradeSim.ALL[&"seats"]["levels"]]:
		var simulation := ModuleRegistry.create_simulation(1)
		var trip: TripSim = simulation.get_module(&"trip")
		(simulation.get_module(&"upgrades") as UpgradeSim).levels[&"seats"] = level
		trip.unlocked = true
		var income: Array[float] = []
		for i in 1000:
			simulation.submit(&"trip", &"depart")
			simulation.advance_to(simulation.now_usec + 1_200_000_000)
			income.append(trip.last_income)
		_report("Knöpfe pro Fahrt (20 Min), Sessel Stufe %d" % level, income)
	quit()


func _spin(simulation: Simulation, limit: int) -> void:
	var slot: SlotSim = simulation.get_module(&"slot")
	var stake := SlotSim.STAKES[0]
	for choice in SlotSim.STAKES.slice(0, slot.open_stakes(simulation)):
		if choice <= limit:
			stake = choice
	simulation.submit(&"slot", &"spin", {"stake": stake})
	simulation.advance_to(slot.ready_usec)


func _play_until_departure(game_seed: int, with_bar: bool) -> float:
	var simulation := ModuleRegistry.create_simulation(game_seed)
	var trip: TripSim = simulation.get_module(&"trip")
	while not trip.can_depart(simulation):
		if with_bar:
			simulation.submit(&"mouse", &"collect")
		_spin(simulation, simulation.buttons / 8)
	return simulation.now_usec / 60e6


## Spielt durchgehend selbst, fährt immer wieder ab und kauft das Billigste zuerst.
func _play_on(game_seed: int, empty: Array[float], built: Array[float]) -> void:
	var simulation := ModuleRegistry.create_simulation(game_seed)
	var trip: TripSim = simulation.get_module(&"trip")
	var slot: SlotSim = simulation.get_module(&"slot")
	var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
	var emptied := false
	while simulation.now_usec < 48 * 3_600_000_000:
		simulation.submit(&"mouse", &"collect")
		simulation.submit(&"trip", &"depart")
		var cheapest := &""
		for id in UpgradeSim.ALL:
			if not upgrades.is_full(id) and (cheapest == &"" or upgrades.price(id) < upgrades.price(cheapest)):
				cheapest = id
		if trip.unlocked:
			if cheapest == &"":
				built.append(simulation.now_usec / 60e6)
				break
			simulation.submit(&"upgrades", &"buy", {"id": String(cheapest)})
		_spin(simulation, simulation.buttons / 8 if slot.is_lucky() else 0)
		if not emptied and not slot.is_lucky():
			emptied = true
			empty.append(simulation.now_usec / 60e6)


func _report(label: String, values: Array[float]) -> void:
	var sum := 0.0
	for value in values:
		sum += value
	values.sort()
	print("%-44s Schnitt %8.1f   10%% unter %8.1f   Mitte %8.1f   10%% über %8.1f" % [
		label, sum / values.size(), values[values.size() / 10], values[values.size() / 2], values[values.size() * 9 / 10],
	])
