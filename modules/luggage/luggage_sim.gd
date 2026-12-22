class_name LuggageSim
extends SimModule
## Fundbüro im zweiten Waggon: Nach einer Fahrt bleibt oft ein Koffer liegen und wartet im Regal,
## bis du ihn versteigerst. Ist das Regal voll, kommt keiner dazu, verloren geht nichts.
## In manchen Koffern steckt ein Sammelstück. Volle Sammlungen wirken für immer.

const SHELF := 3
const FORGOTTEN := 0.7  ## Chance je Fahrt
const FIRST_CASES := 2  ## liegen schon da, wenn das Fundbüro aufmacht
const PIECE_CHANCE := 0.3
const PIECE_AFTER := 3  ## spätestens jeder so vielte gewonnene Koffer enthält eins
const BIGGEST := 0.55  ## Chance auf die größte Sorte, die es schon gibt

const MORE_SHELF := 2
const RAT := 1.5
const INCOME := 1.2

## Reihenfolge der Stücke wie in pieces.svg.
const SETS: Dictionary[StringName, Dictionary] = {
	&"travel": {"name": "Reisezeug", "pieces": [&"alarm", &"glasses", &"tag"], "effect": "2 Plätze mehr im Kofferregal"},
	&"toys": {"name": "Altes Spielzeug", "pieces": [&"top", &"soldier", &"musicbox"], "effect": "Die Ratte findet 50 % mehr"},
	&"jewels": {"name": "Familienschmuck", "pieces": [&"cufflink", &"pearls", &"watch"], "effect": "20 % mehr je Fahrt"},
	&"marten": {"name": "Marders Nachlass", "pieces": [&"ace", &"cigars", &"eye"], "effect": "Du siehst, was der Fuchs bietet"},
}

const PIECES: Dictionary[StringName, String] = {
	&"alarm": "Reisewecker", &"glasses": "Opernglas", &"tag": "Kofferanhänger",
	&"top": "Blechkreisel", &"soldier": "Zinnsoldat", &"musicbox": "Spieldose",
	&"cufflink": "Manschettenknopf", &"pearls": "Perlenkette", &"watch": "Taschenuhr",
	&"ace": "Gezinktes Ass", &"cigars": "Zigarrenetui", &"eye": "Glasauge",
}

var cases: Array[Case] = []
var pieces: Array[StringName] = []
var opened := 0  ## gewonnene Koffer
var dry := 0  ## gewonnene Koffer seit dem letzten Sammelstück
var sold := 0  ## Auktionen bisher
var last: Result  ## Ausgang der letzten Auktion, wird nicht gespeichert


static func has_set(simulation: Simulation, id: StringName) -> bool:
	var luggage: LuggageSim = simulation.get_module(&"luggage")
	return luggage != null and luggage.is_complete(id)


static func income_factor(simulation: Simulation) -> float:
	return INCOME if has_set(simulation, &"jewels") else 1.0


static func rat_factor(simulation: Simulation) -> float:
	return RAT if has_set(simulation, &"toys") else 1.0


static func is_open(simulation: Simulation) -> bool:
	return DebtSim.paid_of(simulation) >= DebtSim.LUGGAGE


func is_complete(id: StringName) -> bool:
	for piece: StringName in SETS[id]["pieces"]:
		if not pieces.has(piece):
			return false
	return true


func shelf() -> int:
	return SHELF + (MORE_SHELF if is_complete(&"travel") else 0)


func open_office() -> void:
	for i in FIRST_CASES:
		_put(0)


## Nach jeder Fahrt: Was haben die Gäste liegen lassen?
func collect(simulation: Simulation) -> void:
	if not is_open(simulation) or cases.size() >= shelf() or rng.randf() >= FORGOTTEN:
		return
	var biggest := clampi(DebtSim.paid_of(simulation) - DebtSim.LUGGAGE, 0, LuggageGame.SIZES.size() - 1)
	_put(biggest if biggest == 0 or rng.randf() < BIGGEST else rng.randi_range(0, biggest - 1))


func _put(size: int) -> void:
	var case := Case.new()
	case.size = size
	case.load = LuggageGame.draw_load(rng)
	case.weight = LuggageGame.draw_hint(case.load, "weights", rng)
	case.sound = LuggageGame.draw_hint(case.load, "sounds", rng)
	for rival in LuggageGame.RIVALS:
		case.rivals.append(LuggageGame.rival_bid(size, case.weight, case.sound, rng))
	cases.append(case)


## Befehl "bid" mit {"case": Platz im Regal, "level": Platz in LuggageGame.BIDS}: Der Koffer kommt
## unter den Hammer und ist danach weg, so oder so.
func handle(simulation: Simulation, action: StringName, args: Dictionary) -> bool:
	var at: Variant = args.get("case")
	var level: Variant = args.get("level")
	if action != &"bid" or not at is int or at < 0 or at >= cases.size() or not level is int or level < 0 or level >= LuggageGame.BIDS.size():
		return false
	var case := cases[at]
	var bid := LuggageGame.bid(case.size, level)
	if simulation.buttons < bid:
		return false
	cases.remove_at(at)
	sold += 1
	last = Result.new()
	last.case = case
	last.bid = bid
	last.won = bid >= case.rivals.max()
	last.words = LuggageGame.LOADS[case.load]["words"][rng.randi_range(0, 2)]
	if not last.won:
		return true
	last.value = LuggageGame.value(case.size, case.load)
	simulation.buttons += last.value - bid
	opened += 1
	dry += 1
	_find_piece(simulation)
	return true


func _find_piece(simulation: Simulation) -> void:
	var missing := PIECES.keys().filter(func(id: StringName) -> bool: return not pieces.has(id))
	if missing.is_empty() or (dry < PIECE_AFTER and rng.randf() >= PIECE_CHANCE):
		return
	dry = 0
	last.piece = missing[rng.randi_range(0, missing.size() - 1)]
	# Bis hierher sucht die Ratte noch im alten Tempo.
	(simulation.get_module(&"mouse") as MouseSim).settle(simulation)
	pieces.append(last.piece)
	for id in SETS:
		if SETS[id]["pieces"].has(last.piece) and is_complete(id):
			last.completed = id


func save_state() -> Dictionary:
	return {
		"cases": cases.map(func(case: Case) -> Array: return [case.size, case.load, case.weight, case.sound, case.rivals.duplicate()]),
		"pieces": pieces.map(func(id: StringName) -> String: return String(id)),
		"opened": opened, "dry": dry, "sold": sold,
	}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	cases.clear()
	for entry: Array in data["cases"]:
		var case := Case.new()
		case.size = int(entry[0])
		case.load = int(entry[1])
		case.weight = int(entry[2])
		case.sound = int(entry[3])
		for bid: float in entry[4]:
			case.rivals.append(int(bid))
		cases.append(case)
	pieces.clear()
	for id: String in data["pieces"]:
		if PIECES.has(StringName(id)):
			pieces.append(StringName(id))
	opened = int(data["opened"])
	dry = int(data["dry"])
	sold = int(data["sold"])


class Case:
	extends RefCounted
	var size: int
	var load: int  ## Inhalt, bis zum Zuschlag geheim
	var weight: int
	var sound: int
	var rivals: Array[int] = []  ## Gebote von Fuchs und Krähe, ebenso geheim


class Result:
	extends RefCounted
	var case: Case
	var bid: int
	var won: bool
	var value := 0
	var words: String  ## was darin war
	var piece := &""
	var completed := &""  ## Sammlung, die damit voll ist
