extends Node
## Auswahl der Demos. Startparameter hinter "--":
## --demo=keller|zug|jahrmarkt|automat, --bild=PFAD, --nach=SEKUNDEN, --blick=x,y,z,yaw,pitch, --pose, --ohne-anzeige

const DEMOS: Array[Dictionary] = [
	{"id": "keller", "script": "res://keller.gd", "title": "Kellercasino", "color": Color(1.0, 0.3, 0.45),
		"text": "Unter der Autowerkstatt.\nAutomaten aufstellen, Münzen\nper Band in den Tresor.\nWenn die Polizei kommt: Hebel!"},
	{"id": "zug", "script": "res://zug.gd", "title": "Schrottzug", "color": Color(1.0, 0.62, 0.2),
		"text": "Nur Zug, kein Glücksspiel.\nSchrott von der Strecke holen,\nverarbeiten, Wagen anhängen,\nund alles läuft im Fahren."},
	{"id": "jahrmarkt", "script": "res://nachtzug.gd", "title": "Jahrmarkt per Zug", "color": Color(0.75, 0.45, 1.0),
		"text": "Aus jedem Wagen klappt eine\nBahn, und du fährst alles selbst.\nIm Zelt läuft heimlich ein Casino.\nMorgens packst du ein, weiter."},
	{"id": "automat", "script": "res://automat.gd", "title": "Im Automaten", "color": Color(0.3, 0.85, 1.0),
		"text": "Du bist winzig und lebst in\neinem Snackautomaten.\nDraußen drückt ein Riese B2.\nLiefer, sonst tritt er dagegen."},
]


func _ready() -> void:
	if DisplayServer.get_name() != "headless":  # ein Rechenschritt je Bild, sonst ruckeln Fahrten auf schnellen Bildschirmen
		Engine.physics_ticks_per_second = clampi(roundi(DisplayServer.screen_get_refresh_rate()), 60, 165)
	var wanted := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--demo="):
			wanted = argument.trim_prefix("--demo=")
	for entry in DEMOS:
		if entry["id"] == wanted and not get_tree().root.has_meta(&"started"):
			get_tree().root.set_meta(&"started", true)
			start.call_deferred(entry)
			return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var back := ColorRect.new()
	back.color = Color(0.05, 0.05, 0.07)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(middle)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	middle.add_child(column)
	var head := Hud.text("Vier Richtungen, welche fühlt sich gut an?", 38)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	for entry in DEMOS:
		var color: Color = entry["color"]
		var card := Hud.button("", color, start.bind(entry))
		card.custom_minimum_size = Vector2(284, 372)
		var inside := VBoxContainer.new()
		inside.set_anchors_preset(Control.PRESET_FULL_RECT)
		inside.offset_left = 12
		inside.offset_top = 12
		inside.offset_right = -12
		inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_theme_constant_override("separation", 12)
		card.add_child(inside)
		var picture := TextureRect.new()
		var path := "res://bilder/%s.webp" % entry["id"]
		if ResourceLoader.exists(path):
			picture.texture = load(path)
		picture.custom_minimum_size = Vector2(260, 170)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.clip_contents = true
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_child(picture)
		inside.add_child(Hud.text("%d  %s" % [DEMOS.find(entry) + 1, entry["title"]], 23, color))
		inside.add_child(Hud.text(entry["text"], 17, Color(1, 1, 1, 0.85)))
		row.add_child(card)
	var foot := Hud.text("Jede ist kurz, oben steht immer die nächste Aufgabe. Esc bringt dich hierher zurück.", 20, Color(1, 1, 1, 0.65))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(foot)
	var leave := Hud.button("Beenden", Color(0.6, 0.6, 0.7), get_tree().quit)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(leave)
	_picture()


func start(entry: Dictionary) -> void:
	for child in get_children():
		child.queue_free()
	add_child((load(entry["script"]) as GDScript).new())
	_picture()


## Nur für Prüfläufe.
func _picture() -> void:
	var path := ""
	var after := 2.0
	var view := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--bild="):
			path = argument.trim_prefix("--bild=")
		elif argument.begins_with("--nach="):
			after = float(argument.trim_prefix("--nach="))
		elif argument.begins_with("--blick="):
			view = argument.trim_prefix("--blick=").split(",")
		elif argument == "--pose" and get_child_count() > 0 and get_child(-1).has_method(&"pose"):
			get_child(-1).call(&"pose")
	if "--ohne-anzeige" in OS.get_cmdline_user_args():
		(get_child(-1) as Demo).hud.visible = false
	if view.size() == 5:
		var demo := get_child(-1) as Demo
		demo.player.position = Vector3(float(view[0]), float(view[1]), float(view[2]))
		demo.player.look(deg_to_rad(float(view[3])), deg_to_rad(float(view[4])))
	if path != "":
		await get_tree().create_timer(after).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
	if path != "" or "--ende" in OS.get_cmdline_user_args():
		get_tree().quit()
