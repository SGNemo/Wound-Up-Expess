class_name SaveMenu
extends VBoxContainer
## Kleine Taste unter dem Geldbeutel: Spielstand als Datei sichern oder eine Datei laden.

signal export_wanted(path: String)
signal import_wanted(path: String)

const FILTER := "*.json;Spielstand"

var _entry := Hud.button("Spielstand", false)
var _choices := Hud.panel()
var _dialog: FileDialog


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	_entry.add_theme_font_size_override("font_size", 15)
	_entry.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_entry.modulate.a = 0.75
	_entry.pressed.connect(func() -> void: _choices.visible = not _choices.visible)
	add_child(_entry)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	_choices.add_child(rows)
	_choices.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_choices.visible = false
	add_child(_choices)
	var out := Hud.button("Als Datei sichern", false)
	out.pressed.connect(_ask.bind(true))
	rows.add_child(out)
	var back := Hud.button("Aus Datei laden", false)
	back.pressed.connect(_ask.bind(false))
	rows.add_child(back)


func _ask(saving: bool) -> void:
	_choices.visible = false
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
	_dialog.file_selected.connect(func(path: String) -> void: (export_wanted if saving else import_wanted).emit(path))
	add_child(_dialog)
	_dialog.popup_centered(Vector2i(900, 600))
