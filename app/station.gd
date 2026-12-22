class_name Station
extends RefCounted
## Ein Platz im Waggon, an dem der Heizer etwas tun kann. Maße im Innenraum.

var title: String  ## Aufschrift der Wegweiser-Taste
var icon := -1  ## Zeichen auf dem Wegweiser, Hud.Icon
var back := false  ## steht im zweiten Waggon
var range_x: Vector2  ## wer hier steht oder hierhin klickt, ist gemeint
var stand: Vector2  ## (x, z), hier bleibt der Heizer stehen
var facing: float  ## Blickrichtung in Grad, 0 = zur Kamera
var camera_from: Vector3
var camera_at: Vector3
var panel: Control  ## erscheint unten, solange der Heizer hier steht
var primary: Callable  ## Leertaste; darf jedes Bild aufgerufen werden
var open := true  ## false = gibt es noch nicht


func _init(values: Dictionary) -> void:
	for key: String in values:
		set(key, values[key])


func width() -> float:
	return range_x.y - range_x.x


func contains(x: float) -> bool:
	return x >= range_x.x and x <= range_x.y
