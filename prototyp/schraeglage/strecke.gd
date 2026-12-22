extends RefCounted
## Die Strecke: abwechselnd gerade Stücke und Kurven. Wege sind in Sekunden bei normalem Tempo
## angegeben. Biegung +1 heißt: alles rutscht nach rechts, -1: alles rutscht nach links.

const GRAD := 16.0  ## Schräglage der schärfsten Kurve bei Tempo 1
const HOECHSTENS := 25.0
const HALT_ALLE := 24.0  ## so weit liegen die Halte auseinander

var _kurven: Array[Vector3] = []  ## Anfang, Länge, Biegung


func _init(rng: RandomNumberGenerator) -> void:
	var weg := 5.0
	var seite := 1.0
	while weg < 520.0:
		var laenge := rng.randf_range(4.0, 6.5)
		var spaet := clampf(weg / 300.0, 0.0, 1.0)
		if rng.randf() < 0.7:
			seite = -seite
		_kurven.append(Vector3(weg, laenge, seite * rng.randf_range(0.5 + 0.15 * spaet, 0.8 + 0.2 * spaet)))
		weg += laenge + rng.randf_range(1.8, 4.5)


func biegung(weg: float) -> float:
	for kurve in _kurven:
		if weg < kurve.x:
			return 0.0
		if weg < kurve.x + kurve.y:
			var teil := (weg - kurve.x) / kurve.y
			return kurve.z * minf(1.0, sin(teil * PI) * 1.5)
	return 0.0


## Schräglage in Grad an dieser Stelle bei diesem Tempo.
func neigung(weg: float, tempo: float) -> float:
	return clampf(biegung(weg) * tempo * tempo * GRAD, -HOECHSTENS, HOECHSTENS)
