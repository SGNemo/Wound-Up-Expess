class_name Station
extends RefCounted
## Ein Platz im Waggon, an dem der Schaffner etwas tun kann. Maße im Innenraum.

var title: String  ## Aufschrift der Wegweiser-Taste
var range_x: Vector2  ## wer hier steht oder hierhin klickt, ist gemeint
var stand: Vector2  ## (x, z), hier bleibt der Schaffner stehen
var facing: float  ## Blickrichtung in Grad, 0 = zur Kamera
var camera_from: Vector3
var camera_at: Vector3
var panel: Control  ## erscheint unten, solange der Schaffner hier steht
var primary: Callable  ## Leertaste; darf jedes Bild aufgerufen werden


func _init(values: Dictionary) -> void:
	for key: String in values:
		set(key, values[key])


func contains(x: float) -> bool:
	return x >= range_x.x and x <= range_x.y
