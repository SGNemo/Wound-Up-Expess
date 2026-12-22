class_name RouletteWheel
extends RefCounted
## Die Scheibe mit den Fächern. wheel.svg folgt RouletteGame.WHEEL im Uhrzeigersinn, die 0 oben.

const FACE := preload("res://modules/roulette/wheel.svg")
const PITS := 0.585  ## hier liegt die Kugel, Anteil des Radius


## Scheibe vor +Z.
static func disc(parent: Node3D, radius: float, material: ShaderMaterial, position := Vector3.ZERO) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	var result := Shapes.add_mesh(parent, quad, material, position)
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	result.layers = Patina.INSIDE_LAYER
	return result


static func make_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://modules/roulette/wheel.gdshader")
	material.set_shader_parameter("face", FACE)
	material.set_shader_parameter("surfaces", Patina.SURFACES)
	return material


## Ort auf der Scheibe, angle im Uhrzeigersinn von oben.
static func at(angle: float, radius: float, height := 0.0) -> Vector3:
	return Vector3(sin(angle) * radius, cos(angle) * radius, height)


static func pocket_angle(pocket: int) -> float:
	return TAU * pocket / RouletteGame.POCKETS
