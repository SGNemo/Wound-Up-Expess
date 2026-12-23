class_name Props
## Fertige Dinge (Poly Haven, CC0), verkleinert von modelle.py. Alle teilen sich ein Bild,
## deshalb wird eine ganze Ecke mit hundert Dingen ein einziges Mesh (Bunch).

static var _meshes: Dictionary[StringName, ArrayMesh] = {}
static var _look: ShaderMaterial
static var _green: ShaderMaterial


static func _load() -> void:
	var file := FileAccess.open("res://modelle/dinge.bin", FileAccess.READ)
	var head_size := file.get_32()
	var size := file.get_32()
	var packed := file.get_32()
	var head: Dictionary = JSON.parse_string(file.get_buffer(head_size).get_string_from_utf8())
	var data := file.get_buffer(packed).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	for name: String in head:
		var at := int(head[name][0])
		var count := int(head[name][1])
		var spots := data.slice(at, at + count * 12).to_vector3_array()
		var normals := data.slice(at + count * 12, at + count * 24).to_vector3_array()
		var places := data.slice(at + count * 24, at + count * 32).to_vector2_array()
		var extra := data.slice(at + count * 32, at + count * 36).to_float32_array()
		var index := data.slice(at + count * 36, at + count * 36 + int(head[name][2]) * 4).to_int32_array()
		var colors := PackedColorArray()
		colors.resize(count)
		for i in count:
			colors[i] = Color(1, 1, 1, extra[i])
		for i in range(0, index.size(), 3):  # Godot dreht andersherum
			var kept := index[i + 1]
			index[i + 1] = index[i + 2]
			index[i + 2] = kept
		var tool := SurfaceTool.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = spots
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = places
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = index
		tool.create_from_arrays(arrays)
		tool.generate_tangents()
		_meshes[StringName(name)] = tool.commit()


static func mesh(name: StringName) -> ArrayMesh:
	if _meshes.is_empty():
		_load()
	return _meshes[name]


static func names() -> Array:
	if _meshes.is_empty():
		_load()
	return _meshes.keys()


static func look() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = load("res://modelle/dinge.gdshader")
		_look.set_shader_parameter(&"farbe", load("res://modelle/dinge.webp"))
		_look.set_shader_parameter(&"relief", load("res://modelle/dinge_relief.webp"))
	return _look


static func green() -> ShaderMaterial:
	if _green == null:
		_green = ShaderMaterial.new()
		_green.shader = load("res://modelle/gruen.gdshader")
		_green.set_shader_parameter(&"farbe", load("res://modelle/gruen.webp"))
	return _green


## Ein einzelnes Ding, das sich bewegen darf.
static func one(parent: Node3D, name: StringName, at: Vector3, turn := Vector3.ZERO, scale := 1.0) -> MeshInstance3D:
	var node := Kit.show(parent, mesh(name), at, look(), turn)
	node.scale = Vector3.ONE * scale
	return node


## Viele gleiche auf einmal, für Wald und Wiese.
static func many(parent: Node3D, name: StringName, spots: Array[Transform3D], material: Material, far := 0.0, shadow := true) -> MultiMeshInstance3D:
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = mesh(name)
	crowd.instance_count = spots.size()
	for i in spots.size():
		crowd.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = crowd
	node.material_override = material
	node.visibility_range_end = far
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Sammelt stehende Dinge einer Ecke und macht daraus ein Mesh.
class Bunch:
	var tool := SurfaceTool.new()
	var node: Node3D
	var walls: StaticBody3D

	func _init(parent: Node3D, at := Vector3.ZERO) -> void:
		node = Node3D.new()
		node.position = at
		parent.add_child(node)
		walls = StaticBody3D.new()
		node.add_child(walls)
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	## solid: Größe des Hindernisses, null heißt durchlässig.
	func put(name: StringName, at: Vector3, turn := 0.0, scale := 1.0, solid := Vector3.ZERO, tilt := Vector3.ZERO) -> Bunch:
		var basis := Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(turn), deg_to_rad(tilt.z)))
		tool.append_from(Props.mesh(name), 0, Transform3D(basis.scaled(Vector3.ONE * scale), at))
		if solid != Vector3.ZERO:
			wall(solid, at + Vector3(0, solid.y / 2.0, 0), turn)
		return self

	func wall(size: Vector3, at: Vector3, turn := 0.0) -> void:
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = size
		shape.shape = form
		shape.position = at
		shape.rotation_degrees.y = turn
		walls.add_child(shape)

	func done() -> Node3D:
		var shown := MeshInstance3D.new()
		shown.mesh = tool.commit()
		shown.material_override = Props.look()
		node.add_child(shown)
		return node
