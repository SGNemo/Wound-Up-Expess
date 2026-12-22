class_name StorySim
extends SimModule
## Merkt sich, welche Kapitel schon erzählt sind. Wann eines dran ist, folgt aus dem Spiel.

## In dieser Reihenfolge. Die Texte dazu stehen in story_view.gd.
const CHAPTERS: Array[StringName] = [
	&"note", &"rate_1", &"wagon", &"rate_2", &"half", &"rate_3", &"marten", &"rate_4", &"shine", &"rate_5",
]

var told: Array[StringName] = []


## Das nächste Kapitel, das jetzt erzählt werden kann, sonst &"".
func pending(simulation: Simulation) -> StringName:
	for id in CHAPTERS:
		if not told.has(id) and _is_due(simulation, id):
			return id
	return &""


static func _is_due(simulation: Simulation, id: StringName) -> bool:
	match id:
		&"note":
			return (simulation.get_module(&"debt") as DebtSim).is_known(simulation)
		&"marten":
			return LuggageSim.has_set(simulation, &"marten")
		&"wagon", &"half", &"shine":
			return _is_built(simulation.get_module(&"upgrades"), id)
	return DebtSim.paid_of(simulation) >= String(id).trim_prefix("rate_").to_int()


static func _is_built(upgrades: UpgradeSim, id: StringName) -> bool:
	match id:
		&"wagon":
			return upgrades.levels.get(&"wagon", 0) > 0
		&"half":
			return upgrades.progress() >= 0.5
	return upgrades.progress() >= 1.0


## Ausbau-Kapitel, die ein alter Spielstand schon hinter sich hat.
static func passed(upgrades: UpgradeSim) -> Array:
	return ["wagon", "half", "shine"].filter(func(id: String) -> bool: return _is_built(upgrades, StringName(id)))


## Befehl "told" mit {"id"}: Das Kapitel ist zu Ende erzählt.
func handle(simulation: Simulation, action: StringName, args: Dictionary) -> bool:
	var id := StringName(str(args.get("id")))
	if action != &"told" or not CHAPTERS.has(id) or told.has(id) or not _is_due(simulation, id):
		return false
	told.append(id)
	return true


func save_state() -> Dictionary:
	return {"told": told.map(func(id: StringName) -> String: return String(id))}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	told.clear()
	for id: String in data["told"]:
		if CHAPTERS.has(StringName(id)):
			told.append(StringName(id))
