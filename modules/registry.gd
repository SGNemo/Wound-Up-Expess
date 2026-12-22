class_name ModuleRegistry
extends RefCounted
## Eine Zeile pro Modul-Ordner. "sim" darf fehlen (reine Kulisse).

const MODULES: Array[Dictionary] = [
	{"id": &"attic", "view": "res://modules/attic/attic_view.gd"},
	{"id": &"train", "sim": "res://modules/train/train_sim.gd", "view": "res://modules/train/train_view.gd"},
]


static func create_simulation() -> Simulation:
	var simulation := Simulation.new()
	for entry in MODULES:
		if entry.has("sim"):
			simulation.add_module(entry["id"], load(entry["sim"]).new())
	return simulation


static func create_views(simulation: Simulation) -> Array[ModuleView]:
	var views: Array[ModuleView] = []
	for entry in MODULES:
		var view: ModuleView = load(entry["view"]).new()
		view.name = String(entry["id"]).to_pascal_case()
		view.setup(simulation.get_module(entry["id"]))
		views.append(view)
	return views
