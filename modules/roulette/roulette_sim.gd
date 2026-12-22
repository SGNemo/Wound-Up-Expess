class_name RouletteSim
extends SimModule
## Das große Kurvenroulette im zweiten Waggon, an dem du selbst spielst. Ob der Zug beim
## Fallen der Kugel in der Kurve liegt, steht schon beim Wurf fest: Der Fahrplan ist bekannt.
## Nieten laden den Ruckhebel. Ist er voll, lässt sich die Kugel einmal ein Fach weiterrucken.

const CHIPS: Array[int] = [10, 20, 50, 80, 120]
const START_CHIPS := 3
const MAX_CHIPS := 5  ## je Wurf
const ROLL_USEC := 5_200_000  ## bis die Kugel liegt
const SHOW_USEC := 1_300_000
const JERK_SHARE := 0.5  ## geruckte Gewinne zahlen nur die Hälfte
const JERK_FULL := 5  ## Nieten bis zum Ruck

var ready_usec := 0
var sector := 0  ## erstes glühendes Fach des nächsten Wurfs
var losses := 0

## Letzter Wurf, nur zum Anzeigen und Rucken, steht nicht im Spielstand.
var throw_usec := 0
var fall_usec := 0
var last_sector := 0
var last_lean := 0.0
var last_pocket := 0
var last_bets: Dictionary[int, int] = {}
var last_chip := 0
var last_payout := 0
var last_jerked := false


func is_open(simulation: Simulation) -> bool:
	return UpgradeSim.level_of(simulation, &"wagon") > 0


func open_chips(simulation: Simulation) -> int:
	return mini(START_CHIPS + UpgradeSim.level_of(simulation, &"chips"), CHIPS.size())


## Schräglage, die ein Wurf in diesem Augenblick erwischt.
func lean_if_thrown(simulation: Simulation) -> float:
	var train: TrainSim = simulation.get_module(&"train")
	return train.lean_at(simulation, simulation.now_usec + ROLL_USEC)


func number() -> int:
	return RouletteGame.WHEEL[last_pocket]


## Gewinn, den ein Ruck noch dazu brächte. 0 = er ginge nicht oder nützte nichts.
func jerk_gain(simulation: Simulation) -> int:
	if losses < JERK_FULL or last_bets.is_empty() or last_jerked or simulation.now_usec < fall_usec:
		return 0
	var next := RouletteGame.WHEEL[(last_pocket + 1) % RouletteGame.POCKETS]
	return maxi(0, int(RouletteGame.payout(last_bets, next) * last_chip * JERK_SHARE) - last_payout)


## Befehle: "throw" mit {"chip": Wert, "bets": [[Setzfeld, Chips], ...]} und "jerk".
func handle(simulation: Simulation, action: StringName, args: Dictionary) -> bool:
	match action:
		&"throw":
			return _throw(simulation, args)
		&"jerk":
			return _jerk(simulation)
	return false


func _throw(simulation: Simulation, args: Dictionary) -> bool:
	if not is_open(simulation) or simulation.now_usec < ready_usec:
		return false
	var chip: Variant = args.get("chip")
	var index := CHIPS.find(chip) if chip is int else -1
	if index < 0 or index >= open_chips(simulation) or not args.get("bets") is Array:
		return false
	var bets: Dictionary[int, int] = {}
	var count := 0
	for bet: Variant in args["bets"]:
		if not bet is Array or bet.size() != 2 or not bet[0] is int or not bet[1] is int:
			return false
		if bet[0] < 0 or bet[0] >= RouletteGame.FIELDS or bet[1] < 1 or bets.has(bet[0]):
			return false
		bets[bet[0]] = bet[1]
		count += bet[1]
	if count < 1 or count > MAX_CHIPS:
		return false
	var paid: int = count * chip
	if paid > simulation.buttons:
		# Wer blank ist, wirft einen kleinsten Chip gratis und sitzt nie fest.
		if count > 1 or index > 0:
			return false
		paid = 0

	throw_usec = simulation.now_usec
	fall_usec = throw_usec + ROLL_USEC
	ready_usec = fall_usec + SHOW_USEC
	last_lean = lean_if_thrown(simulation)
	last_sector = sector
	last_pocket = RouletteGame.draw(rng, sector, last_lean)
	last_bets = bets
	last_chip = chip
	last_jerked = false
	last_payout = RouletteGame.payout(bets, number()) * last_chip
	if last_payout == 0:
		losses = mini(losses + 1, JERK_FULL)
	simulation.buttons += last_payout - paid
	sector = rng.randi_range(0, RouletteGame.POCKETS - 1)
	return true


func _jerk(simulation: Simulation) -> bool:
	var gain := jerk_gain(simulation)
	if gain <= 0:
		return false
	last_pocket = (last_pocket + 1) % RouletteGame.POCKETS
	last_payout += gain
	last_jerked = true
	losses = 0
	ready_usec = simulation.now_usec + SHOW_USEC
	simulation.buttons += gain
	return true


func save_state() -> Dictionary:
	return {"ready_usec": ready_usec, "sector": sector, "losses": losses}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	ready_usec = int(data["ready_usec"])
	sector = int(data["sector"])
	losses = int(data["losses"])
