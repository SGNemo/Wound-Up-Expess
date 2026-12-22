class_name Breath
extends MultiMeshInstance3D
## Rauch aller Figuren eines Raums: ein Zeichenaufruf, und nur solange welcher in der Luft liegt.

const PUFFS := 40

var _material := ShaderMaterial.new()
var _next := 0
var _clock := 0.0
var _ends := 0.0


## Der Rauch hängt am Raum, nicht an der Figur, damit er stehen bleibt, wenn sie sich bewegt.
static func of(room: Node3D) -> Breath:
	var found := room.get_node_or_null(^"Breath") as Breath
	if found == null:
		found = Breath.new()
		found.name = "Breath"
		room.add_child(found)
	return found


func _init() -> void:
	_material.shader = preload("res://app/breath.gdshader")
	_material.set_shader_parameter("puffs", Haze.PUFFS)
	var quad := QuadMesh.new()
	quad.material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = PUFFS
	for i in PUFFS:
		multimesh.set_instance_custom_data(i, Color(-100.0, 1.0, 0.0, 0.0))
	custom_aabb = AABB(Vector3(-10, -1, -4), Vector3(20, 6, 8))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	set_process(false)


## from und way im Raum: wo die Wolke beginnt und wie weit der Atem sie treibt.
func puff(from: Vector3, way: Vector3, size := 0.3, seconds := 2.6, strength := 0.5) -> void:
	multimesh.set_instance_transform(_next, Transform3D(Basis(Vector3(size, 0, 0), way, Vector3(0, 0, size)), from))
	multimesh.set_instance_custom_data(_next, Color(_clock, seconds, strength, randf()))
	_next = (_next + 1) % PUFFS
	_ends = maxf(_ends, _clock + seconds)
	visible = true
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	_material.set_shader_parameter("clock", _clock)
	if _clock > _ends:
		visible = false
		set_process(false)
		# Klein halten, sonst wird die Uhr im Shader mit den Stunden ungenau.
		_clock = 0.0
		_ends = 0.0
		for i in PUFFS:
			multimesh.set_instance_custom_data(i, Color(-100.0, 1.0, 0.0, 0.0))
