extends SceneTree
## Zahlen für die Balance: godot --headless --script res://tools/bilanz.gd
## Die Startwerte stehen als Konstanten in den Modulen.

const RUNS := 150


## Alles, mit "-- --nur-schulden" nur den Weg durch die Raten, mit "-- --nur-vorrat" nur die Vorräte.
func _init() -> void:
	if "--nur-vorrat" in OS.get_cmdline_user_args():
		_compare_pantry()
		quit()
		return
	if "--nur-schulden" in OS.get_cmdline_user_args():
		_follow_debt()
		quit()
		return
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
	_compare_boni()
	_compare_nights()
	_compare_players()
	_compare_edges()
	_compare_pantry()
	_follow_debt()
	quit()


## Welcher Hausvorteil lohnt sich wo? Alle Tische gleich gestellt.
func _compare_edges() -> void:
	print("\nKnöpfe pro Fahrt je Hausvorteil an allen Tischen, + = Andrang:")
	for setup: Array in [["kleiner Zug, Ofenrunde", 0, 0, &"stove", 0], ["voller Zug, Ofenrunde", 1, 2, &"stove", 0], ["voller Zug, Große Runde", 1, 2, &"grand", 2], ["voller Zug, Mondscheinrunde", 1, 2, &"moon", 4]]:
		for rush: bool in [false, true]:
			var line := "  %-30s" % (setup[0] + (" +" if rush else ""))
			for level in TripSim.EDGES.size():
				var simulation := _train(setup)
				var trip: TripSim = simulation.get_module(&"trip")
				trip.edges.fill(level)
				var before := simulation.buttons
				for i in 150:
					trip.rush = trip.route if rush else &""
					simulation.submit(&"trip", &"depart")
					simulation.advance_to(simulation.now_usec + 1_200_000_000)
				line += "  %s %d" % [TripSim.EDGES[level]["name"], (simulation.buttons - before) / 150]
			print(line)


## Was Vorräte bringen, nach Abzug des Einkaufs: ohne, mit gleichmäßigem und mit passendem Zettel,
## und welcher Preis sich lohnt, je nachdem, wie oft jemand auffüllt.
func _compare_pantry() -> void:
	print("\nVorräte, Knöpfe pro Fahrt nach Abzug des Einkaufs:")
	for setup: Array in [["kleiner Zug, Ofenrunde", 0, 0, &"stove", 0], ["voller Zug, Ofenrunde", 1, 2, &"stove", 0], ["voller Zug, Große Runde", 1, 2, &"grand", 2], ["voller Zug, Mondscheinrunde", 1, 2, &"moon", 4]]:
		for level: int in [0, 3]:
			for hours: int in [1, 4, 12]:
				var line := "  %-28s Regal %d, alle %2d Std.:  leer %d" % [setup[0], level, hours, _stocked(setup, level, hours, [0, 0, 0], 0)]
				for mix: Array in [[4, 4, 4], [5, 6, 1], [5, 1, 6]]:
					line += "  %s" % "/".join(mix)
					for price in PantrySim.PRICES.size():
						line += " %d" % _stocked(setup, level, hours, mix, price)
				print(line)


func _stocked(setup: Array, level: int, hours: int, mix: Array, price: int) -> int:
	var simulation := _train(setup)
	simulation.buttons = 100_000_000
	var trip: TripSim = simulation.get_module(&"trip")
	var pantry: PantrySim = simulation.get_module(&"pantry")
	trip.unlocked = true
	(simulation.get_module(&"upgrades") as UpgradeSim).levels[&"pantry"] = level
	pantry.price_level = price
	for i in 3:
		pantry.plan[PantrySim.GOODS.keys()[i]] = mix[i]
		pantry.stock[PantrySim.GOODS.keys()[i]] = 0
	var before := simulation.buttons
	var trips := maxi(72, hours * 3 * 3)
	for i in trips:
		if i % (hours * 3) == 0:
			simulation.submit(&"pantry", &"fill")
		simulation.submit(&"trip", &"depart")
		simulation.advance_to(simulation.now_usec + 1_200_000_000)
	# Was noch im Regal steht, ist nicht verloren.
	return (simulation.buttons + pantry.bill(simulation, pantry.stock) - before) / trips


