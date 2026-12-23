class_name Zottel
extends Node3D
## Eine Figur: Körper aus koerper.py, Fell, Gesicht. Wie sie sich bewegt, steht in puppe.gd.

const BONES: Array[StringName] = [&"hips", &"belly", &"chest", &"head", &"jaw",
	&"arm_l", &"fore_l", &"hand_l", &"arm_r", &"fore_r", &"hand_r",
	&"leg_l", &"shin_l", &"foot_l", &"leg_r", &"shin_r", &"foot_r", &"tuft", &"ear_l", &"ear_r"]
const PARTS: Array[StringName] = [&"fell", &"ohren", &"haende"]  ## was man tauschen kann
const EARS: Dictionary[String, float] = {"lulatsch": 0.09, "kugel": 0.17, "birne": 0.23, "schrank": 0.045}  ## Länge in Metern
static var LAYERS := 20  ## Fellschichten, weniger = schneller

static var _sheet: Dictionary = {}
static var _meshes: Dictionary = {}
static var _shades: Dictionary = {}

var kind := ""
var sheet: Dictionary
var wears: Dictionary[StringName, String] = {}  ## Teil -> von wem es ist, "" = gerupft
var swell: Dictionary[StringName, Vector2] = {&"ohren": Vector2(1, 0), &"haende": Vector2(1, 0)}  ## Größe gegenüber den eigenen, Tempo
var skeleton := Skeleton3D.new()
var body: MeshInstance3D
var fur: ShaderMaterial
var joints: Dictionary[String, Vector3] = {}
var eyes: Array[Node3D] = []  ## links, rechts
var lids: Array[ShaderMaterial] = []
var irises: Array[ShaderMaterial] = []
var head := Node3D.new()  ## läuft mit dem Kopf mit
var jaw := Node3D.new()
var tuft := Node3D.new()


static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func hue(a: Array) -> Color:
	return Color(a[0], a[1], a[2])


func _init(which: String) -> void:
	kind = which
	for part in PARTS:
		wears[part] = which
	if _sheet.is_empty():
		_sheet = JSON.parse_string(FileAccess.get_file_as_string("res://figuren/koerper.json"))
	sheet = _sheet[which]
	for key: String in sheet["joints"]:
		joints[key] = v3(sheet["joints"][key])
	_bones()
	fur = ShaderMaterial.new()
	fur.shader = load("res://figuren/fell.gdshader")
	fur.set_shader_parameter("hair", sheet["fur"])
	fur.set_shader_parameter("fur", hue(sheet["color"]))
	fur.set_shader_parameter("fur_light", hue(sheet["light"]))
	fur.set_shader_parameter("skin", hue(sheet["skin"]))
	body = MeshInstance3D.new()
	body.mesh = _mesh(which)
	body.material_override = fur
	body.extra_cull_margin = 1.0
	skeleton.add_child(body)
	body.skeleton = ^".."
	# Schatten wirft nur der Körper. Täten es alle Fellschichten, stünden dunkle Punkte im Fell, die bei jeder Bewegung springen.
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade := MeshInstance3D.new()
	shade.mesh = _shades[which]
	shade.material_override = StandardMaterial3D.new()
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.extra_cull_margin = 1.0
	skeleton.add_child(shade)
	shade.skeleton = ^".."
	for node: Node3D in [head, jaw, tuft]:
		skeleton.add_child(node)
	head.position = joints["head"]
	jaw.position = joints["jaw"]
	tuft.position = joints["tuft"]
	_face()
	_hair()


## Trägt ab jetzt Fell, Ohren oder Hände von jemand anderem. Fell von "" heißt: nackt.
func wear(part: StringName, from: String) -> void:
	wears[part] = from
	if part != &"fell":
		return
	var other: Dictionary = _sheet[from if from != "" else kind]
	var bare := hue(sheet["skin"]).lerp(Color(0.90, 0.62, 0.55), 0.5)
	fur.set_shader_parameter("hair", other["fur"] if from != "" else 0.0012)
	fur.set_shader_parameter("fur", hue(other["color"]) if from != "" else bare)
	fur.set_shader_parameter("fur_light", hue(other["light"]) if from != "" else bare.lightened(0.12))
	for lid in lids:
		lid.set_shader_parameter("tone", hue(other["color"]).lerp(bare, 0.10) if from != "" else bare)


static func swap(a: Zottel, b: Zottel, part: StringName) -> void:
	var mine := a.wears[part]
	a.wear(part, b.wears[part])
	b.wear(part, mine)


## So groß soll das Teil an diesem Körper sein. Unterschiede sind absichtlich übertrieben.
func fit(part: StringName) -> float:
	var from := wears[part]
	if from == kind or from == "":
		return 1.0
	if part == &"ohren":
		return clampf(EARS[from] / EARS[kind], 0.3, 3.2)
	return clampf(pow(_palm(from) / _palm(kind), 1.7), 0.5, 2.6)


