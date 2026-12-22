class_name SaveFile
extends RefCounted
## Spielstand als JSON-Datei. Geschrieben wird erst daneben, dann getauscht. Die
## vorige Fassung bleibt als .bak liegen.

enum Result { OK, MISSING, BROKEN, TOO_NEW }


static func write(path: String, simulation: Simulation, unix_time: float) -> Error:
	var error := export_to(path + ".tmp", simulation, unix_time)
	if error != OK:
		return error
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path)


## Lädt den Stand und rechnet die Zeit seit dem Speichern nach. Ist die Datei
## kaputt oder weg, gilt die Sicherung. Bei allem außer OK bleibt die Simulation unberührt.
static func read(path: String, simulation: Simulation, unix_time: float) -> Result:
	var result := Result.MISSING
	for candidate: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var data := _parse(FileAccess.get_file_as_string(candidate))
		if data.is_empty():
			result = Result.BROKEN
			continue
		if int(data["version"]) > Simulation.SAVE_VERSION:
			return Result.TOO_NEW
		simulation.load_state(data)
		# Eine zurückgestellte Uhr darf nichts wegnehmen.
		var away := maxf(0.0, unix_time - float(data["saved_unix"]))
		simulation.advance_to(simulation.now_usec + int(away * 1e6))
		return Result.OK
	return result


## Für ein neues Spiel. Der bisherige Stand bleibt als .vorher liegen.
static func set_aside(path: String) -> void:
	for candidate: String in [path + ".bak", path]:
		if FileAccess.file_exists(candidate):
			DirAccess.rename_absolute(candidate, path + ".vorher")


## Leer, wenn der Text kein vollständiger Spielstand ist.
static func _parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	for key: String in ["version", "saved_unix", "now_usec", "buttons"]:
		if not data.get(key) is float and not data.get(key) is int:
			return {}
	return data if data.get("modules") is Dictionary else {}


## Schreibt das Spiel an einen beliebigen Ort, auch als Kopie für den Spieler.
static func export_to(path: String, simulation: Simulation, unix_time: float) -> Error:
	var data := simulation.save_state()
	data["saved_unix"] = unix_time
	return _store(path, JSON.stringify(data, "\t"))


## Macht eine exportierte Datei zum Spielstand. Geladen wird er erst beim nächsten read. Der
## bisherige bleibt als .vorher liegen. Bei allem außer OK ändert sich nichts.
static func import_from(source: String, path: String) -> Result:
	if not FileAccess.file_exists(source):
		return Result.MISSING
	var text := FileAccess.get_file_as_string(source)
	var data := _parse(text)
	if data.is_empty():
		return Result.BROKEN
	if int(data["version"]) > Simulation.SAVE_VERSION:
		return Result.TOO_NEW
	if _store(path + ".tmp", text) != OK:
		return Result.BROKEN
	set_aside(path)
	DirAccess.rename_absolute(path + ".tmp", path)
	return Result.OK


static func _store(path: String, text: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.flush()
	return file.get_error()
