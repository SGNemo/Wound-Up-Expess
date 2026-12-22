class_name Shapes
extends RefCounted
## Kurzschreibweisen für die wenigen Teile, die kein TinMesh sind (Bildschirme, Münzen).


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
