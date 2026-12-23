extends Node
## Auswahl der Demos. Startparameter hinter "--":
## --demo=figuren|keller|zug|jahrmarkt|automat (Jahrmarkt auch mit --gastgeber oder --beitreten=ADRESSE), --bild=PFAD, --nach=SEKUNDEN, --blick=x,y,z,yaw,pitch, --pose, --ohne-anzeige

const DEMOS: Array[Dictionary] = [
	{"id": "figuren", "script": "res://figuren/zimmer.gd", "title": "Zottel", "color": Color(0.95, 0.72, 0.42),
		"text": "Noch kein Spiel, nur die Figuren.\nLaufen, schubsen, hinfallen\nund ihnen in die Augen schauen.\nNeu"},
	{"id": "keller", "script": "res://keller.gd", "title": "Kellercasino", "color": Color(1.0, 0.3, 0.45),
		"text": "Unter der Autowerkstatt.\nAutomaten aufstellen, Münzen\nper Band in den Tresor.\nWenn die Polizei kommt: Hebel!"},
	{"id": "zug", "script": "res://zug.gd", "title": "Schrottzug", "color": Color(1.0, 0.62, 0.2),
		"text": "Nur Zug, kein Glücksspiel.\nSchrott von der Strecke holen,\nverarbeiten, Wagen anhängen,\nund alles läuft im Fahren."},
	{"id": "jahrmarkt", "script": "res://nachtzug.gd", "coop": true, "title": "Jahrmarkt per Zug", "color": Color(0.75, 0.45, 1.0),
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
			if "--gastgeber" in OS.get_cmdline_user_args():
				invite.call_deferred(entry)
				return
			for argument in OS.get_cmdline_user_args():
				if argument.begins_with("--beitreten="):
					join.call_deferred(entry, argument.trim_prefix("--beitreten="))
					return
			start.call_deferred(entry)
			return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var old := get_tree().root.get_node_or_null(^"Coop") as Coop
	if old != null:
		old.quit()
	_cards()


func _cards() -> void:
	for child in get_children():
		child.queue_free()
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
	var head := Hud.text("Erst die Figuren, dann das Spiel", 38)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	for entry in DEMOS:
		var color: Color = entry["color"]
		var card := Hud.button("", color, _lobby.bind(entry) if entry.has("coop") else start.bind(entry))
		card.custom_minimum_size = Vector2(240, 350)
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
		picture.custom_minimum_size = Vector2(216, 146)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.clip_contents = true
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_child(picture)
		inside.add_child(Hud.text("%d  %s" % [DEMOS.find(entry) + 1, entry["title"]], 21, color))
		inside.add_child(Hud.text(entry["text"], 14, Color(1, 1, 1, 0.85)))
		row.add_child(card)
	var foot := Hud.text("Jede ist kurz, oben steht immer die nächste Aufgabe. Esc bringt dich hierher zurück.", 20, Color(1, 1, 1, 0.65))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(foot)
	var leave := Hud.button("Beenden", Color(0.6, 0.6, 0.7), get_tree().quit)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(leave)
	if _news != "":
		column.add_child(Hud.text(_news, 22, Color(1.0, 0.6, 0.5)))
		_news = ""
	_picture()
	if "--lobby" in OS.get_cmdline_user_args() and not has_meta(&"gezeigt"):
		set_meta(&"gezeigt", true)
		_lobby(DEMOS[3])


static var _news := ""  ## was beim letzten Coop schiefging


## Allein, einladen oder mitspielen.
func _lobby(entry: Dictionary) -> void:
	for child in get_children():
		child.queue_free()
	var kept := ConfigFile.new()
	kept.load("user://coop.cfg")
	var color: Color = entry["color"]
	var back := ColorRect.new()
	back.color = Color(0.05, 0.05, 0.07)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(middle)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.custom_minimum_size.x = 560
	middle.add_child(column)
	column.add_child(Hud.text(entry["title"], 44, color))
	column.add_child(Hud.text("Gemacht für 2 bis 4, jeder an seinem PC. Allein geht es auch.", 20, Color(1, 1, 1, 0.75)))
	column.add_child(Hud.text("Dein Name", 20))
	var name_field := _field(kept.get_value("coop", "name", ""), "Spieler")
	column.add_child(name_field)
	var keep := func(address: String) -> void:
		kept.set_value("coop", "name", name_field.text)
		if address != "":
			kept.set_value("coop", "adresse", address)
		kept.save("user://coop.cfg")
	column.add_child(Hud.button("Allein losfahren", color, start.bind(entry)))
	column.add_child(Hud.button("Freunde einladen", color, func() -> void:
		keep.call("")
		invite(entry, name_field.text)))
	column.add_child(Hud.text("Adresse von deinem Freund (steht bei ihm oben links im Spiel)", 20))
	var address_field := _field(kept.get_value("coop", "adresse", ""), "84.123.45.67")
	column.add_child(address_field)
	column.add_child(Hud.button("Mitspielen", color, func() -> void:
		keep.call(address_field.text)
		join(entry, address_field.text, name_field.text)))
	column.add_child(Hud.button("Zurück", Color(0.6, 0.6, 0.7), _cards))
	_picture()


func _field(content: String, example: String) -> LineEdit:
	var field := LineEdit.new()
	field.text = content
	field.placeholder_text = example
	field.max_length = 60
	field.add_theme_font_override("font", Kit.FONT)
	field.add_theme_font_size_override("font_size", 24)
	field.add_theme_stylebox_override("normal", Hud.plate(Color(0.12, 0.12, 0.16), Color(1, 1, 1, 0.25)))
	return field


func _coop(name_shown: String) -> Coop:
	var coop := Coop.new()
	coop.name = "Coop"
	coop.my_name = name_shown.strip_edges() if name_shown.strip_edges() != "" else "Spieler"
	get_tree().root.add_child(coop)
	coop.failed.connect(_back_with)
	return coop


## Auch mitten im Spiel: zurück zur Auswahl und sagen, warum.
static func _back_with(why: String) -> void:
	_news = why
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	tree.change_scene_to_file("res://auswahl.tscn")


func invite(entry: Dictionary, name_shown := "Gastgeber") -> void:
	if _coop(name_shown).host():
		start(entry)
	else:
		_back_with("Der Port %d ist schon belegt. Läuft das Spiel noch einmal?" % Net.PORT)


func join(entry: Dictionary, address: String, name_shown := "Spieler") -> void:
	var coop := _coop(name_shown)
	coop.joined.connect(start.bind(entry))
	if not coop.net.join(address):
		_back_with("Diese Adresse verstehe ich nicht: %s" % address)
		return
	for child in get_children():
		child.queue_free()
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	middle.add_child(Hud.text("Verbinde mit %s" % address, 30))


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
		var shown_now := get_child(-1) as Demo
		if shown_now != null:
			shown_now.hud.visible = false
	if view.size() == 5:
		var demo := get_child(-1) as Demo
		demo.player.position = Vector3(float(view[0]), float(view[1]), float(view[2]))
		demo.player.look(deg_to_rad(float(view[3])), deg_to_rad(float(view[4])))
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--bilder="):  # mehrere Blicke in einem Lauf: name:x,y,z,yaw,pitch;...
			await get_tree().create_timer(after).timeout
			var shown := get_child(-1) as Demo
			for entry in argument.trim_prefix("--bilder=").split(";"):
				var spot := entry.get_slice(":", 1).split_floats(",")
				shown.player.position = Vector3(spot[0], spot[1], spot[2])
				shown.player.look(deg_to_rad(spot[3]), deg_to_rad(spot[4]))
				await get_tree().create_timer(0.6).timeout
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(path.get_basename() + "_" + entry.get_slice(":", 0) + ".png")
				print("%s: %d Zeichenaufrufe, %d Tsd. Dreiecke, %d Objekte" % [entry.get_slice(":", 0), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
			get_tree().quit()
			return
	if path != "":
		await get_tree().create_timer(after).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
	if path != "" or "--ende" in OS.get_cmdline_user_args():
		get_tree().quit()