static func _palm(which: String) -> float:
	var at: Dictionary = _sheet[which]["joints"]
	return v3(at["tip"]).distance_to(v3(at["wrist"]))


## Ruhelage jedes Knochens: nur ein Ort, keine Drehung. Alle liegen flach nebeneinander, die Puppe setzt sie einzeln.
func rest_of(bone: StringName) -> Vector3:
	var side := -1.0 if bone.ends_with("_r") else 1.0
	var at: Vector3
	match String(bone).trim_suffix("_l").trim_suffix("_r"):
		"arm": at = joints["shoulder"]
		"fore": at = joints["elbow"]
		"hand": at = joints["wrist"]
		"leg": at = joints["hip"]
		"shin": at = joints["knee"]
		"foot": at = joints["ankle"]
		var other: at = joints[other]
	return Vector3(at.x * side, at.y, at.z) if side < 0.0 else at


func _bones() -> void:
	add_child(skeleton)
	for bone in BONES:
		var i := skeleton.add_bone(bone)
		var rest := Transform3D(Basis(), rest_of(bone))
		skeleton.set_bone_rest(i, rest)
		skeleton.set_bone_pose(i, rest)


static func _mesh(which: String) -> ArrayMesh:
	if _meshes.has(which):
		return _meshes[which]
	var file := FileAccess.open("res://figuren/%s.bin" % which, FileAccess.READ)
	var n := file.get_32()
	var m := file.get_32()
	var points := _v3s(file.get_buffer(n * 12))
	var normals := _v3s(file.get_buffer(n * 12))
	var paint := file.get_buffer(n * 16).to_float32_array()
	var bones := file.get_buffer(n * 16).to_int32_array()
	var weights := file.get_buffer(n * 16).to_float32_array()
	var tris := file.get_buffer(m * 4).to_int32_array()
	var colors := PackedColorArray()
	var custom := PackedFloat32Array()
	colors.resize(n)
	custom.resize(n * 4)
	for i in n:
		colors[i] = Color(paint[i * 4 + 1], paint[i * 4 + 2], paint[i * 4 + 3])
		custom[i * 4] = points[i].x
		custom[i * 4 + 1] = points[i].y
		custom[i * 4 + 2] = points[i].z
		custom[i * 4 + 3] = paint[i * 4]
	if not _shades.has(which):
		var plain := []
		plain.resize(Mesh.ARRAY_MAX)
		plain[Mesh.ARRAY_VERTEX] = points
		plain[Mesh.ARRAY_NORMAL] = normals
		plain[Mesh.ARRAY_BONES] = bones
		plain[Mesh.ARRAY_WEIGHTS] = weights
		plain[Mesh.ARRAY_INDEX] = tris
		var shade := ArrayMesh.new()
		shade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plain)
		_shades[which] = shade
	var hairy := PackedInt32Array()  # nur wo Fell wächst, braucht es Schichten
	for i in range(0, m, 3):
		if maxf(paint[tris[i] * 4], maxf(paint[tris[i + 1] * 4], paint[tris[i + 2] * 4])) > 0.04:
			hairy.append_array([tris[i], tris[i + 1], tris[i + 2]])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var no := PackedVector3Array()
	var c := PackedColorArray()
	var cu := PackedFloat32Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	for layer in LAYERS + 1:
		p.append_array(points)
		no.append_array(normals)
		c.append_array(colors)
		cu.append_array(custom)
		bo.append_array(bones)
		we.append_array(weights)
		var level := PackedVector2Array()
		level.resize(n)
		level.fill(Vector2(float(layer) / LAYERS, 0.0))
		uv.append_array(level)
		var part := tris.duplicate() if layer == 0 else hairy.duplicate()
		if layer > 0:
			for i in part.size():
				part[i] += n * layer
		index.append_array(part)
	all[Mesh.ARRAY_VERTEX] = p
	all[Mesh.ARRAY_NORMAL] = no
	all[Mesh.ARRAY_COLOR] = c
	all[Mesh.ARRAY_CUSTOM0] = cu
	all[Mesh.ARRAY_BONES] = bo
	all[Mesh.ARRAY_WEIGHTS] = we
	all[Mesh.ARRAY_TEX_UV2] = uv
	all[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_meshes[which] = mesh
	return mesh


## Dichte des Fells ändern, wenn der Rechner nicht hinterherkommt. Die Figuren müssen danach `refit` rufen.
static func thin(count: int) -> bool:
	if count == LAYERS:
		return false
	LAYERS = count
	_meshes.clear()
	return true


func refit() -> void:
	body.mesh = _mesh(kind)


static func _v3s(bytes: PackedByteArray) -> PackedVector3Array:
	var floats := bytes.to_float32_array()
	var out := PackedVector3Array()
	out.resize(floats.size() / 3)
	for i in out.size():
		out[i] = Vector3(floats[i * 3], floats[i * 3 + 1], floats[i * 3 + 2])
	return out


func _face() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	for eye: Dictionary in sheet["eyes"]:
		for side: float in [1.0, -1.0]:
			var at := v3(eye["at"])
			var holder := Node3D.new()
			holder.position = Vector3(at.x * side, at.y, at.z) - joints["head"]
			head.add_child(holder)
			var apple := MeshInstance3D.new()
			apple.mesh = ball
			apple.scale = Vector3.ONE * float(eye["r"])
			var look := ShaderMaterial.new()
			look.shader = load("res://figuren/auge.gdshader")
			look.set_shader_parameter("iris", hue(sheet["iris"]))
			apple.material_override = look
			holder.add_child(apple)
			var lid := MeshInstance3D.new()
			lid.mesh = ball
			lid.scale = Vector3.ONE * float(eye["r"]) * 1.07
			var felt := ShaderMaterial.new()
			felt.shader = load("res://figuren/lid.gdshader")
			felt.set_shader_parameter("side", side)
			felt.set_shader_parameter("tone", hue(sheet["color"]).lerp(hue(sheet["skin"]), 0.10))
			lid.material_override = felt
			holder.add_child(lid)
			eyes.append(apple)
			irises.append(look)
			lids.append(felt)
	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.86, 0.78, 0.60)
	bone.roughness = 0.28
	var mouth: Dictionary = sheet["mouth"]
	var place := v3(mouth["at"])
	for tooth: Array in mouth["teeth"]:  # x, Breite, Höhe, oben (1) oder unten (-1)
		var one := MeshInstance3D.new()
		var shape := CapsuleMesh.new()
		shape.radius = 0.5
		shape.height = 1.7
		one.mesh = shape
		one.material_override = bone
		one.scale = Vector3(tooth[1], tooth[2], float(tooth[1]) * 0.6)
		var x: float = tooth[0]
		var line: float = mouth["curve"] * pow(x / float(mouth["wide"]), 2.0) * float(mouth["wide"])
		var back := (1.0 - sqrt(maxf(1.0 - pow(x / (float(mouth["wide"]) * 1.25), 2.0), 0.0))) * float(mouth["deep"]) * 0.8
		var owner_ := head if tooth[3] > 0 else jaw
		one.position = place + Vector3(x, line - float(tooth[3]) * float(tooth[2]) * 0.35, -0.02 - back) - (joints["head"] if tooth[3] > 0 else joints["jaw"])
		one.rotation = Vector3(0, 0, randf_range(-0.12, 0.12))
		owner_.add_child(one)
	var tongue := MeshInstance3D.new()
	tongue.mesh = ball
	tongue.scale = Vector3(float(mouth["wide"]) * 0.55, float(mouth["room"]) * 0.55, float(mouth["deep"]) * 0.42)
	tongue.position = place + Vector3(0, -float(mouth["room"]) * 0.75, -float(mouth["deep"]) * 0.52) - joints["jaw"]
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.62, 0.20, 0.20)
	wet.roughness = 0.3
	tongue.material_override = wet
	jaw.add_child(tongue)


