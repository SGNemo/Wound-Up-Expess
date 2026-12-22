extends Node3D
## Einfache Gestalt aus grauen Formen. Alles kippt um die Füße.

var kippen := 0.0  ## 0 = steht, 1 = liegt
var kippseite := 1.0

var _koerper := Node3D.new()
var _stapel: Array[MeshInstance3D] = []
var _takt := 0.0


func _init(mantel: Color, kopf: Color, schnauze := 0.0, ohren := false) -> void:
	add_child(_koerper)
	var rumpf := CapsuleMesh.new()
	rumpf.radius = 0.27
	rumpf.height = 1.15
	_teil(rumpf, Vector3(0, 0.62, 0), mantel)
	var rund := SphereMesh.new()
	rund.radius = 0.22
	rund.height = 0.44
	_teil(rund, Vector3(0, 1.36, 0), kopf)
	if schnauze > 0.0:
		var kegel := CylinderMesh.new()
		kegel.top_radius = 0.02
		kegel.bottom_radius = 0.11
		kegel.height = schnauze
		_teil(kegel, Vector3(0, 1.33, 0.2 + schnauze * 0.4), kopf.darkened(0.25)).rotation.x = PI / 2
	else:
		var schirm := CylinderMesh.new()
		schirm.top_radius = 0.24
		schirm.bottom_radius = 0.26
		schirm.height = 0.14
		_teil(schirm, Vector3(0, 1.54, 0), mantel.darkened(0.4))
	if ohren:
		for seite: float in [-1.0, 1.0]:
			var ohr := CylinderMesh.new()
			ohr.top_radius = 0.0
			ohr.bottom_radius = 0.09
			ohr.height = 0.24
			_teil(ohr, Vector3(seite * 0.13, 1.6, 0), kopf)


func bewege(delta: float, tempo: float, neigung: float) -> void:
	_takt += delta * (3.0 + tempo * 3.4)
	var ziel := Vector3(0, absf(sin(_takt)) * 0.05 * minf(tempo, 2.0), 0)
	_koerper.position = _koerper.position.lerp(ziel, minf(1.0, delta * 20.0))
	# Wer steht, stemmt sich gegen die Schräglage. Wer fällt, fällt mit ihr.
	_koerper.global_rotation = Vector3(0, 0, 0)
	_koerper.global_basis = Basis(Vector3.BACK, deg_to_rad(neigung) * 0.8 * (1.0 - kippen) - kippseite * kippen * 1.45) * Basis(Vector3.UP, rotation.y)
	if kippen > 0.0:
		_koerper.position.y += 0.2 * kippen


## So viele Chips trägt die Gestalt vor sich her.
func zeige_stapel(menge: int, material: Material) -> void:
	while _stapel.size() < menge:
		var scheibe := CylinderMesh.new()
		scheibe.top_radius = 0.15
		scheibe.bottom_radius = 0.15
		scheibe.height = 0.05
		var chip := MeshInstance3D.new()
		chip.mesh = scheibe
		chip.material_override = material
		var nummer := _stapel.size()
		chip.position = Vector3(-0.17 if nummer % 2 else 0.17, 0.8 + nummer / 2 * 0.055, 0.36)
		_koerper.add_child(chip)
		_stapel.append(chip)
	for i in _stapel.size():
		_stapel[i].visible = i < menge


func _teil(netz: Mesh, ort: Vector3, ton: Color) -> MeshInstance3D:
	var teil := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = ton
	material.roughness = 0.8
	teil.mesh = netz
	teil.material_override = material
	teil.position = ort
	_koerper.add_child(teil)
	return teil