## Wer nur zweimal am Tag hineinschaut: Wann ist welche Rate bezahlt, wann die Sammlung voll?
func _follow_debt() -> void:
	print("\nZwei Besuche am Tag, sonst fährt Kurt. Billigstes zuerst, Koffer mit „Mutig“:")
	for game_seed in 3:
		var simulation := ModuleRegistry.create_simulation(game_seed)
		var trip: TripSim = simulation.get_module(&"trip")
		var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
		var debt: DebtSim = simulation.get_module(&"debt")
		var luggage: LuggageSim = simulation.get_module(&"luggage")
		trip.unlocked = true
		upgrades.levels[&"winder"] = 1
		simulation.submit(&"trip", &"depart")
		var line := " "
		var built := false
		var collected := false
		for visit in 200:
			simulation.advance_to(simulation.now_usec + 12 * 3_600_000_000)
			simulation.submit(&"mouse", &"collect")
			var day := (visit + 1) / 2.0
			while true:
				var cheapest := &""
				for id in UpgradeSim.ALL:
					if upgrades.is_open(id) and not upgrades.is_full(id) and (cheapest == &"" or upgrades.price(id) < upgrades.price(cheapest)):
						cheapest = id
				if cheapest == &"" and not built:
					built = true
					line += " Vollausbau Tag %.1f," % day
				if debt.can_pay(simulation) and (cheapest == &"" or debt.price() <= upgrades.price(cheapest)):
					simulation.submit(&"debt", &"pay")
					line += " Rate %d Tag %.1f," % [debt.paid, day]
				elif cheapest == &"" or not simulation.submit(&"upgrades", &"buy", {"id": String(cheapest)}):
					break
			while not luggage.cases.is_empty() and simulation.submit(&"luggage", &"bid", {"case": 0, "level": 2}):
				pass
			if not collected and luggage.pieces.size() == LuggageSim.PIECES.size():
				collected = true
				line += " Sammlung Tag %.1f" % day
			if collected and debt.is_free():
				break
		print(line)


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


## Was bringt jeder Bonus, wenn er von der Abfahrt an und als einziger mitfährt?
func _compare_boni() -> void:
	print("\nKnöpfe pro Fahrt mit nur einem Bonus, von Anfang an. Dahinter: normale Fahrt mit Vorgabe")
	for setup: Array in [["kleiner Zug, Ofenrunde", 0, 0, &"stove", 0], ["voller Zug, Ofenrunde", 1, 2, &"stove", 0], ["voller Zug, Große Runde", 1, 2, &"grand", 2], ["voller Zug, Mondscheinrunde", 1, 2, &"moon", 4], ["falsche Tische, Mondscheinrunde", 1, 2, &"moon", 0]]:
		var line := "  %-32s" % setup[0]
		for bonus: StringName in [&""] + Boni.ALL.keys() + [&"alle"]:
			var simulation := _train(setup)
			var trip: TripSim = simulation.get_module(&"trip")
			var before := simulation.buttons
			for i in 150:
				simulation.submit(&"trip", &"depart")
				if Boni.ALL.has(bonus):
					trip._take(bonus)
				var end := simulation.now_usec + 1_200_000_000
				while bonus != &"alle" and simulation.now_usec < end:
					simulation.advance_to(mini(end, trip.phase_end_usec))
					trip.offer.clear()
				simulation.advance_to(end)
			line += " %s %d " % ["ohne" if bonus == &"" else String(bonus), (simulation.buttons - before) / 150]
		print(line)


## setup: Name, zweiter Waggon, Stellplätze dazu, Strecke, Roulettetische.
func _train(setup: Array) -> Simulation:
	var simulation := ModuleRegistry.create_simulation(1)
	var trip: TripSim = simulation.get_module(&"trip")
	var upgrades: UpgradeSim = simulation.get_module(&"upgrades")
	upgrades.levels[&"wagon"] = setup[1]
	upgrades.levels[&"spots"] = setup[2]
	trip.unlocked = true
	trip.route = setup[3]
	for i in trip.tables.size():
		trip.tables[i] = &"curve_roulette" if i < setup[4] else &"slot"
	return simulation


## Was liegt morgens in der Kasse?
func _compare_nights() -> void:
	print("\n8 Stunden allein unterwegs:")
	for setup: Array in [["kleiner Zug", 0, 0, &"stove", 0], ["voller Zug", 1, 2, &"grand", 2]]:
		var simulation := _train(setup)
		simulation.buttons = UpgradeSim.ALL[&"winder"]["price"]
		simulation.submit(&"upgrades", &"buy", {"id": "winder"})
		simulation.advance_to(8 * 3_600_000_000)
		print("  %-12s %d Fahrten, %d Knöpfe" % [setup[0], (simulation.get_module(&"trip") as TripSim).trips_done, simulation.buttons])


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
