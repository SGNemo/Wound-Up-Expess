class_name SlotOdds
extends RefCounted
## Rechnet die Gewinnchancen des Automaten aus seinen Regeln aus, für die Tafel am Kessel.
## Die Ketten sind exakt. MEASURED hängt davon ab, was alle Symbole zugleich zeigen,
## und kommt aus je 200 Millionen Drehs. FREE_SPIN ist exakt, dauert aber Sekunden.
## Wer SlotGame.WEIGHTS, PAYS oder TICKET_CHANCE ändert, muss beide erneuern
## (tools/dauerlauf.gd mit --messwerte); der Test schlägt sonst an.

## any: irgendein Gewinn, even: mindestens der Einsatz, dry: Niete ohne drei Fahrscheine.
const MEASURED: Dictionary[bool, Dictionary] = {
	false: {"any": 0.56747, "even": 0.13615, "dry": 0.42581},
	true: {"any": 0.68387, "even": 0.25741, "dry": 0.31072},
}
## Schnitt je Freispiel mit 1, 2, 3 Glutzeichen, aus free_spin_average().
const FREE_SPIN: Dictionary[bool, Array] = {
	false: [2.06839, 3.53136, 4.84799],
	true: [2.38799, 3.74693, 4.97308],
}

static var _chains: Dictionary[Vector3i, PackedFloat64Array] = {}  ## je Symbolart und Gewicht


## Chance je Dreh, dass die längste Kette eines Symbols genau 3, 4 oder 5 lang ist.
static func chain_chances(symbol: int, weights: Array[int]) -> PackedFloat64Array:
	var total := 0
	for weight in weights:
		total += weight
	var key := Vector3i(weights[symbol], total, weights[SlotGame.WILD] * 2 + int(symbol == SlotGame.SEVEN))
	if not _chains.has(key):
		_chains[key] = _count_chains(float(weights[symbol]) / total, float(weights[SlotGame.WILD]) / total, symbol == SlotGame.SEVEN)
	return _chains[key]


## Geht die Walzen durch und merkt sich je Zeile die längste Kette, die dort endet, ohne
## und mit echtem Symbol (wie SlotGame), dazu die beste bisher. Jede Ziffer zur Basis 6.
static func _count_chains(genuine: float, wild: float, wild_counts: bool) -> PackedFloat64Array:
	var cells := [1.0 - genuine - wild, genuine, wild]
	var columns: Dictionary[Vector3i, float] = {}  # 0 = etwas anderes, 1 = Symbol, 2 = Schlüssel
	for a in 3:
		for b in 3:
			for c in 3:
				var chance: float = cells[a] * cells[b] * cells[c]
				_add(columns, Vector3i(a, b, c), chance * (1.0 - SlotGame.TICKET_CHANCE))
				for ticket: Vector3i in [Vector3i(0, b, c), Vector3i(a, 0, c), Vector3i(a, b, 0)]:
					_add(columns, ticket, chance * SlotGame.TICKET_CHANCE / 3.0)
	var states: Dictionary[int, float] = {0: 1.0}
	for reel in SlotGame.REELS:
		var next: Dictionary[int, float] = {}
		for state in states:
			var plain := PackedInt32Array([state % 6, state / 6 % 6, state / 36 % 6])
			var real := PackedInt32Array([state / 216 % 6, state / 1296 % 6, state / 7776 % 6])
			var near_plain := [maxi(plain[0], plain[1]), maxi(maxi(plain[0], plain[1]), plain[2]), maxi(plain[1], plain[2])]
			var near_real := [maxi(real[0], real[1]), maxi(maxi(real[0], real[1]), real[2]), maxi(real[1], real[2])]
			for column in columns:
				var best := state / 46656
				var after := 0
				var place := 1
				for row in SlotGame.ROWS:
					if column[row] == 1:
						var length := maxi(near_plain[row], near_real[row]) + 1
						after += length * place * 216
						best = maxi(best, length)
					elif column[row] == 2:
						after += (near_plain[row] + 1) * place
						if near_real[row] > 0:
							after += (near_real[row] + 1) * place * 216
							best = maxi(best, near_real[row] + 1)
						if wild_counts:
							best = maxi(best, near_plain[row] + 1)
					place *= 6
				_add(next, after + best * 46656, states[state] * columns[column])
		states = next
	var chances := PackedFloat64Array([0, 0, 0])
	for state in states:
		if state / 46656 >= 3:
			chances[state / 46656 - 3] += states[state]
	return chances


