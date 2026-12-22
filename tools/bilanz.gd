extends SceneTree
## Zahlen für die Balance: godot --headless --script res://tools/bilanz.gd
## Die Startwerte stehen als Konstanten in den Modulen.

const RUNS := 150


func _init() -> void:
	var first: Array[float] = []
	var lazy: Array[float] = []
	var empty: Array[float] = []
	var second: Array[float] = []
	var built: Array[float] = []
	for game_seed in RUNS:
		first.append(_play_until_departure(game_seed, true))
		lazy.append(_play_until_departure(game_seed, false))
	_report("Minuten bis zur ersten Abfahrt", first)
	_report("... ohne Bar", lazy)
	for game_seed in RUNS / 10:
		_play_on(game_seed, empty, second, built)
	_report("Minuten, bis der Automat nicht mehr klemmt", empty)
	_report("Minuten bis zum zweiten Waggon", second)
	_report("Minuten bis zum Vollausbau", built)

	print("\nKnöpfe pro Fahrt (20 Min), im Schnitt. Je Zeile die Spiele auf den Stellplätzen.")
	for wagon in 2:
		for spots: int in ([0, 2] if wagon else [0]):
			for only_fitting: bool in [false, true]:
				_compare_routes(wagon, spots, only_fitting)
	_compare_players()
	quit()


## Welche Strecke passt zu welchem Zug?
func _compare_routes(wagon: int, spots: int, only_fitting: bool) -> void:
	print("Waggons %d, Stellplätze %d, Einstieg: %s" % [1 + wagon, 2 + wagon + spots, "nur Passende" if only_fitting else "alle"])
	for roulettes in (3 + spots + 1 if wagon else 1):
		var line := "  %d x Roulette " % roulettes
		for route: StringName in [&"stove", &"grand", &"moon"]:
			for rush: bool in [false, true]:
				var simulation := ModuleRegistry.create_simulation(1)
				var trip: TripSim = simulation.get_module(&"trip")
				var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
				upgrades.levels[&"wagon"] = wagon
				upgrades.levels[&"spots"] = spots
				trip.unlocked = true
				trip.route = route
				trip.only_fitting = only_fitting
				for i in trip.tables.size():
					trip.tables[i] = &"curve_roulette" if i < roulettes else &"slot"
				var sum := 0
				for i in 200:
					trip.rush = route if rush else &""
					simulation.submit(&"trip", &"depart")
					simulation.advance_to(simulation.now_usec + 1_200_000_000)
					sum += trip.last_income
				line += "  %s%s %5d" % [route, "+" if rush else " ", sum / 200]
		print(line)


## Was bringt das Selbstspielen am Roulette? Einsatz zurück in Prozent.
func _compare_players() -> void:
	print("\nRoulette, Rückzahlung für dich:")
	for player: String in ["Rot, wann es kommt", "Glühende Fächer in der Kurve", "... mit Ruck"]:
		var simulation := ModuleRegistry.create_simulation(5)
		var trip: TripSim = simulation.get_module(&"trip")
		var roulette: RouletteSim = simulation.get_module(&"curve_roulette")
		(simulation.get_module(&"upgrades") as UpgradeSim).levels[&"wagon"] = 1
		trip.unlocked = true
		var paid := 0
		var won := 0
		var started := simulation.now_usec
		var throws := 20_000
		for i in throws:
			simulation.advance_to(roulette.ready_usec)
			simulation.submit(&"trip", &"depart")
			var bets := [[RouletteGame.RED, 5]]
			if player != "Rot, wann es kommt":
				bets = range(RouletteGame.SECTOR).map(func(k: int) -> Array: return [RouletteGame.WHEEL[(roulette.sector + k) % RouletteGame.POCKETS], 1])
				var tries := 0
				while roulette.lean_if_thrown(simulation) < 0.9 and tries < 100:
					tries += 1
					simulation.advance_to(simulation.now_usec + 500_000)
					simulation.submit(&"trip", &"depart")
			simulation.buttons = 1000
			simulation.submit(&"curve_roulette", &"throw", {"chip": 10, "bets": bets})
			paid += 50
			won += roulette.last_payout
			if player == "... mit Ruck":
				simulation.advance_to(roulette.fall_usec)
				won += roulette.jerk_gain(simulation)
				simulation.submit(&"curve_roulette", &"jerk")
		print("  %-32s %5.1f %%, %4.1f s je Wurf" % [player, 100.0 * won / paid, (simulation.now_usec - started) / 1e6 / throws])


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
func _play_on(game_seed: int, empty: Array[float], wagon: Array[float], built: Array[float]) -> void:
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
			if upgrades.is_open(id) and not upgrades.is_full(id) and (cheapest == &"" or upgrades.price(id) < upgrades.price(cheapest)):
				cheapest = id
		if trip.unlocked:
			if cheapest == &"":
				built.append(simulation.now_usec / 60e6)
				break
			if simulation.submit(&"upgrades", &"buy", {"id": String(cheapest)}) and cheapest == &"wagon":
				wagon.append(simulation.now_usec / 60e6)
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
