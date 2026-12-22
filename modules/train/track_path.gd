class_name TrackPath
extends RefCounted
## Ovale Schiene: zwei Geraden, zwei Halbkreise. Punkte sind (x, z) in Szeneneinheiten
## (1 Einheit = 10 cm). Alles in geschlossener Form, darum exakt nach Bogenlänge.

const STRAIGHT := 6.0
const RADIUS := 3.2
const LENGTH := 2.0 * STRAIGHT + TAU * RADIUS


static func point_at(distance: float) -> Vector2:
	var s := fposmod(distance, LENGTH)
	var arc := PI * RADIUS
	if s < STRAIGHT:
		return Vector2(-STRAIGHT / 2.0 + s, RADIUS)
	s -= STRAIGHT
	if s < arc:
		return Vector2(STRAIGHT / 2.0 + RADIUS * sin(s / RADIUS), RADIUS * cos(s / RADIUS))
	s -= arc
	if s < STRAIGHT:
		return Vector2(STRAIGHT / 2.0 - s, -RADIUS)
	s -= STRAIGHT
	return Vector2(-STRAIGHT / 2.0 - RADIUS * sin(s / RADIUS), -RADIUS * cos(s / RADIUS))


static func direction_at(distance: float) -> Vector2:
	var s := fposmod(distance, LENGTH)
	var arc := PI * RADIUS
	if s < STRAIGHT:
		return Vector2.RIGHT
	s -= STRAIGHT
	if s < arc:
		return Vector2(cos(s / RADIUS), -sin(s / RADIUS))
	s -= arc
	if s < STRAIGHT:
		return Vector2.LEFT
	s -= STRAIGHT
	return Vector2(-cos(s / RADIUS), sin(s / RADIUS))


## Bogenlänge des Punkts hinter distance, der in Luftlinie genau chord entfernt liegt.
## So bleibt ein starres Fahrgestell in der Kurve gleich lang.
static func trail(distance: float, chord: float) -> float:
	var front := point_at(distance)
	var behind := distance - chord
	for i in 6:
		behind -= chord - front.distance_to(point_at(behind))
	return behind