static func _add(to: Dictionary, key: Variant, chance: float) -> void:
	to[key] = to.get(key, 0.0) + chance


## Chance je Freispiel, dass ein Glutzeichen genau 3, 4 oder 5 Walzen füllt.
static func fill_chances(symbol: int, weights: Array[int]) -> PackedFloat64Array:
	var total := 0
	for weight in weights:
		total += weight
	var miss := 1.0 - float(weights[symbol]) / total
	var on_reel := 1.0 - miss * miss * (miss * (1.0 - SlotGame.TICKET_CHANCE) + SlotGame.TICKET_CHANCE)
	return _of_five(on_reel)


## Chance auf genau 3, 4, 5 Fahrscheine.
static func ticket_chances() -> PackedFloat64Array:
	return _of_five(SlotGame.TICKET_CHANCE)


static func _of_five(chance: float) -> PackedFloat64Array:
	var miss := 1.0 - chance
	return PackedFloat64Array([10.0 * pow(chance, 3) * miss * miss, 5.0 * pow(chance, 4) * miss, pow(chance, 5)])


static func sum(chances: PackedFloat64Array) -> float:
	return chances[0] + chances[1] + chances[2]


## Was ein Dreh im Schnitt auszahlt, als Vielfaches des Einsatzes.
static func average_spin(lucky: bool, glow := PackedInt32Array()) -> float:
	var weights := SlotGame.weights(lucky, glow)
	var tenths := 0.0
	for symbol in SlotGame.PAYING:
		var chains := chain_chances(symbol, weights)
		for i in 3:
			tenths += chains[i] * SlotGame.PAYS[symbol][i]
	for symbol in glow:
		var filled := fill_chances(symbol, weights)
		for i in 3:
			tenths += filled[i] * SlotGame.PAYS[symbol][i] * SlotGame.FILL_TIMES
	return tenths / 10.0


## So viel vom Einsatz kommt auf Dauer zurück, Freispiele und Kessel eingerechnet.
static func payback(lucky: bool, extra_free_spins: int, pressure_full: int) -> float:
	var tickets := ticket_chances()
	var by_ticket := sum(tickets)
	var dry: float = MEASURED[lucky]["dry"]
	# Bezahlte Drehs bis zu den nächsten Freispielen: durch Fahrscheine oder genug Nieten.
	var heats := dry / (by_ticket + dry)
	var kettle := pow(heats, pressure_full)
	var spins := (1.0 - kettle) / (1.0 - heats) / (by_ticket + dry)
	var values := FREE_SPIN[lucky]
	var free := kettle * _free_round(SlotSim.FREE_SPINS[0] + extra_free_spins, values, by_ticket)
	for i in 3:
		free += (1.0 - kettle) * tickets[i] / by_ticket * _free_round(SlotSim.FREE_SPINS[i] + extra_free_spins, values, by_ticket)
	return average_spin(lucky) + free / spins


## Schnitt je Freispiel mit so vielen Glutzeichen, über alle, die gezogen werden können.
static func free_spin_average(lucky: bool, glowing: int) -> float:
	var total := 0.0
	var count := 0
	for choice in 1 << SlotGame.PAYING:
		var glow := PackedInt32Array()
		for symbol in SlotGame.PAYING:
			if choice >> symbol & 1:
				glow.append(symbol)
		if glow.size() == glowing:
			total += average_spin(lucky, glow)
			count += 1
	return total / count


## Erwarteter Gewinn einer ganzen Freifahrt, Dreh für Dreh, bis nichts mehr übrig ist.
## again: Chance auf mehr Freispiele samt weiterem Glutzeichen.
static func _free_round(spins: int, values: Array, again: float) -> float:
	var left: Dictionary[Vector2i, float] = {Vector2i(spins, 0): 1.0}
	var worth := 0.0
	while not left.is_empty():
		var next: Dictionary[Vector2i, float] = {}
		for state in left:
			var chance := left[state]
			worth += chance * values[state.y]
			if state.x > 1:
				_add(next, Vector2i(state.x - 1, state.y), chance * (1.0 - again))
			if chance > 1e-9:
				_add(next, Vector2i(state.x - 1 + SlotSim.MORE_FREE_SPINS, mini(state.y + 1, SlotSim.MAX_GLOW - 1)), chance * again)
		left = next
	return worth
