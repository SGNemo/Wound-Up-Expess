class_name PantrySim
extends SimModule
## Das Vorratsregal: Essen, Trinken und Spielsets, die Gäste unterwegs kaufen. Einräumen muss es
## der Spieler. Ist etwas aus, gehen die Gäste leer aus und spielen weiter, mehr passiert nicht.
##
## Das Regal hat SHELVES Fächer, der Zettel (plan) verteilt sie auf die Waren. Wer viel auf einer
## Strecke fährt, richtet ihn nach deren Gästen. Wer kauft, bestimmt TripSim (Guest.next_want).
## Alle Zahlen sind Startwerte für die Testwoche.

## price: zahlt der Gast, cost: kostet das Einräumen. Beides wächst mit dem Zug (TripSim.share):
## Im Samtsessel will niemand Dosenbier.
const GOODS: Dictionary[StringName, Dictionary] = {
	&"drink": {"name": "Getränke", "price": 45, "cost": 18},
	&"food": {"name": "Essen", "price": 55, "cost": 22},
	&"cards": {"name": "Spielsets", "price": 70, "cost": 28},
}

## Preisschild: Faktor auf den Preis und wie viele von 1000 Gästen dann noch kaufen. Teuer bringt
## je Fahrt weniger und je Stück mehr, lohnt also, wenn das Regal sonst vor dem nächsten Besuch leer ist.
const PRICES: Array[Dictionary] = [
	{"name": "Fair", "factor": 1.0, "buyers": 1000},
	{"name": "Gepfeffert", "factor": 1.4, "buyers": 530},
	{"name": "Halsabschneider", "factor": 2.0, "buyers": 270},
]

const SHELVES := 12
const DEPTH := 20  ## Stück je Fach, jede Stufe Tiefes Regal verdoppelt
const START := 10  ## so viel von jeder Ware lag schon im Zug
const FIRST_WANT := 5  ## spätestens so viele Halte nach dem Einsteigen will ein Gast etwas
const NEXT_WANT := Vector2i(4, 7)  ## Halte bis zum nächsten Wunsch

var stock: Dictionary[StringName, int] = {&"drink": START, &"food": START, &"cards": START}
var plan: Dictionary[StringName, int] = {&"drink": 4, &"food": 4, &"cards": 4}  ## Fächer je Ware
var price_level := 0

var takings := 0  ## diese Fahrt, noch ohne TripSim.share
var sold: Dictionary[StringName, int] = {}  ## diese Fahrt
var short: Dictionary[StringName, int] = {}  ## diese Fahrt: wollte jemand, war aber aus

var pace: Dictionary[StringName, int] = {}  ## Tausendstel, die Gäste zuletzt je Fahrt wollten, geglättet


## Zu sehen ab der ersten Abfahrt.
func is_known(simulation: Simulation) -> bool:
	return (simulation.get_module(&"trip") as TripSim).unlocked


func depth(simulation: Simulation) -> int:
	return DEPTH << UpgradeSim.level_of(simulation, &"pantry")


## So viele Stück passen bei diesem Zettel hinein.
func room(simulation: Simulation, good: StringName) -> int:
	return plan[good] * depth(simulation)


func free_shelves() -> int:
	return SHELVES - plan[&"drink"] - plan[&"food"] - plan[&"cards"]


func price(simulation: Simulation, good: StringName) -> int:
	return roundi(GOODS[good]["price"] * PRICES[price_level]["factor"] * TripSim.share(simulation))


func cost(simulation: Simulation, good: StringName) -> int:
	return roundi(GOODS[good]["cost"] * TripSim.share(simulation))


## Was fehlt bis zum Zettel, so weit im Regal Platz ist. Reste einer umgeplanten Ware stehen im Weg.
func missing(simulation: Simulation) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	var wanted := 0
	var space := SHELVES * depth(simulation)
	for good in GOODS:
		result[good] = maxi(0, room(simulation, good) - stock[good])
		wanted += result[good]
		space -= stock[good]
	if wanted > space:
		_shrink(result, maxf(space, 0.0) / wanted)
	return result


## Was "fill" jetzt kauft. Reicht das Geld nicht für alles, von jeder Ware gleich viel weniger.
func delivery(simulation: Simulation) -> Dictionary[StringName, int]:
	var result := missing(simulation)
	var total := bill(simulation, result)
	if total > simulation.buttons:
		_shrink(result, float(simulation.buttons) / total)
	return result


