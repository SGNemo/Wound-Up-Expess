class_name Simulation
extends RefCounted
## Spielzustand ohne Nodes. Kennt nur die vergangene Zeit und Befehle.

var now_usec: int = 0

var _modules: Dictionary[StringName, SimModule] = {}


func add_module(id: StringName, module: SimModule) -> void:
	assert(not _modules.has(id), "Modul doppelt: %s" % id)
	_modules[id] = module
	module.advance_to(now_usec)


func get_module(id: StringName) -> SimModule:
	return _modules.get(id)


## Setzt die Simulation auf einen Zeitpunkt seit Spielstart. Wie oft oder in
## welchen Schritten das geschieht, darf am Ergebnis nichts ändern.
func advance_to(usec: int) -> void:
	now_usec = maxi(now_usec, usec)
	for module: SimModule in _modules.values():
		module.advance_to(now_usec)


## Einziger Eingang für Spieleraktionen. Liefert false, wenn das Modul fehlt
## oder den Befehl nicht annimmt.
func submit(module_id: StringName, action: StringName, args: Dictionary = {}) -> bool:
	var module := get_module(module_id)
	return module != null and module.handle(action, args)
