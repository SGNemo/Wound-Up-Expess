class_name BonusProps
extends Node3D
## Was gerade mitfährt, steht auf der Theke, damit man es im Waggon sieht.

const PLACES: Array[Vector3] = [Vector3(-2.47, 1.04, -0.78), Vector3(-1.5, 1.04, -0.86), Vector3(-0.64, 1.04, -0.72)]
const Finish := TinMesh.Finish

var _items: Array[Node3D] = []


func show_boni(boni: Array[StringName]) -> void:
	for old in _items:
		old.queue_free()
	_items.clear()
	for i in mini(boni.size(), PLACES.size()):
		_items.append(_make(boni[i]).build(self, PLACES[i], [14.0, -10.0, -22.0][i]))


static func _make(id: StringName) -> TinMesh:
	var t := TinMesh.new().with_rust(0.25)
	var brass := Figures.BRASS
	var iron := Figures.IRON
	match id:
		&"schnapps":
			t.cylinder(0.075, 0.075, 0.24, Color(0.34, 0.17, 0.06), Vector3(0, 0.12, 0), Vector3.ZERO, Finish.LACQUER, 16)
			t.cylinder(0.075, 0.026, 0.09, Color(0.34, 0.17, 0.06), Vector3(0, 0.285, 0), Vector3.ZERO, Finish.LACQUER, 16)
			t.cylinder(0.026, 0.026, 0.09, Color(0.34, 0.17, 0.06), Vector3(0, 0.37, 0), Vector3.ZERO, Finish.LACQUER, 12)
			t.cylinder(0.02, 0.022, 0.045, Color(0.55, 0.4, 0.25), Vector3(0, 0.43, 0), Vector3.ZERO, Finish.WOOD, 10)
			t.cylinder(0.077, 0.077, 0.11, Color(0.72, 0.63, 0.46), Vector3(0, 0.13, 0), Vector3.ZERO, Finish.CLOTH, 16)
			for x: float in [-0.16, 0.15, 0.24]:
				t.cylinder(0.026, 0.034, 0.07, Color(0.6, 0.42, 0.2), Vector3(x, 0.035, 0.06 - absf(x) * 0.3), Vector3.ZERO, Finish.METAL, 12)
		&"grease":
			t.cylinder(0.12, 0.12, 0.15, Color(0.46, 0.13, 0.1), Vector3(0, 0.075, 0), Vector3.ZERO, Finish.LACQUER, 20)
			for y: float in [0.01, 0.145]:
				t.ring(0.108, 0.128, iron, Vector3(0, y, 0), Vector3.ZERO, Finish.METAL, 22)
			t.sphere(0.105, Color(0.85, 0.62, 0.24), Vector3(0, 0.15, 0), Vector3(1, 0.4, 1), Vector3.ZERO, Finish.LACQUER, 16)
			t.box(Vector3(0.03, 0.24, 0.012), Color(0.45, 0.31, 0.2), Vector3(0.06, 0.24, 0), Vector3(0, 20, -24), Finish.WOOD)
			t.cylinder(0.125, 0.125, 0.02, Color(0.46, 0.13, 0.1), Vector3(-0.2, 0.11, 0.05), Vector3(0, 0, 74), Finish.LACQUER, 20)
		&"ball":
			t.ring(0.07, 0.115, brass, Vector3(0, 0.03, 0), Vector3.ZERO, Finish.METAL, 22)
			t.sphere(0.125, Color(0.66, 0.63, 0.6), Vector3(0, 0.15, 0), Vector3.ONE, Vector3.ZERO, Finish.METAL, 24)
			t.box(Vector3(0.16, 0.09, 0.012), Color(0.72, 0.63, 0.46), Vector3(0.03, 0.045, 0.15), Vector3(-14, 16, 0), Finish.CLOTH)
		&"tips":
			t.with_joint(TinMesh.Joint.RIVETS_LEVEL, 0.01)
			t.cylinder(0.11, 0.11, 0.21, Color(0.2, 0.3, 0.27), Vector3(0, 0.105, 0), Vector3.ZERO, Finish.LACQUER, 20)
			t.with_joint(TinMesh.Joint.NONE)
			t.ring(0.09, 0.118, brass, Vector3(0, 0.21, 0), Vector3.ZERO, Finish.METAL, 22)
			t.cylinder(0.095, 0.095, 0.01, Color(0.03, 0.03, 0.03), Vector3(0, 0.205, 0), Vector3.ZERO, Finish.PLAIN, 18)
			for i in 6:
				t.cylinder(0.034, 0.034, 0.012, brass if i % 2 else Color(0.6, 0.3, 0.2), Vector3([0.0, 0.17, 0.22, 0.19, -0.03, 0.03][i], [0.235, 0.006, 0.006, 0.018, 0.22, 0.215][i], [0.0, 0.02, 0.07, 0.04, 0.03, -0.03][i]), Vector3([70, 0, 0, 5, 24, -20][i], i * 40, 0), Finish.METAL, 14)
		&"whistle":
			t.cylinder(0.075, 0.075, 0.085, brass, Vector3(0, 0.075, 0), Vector3(90, 0, 0), Finish.METAL, 22)
			t.box(Vector3(0.2, 0.045, 0.08), brass, Vector3(0.11, 0.125, 0), Vector3.ZERO, Finish.METAL)
			t.box(Vector3(0.035, 0.012, 0.084), Color(0.05, 0.04, 0.03), Vector3(0.055, 0.146, 0))
			t.ring(0.02, 0.034, iron, Vector3(-0.1, 0.09, 0), Vector3(90, 0, 0), Finish.METAL, 14)
			t.pipe([Vector3(-0.12, 0.07, 0), Vector3(-0.18, 0.012, 0.05), Vector3(-0.05, 0.012, 0.14), Vector3(0.14, 0.012, 0.12), Vector3(0.24, 0.012, 0.04)], 0.009, Color(0.45, 0.1, 0.08), Finish.CLOTH)
		&"gramophone":
			t.with_joint(TinMesh.Joint.RIVETS, 0.009)
			t.box(Vector3(0.3, 0.13, 0.28), Color(0.36, 0.22, 0.13), Vector3(0, 0.065, 0), Vector3.ZERO, Finish.WOOD)
			t.with_joint(TinMesh.Joint.NONE)
			t.cylinder(0.125, 0.125, 0.012, Color(0.04, 0.035, 0.035), Vector3(0, 0.142, 0), Vector3.ZERO, Finish.LACQUER, 24)
			t.cylinder(0.04, 0.04, 0.014, Color(0.55, 0.16, 0.1), Vector3(0, 0.143, 0), Vector3.ZERO, Finish.LACQUER, 16)
			t.pipe([Vector3(0.13, 0.12, -0.12), Vector3(0.13, 0.26, -0.13), Vector3(0.05, 0.31, -0.07)], 0.016, brass, Finish.METAL)
			# Trichter, offen nach vorn
			var tilt := Vector3(62, 18, 0)
			t.cylinder(0.022, 0.07, 0.16, brass, Vector3(0.03, 0.36, -0.03), tilt, Finish.METAL, 20)
			t.cylinder(0.07, 0.19, 0.12, brass, Vector3(0.07, 0.425, 0.09), tilt, Finish.METAL, 24)
			for i in 3:
				var wide := 0.165 - i * 0.05
				t.cylinder(wide, wide, 0.01, Color(0.36, 0.2, 0.07).darkened(i * 0.42), Vector3(0.087, 0.453, 0.143) + Vector3(0.27, 0.47, 0.84) * 0.002 * i, tilt, Finish.CLOTH, 24)
			t.pipe([Vector3(-0.15, 0.07, 0.0), Vector3(-0.21, 0.07, 0.0), Vector3(-0.21, 0.13, 0.0)], 0.01, iron, Finish.METAL)
	return t
