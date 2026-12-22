class_name GuestTable
extends Node3D
## Möbel eines Spiels auf einem Stellplatz, mit TripSim.SEATS Plätzen. Ursprung ist die
## Mitte des Stellplatzes auf dem Boden, +Z zeigt zur offenen Seite.

const WALL_Z := -1.55  ## davor beginnt der Platz für Möbel

var seats: Array[Vector3] = []  ## Sitzplätze, x und z
var turns: Array[float] = []  ## Blickrichtung je Platz in Grad, 0 = zur Kamera


## variant: Nummer des Stellplatzes, damit nicht alles gleich aussieht.
func build(_variant: int) -> void:
	pass


## Läuft nur, solange man hineinsieht. taken: ein Eintrag je Platz.
func refresh(_clock: float, _taken: Array[bool]) -> void:
	pass
