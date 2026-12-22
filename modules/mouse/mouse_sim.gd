class_name MouseSim
extends SimModule
## Die Ratte sucht verlorene Knöpfe, auch wenn das Spiel zu ist. Ganz ohne
## Glück: So geht es immer voran. Ihr Beutel fasst POUCH_HOURS, dann wartet sie.

const PER_MINUTE := 60.0
const GROWTH := 1.15  ## je Stufe
const POUCH_HOURS := 4.0

var stored := 0.0
var since_usec := 0


func per_minute(simulation: Simulation) -> float:
	return PER_MINUTE * pow(GROWTH, UpgradeSim.level_of(simulation, &"mouse")) * LuggageSim.rat_factor(simulation)


func pouch(simulation: Simulation) -> int:
	return floori(_exact(simulation) + 1e-6)


func settle(simulation: Simulation) -> void:
	stored = _exact(simulation)
	since_usec = simulation.now_usec


func _exact(simulation: Simulation) -> float:
	var rate := per_minute(simulation)
	return maxf(stored, minf(stored + rate * (simulation.now_usec - since_usec) / 60e6, rate * 60.0 * POUCH_HOURS))


## Befehl "collect": Beutel leeren.
func handle(simulation: Simulation, action: StringName, _args: Dictionary) -> bool:
	var found := pouch(simulation)
	if action != &"collect" or found <= 0:
		return false
	settle(simulation)
	stored -= found
	simulation.buttons += found
	return true


func save_state() -> Dictionary:
	return {"stored": stored, "since_usec": since_usec}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	stored = float(data["stored"])
	since_usec = int(data["since_usec"])
