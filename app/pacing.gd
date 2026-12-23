class_name Pacing
extends RefCounted
## Bildabstände: Läuft es ruhig, oder ruckelt es zwischendurch? Der Schnitt in Bildern je
## Sekunde verschweigt einzelne lange Bilder, darum hier Median, 99 % und das längste.

const HITCH_USEC := 50_000  ## ab hier sieht man es

var _gaps := PackedInt32Array()
var _last_usec := 0


## Einmal je Bild rufen.
func tick(usec: int) -> void:
	if _last_usec > 0:
		_gaps.append(usec - _last_usec)
	_last_usec = usec


## Zeile für tools/messen.ps1, Zeiten in Millisekunden.
func summary() -> String:
	if _gaps.is_empty():
		return "ruckler keine"
	var sorted := _gaps.duplicate()
	sorted.sort()
	var hitches := sorted.size() - sorted.bsearch(HITCH_USEC, false)
	return "ruckler median=%.1f p99=%.1f max=%.1f ueber50=%d" % [
		_at(sorted, 0.5), _at(sorted, 0.99), _at(sorted, 1.0), hitches,
	]


static func _at(sorted: PackedInt32Array, share: float) -> float:
	return sorted[mini(int(sorted.size() * share), sorted.size() - 1)] / 1000.0
