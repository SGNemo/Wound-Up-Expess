class_name GameMenu
extends Button
## Taste unter dem Geldbeutel und das Blatt dahinter: Spielstand, Fenster und alle Tasten.

signal opened(sheet: Control)
signal closed(sheet: Control)
signal export_wanted(path: String)
signal import_wanted(path: String)
signal small_wanted
signal quit_wanted

const RIDE := "res://schraeglage/main.tscn"

const FILTER := "*.json;Spielstand"
const KEYS: Array[Array] = [
	["Klick, WASD", "laufen"],
	["0 bis 9", "zum Platz mit dieser Nummer"],
	["Leertaste", "Haupttaste am Platz"],
	["Mausrad", "näher heran, weiter weg"],
	["Tab", "kleines Fenster und zurück"],
	["T", "kleines Fenster immer vorn, an oder aus"],
	["M", "minimieren, der Zug fährt weiter"],
	["Esc", "dieses Menü"],
]

var _sheet := Hud.panel("Menü")
var _dialog: FileDialog
var _sound: Sound


func _init(sound: Sound) -> void:
	_sound = sound
	text = "Menü"
	Hud.dress(self, false)
	icon = (Hud.button("", false, Hud.Icon.MENU) as Button).icon
	add_theme_constant_override("icon_max_width", 18)
	add_theme_font_size_override("font_size", 17)
	add_theme_color_override("icon_normal_color", Hud.DIM)
	pressed.connect(func() -> void: opened.emit(_sheet))
	_build()


func _build() -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 34)
	_sheet.add_child(columns)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.custom_minimum_size.x = 270
	columns.add_child(actions)
	var back := Hud.button("Weiterspielen", true)
	back.pressed.connect(_close)
	actions.add_child(back)
	for entry: Array in [
		["Schräglage fahren", Hud.Icon.WAGON, _ride],
		["Kleines Fenster", Hud.Icon.SMALL, func() -> void:
			_close()
			small_wanted.emit()],
		["Spielstand sichern", Hud.Icon.SAVE, _ask.bind(true)],
		["Spielstand laden", Hud.Icon.LOAD, _ask.bind(false)],
		["Spiel beenden", Hud.Icon.DOOR, quit_wanted.emit],
	]:
		var action := Hud.button(entry[0], false, entry[1])
		action.alignment = HORIZONTAL_ALIGNMENT_LEFT
		action.pressed.connect(entry[2])
		actions.add_child(action)
	actions.add_child(Hud.rule())
	_build_sound(actions)
	var keys := GridContainer.new()
	keys.columns = 2
	keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	keys.add_theme_constant_override("h_separation", 20)
	keys.add_theme_constant_override("v_separation", 9)
	columns.add_child(keys)
	for key: Array in KEYS:
		var name := Hud.label(key[0], 18, Hud.GOLD)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		keys.add_child(name)
		keys.add_child(Hud.label(key[1], 18, Hud.CREAM))


func _build_sound(actions: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(Hud.label("Ton", 18, Hud.CREAM))
	var group := ButtonGroup.new()
	for i in Sound.LEVELS.size():
		var choice := Hud.toggle(Sound.LEVELS[i]["name"])
		choice.name = "ton%d" % i
		choice.add_theme_font_size_override("font_size", 16)
		choice.button_group = group
		choice.set_pressed_no_signal(i == _sound.level)
		choice.pressed.connect(func() -> void: _sound.set_level(i))
		row.add_child(choice)
	actions.add_child(row)
	var small := Hud.toggle("")
	small.name = "ton_klein"
	small.add_theme_font_size_override("font_size", 16)
	var write := func() -> void: small.text = "Im kleinen Fenster: %s" % ("mit Ton" if _sound.in_small else "still")
	small.set_pressed_no_signal(_sound.in_small)
	small.toggled.connect(func(on: bool) -> void:
		_sound.set_in_small(on)
		write.call())
	write.call()
	actions.add_child(small)


## Die Fahrt zum Selbstfahren bekommt ein eigenes Fenster. Der Zug hier fährt weiter.
func _ride() -> void:
	_close()
	var arguments := PackedStringArray()
	if OS.has_feature("editor"):
		arguments.append_array(["--path", ProjectSettings.globalize_path("res://")])
	if OS.get_name() == "Windows":
		arguments.append_array(["--audio-driver", "WASAPI"])
	arguments.append(RIDE)
	_sound.hush_for(OS.create_instance(arguments))


func _close() -> void:
	closed.emit(_sheet)


## Wer gerade etwas anderes vor sich hat, dem fehlt die Taste. Dann bleibt auch Esc ohne Wirkung.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or (event as InputEventKey).physical_keycode != KEY_ESCAPE:
		return
	if _sheet.is_visible_in_tree():
		_close()
	elif is_visible_in_tree():
		opened.emit(_sheet)


func _ask(saving: bool) -> void:
	if _dialog != null:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.use_native_dialog = true
	_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	_dialog.title = "Spielstand sichern" if saving else "Spielstand laden"
	_dialog.filters = [FILTER]
	_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if saving:
		_dialog.current_file = "wound-up-express-%s.json" % Time.get_date_string_from_system()
	_dialog.file_selected.connect(func(path: String) -> void:
		_close()
		(export_wanted if saving else import_wanted).emit(path))
	_sheet.add_child(_dialog)
	_dialog.popup_centered(Vector2i(900, 600))


func _exit_tree() -> void:
	if not _sheet.is_inside_tree():
		_sheet.queue_free()
