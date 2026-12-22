class_name SaveFile
extends RefCounted
## Spielstand als JSON-Datei. Geschrieben wird erst daneben, dann getauscht. Die
## vorige Fassung bleibt als .bak liegen.

enum Result { OK, MISSING, BROKEN, TOO_NEW }


static func write(path: String, simulation: Simulation, unix_time: float) -> Error:
	var data := simulation.save_state()
	data["saved_unix"] = unix_time
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	var error := file.get_error()
	file.close()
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
