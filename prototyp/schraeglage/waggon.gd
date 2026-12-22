extends Node3D
## Der graue Kasten: Boden, Wände, Tische, Kasse und die Schienen vor dem Fenster.
## Der Kasten selbst steht still. Schief werden nur Schwerkraft und Kamera.

const HALB := 7.0  ## halbe Breite, links und rechts sind die Türen offen
const TIEFE := 2.0
const TISCH := Vector3(-0.4, 0.95, -0.35)
const TISCH_RADIUS := 1.25
const KASSE := Vector3(5.1, 0.0, -1.1)
const THEKE := Vector3(-5.0, 0.0, -1.55)
const SCHWELLEN := 60
const ABSTAND := 1.7
const ROT := Color(0.85, 0.2, 0.14)
const SCHWARZ := Color(0.13, 0.14, 0.17)

var kugel: MeshInstance3D
var _schwellen := MultiMesh.new()
var _masten := MultiMesh.new()


func _ready() -> void:
	var grau := Color(0.42, 0.41, 0.4)
	_kasten(Vector3(HALB * 2, 0.4, TIEFE * 2), Vector3(0, -0.2, 0), Color(0.36, 0.33, 0.3))
	_kasten(Vector3(HALB * 2, 1.7, 0.2), Vector3(0, 0.85, -TIEFE - 0.1), grau)
	_kasten(Vector3(HALB * 2, 0.35, 0.2), Vector3(0, 4.3, -TIEFE - 0.1), grau)
	for i in 5:
		_kasten(Vector3(0.22, 2.6, 0.2), Vector3(-HALB + i * HALB / 2.0, 3.0, -TIEFE - 0.1), grau)
	for seite: float in [-1.0, 1.0]:  # Stirnwände, in der Mitte die offene Tür
		_kasten(Vector3(0.2, 1.5, 0.95), Vector3(seite * HALB, 0.75, -TIEFE + 0.45), grau)
		_kasten(Vector3(0.2, 0.5, 0.95), Vector3(seite * HALB, 0.25, TIEFE - 0.45), grau)
		_schild("TÜR", Vector3(seite * (HALB - 0.1), 1.9, 0.1), 40, Color(0.7, 0.68, 0.6))
	_kasten(Vector3(HALB * 2, 0.22, 0.16), Vector3(0, 0.11, TIEFE + 0.08), grau)
	_kasten(Vector3(HALB * 2, 4.0, 0.1), Vector3(0, 2.0, TIEFE + 0.2), grau, false)

	_kasten(Vector3(3.2, 0.95, 0.7), THEKE + Vector3(0, 0.475, 0), Color(0.45, 0.34, 0.25))
	_kasten(Vector3(1.3, 0.8, 0.9), KASSE + Vector3(0, 0.4, 0), Color(0.75, 0.56, 0.2))
	_schild("KASSE", KASSE + Vector3(0, 1.25, 0.3), 56, Color(1.0, 0.82, 0.4))

	# Der Kugeltisch, links Rot, rechts Schwarz.
	for seite: float in [-1.0, 1.0]:
		var flaeche := MeshInstance3D.new()
		flaeche.mesh = _halbe_scheibe(TISCH_RADIUS, seite)
		flaeche.material_override = farbe(ROT if seite < 0.0 else SCHWARZ)
		flaeche.position = TISCH
		add_child(flaeche)
	var rand := TorusMesh.new()
	rand.inner_radius = TISCH_RADIUS
	rand.outer_radius = TISCH_RADIUS + 0.14
	_netz(rand, TISCH, Color(0.7, 0.55, 0.3))
	var fuss := CylinderMesh.new()
	fuss.top_radius = 0.5
	fuss.bottom_radius = 0.75
	fuss.height = 0.88
	_netz(fuss, Vector3(TISCH.x, 0.44, TISCH.z), Color(0.3, 0.27, 0.25))
	var koerper := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var walze := CylinderShape3D.new()
	walze.radius = 0.75
	walze.height = 0.95
	form.shape = walze
	koerper.add_child(form)
	koerper.position = Vector3(TISCH.x, 0.475, TISCH.z)
	add_child(koerper)
	var rund := SphereMesh.new()
	rund.radius = 0.13
	rund.height = 0.26
	kugel = _netz(rund, TISCH + Vector3(0, 0.16, 0), Color(0.97, 0.95, 0.88))

	# Draußen: Boden, Schwellen, Masten.
	var land := PlaneMesh.new()
	land.size = Vector2(300, 240)
	_netz(land, Vector3(0, -1.6, -100), Color(0.16, 0.17, 0.2))
	_schwellen = _viele(Vector3(3.4, 0.12, 0.5), SCHWELLEN, Color(0.62, 0.55, 0.42))
	_masten = _viele(Vector3(0.22, 4.0, 0.22), 24, Color(0.5, 0.48, 0.46))


