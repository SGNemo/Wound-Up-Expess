class_name Hud
extends CanvasLayer

var demo: Demo

var _money := text("", 40)
var _status := text("", 21)
var _goal := text("", 23)
var _hint := text("", 24)
var _said := text("", 34)
var _said_for := 0.0
var _bar := HBoxContainer.new()
var _cards: Array[PanelContainer] = []
var _pause := CenterContainer.new()
var _build_hint := text("", 18, Color(1, 1, 1, 0.75))


static func text(content: String, size: int, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_override("font", Kit.FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("outline_size", 8)
	return label


static func plate(color: Color, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var look := StyleBoxFlat.new()
	look.bg_color = color
	look.border_color = edge
	look.set_border_width_all(2 if edge.a > 0.0 else 0)
	look.set_corner_radius_all(10)
	look.set_content_margin_all(12)
	return look


static func button(content: String, accent: Color, pressed: Callable) -> Button:
	var node := Button.new()
	node.text = content
	node.add_theme_font_override("font", Kit.FONT)
	node.add_theme_font_size_override("font_size", 24)
	node.add_theme_stylebox_override("normal", plate(Color(0.1, 0.1, 0.13, 0.95), accent.darkened(0.3)))
	node.add_theme_stylebox_override("hover", plate(accent.darkened(0.45), accent))
	node.add_theme_stylebox_override("pressed", plate(accent.darkened(0.3), accent))
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	node.custom_minimum_size = Vector2(320, 0)
	node.pressed.connect(pressed)
	return node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var corner := VBoxContainer.new()
	corner.position = Vector2(26, 18)
	root.add_child(corner)
	for label: Label in [_money, _status]:
		corner.add_child(label)
	_money.add_theme_color_override("font_color", demo.accent)
	var task := PanelContainer.new()
	task.add_theme_stylebox_override("panel", plate(Color(0.04, 0.04, 0.06, 0.72)))
	task.set_anchors_preset(Control.PRESET_CENTER_TOP)
	task.grow_horizontal = Control.GROW_DIRECTION_BOTH
	task.position.y = 16
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.custom_minimum_size.x = 560
	task.add_child(_goal)
	root.add_child(task)
	_place(root, _said, 0.5, 0.34)
	_place(root, _hint, 0.5, 0.56)
	_place(root, _build_hint, 0.5, 0.835)
	var cross := text("•", 22)
	_place(root, cross, 0.5, 0.5)
	_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.position.y = -14
	_bar.add_theme_constant_override("separation", 8)
	root.add_child(_bar)
	for i in demo.build_list.size():
		var kind: Dictionary = demo.factory.kinds[demo.build_list[i]]
		var card := PanelContainer.new()
		var label := text("%d  %s\n%s" % [i + 1, kind["title"], demo.unit % kind["cost"]], 19)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(label)
		_bar.add_child(card)
		_cards.append(card)
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.name = "Schatten"
	root.add_child(shade)
	root.add_child(_pause)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_pause.add_child(column)
	column.add_child(text(demo.title, 44, demo.accent))
	column.add_child(text("WASD laufen, Umschalt rennen, Leertaste springen\nE oder Linksklick greifen und benutzen, Rechtsklick werfen\nZifferntasten bauen, R oder Mausrad drehen, X abreißen\nF schubsen, U Unfugliste", 20))
	column.add_child(button("Weiter", demo.accent, func() -> void: demo.pause(false)))
	column.add_child(button("Von vorn", demo.accent, func() -> void: demo.again()))
	if demo.quality != null:
		var picture := button("", demo.accent, demo.quality.next)
		var show_level := func() -> void: picture.text = demo.quality.label()
		picture.pressed.connect(show_level)
		_pause.visibility_changed.connect(show_level)
		show_level.call()
		column.add_child(picture)
	column.add_child(button("Zur Auswahl", demo.accent, func() -> void: demo.leave()))
	shade.visible = false
	_pause.visible = false


func _place(root: Control, label: Label, x: float, y: float) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.anchor_left = x
	label.anchor_right = x
	label.anchor_top = y
	label.anchor_bottom = y
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)


func say(content: String, seconds: float) -> void:
	_said.text = content
	_said_for = seconds


## Ein Abzug aus der Fotowand, kurz in der Ecke.
func polaroid(picture: Texture2D) -> void:
	var frame := PanelContainer.new()
	var look := plate(Color(0.95, 0.94, 0.9))
	look.set_corner_radius_all(3)
	look.content_margin_bottom = 46
	frame.add_theme_stylebox_override("panel", look)
	var shown := TextureRect.new()
	shown.texture = picture
	frame.add_child(shown)
	get_child(0).add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	frame.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	frame.offset_right = -40
	frame.rotation = 0.05
	frame.pivot_offset = Vector2(260, 200)
	frame.scale = Vector2.ONE * 0.2
	var tween := frame.create_tween()
	tween.tween_property(frame, "scale", Vector2.ONE * 0.85, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(4.5)
	tween.tween_property(frame, "modulate:a", 0.0, 0.6)
	tween.tween_callback(frame.queue_free)


## Torte im eigenen Gesicht.
func cream() -> void:
	var root := get_child(0) as Control
	for i in 11:
		var blob := Panel.new()
		var look := StyleBoxFlat.new()
		look.bg_color = Color(1.0, 0.96, 0.88, 0.97)
		look.set_corner_radius_all(400)
		look.shadow_color = Color(0.5, 0.4, 0.35, 0.35)
		look.shadow_size = 14
		blob.add_theme_stylebox_override("panel", look)
		blob.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wide := randf_range(150, 420)
		blob.size = Vector2(wide, wide * randf_range(0.7, 1.0))
		blob.position = Vector2(randf_range(-60, root.size.x - 200), randf_range(-60, root.size.y - 200))
		root.add_child(blob)
		var tween := blob.create_tween()
		tween.tween_interval(randf_range(0.5, 1.6))
		tween.tween_property(blob, "position:y", root.size.y + 80.0, randf_range(1.4, 2.6)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_callback(blob.queue_free)


func show_pause(on: bool) -> void:
	if is_node_ready():
		_pause.visible = on
		(_pause.get_parent().get_node("Schatten") as ColorRect).visible = on


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		if demo.player.tool != null and not demo.paused:
			demo.player.tool.call(&"stop_building")
		elif demo.player.building != &"" and not demo.paused:
			demo.player.choose(&"")
		else:
			demo.pause(not demo.paused)


func _process(delta: float) -> void:
	if demo.paused:
		return
	_money.text = demo.unit % demo.money
	_status.text = demo.status()
	_goal.text = demo.goal()
	_said_for -= delta
	_said.modulate.a = clampf(_said_for * 2.0, 0.0, 1.0)
	var player := demo.player
	var hint := ""
	if player.building != &"":
		hint = ""
	elif player.aim_item != null:
		hint = "E  %s nehmen" % player.aim_item.title
	elif player.aim_body != null:
		if player.aim_body.has_meta(&"piece") and not player.hands.is_empty():
			hint = "E  hineinlegen"
		else:
			hint = "E  " + player.hint_of(player.aim_body)
	_hint.text = hint
	_build_hint.text = ""
	if player.tool != null:
		_hint.text = ""
		_build_hint.text = player.tool.call(&"hint")
	elif player.seat != null:
		_build_hint.text = "W schneller   S langsamer   Leertaste abspringen"
		if player.seat.has_meta(&"cart"):
			_build_hint.text = "WASD fahren   E hupen   Leertaste aussteigen"
		elif player.seat in Kit.seats:
			_build_hint.text = "Leertaste aufstehen"
	elif player.building != &"":
		_build_hint.text = "Linksklick bauen   R drehen   Rechtsklick abreißen   Esc fertig"
	for i in _cards.size():
		var kind := demo.build_list[i]
		var rich: bool = demo.money >= demo.factory.kinds[kind]["cost"]
		var chosen := player.building == kind
		_cards[i].add_theme_stylebox_override("panel", _look(chosen, rich))
		_cards[i].modulate.a = 1.0 if rich else 0.55


var _looks: Dictionary[String, StyleBoxFlat] = {}
func _look(chosen: bool, rich: bool) -> StyleBoxFlat:
	var key := "%s%s" % [chosen, rich]
	if not _looks.has(key):
		_looks[key] = plate(demo.accent.darkened(0.55) if chosen else Color(0.05, 0.05, 0.08, 0.8), demo.accent if chosen else Color(1, 1, 1, 0.15))
	return _looks[key]
