class_name TinMesh
extends RefCounted
## Fügt viele kleine Teile zu einem Mesh mit höchstens zwei Zeichenaufrufen zusammen:
## Lack (farbig) und Metall. Die Farbe steckt in den Eckpunkten.

enum Finish { LACQUER, METAL }

static var _materials: Array[StandardMaterial3D] = []

var _parts: Array[Dictionary] = [{}, {}]


func box(size: Vector3, color: Color, position: Vector3, rotation := Vector3.ZERO, finish := Finish.LACQUER) -> TinMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(mesh, color, position, rotation, Vector3.ONE, finish)


func cylinder(bottom: float, top: float, height: float, color: Color, position: Vector3, rotation := Vector3.ZERO, finish := Finish.LACQUER) -> TinMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 1
	return add(mesh, color, position, rotation, Vector3.ONE, finish)


func sphere(radius: float, color: Color, position: Vector3, stretch := Vector3.ONE, rotation := Vector3.ZERO, finish := Finish.LACQUER) -> TinMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	return add(mesh, color, position, rotation, stretch, finish)


func ring(inner: float, outer: float, color: Color, position: Vector3, rotation := Vector3.ZERO, finish := Finish.METAL) -> TinMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 20
	mesh.ring_segments = 8
	return add(mesh, color, position, rotation, Vector3.ONE, finish)


func add(mesh: PrimitiveMesh, color: Color, position: Vector3, rotation: Vector3, stretch: Vector3, finish: Finish) -> TinMesh:
	var place := Transform3D(Basis.from_euler(rotation * (PI / 180.0)).scaled_local(stretch), position)
	var normals_basis := place.basis.inverse().transposed()
	var arrays := mesh.get_mesh_arrays()
	var part := _parts[finish]
	if part.is_empty():
		part.merge({"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()})
	var first: int = part["v"].size()
	for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		part["v"].append(place * vertex)
		part["c"].append(color)
	for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		part["n"].append((normals_basis * normal).normalized())
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		part["i"].append(first + index)
	return self


func build(parent: Node3D, position := Vector3.ZERO, turn := 0.0) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for finish in _parts.size():
		var part := _parts[finish]
		if part.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part["v"]
		arrays[Mesh.ARRAY_NORMAL] = part["n"]
		arrays[Mesh.ARRAY_COLOR] = part["c"]
		arrays[Mesh.ARRAY_INDEX] = part["i"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(finish))
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.rotation_degrees.y = turn
	parent.add_child(instance)
	return instance


static func _material(finish: int) -> StandardMaterial3D:
	if _materials.is_empty():
		_materials = [Shapes.tin(Color.WHITE, 0.3, 0.25), Shapes.tin(Color.WHITE, 0.85, 0.25)]
		for material in _materials:
			material.vertex_color_use_as_albedo = true
			material.vertex_color_is_srgb = true
	return _materials[finish]
