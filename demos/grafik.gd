class_name Quality
extends Node
## Hält das Spiel flüssig: Bleibt es unter 50 Bildern je Sekunde, wird eine Stufe zurückgeschaltet.
## Im Menü lässt sich die Stufe auch fest wählen, das merkt sich die Datei.

const NAMES: Array[String] = ["hoch", "mittel", "niedrig", "sehr niedrig"]
const FILE := "user://grafik.cfg"
const TOO_SLOW := 50.0

static var fixed := -1  ## -1: von selbst
static var level := 0
static var smooth := false  ## über mehrere Bilder glätten, für Fell

var _wait := 5.0
var _time := 0.0
var _frames := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		fixed = clampi(int(file.get_value("grafik", "stufe", -1)), -1, NAMES.size() - 1)
	for word in OS.get_cmdline_user_args():
		if word.begins_with("--bild"):  # Bilder immer in voller Güte
			fixed = 0
		elif word.begins_with("--stufe="):
			fixed = int(word.trim_prefix("--stufe="))
	if fixed >= 0:
		level = fixed
	apply.call_deferred()


func _process(delta: float) -> void:
	if fixed >= 0 or level >= NAMES.size() - 1 or not get_window().has_focus():
		_wait = maxf(_wait, 2.0)
		return
	if _wait > 0.0:  # Laden und Umschalten zählen nicht
		_wait -= delta
		_time = 0.0
		_frames = 0
		return
	_time += delta
	_frames += 1
	if _time < 3.0:
		return
	if _frames / _time < TOO_SLOW:
		level += 1
		apply()
		_wait = 3.0
	_time = 0.0
	_frames = 0


func label() -> String:
	return "Grafik: %s" % ("automatisch (%s)" % NAMES[level] if fixed < 0 else NAMES[fixed])


func next() -> void:
	fixed = fixed + 1 if fixed < NAMES.size() - 1 else -1
	level = maxi(fixed, 0)
	var file := ConfigFile.new()
	file.set_value("grafik", "stufe", fixed)
	file.save(FILE)
	_wait = 3.0
	apply()


func apply() -> void:
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if level > 0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = [1.0, 0.77, 0.67, 0.5][level]
	view.msaa_3d = Viewport.MSAA_4X if level < 2 else Viewport.MSAA_DISABLED
	view.use_taa = smooth
	if smooth and level > 0:
		view.msaa_3d = Viewport.MSAA_DISABLED
	view.mesh_lod_threshold = [1.0, 2.0, 4.0, 8.0][level]
	for node in get_parent().find_children("*", "WorldEnvironment", true, false):
		var world := (node as WorldEnvironment).environment
		world.ssao_enabled = level < 1
		if not world.has_meta(&"nebel"):
			world.set_meta(&"nebel", world.volumetric_fog_enabled)
		world.volumetric_fog_enabled = world.get_meta(&"nebel") and level < 2
	for node in get_parent().find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if not light.has_meta(&"schatten"):
			light.set_meta(&"schatten", light.shadow_enabled)
		light.shadow_enabled = light.get_meta(&"schatten") and (level < 2 or (level < 3 and light is DirectionalLight3D))
