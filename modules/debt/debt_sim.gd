class_name DebtSim
extends SimModule
## Der Schuldschein: Der Zug kam samt Schulden, und die liegen beim Sparschwein. Abgezahlt wird in
## Raten ohne Frist. Für jede rückt es etwas heraus, das der alte Besitzer bei ihm versetzt hat.

## price: Knöpfe, perk: was es dafür gibt, wagon: braucht den zweiten Waggon. Die Wirkung steht im
## jeweiligen Modul. Alle Zahlen sind Startwerte für die Testwoche.
const RATES: Array[Dictionary] = [
	{"price": 2000, "perk": "Stellschrauben für den Hausvorteil"},
	{"price": 8000, "perk": "Das Fundbüro samt Kofferauktion", "wagon": true},
	{"price": 75000, "perk": "Schrankkoffer im Fundbüro"},
	{"price": 750000, "perk": "Überseekoffer im Fundbüro"},
	{"price": 5000000, "perk": "Der Zugbrief: 25 % mehr je Fahrt"},
]

## So viele Raten braucht es.
const EDGES := 1
const LUGGAGE := 2
const FREE := 5

const FREE_BONUS := 1.25  ## Einnahmen je Fahrt, sobald der Zug dir gehört

var paid := 0


static func paid_of(simulation: Simulation) -> int:
	var debt: DebtSim = simulation.get_module(&"debt")
	return debt.paid if debt else 0


static func income_factor(simulation: Simulation) -> float:
	return FREE_BONUS if paid_of(simulation) >= FREE else 1.0


## Das Sparschwein zeigt den Schein nach der ersten Fahrt.
func is_known(simulation: Simulation) -> bool:
	return paid > 0 or (simulation.get_module(&"trip") as TripSim).trips_done > 0


func is_free() -> bool:
	return paid >= RATES.size()


func price() -> int:
	return 0 if is_free() else RATES[paid]["price"]


## Was noch offen ist.
func rest() -> int:
	var sum := 0
	for rate in RATES.slice(paid):
		sum += rate["price"]
	return sum


func is_open(simulation: Simulation) -> bool:
	return is_known(simulation) and not is_free() and (not RATES[paid].has("wagon") or UpgradeSim.level_of(simulation, &"wagon") > 0)


func can_pay(simulation: Simulation) -> bool:
	return is_open(simulation) and simulation.buttons >= price()


## Befehl "pay": die nächste Rate.
func handle(simulation: Simulation, action: StringName, _args: Dictionary) -> bool:
	if action != &"pay" or not can_pay(simulation):
		return false
	simulation.buttons -= price()
	paid += 1
	if paid == LUGGAGE:
		(simulation.get_module(&"luggage") as LuggageSim).open_office()
	return true


func save_state() -> Dictionary:
	return {"paid": paid}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	paid = clampi(int(data["paid"]), 0, RATES.size())
