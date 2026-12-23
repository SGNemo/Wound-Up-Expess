class_name Simulation
extends RefCounted
## Spielzustand ohne Nodes. Kennt nur die vergangene Zeit, Ereignisse und Befehle.

const SAVE_VERSION := 9

var now_usec: int = 0
var buttons: int = 0  ## Knöpfe, die Spielwährung
var revision: int = 0  ## steigt mit jedem Ereignis und Befehl, dazwischen folgt alles aus der Zeit

var games: Dictionary[StringName, GameRules] = {}
var regions: Dictionary[StringName, Region] = {}

var _seed: int
var _modules: Dictionary[StringName, SimModule] = {}
var _order: Array[SimModule] = []  ## dieselben Module, ohne Umweg über das Wörterbuch


func _init(game_seed: int = 0) -> void:
	_seed = game_seed


func add_module(id: StringName, module: SimModule) -> void:
	assert(not _modules.has(id), "Modul doppelt: %s" % id)
	_modules[id] = module
	_order.append(module)
	module.rng.seed = ("%d/%s" % [_seed, id]).hash()
	module.advance_to(self)


func get_module(id: StringName) -> SimModule:
	return _modules.get(id)


## Setzt die Simulation auf einen Zeitpunkt seit Spielstart und springt dabei von
## Ereignis zu Ereignis, über alle Module in zeitlicher Reihenfolge. In welchen
## Schritten das geschieht, darf am Ergebnis nichts ändern.
func advance_to(usec: int) -> void:
	var target := maxi(now_usec, usec)
	while true:
		var next: SimModule = null
		var at := target + 1
		for module in _order:
			if module.next_event_usec < at:
				at = module.next_event_usec
				next = module
		if next == null:
			break
		now_usec = at
		next.on_event(self)
		revision += 1
		assert(next.next_event_usec > at, "Ereignis kommt nicht voran")
	now_usec = target
	for module in _order:
		module.advance_to(self)


## Einziger Eingang für Spieleraktionen. Liefert false, wenn das Modul fehlt
## oder den Befehl nicht annimmt.
func submit(module_id: StringName, action: StringName, args: Dictionary = {}) -> bool:
	var module := get_module(module_id)
	if module == null or not module.handle(self, action, args):
		return false
	revision += 1
	return true


func save_state() -> Dictionary:
	var modules := {}
	for id in _modules:
		var data := _modules[id].save_state()
		# Als Text, weil JSON 64-Bit-Zahlen rundet.
		data["rng"] = str(_modules[id].rng.state)
		modules[String(id)] = data
	return {
		"version": SAVE_VERSION,
		"now_usec": now_usec,
		"buttons": buttons,
		"modules": modules,
	}


## Module, die im Spielstand fehlen, behalten ihren Anfangszustand.
func load_state(data: Dictionary) -> void:
	if int(data["version"]) < 2:
		data = _from_version_1(data)
	if int(data["version"]) < 3:
		data = _from_version_2(data)
	if int(data["version"]) < 4:
		data = _from_version_3(data)
	if int(data["version"]) < 5:
		data = _from_version_4(data)
	if int(data["version"]) < 6:
		data = _from_version_5(data)
	if int(data["version"]) < 7:
		data = _from_version_6(data)
	if int(data["version"]) < 8:
		data = _from_version_7(data)
	if int(data["version"]) < 9:
		data = _from_version_8(data)
	now_usec = int(data["now_usec"])
	buttons = int(data["buttons"])
	for id in _modules:
		var saved: Dictionary = data["modules"].get(String(id), {})
		if not saved.is_empty():
			_modules[id].rng.state = String(saved["rng"]).to_int()
			_modules[id].load_state(saved, self)
	for module in _order:
		module.advance_to(self)


