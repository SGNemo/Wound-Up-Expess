class_name ModuleView
extends Node3D
## Basis für den sichtbaren Teil eines Moduls. Liest die Simulation, ändert sie nie.
## Was der Spieler tut, geht als Befehl über submitted hinaus.

signal submitted(module_id: StringName, action: StringName, args: Dictionary)

## Beides steht schon vor setup() bereit.
var simulation: Simulation
var stage: Stage


## sim ist null, wenn das Modul nur aus Kulisse besteht.
func setup(_sim: SimModule) -> void:
	pass


## Läuft einmal pro gezeichnetem Bild. delta nur für Zierbewegungen, nie für Spielregeln.
func refresh(_delta: float) -> void:
	pass
