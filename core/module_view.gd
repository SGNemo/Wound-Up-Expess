class_name ModuleView
extends Node3D
## Basis für den sichtbaren Teil eines Moduls. Liest die Simulation, ändert sie nie.


## sim ist null, wenn das Modul nur aus Kulisse besteht.
func setup(_sim: SimModule) -> void:
	pass


## Läuft einmal pro gezeichnetem Bild.
func refresh() -> void:
	pass
