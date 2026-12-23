extends CanvasLayer
## Ladebild. Die Grafikkarte übersetzt jeden Shader erst beim ersten Zeichnen, das dauert auf
## manchen Rechnern mehrere Sekunden. Darum baut `main.gd` dahinter je Bild nur eine Ansicht, und
## danach kommt je Bild nur ein Material dazu. So bewegt sich der Balken, und das Fenster friert
## nicht am Stück ein.

const MAIN := "res://app/main.tscn"
const BUILDING := 0.4  ## so weit kommt der Balken, bis alles aufgebaut ist

var _bar := Hud.bar(420, 16)
var _cover := ColorRect.new()
var _groups: Array[Array] = []  ## je Material alles, was es trägt: [Knoten, Ebenen]
var _step := 0
var _steps := 1
var _shown_msec := 0  ## seit dem Programmstart, dann stand das Ladebild
var _last_msec := 0
var _longest_pause := 0


func _ready() -> void:
	layer = 100
	_cover.color = Color(0.055, 0.04, 0.03)
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(middle)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	middle.add_child(rows)
	for line: Label in [Hud.label("Wound-Up Express", 44, Hud.GOLD, true), Hud.label("Der Kessel wird angeheizt …", 20, Hud.DIM)]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(line)
	_bar.max_value = 1.0
	rows.add_child(_bar)
	# Erst muss das Ladebild wirklich zu sehen sein.
	for i in 2:
		await get_tree().process_frame
	var main: Node = (load(MAIN) as PackedScene).instantiate()
	main.loading = true
	var built := [false]
	main.progressed.connect(func(done: float) -> void:
		_bar.value = done * BUILDING
		built[0] = done >= 1.0)
	add_child(main)
	while not built[0]:
		await get_tree().process_frame
	_hold_back(main)
	while not _groups.is_empty():
		for held: Array in _groups.pop_front():
			if is_instance_valid(held[0]):
				held[0].layers = held[1]
		_step += 1
		_bar.value = lerpf(BUILDING, 1.0, float(_step) / _steps)
		await get_tree().process_frame
	await get_tree().process_frame
	_cover.queue_free()
	main.loading = false


## Misst den Start für tools/messen.ps1: wann das Ladebild steht, wann es weg ist, und wie
## lange das Fenster dazwischen höchstens stillstand.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _shown_msec > 0:
		_longest_pause = maxi(_longest_pause, now - _last_msec)
	elif Engine.get_frames_drawn() > 0:
		_shown_msec = now
	_last_msec = now
	if not is_instance_valid(_cover):
		print("start ladebild=%.1f bereit=%.1f pause=%.1f" % [_shown_msec / 1000.0, now / 1000.0, _longest_pause / 1000.0])
		set_process(false)


## Hinter dem Ladebild soll niemand blind etwas auslösen.
func _input(_event: InputEvent) -> void:
	if is_instance_valid(_cover):
		get_viewport().set_input_as_handled()


## Ebene 0 zeichnet nichts und kommt der Sichtbarkeit nicht in die Quere, die gehört den Ansichten.
func _hold_back(main: Node) -> void:
	var by_material := {}
	for node: GeometryInstance3D in main.find_children("*", "GeometryInstance3D", true, false):
		var key: Variant = node.get_class()
		if node.material_override != null:
			key = node.material_override
		elif node is MeshInstance3D and node.mesh != null and node.mesh.get_surface_count() > 0:
			key = node.get_active_material(0)
		by_material.get_or_add(key, []).append([node, node.layers])
		node.layers = 0
	_groups.assign(by_material.values())
	_steps = _groups.size() + 1