## Version 2 rechnet mit zehnmal so vielen Knöpfen, Automat und Ratte sind neu.
static func _from_version_1(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	data["buttons"] = data["buttons"] * 10
	var modules: Dictionary = data["modules"]
	modules.erase("slot")
	if modules.has("trip"):
		var trip: Dictionary = modules["trip"]
		trip["till"] *= 10
		trip["last_income"] *= 10
		for guest: Array in trip["guests"]:
			guest[1] *= 10
	modules["mouse"] = {"stored": 0.0, "since_usec": data["now_usec"], "rng": "1"}
	return data


## Version 3 kennt statt Zinnsoldat und Mottendame fünf Tiere mit denselben Vorlieben.
static func _from_version_2(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	if data["modules"].has("trip"):
		for guest: Array in data["modules"]["trip"]["guests"]:
			guest[0] = {"tin_soldier": "crow", "moth_lady": "owl"}.get(guest[0], guest[0])
	return data


## Version 4 kennt Glutzeichen statt Faktor. Laufende Freispiele gehen mit der Laterne weiter.
static func _from_version_3(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	if data["modules"].has("slot"):
		var slot: Dictionary = data["modules"]["slot"]
		slot.erase("free_factor")
		slot["glow"] = [4] if slot.get("free_left", 0) > 0 else []
	return data


## Version 5 kennt mehrere Strecken und Stellplätze. Die Gäste behalten ihre Plätze.
static func _from_version_4(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	if data["modules"].has("trip"):
		var trip: Dictionary = data["modules"]["trip"]
		trip.merge(TripSim.new().setup_state())
		for seat in trip["guests"].size():
			trip["guests"][seat].append(seat)
	return data


## Version 6 hält achtzehnmal statt dreimal je Fahrt. Ein alter Abschnitt sind sechs neue, und
## der laufende endet jetzt, damit der Zug nicht minutenlang am selben Bahnsteig steht.
static func _from_version_5(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	if data["modules"].has("trip"):
		var trip: Dictionary = data["modules"]["trip"]
		trip["waiting"] = []
		trip["stop_index"] = int(trip["stop_index"]) * 6
		for guest: Array in trip["guests"]:
			guest[2] = trip["stop_index"] + int(guest[2]) * 3
			guest.append(0.0)
		trip["ridden"] = 0.0
		trip["played"] = 0.0
		if int(trip["phase"]) != TripSim.Phase.WAITING:
			trip["phase"] = TripSim.Phase.AT_STOP
			trip["phase_start_usec"] = data["now_usec"]
			trip["phase_end_usec"] = int(data["now_usec"]) + 5_000_000
	return data


## Version 7 kennt Aufzieher, Fahrt-Boni und Bericht.
static func _from_version_6(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	if data["modules"].has("trip"):
		var trip: Dictionary = data["modules"]["trip"]
		trip.merge(TripSim.new().solo_state())
		trip["departed_usec"] = data["now_usec"]
	return data


## Version 8 kennt Hausvorteil, Schuldschein, Koffer und Kapitel. Was der Zug schon hinter sich
## hat, wird nicht nachträglich erzählt.
static func _from_version_7(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	var modules: Dictionary = data["modules"]
	if modules.has("trip"):
		modules["trip"].merge(TripSim.new().edge_state())
	var upgrades := UpgradeSim.new()
	if modules.has("upgrades"):
		upgrades.load_state(modules["upgrades"], null)
	modules["story"] = {"told": StorySim.passed(upgrades), "rng": "1"}
	return data


## Version 9 kennt Vorräte. Wer schon mitfährt, will erst nach dem nächsten Einsteigen etwas.
static func _from_version_8(old: Dictionary) -> Dictionary:
	var data := old.duplicate(true)
	if data["modules"].has("trip"):
		var trip: Dictionary = data["modules"]["trip"]
		trip["last_sales"] = 0
		trip["report"].merge(TripReport.new().pantry_state())
		for guest: Array in trip["guests"]:
			guest.append_array([0, "", -1, false])
	return data
