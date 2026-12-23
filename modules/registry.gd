class_name ModuleRegistry
extends RefCounted
## Eine Zeile pro Modul-Ordner. Alles außer "id" darf fehlen:
## "table" Möbel für Gäste, "sim" Regeln, "game" Quoten eines Spiels, "region" Halte und Gäste, "view" Darstellung.

const START_BUTTONS := 200

const MODULES: Array[Dictionary] = [
	{"id": &"attic", "region": "res://modules/attic/attic_region.gd", "view": "res://modules/attic/attic_view.gd"},
	{"id": &"train", "sim": "res://modules/train/train_sim.gd", "view": "res://modules/train/train_view.gd"},
	{"id": &"slot", "game": "res://modules/slot/slot_game.gd", "table": "res://modules/slot/slot_bank.gd", "sim": "res://modules/slot/slot_sim.gd", "view": "res://modules/slot/slot_view.gd"},
	{"id": &"curve_roulette", "game": "res://modules/roulette/roulette_game.gd", "table": "res://modules/roulette/roulette_table.gd", "sim": "res://modules/roulette/roulette_sim.gd", "view": "res://modules/roulette/roulette_view.gd"},
	{"id": &"trip", "sim": "res://modules/trip/trip_sim.gd", "view": "res://modules/trip/trip_view.gd"},
	{"id": &"winder", "view": "res://modules/winder/winder_view.gd"},
	{"id": &"report", "view": "res://modules/report/report_view.gd"},
	{"id": &"mouse", "sim": "res://modules/mouse/mouse_sim.gd"},
	{"id": &"upgrades", "sim": "res://modules/upgrades/upgrade_sim.gd", "view": "res://modules/upgrades/upgrades_view.gd"},
	{"id": &"pantry", "sim": "res://modules/pantry/pantry_sim.gd", "view": "res://modules/pantry/pantry_view.gd"},
	{"id": &"debt", "sim": "res://modules/debt/debt_sim.gd", "view": "res://modules/debt/debt_view.gd"},
	{"id": &"luggage", "sim": "res://modules/luggage/luggage_sim.gd", "view": "res://modules/luggage/luggage_view.gd"},
	{"id": &"story", "sim": "res://modules/story/story_sim.gd", "view": "res://modules/story/story_view.gd"},
	{"id": &"sound", "view": "res://modules/sound/sound_view.gd"},
]


## Neues Spiel. Gleicher Startwert und gleiche Befehle ergeben das gleiche Spiel.
static func create_simulation(game_seed: int = 0) -> Simulation:
	var simulation := Simulation.new(game_seed)
	simulation.buttons = START_BUTTONS
	for entry in MODULES:
		if entry.has("game"):
			simulation.games[entry["id"]] = load(entry["game"]).new()
		if entry.has("region"):
			simulation.regions[entry["id"]] = load(entry["region"]).new()
		if entry.has("sim"):
			simulation.add_module(entry["id"], load(entry["sim"]).new())
	return simulation


## Möbel eines Spiels für einen Stellplatz.
static func create_table(game: StringName) -> GuestTable:
	for entry in MODULES:
		if entry["id"] == game:
			return load(entry["table"]).new()
	return null


## `between` läuft nach jeder Ansicht und bekommt den Anteil, der steht. Das Ladebild wartet darin ein Bild ab, ohne es steht alles sofort.
static func create_views(simulation: Simulation, stage: Stage, between := Callable()) -> Array[ModuleView]:
	var views: Array[ModuleView] = []
	var done := 0
	for entry in MODULES:
		done += 1
		if not entry.has("view"):
			continue
		var view: ModuleView = load(entry["view"]).new()
		view.name = String(entry["id"]).to_pascal_case()
		view.simulation = simulation
		view.stage = stage
		stage.add_child(view)
		view.setup(simulation.get_module(entry["id"]))
		views.append(view)
		if between.is_valid():
			await between.call(float(done) / MODULES.size())
	return views
