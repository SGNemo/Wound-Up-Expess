class_name LaunchOptions
extends RefCounted
## Eigene Startparameter, hinter "--" auf der Befehlszeile:
##   --zustand=gross|klein|minimiert
##   --neu                 legt den Spielstand beiseite und fängt von vorn an
##   --fahrt               beginnt mitten in einer Fahrt, ohne Geschichte (für Messungen)
##   --dauer=SEKUNDEN      beendet sich selbst und schreibt eine Zusammenfassung
##   --screenshot=PFAD     speichert nach SCREENSHOT_SECONDS ein Bild
## Den Renderer wählt der Godot-Parameter --rendering-method davor.

const SCREENSHOT_SECONDS := 4.0

var state := WindowStates.State.LARGE
var fresh := false
var riding := false
var duration := 0.0
var screenshot := ""


static func parse(arguments: PackedStringArray) -> LaunchOptions:
	var options := LaunchOptions.new()
	for argument in arguments:
		var value := argument.get_slice("=", 1)
		match argument.get_slice("=", 0):
			"--zustand":
				var found: Variant = WindowStates.NAMES.find_key(value)
				if found == null:
					push_error("Unbekannter Zustand: %s" % value)
				else:
					options.state = found
			"--neu":
				options.fresh = true
			"--fahrt":
				options.riding = true
			"--dauer":
				options.duration = value.to_float()
			"--screenshot":
				options.screenshot = argument.trim_prefix("--screenshot=")
			"--bilder", "--nur-waggon", "--nur-kurt", "--nur-koffer", "--ohne-kurt", "--nur", "--scharf":
				pass  # gehört tests/play_test.gd und tools/tafeln.gd
			_:
				push_error("Unbekannter Startparameter: %s" % argument)
	return options
