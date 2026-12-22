class_name Shapes
extends RefCounted
## Kurzschreibweisen für einfache Formen und Materialien.


static func add_mesh(parent: Node3D, mesh: Mesh, material: Material, position: Vector3, rotation := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = rotation
	parent.add_child(instance)
	return instance


static func box(parent: Node3D, size: Vector3, material: Material, position: Vector3, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add_mesh(parent, mesh, material, position, rotation)


## Zylinder entlang Y; mit rotation kippen.
static func cylinder(parent: Node3D, radius: float, height: float, material: Material, position: Vector3, rotation := Vector3.ZERO, top_radius := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 1
	return add_mesh(parent, mesh, material, position, rotation)


static func torus(parent: Node3D, inner: float, outer: float, material: Material, position: Vector3, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 24
	mesh.ring_segments = 10
	return add_mesh(parent, mesh, material, position, rotation)


## Lackiertes Blech: farbiger, glatter Lack mit Metallanteil.
static func tin(color: Color, metallic := 0.45, roughness := 0.22) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


static func matte(color: Color) -> StandardMaterial3D:
	return tin(color, 0.0, 0.85)


static func glowing(color: Color, energy: float) -> StandardMaterial3D:
	var material := matte(color)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
