class_name EdgeSign
extends Node3D
## Schild über einem Stellplatz mit dem Hausvorteil, der dort gilt. Je gieriger, desto röter.

const TONES: Array[Color] = [Color(0.55, 0.75, 0.5), Color(0.95, 0.85, 0.71), Color(1.0, 0.6, 0.24), Color(1.0, 0.27, 0.1)]

var _text := Label3D.new()


func _init() -> void:
	var tin := TinMesh.new()
	tin.with_joint(TinMesh.Joint.RIVETS, 0.012)
	tin.box(Vector3(0.66, 0.31, 0.03), Color(0.1, 0.075, 0.06), Vector3.ZERO)
	tin.with_joint(TinMesh.Joint.NONE)
	for side: float in [-1.0, 1.0]:
		tin.barrel(0.007, 0.22, Figures.IRON, Vector3(side * 0.26, 0.25, 0), Vector3.ZERO, TinMesh.Finish.METAL, 6)
	tin.build(self)
	_text.font = Hud.FONT
	_text.font_size = 80
	_text.pixel_size = 0.0025
	_text.outline_size = 0
	_text.position = Vector3(0, -0.005, 0.018)
	add_child(_text)


func show_edge(rules: GameRules, level: int) -> void:
	_text.text = "%d %%" % EdgeRow.percent(rules, level)
	_text.modulate = TONES[level]
