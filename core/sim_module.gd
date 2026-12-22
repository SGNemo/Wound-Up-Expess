class_name SimModule
extends RefCounted
## Basis für den Simulationsteil eines Moduls.

const NEVER := 9_223_372_036_854_775_807

## Zeitpunkt des nächsten Ereignisses. Bis dahin rechnet das Modul nichts.
var next_event_usec := NEVER
## Eigene Zufallsfolge je Modul, damit sich Module nicht gegenseitig verschieben.
var rng := RandomNumberGenerator.new()


## Läuft genau zu next_event_usec und muss next_event_usec in die Zukunft setzen.
func on_event(_simulation: Simulation) -> void:
	pass


## Für Werte, die stetig aus der Zeit folgen. Läuft nach allen Ereignissen.
func advance_to(_simulation: Simulation) -> void:
	pass


func handle(_simulation: Simulation, _action: StringName, _args: Dictionary) -> bool:
	return false


## Nur Werte, die JSON kennt. Zahlen kommen beim Laden als float zurück.
func save_state() -> Dictionary:
	return {}


func load_state(_data: Dictionary, _simulation: Simulation) -> void:
	pass
