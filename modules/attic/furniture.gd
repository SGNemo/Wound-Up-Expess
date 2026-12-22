class_name Furniture
extends RefCounted
## Möbel in echter Größe (Poly Haven, CC0). Alle teilen sich ein Material und werden zu wenigen
## Stücken verschmolzen: ein Zeichenaufruf je Ecke des Dachbodens statt einem je Möbel.

const FOLDER := "res://modules/attic/furniture/%s.res"
const TINT := Color(0.8, 0.76, 0.72)

static var _material: ShaderMaterial

var _tool := SurfaceTool.new()


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://modules/attic/furniture/furniture.gdshader")
		_material.set_shader_parameter("surfaces", preload("res://modules/attic/furniture/furniture.webp"))
		_material.set_shader_parameter("bumps", preload("res://modules/attic/furniture/furniture_normal.webp"))
	return _material


## Das Möbel steht mit seiner tiefsten Stelle auf at.y.
func put(model: String, at: Vector3, turn := 0.0, size := 1.0, tilt := Vector3.ZERO, shade := TINT) -> Furniture:
	var mesh: ArrayMesh = load(FOLDER % model)
	var place := Transform3D(Basis.from_euler(Vector3(tilt.x, turn, tilt.z) * PI / 180.0).scaled(Vector3.ONE * size), at)
	place.origin.y += at.y - (place * mesh.get_aabb()).position.y
	var arrays := mesh.surface_get_arrays(0)
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(shade.srgb_to_linear())
	arrays[Mesh.ARRAY_COLOR] = colors
	var tinted := ArrayMesh.new()
	tinted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tool.append_from(tinted, 0, place)
	return self


func build(parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _tool.commit()
	node.material_override = material()
	parent.add_child(node)
	return node
