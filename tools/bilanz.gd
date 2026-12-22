extends SceneTree
## Zahlen für die Balance, Startwerte stehen in attic_region.gd, slot_game.gd,
## slot_sim.gd und trip_sim.gd: godot --headless --script res://tools/bilanz.gd

const RUNS := 1000


func _init() -> void:
	var first: Array[float] = []
	var empty: Array[float] = []
	for game_seed in RUNS:
		var simulation := ModuleRegistry.create_simulation(game_seed)
		var slot: SlotSim = simulation.get_module(&"slot")
		var trip: TripSim = simulation.get_module(&"trip")
		var departed := false
		while not slot.is_empty():
			if not departed and trip.can_depart(simulation):
				departed = true
				first.append(simulation.now_usec / 60e6)
			simulation.submit(&"slot", &"spin", {"stake": clampi(simulation.buttons / 4, 1, SlotSim.MAX_STAKE)})
			simulation.advance_to(slot.ready_usec)
		empty.append(simulation.now_usec / 60e6)
	_report("Minuten bis zur ersten Abfahrt", first)
	_report("Minuten, bis der Automat leer ist", empty)

	var simulation := ModuleRegistry.create_simulation(1)
	var trip: TripSim = simulation.get_module(&"trip")
	trip.unlocked = true
	var income: Array[float] = []
	var guests: Array[float] = []
	for i in RUNS:
		simulation.submit(&"trip", &"depart")
		simulation.advance_to(simulation.now_usec + 1_200_000_000)
		income.append(trip.last_income)
		guests.append(trip.guests_carried)
	_report("Knöpfe pro Fahrt (20 Min)", income)
	_report("Gäste pro Fahrt", guests)
	quit()


func _report(label: String, values: Array[float]) -> void:
	var sum := 0.0
	for value in values:
		sum += value
	values.sort()
	print("%-36s Schnitt %6.1f   10%% unter %6.1f   Mitte %6.1f   10%% über %6.1f" % [
		label, sum / values.size(), values[values.size() / 10], values[values.size() / 2], values[values.size() * 9 / 10],
	])
