class_name PayTable
extends RefCounted
## Gewinnquoten eines Spiels. Der Spieler zieht einzelne Runden, Gäste werden in
## einem Rutsch gerechnet. Beides folgt aus denselben Zahlen.

const SCALE := 1000

var mean := 0.0  ## Auszahlung pro eingesetztem Knopf
var deviation := 0.0  ## Streuung einer Runde, in Einsätzen

var _chances: Dictionary
var _drift := 0.0  ## Gewinn pro Runde im Schnitt, in Einsätzen


## chances: Vielfaches des Einsatzes -> Chance in Promille. Der Rest sind Nieten.
func _init(chances: Dictionary) -> void:
	_chances = chances
	var squares := 0.0
	var total := 0
	for multiplier: int in chances:
		var chance: float = float(chances[multiplier]) / SCALE
		mean += multiplier * chance
		squares += multiplier * multiplier * chance
		total += chances[multiplier]
	assert(total <= SCALE, "Chancen über 100 %")
	deviation = sqrt(squares - mean * mean)
	_drift = mean - 1.0


## Eine Runde: Vielfaches des Einsatzes, 0 bei Niete.
func draw(rng: RandomNumberGenerator) -> int:
	var roll := rng.randi_range(0, SCALE - 1)
	for multiplier: int in _chances:
		roll -= _chances[multiplier]
		if roll < 0:
			return multiplier
	return 0


## Viele Runden auf einmal (Normalverteilung): Gewinn abzüglich Einsatz, in
## Knöpfen. Mehr als alle Einsätze kann niemand verlieren. edge: Faktor auf den Hausvorteil.
func net_of_rounds(rounds: int, stake: int, rng: RandomNumberGenerator, edge := 1.0) -> int:
	if rounds <= 0:
		return 0
	return maxi(roundi(rng.randfn(rounds * _drift * edge, deviation * sqrt(rounds)) * stake), -rounds * stake)
