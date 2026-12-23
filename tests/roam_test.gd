extends SceneTree
## Lässt die Gäste in beiden Waggons mehrere Minuten wandern und einkaufen, ohne Fenster:
## godot --headless --script res://tests/roam_test.gd

const SECONDS := 300
const STEP := 1.0 / 30.0

var _failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		if _failures <= 20:
			printerr("  Fehler: ", message)


func _run() -> void:
	for back: bool in [false, true]:
		_roam(back)
	print("FEHLGESCHLAGEN: %d" % _failures if _failures else "GÄSTE WANDERN OK")
	quit(1 if _failures else 0)


func _roam(back: bool) -> void:
	seed(4)  # damit wird auch vorn etwas gekauft
	var sim := ModuleRegistry.create_simulation(4)
	sim.buttons = 900000
	var trip: TripSim = sim.get_module(&"trip")
	for id: StringName in UpgradeSim.ALL:
		for k in 8:
			sim.submit(&"upgrades", &"buy", {"id": String(id)})
	sim.submit(&"pantry", &"fill")
	sim.submit(&"trip", &"depart")
	for k in 9:
		sim.advance_to(trip.phase_end_usec + 1)
		trip.catch_up(sim)
	var main: Node = load("res://app/main.tscn").instantiate()
	main.save_path = ""
	main.simulation = sim
	root.add_child(main)
	main.set_process(false)
	var stage: Stage = main.stage
	stage.scripted = false
	for station in stage.stations:
		if station.title == ("Tische hinten" if back else "Bar"):
			stage.walk_to(station)
	var guests: WagonGuests = main._views.filter(func(view: Node) -> bool: return "_people_aboard" in view)[0]._people_aboard

	var start := sim.now_usec
	var set_off := {}
	var arrived := 0
	var elsewhere := 0
	var before := {}
	var bought := {}  ## Gast -> seine Ware, bis er sie in der Hand hat
	var seen := {}
	var got := 0
	for i in roundi(SECONDS / STEP):
		sim.advance_to(start + int(i * STEP * 1e6))
		if i % 600 == 300 and not guests._aboard.is_empty():
			var someone: WagonGuests.Passenger = guests._aboard.pick_random()
			if not bought.has(someone.guest):
				guests.wants(someone, Figure.CARRY_ACTS.keys()[(i / 600) % 3], i % 1200 != 300)
		for view: ModuleView in main._views:
			view.refresh(STEP)
		stage.refresh(STEP)
		var used := {}
		for one in guests._aboard:
			_check(one.spot != null, "%s hat keinen Platz" % one.guest.type)
			_check(one.spot == null or not used.has(one.spot), "Platz doppelt belegt")
			used[one.spot] = true
			var place := one.figure.position
			if before.has(one) and before[one][1] == one.back and guests._is_open(one.back):
				_check(place.distance_to(before[one][0]) < 0.2, "%s springt bei %.1f s" % [one.guest.type, i * STEP])
			before[one] = [place, one.back]
			if one.walk != null and not set_off.has(one):
				set_off[one] = i
			elif one.walk == null and set_off.has(one):
				set_off.erase(one)
				arrived += 1
				elsewhere += int(one.spot.kind != GuestSpot.Kind.GAME)
			var purchase := [one.guest, one.guest.treat_stop]
			if one.guest.treat != &"" and one.guest.served and one.guest.treat_stop == trip.stop_index and not seen.has(purchase):
				seen[purchase] = true
				if one.treat == one.guest.treat and one.served and i * STEP < SECONDS - 90.0:
					bought[one.guest] = one.guest.treat
			if bought.has(one.guest) and one.figure.carry == bought[one.guest]:
				bought.erase(one.guest)
				got += 1
			_check(not set_off.has(one) or (i - set_off[one]) * STEP < 70.0, "%s kommt nie an" % one.guest.type)
	print("%s: %d Wege, davon %d an Sitz- und Stehplätze" % ["hinten" if back else "vorn", arrived, elsewhere])
	for guest: TripSim.Guest in bought:
		_check(not trip.guests.has(guest), "%s hat %s gekauft und nie bekommen" % [guest.type, bought[guest]])
	print("  %d Käufe unterwegs abgeholt" % got)
	_check(arrived >= 8 and elsewhere >= 3, "kaum jemand bewegt sich")
	main.free()
