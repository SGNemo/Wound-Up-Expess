class_name Boni
extends RefCounted
## Fahrt-Boni: An jedem EVERY-ten Halt hat jemand drei Sachen dabei, eine davon kommt mit.
## Sie gelten bis zum Ziel und wirken zusammen. Was sie tun, steht in TripSim.
## Alle Zahlen sind Startwerte für die Testwoche.

const CHOICES := 3
const EVERY := 6  ## jeder wievielte Halt etwas anbietet, der erste ist gleich dabei

const FASTER := 1.2  ## Schnaps: alle spielen schneller
const BOLDER := 1.3  ## Automatenfett, schwere Kugel: höhere Einsätze an diesem Spiel
const CROWD := 2.0  ## Trillerpfeife: mehr Wartende
const TIP := 15  ## Trinkgelddose: Knöpfe je Gast
const AWAKE := 1.5  ## Grammofon: so viel schneller spielen Gelangweilte
const CHEERED := 0.5  ## und so viel weniger verderben sie den anderen die Laune

## game: lohnt sich nur, wenn dieses Spiel an Bord ist.
const ALL: Dictionary[StringName, Dictionary] = {
	&"schnapps": {"name": "Schnaps aufs Haus", "effect": "Alle spielen 20 % schneller"},
	&"grease": {"name": "Automatenfett", "effect": "An Automaten 30 % höhere Einsätze", "game": &"slot"},
	&"ball": {"name": "Schwere Kugel", "effect": "Am Roulette 30 % höhere Einsätze", "game": &"curve_roulette"},
	&"tips": {"name": "Trinkgelddose", "effect": "Jeder Gast gibt 15 Knöpfe extra"},
	&"whistle": {"name": "Trillerpfeife", "effect": "Am Halt warten doppelt so viele"},
	&"gramophone": {"name": "Grammofon", "effect": "Gelangweilte stören weniger"},
}


## Drei verschiedene, die noch nicht mitfahren und zum Zug passen.
static func draw(taken: Array[StringName], games: Array[StringName], rng: RandomNumberGenerator) -> Array[StringName]:
	var pool: Array[StringName] = []
	for id in ALL:
		if not taken.has(id) and (not ALL[id].has("game") or games.has(ALL[id]["game"])):
			pool.append(id)
	var result: Array[StringName] = []
	while result.size() < CHOICES and not pool.is_empty():
		var at := rng.randi_range(0, pool.size() - 1)
		result.append(pool[at])
		pool.remove_at(at)
	return result
