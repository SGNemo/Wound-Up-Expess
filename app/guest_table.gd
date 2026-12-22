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


## Läuft nur, solange man hineinsieht. players: ein Eintrag je Platz, null = niemand da oder
## noch unterwegs. Der Tisch sagt den Figuren, wohin sie greifen und worauf sie schauen.
func refresh(_clock: float, _players: Array[Figure]) -> void:
	pass


## Spielt hier gerade jemand, der sein Spiel gefunden hat?
static func plays(player: Figure) -> bool:
	return player != null and player.is_settled() and not player.bored


## Ort auf diesem Tisch als Ort im Raum, wie ihn die Figuren verstehen.
func in_room(place: Vector3) -> Vector3:
	return transform * place
