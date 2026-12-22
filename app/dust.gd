class_name Dust
extends MultiMeshInstance3D
## Staubkörner im Lampenlicht, alle zusammen ein Zeichenaufruf. Stehen still, solange niemand advance ruft.

var _material := ShaderMaterial.new()
var _clock := 0.0


## clouds: je [Mitte, Halbachsen, Anzahl, Helligkeit]. size ist der Durchmesser eines Korns.
func _init(clouds: Array, size: float, drift: float, color := Color(1.0, 0.78, 0.5)) -> void:
	_material.shader = preload("res://app/dust.gdshader")
	_material.set_shader_parameter("color", color)
	var quad := QuadMesh.new()
	quad.material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	var count := 0
	for cloud: Array in clouds:
		count += cloud[2]
	multimesh.instance_count = count
	var random := RandomNumberGenerator.new()
	random.seed = 17
	var i := 0
	for cloud: Array in clouds:
		var reach: Vector3 = cloud[1]
		for k: int in cloud[2]:
			var at: Vector3 = cloud[0] + Vector3(random.randf_range(-reach.x, reach.x), random.randf_range(-reach.y, reach.y), random.randf_range(-reach.z, reach.z))
			multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at))
			# drift rechnet in Korngrößen, weil der Platz schon verkleinert ist
			multimesh.set_instance_custom_data(i, Color(random.randf(), random.randf(), drift / size, cloud[3]))
			i += 1
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func advance(delta: float) -> void:
	_clock += delta
	_material.set_shader_parameter("clock", _clock)
