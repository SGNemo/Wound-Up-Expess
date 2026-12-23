class_name Item
extends RigidBody3D
## Etwas zum Greifen, Werfen und Befördern.

var kind: StringName
var value := 1
var size := 0.3
var held := false
var wild := false  ## liegt noch draußen und wird von der Demo bewegt
var offered := false  ## gehört schon zu einer Bestellung
var title := ""
var no := 0  ## Nummer im Coop


func _init(what: StringName, radius: float, name_shown: String, worth := 1) -> void:
	kind = what
	size = radius
	title = name_shown
	value = worth
	mass = 0.5
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = Vector3.ONE * radius * 2.0
	shape.shape = form
	add_child(shape)
	collision_layer = 2
	collision_mask = 3
	continuous_cd = true
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.8
	physics_material_override.bounce = 0.15


func rest(still: bool) -> void:
	freeze = still
	collision_layer = 0 if still else 2
	collision_mask = 0 if still else 3
