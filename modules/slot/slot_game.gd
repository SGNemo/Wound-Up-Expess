class_name SlotGame
extends GameRules
## Quoten des Automaten: Vielfaches des Einsatzes -> Chance in Promille.

const NORMAL := {2: 200, 3: 80, 5: 30, 12: 5}  ## zahlt 85 % zurück
## Der alte Automat ist zu deinen Gunsten kaputt und zahlt rund 129 % zurück.
const LUCKY := {2: 300, 3: 130, 5: 40, 12: 8}

var lucky_table := PayTable.new(LUCKY)


func _init() -> void:
	guest_table = PayTable.new(NORMAL)
