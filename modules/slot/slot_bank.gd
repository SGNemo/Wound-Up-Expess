extends GuestTable
## Drei kleine Automaten für Gäste.

const GAP := 0.82
const STOOL := preload("res://app/props/metal_stool_01.res")

var _screens: Array[MeshInstance3D] = []
var _on := Shapes.glowing(Color(1.0, 0.46, 0.18), 1.3)
var _off := Shapes.matte(Color(0.05, 0.04, 0.035))


func build(variant: int) -> void:
	var bank := TinMesh.new()
	for i in 3:
		var x := (i - 1) * GAP
		var look := i + variant * 3
		var color: Color = [Color(0.55, 0.16, 0.12), Color(0.3, 0.36, 0.3), Color(0.5, 0.33, 0.16)][look % 3]
		var crooked := Vector3(0, 0, [1.5, -1.0, 0.6][look % 3])
		bank.box(Vector3(0.68, 0.76, 0.56), [Color(0.2, 0.3, 0.25), Color(0.3, 0.2, 0.16)][look % 2], Vector3(x, 0.38, WALL_Z - 0.1))
		bank.box(Vector3(0.6, 0.72, 0.42), color, Vector3(x, 1.12, WALL_Z - 0.1), crooked)
		bank.cylinder(0.3, 0.3, 0.42, color, Vector3(x, 1.48, WALL_Z - 0.1), Vector3(90, 0, 0), TinMesh.Finish.LACQUER, 24)
		bank.ring(0.27, 0.32, Figures.BRASS, Vector3(x, 1.48, WALL_Z + 0.12), Vector3(90, 0, 0))
		bank.box(Vector3(0.66, 0.05, 0.52), Figures.BRASS, Vector3(x, 0.78, WALL_Z - 0.08), Vector3.ZERO, TinMesh.Finish.METAL)
		bank.box(Vector3(0.46, 0.32, 0.03), Figures.IRON, Vector3(x, 1.22, WALL_Z + 0.115), crooked)
		bank.cylinder(0.018, 0.018, 0.4, Figures.IRON, Vector3(x + 0.35, 1.22, WALL_Z), Vector3(0, 0, -8), TinMesh.Finish.METAL, 8)
		bank.sphere(0.045, Color(0.8, 0.2, 0.14), Vector3(x + 0.38, 1.43, WALL_Z), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.LACQUER, 10)
		bank.prop(STOOL, Vector3(x, 0.02, -0.8), Vector3(0, look * 37, 0), 0.82)
		var screen := Shapes.box(self, Vector3(0.4, 0.26, 0.02), _off, Vector3(x, 1.22, WALL_Z + 0.13), crooked)
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		screen.layers = Patina.INSIDE_LAYER
		_screens.append(screen)
		seats.append(Vector3(x, 0, -0.8))
		turns.append(130.0 + (look % 2) * 100.0)
	bank.build(self)


func refresh(_clock: float, taken: Array[bool]) -> void:
	for i in _screens.size():
		_screens[i].material_override = _on if taken[i] else _off