## Schopf: einzelne Strähnen, die vom Scheitel hängen.
func _hair() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var size: float = sheet.get("size", 1.5)
	var long := 0.10 + 0.05 * size
	for i in 46:
		var turn := rng.randf() * TAU
		var out := Vector3(cos(turn), 0, sin(turn))
		var from := out * rng.randf_range(0.0, 0.045)
		var way := (Vector3.UP * rng.randf_range(0.9, 1.6) + out * rng.randf_range(0.1, 0.9)).normalized()
		var reach := long * rng.randf_range(0.55, 1.15)
		var tint := hue(sheet["color"]).darkened(rng.randf_range(0.05, 0.45))
		var side := way.cross(out if absf(way.dot(out)) < 0.95 else Vector3.RIGHT).normalized()
		var at := from
		var points: Array[Vector3] = []
		for k in 6:
			points.append(at)
			at += way * reach / 5.0
			way = (way + Vector3.DOWN * 0.34 + side * rng.randf_range(-0.25, 0.25)).normalized()
		for k in 5:
			for s in 3:
				var a0 := side.rotated(way, TAU * s / 3.0)
				var a1 := side.rotated(way, TAU * (s + 1) / 3.0)
				var r0 := 0.0042 * (1.0 - k / 5.5)
				var r1 := 0.0042 * (1.0 - (k + 1) / 5.5)
				var quad := [[points[k] + a0 * r0, a0], [points[k + 1] + a0 * r1, a0], [points[k + 1] + a1 * r1, a1], [points[k] + a1 * r0, a1]]
				for corner: int in [0, 1, 2, 0, 2, 3]:
					tool.set_normal((quad[corner][1] as Vector3))
					tool.set_color(tint.lightened(k * 0.05))
					tool.add_vertex(quad[corner][0])
	var strands := MeshInstance3D.new()
	strands.mesh = tool.commit()
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = 0.8
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	strands.material_override = look
	tuft.add_child(strands)