func bill(simulation: Simulation, goods: Dictionary[StringName, int]) -> int:
	var sum := 0
	for good in goods:
		sum += goods[good] * cost(simulation, good)
	return sum


static func _shrink(goods: Dictionary[StringName, int], factor: float) -> void:
	for good in goods:
		goods[good] = floori(goods[good] * factor)


## So viele Halte nach dem Einsteigen will ein Gast das erste Mal etwas.
func first_want() -> int:
	return rng.randi_range(1, FIRST_WANT)


## Ein Gast will etwas, der Vorrat und die Kasse ändern sich sofort. Liefert, in wie vielen Halten
## er wieder etwas will. Läuft auch beim Nachrechnen langer Zeiten, darum nur ein Zufallswert.
func serve(guest: TripSim.Guest, stop: int) -> int:
	var luck := rng.randi()
	if (luck >> 20) % 1000 < PRICES[price_level]["buyers"]:
		var tastes := guest.kind.taste_pool
		var good := tastes[(luck & 0xff) % tastes.size()]
		guest.treat = good
		guest.treat_stop = stop
		guest.served = stock[good] > 0
		if guest.served:
			stock[good] -= 1
			takings += roundi(GOODS[good]["price"] * PRICES[price_level]["factor"])
			sold[good] = sold.get(good, 0) + 1
		else:
			short[good] = short.get(good, 0) + 1
	return NEXT_WANT.x + ((luck >> 8) & 0xff) % (NEXT_WANT.y - NEXT_WANT.x + 1)


func start_trip() -> void:
	takings = 0
	sold.clear()
	short.clear()


func finish_trip() -> void:
	for good in GOODS:
		var wanted: int = (sold.get(good, 0) + short.get(good, 0)) * 1000
		pace[good] = (pace.get(good, wanted) * 7 + wanted * 3) / 10


## Was die Gäste einer Strecke mögen, als Anteile je Ware.
static func demand(route: Region.Route, guest_types: Dictionary[StringName, Region.GuestType]) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {&"drink": 0.0, &"food": 0.0, &"cards": 0.0}
	var total := 0.0
	for stop in route.stops:
		var crowd := (stop.guests_min + stop.guests_max) / 2.0 / stop.pool.size()
		for guest in stop.pool:
			var tastes := guest_types[guest].taste_pool
			total += crowd
			for good in tastes:
				result[good] += crowd / tastes.size()
	for good in result:
		result[good] /= total
	return result


## "plan" mit {"good", "change"} (1 oder -1): Fächer umverteilen. "price" mit {"level"} (Platz in
## PRICES). "fill": einkaufen, was nach dem Zettel fehlt, so weit die Knöpfe reichen.
func handle(simulation: Simulation, action: StringName, args: Dictionary) -> bool:
	if not is_known(simulation):
		return false
	match action:
		&"plan":
			var good := StringName(str(args.get("good")))
			var change: Variant = args.get("change")
			if not GOODS.has(good) or not change is int or absi(change) != 1 or plan[good] + change < 0 or change > free_shelves():
				return false
			plan[good] += change
			return true
		&"price":
			var level: Variant = args.get("level")
			if not level is int or level < 0 or level >= PRICES.size():
				return false
			price_level = level
			return true
		&"fill":
			var goods := delivery(simulation)
			var total := bill(simulation, goods)
			if total <= 0:
				return false
			simulation.buttons -= total
			for good in goods:
				stock[good] += goods[good]
			return true
	return false


func save_state() -> Dictionary:
	return {
		"stock": TripReport.to_text(stock), "plan": TripReport.to_text(plan), "price_level": price_level,
		"takings": takings, "sold": TripReport.to_text(sold), "short": TripReport.to_text(short),
		"pace": TripReport.to_text(pace),
	}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	for good in GOODS:
		stock[good] = maxi(0, int(data["stock"].get(String(good), 0)))
		plan[good] = clampi(int(data["plan"].get(String(good), 0)), 0, SHELVES)
	price_level = clampi(int(data["price_level"]), 0, PRICES.size() - 1)
	takings = int(data["takings"])
	sold = TripReport.from_text(data["sold"])
	short = TripReport.from_text(data["short"])
	pace = TripReport.from_text(data["pace"])