## Zeichnet die Schienen, wie sie vom Zug aus zu sehen sind.
func zeige_strecke(strecke: RefCounted, weg: float) -> void:
	var gefahren := weg * 9.0
	var versatz := fmod(gefahren, ABSTAND)
	var x := 0.0
	var richtung := 0.0
	var mast := 0
	for i in SCHWELLEN:
		var voraus := i * ABSTAND - versatz + 4.0
		var kurve: float = strecke.biegung(weg + voraus / 9.0)
		richtung -= kurve * 0.028  # was nach rechts rutscht, liegt in einer Linkskurve
		x += richtung * ABSTAND
		var dreh := Basis(Vector3.UP, -richtung)
		_schwellen.set_instance_transform(i, Transform3D(dreh, Vector3(x, -1.5, -voraus)))
		var nummer := int(floorf(gefahren / ABSTAND)) + i
		if nummer % 5 == 0 and mast < _masten.instance_count - 1:
			for seite: float in [-1.0, 1.0]:
				_masten.set_instance_transform(mast, Transform3D(dreh, Vector3(x + seite * 6.0, 0.4, -voraus)))
				mast += 1
	for i in range(mast, _masten.instance_count):
		_masten.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -50, 0)))


static func farbe(ton: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = ton
	material.roughness = 0.85
	return material


func _viele(mass: Vector3, menge: int, ton: Color) -> MultiMesh:
	var netz := BoxMesh.new()
	netz.size = mass
	netz.material = farbe(ton)
	var viele := MultiMesh.new()
	viele.transform_format = MultiMesh.TRANSFORM_3D
	viele.mesh = netz
	viele.instance_count = menge
	var teil := MultiMeshInstance3D.new()
	teil.multimesh = viele
	teil.custom_aabb = AABB(Vector3(-150, -60, -200), Vector3(300, 80, 220))
	add_child(teil)
	return viele


func _kasten(mass: Vector3, ort: Vector3, ton: Color, sichtbar := true) -> void:
	var koerper := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var kiste := BoxShape3D.new()
	kiste.size = mass
	form.shape = kiste
	koerper.add_child(form)
	koerper.position = ort
	add_child(koerper)
	if sichtbar:
		var netz := BoxMesh.new()
		netz.size = mass
		_netz(netz, ort, ton)


func _netz(netz: Mesh, ort: Vector3, ton: Color) -> MeshInstance3D:
	var teil := MeshInstance3D.new()
	teil.mesh = netz
	teil.material_override = farbe(ton)
	teil.position = ort
	add_child(teil)
	return teil


func _schild(text: String, ort: Vector3, groesse: int, ton: Color) -> void:
	var schild := Label3D.new()
	schild.text = text
	schild.font_size = groesse
	schild.pixel_size = 0.006
	schild.modulate = ton
	schild.outline_size = 14
	schild.position = ort
	add_child(schild)


func _halbe_scheibe(radius: float, seite: float) -> ArrayMesh:
	var werkzeug := SurfaceTool.new()
	werkzeug.begin(Mesh.PRIMITIVE_TRIANGLES)
	werkzeug.set_normal(Vector3.UP)
	for i in 24:
		var a := -PI / 2 + PI * i / 24.0
		var b := -PI / 2 + PI * (i + 1) / 24.0
		var p := Vector3(cos(a) * seite, 0, sin(a)) * radius
		var q := Vector3(cos(b) * seite, 0, sin(b)) * radius
		for punkt: Vector3 in ([Vector3.ZERO, p, q] if seite > 0.0 else [Vector3.ZERO, q, p]):
			werkzeug.add_vertex(punkt + Vector3(0, 0.03, 0))
	return werkzeug.commit()
