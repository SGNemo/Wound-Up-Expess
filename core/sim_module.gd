class_name SimModule
extends RefCounted
## Basis für den Simulationsteil eines Moduls.


func advance_to(_now_usec: int) -> void:
	pass


func handle(_action: StringName, _args: Dictionary) -> bool:
	return false
