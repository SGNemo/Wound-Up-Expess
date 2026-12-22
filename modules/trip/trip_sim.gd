class_name TripSim
extends SimModule
## Eine Fahrt: abfahren, an Halten Gäste tauschen, am Ende abrechnen. Danach
## wartet der Zug, bis ihn wieder jemand aufzieht. Gerechnet wird nur bei Ankunft
## und Abfahrt.

enum Phase { WAITING, DRIVING, AT_STOP }

const FIRST_DEPARTURE_PRICE := 1000  ## einmalig, spätere Abfahrten kosten nichts
const SEAT_BONUS := 0.5  ## mehr Einnahmen je Stufe Samtsessel
const REGION := &"attic"

## Ausstattung des Waggons.
var seats := 6
var tables: Array[StringName] = [&"slot"]

var phase := Phase.WAITING
var stop_index := 0  ## letzter erreichter Halt
var phase_start_usec := 0  ## mit next_event_usec ergibt sich der Fortschritt
var guests: Array[Guest] = []
var till := 0  ## Fahrtkasse, kann unterwegs im Minus sein
var guests_carried := 0  ## Gäste auf dieser oder der letzten Fahrt
var trips_done := 0
var last_income := 0
var unlocked := false  ## erste Abfahrt bezahlt


func can_depart(simulation: Simulation) -> bool:
	return phase == Phase.WAITING and (unlocked or simulation.buttons >= FIRST_DEPARTURE_PRICE)


## Befehl "depart": Zug aufziehen und losfahren.
func handle(simulation: Simulation, action: StringName, _args: Dictionary) -> bool:
	if action != &"depart" or not can_depart(simulation):
		return false
	if not unlocked:
		simulation.buttons -= FIRST_DEPARTURE_PRICE
		unlocked = true
	stop_index = 0
	till = 0
	guests_carried = 0
	_board(simulation)
	_leave_stop(simulation)
	return true


func on_event(simulation: Simulation) -> void:
	if phase == Phase.AT_STOP:
		_leave_stop(simulation)
	else:
		_arrive(simulation)


func _leave_stop(simulation: Simulation) -> void:
	_enter(Phase.DRIVING, simulation.now_usec, _region(simulation).stops[stop_index].leg_seconds)


func _arrive(simulation: Simulation) -> void:
	var region := _region(simulation)
	_settle_leg(simulation, region.stops[stop_index].leg_seconds)
	stop_index = (stop_index + 1) % region.stops.size()
	if stop_index == 0:
		_finish(simulation)
		return
	guests = guests.filter(func(guest: Guest) -> bool: return guest.legs_left > 0 and guest.purse > 0)
	_board(simulation)
	_enter(Phase.AT_STOP, simulation.now_usec, region.stops[stop_index].dwell_seconds)


## Eine Fahrt kostet nie Knöpfe, auch wenn die Gäste Glück hatten.
func _finish(simulation: Simulation) -> void:
	last_income = roundi(maxi(till, 0) * (1.0 + SEAT_BONUS * UpgradeSim.level_of(simulation, &"seats")))
	simulation.buttons += last_income
	trips_done += 1
	guests.clear()
	till = 0
	phase = Phase.WAITING
	phase_start_usec = simulation.now_usec
	next_event_usec = NEVER


func _enter(new_phase: Phase, now_usec: int, seconds: int) -> void:
	phase = new_phase
	phase_start_usec = now_usec
	next_event_usec = now_usec + seconds * 1_000_000


## Der Zug lädt alle Wartenden ein, solange Plätze frei sind.
func _board(simulation: Simulation) -> void:
	var region := _region(simulation)
	var stop := region.stops[stop_index]
	var waiting := rng.randi_range(stop.guests_min, stop.guests_max)
	for i in mini(waiting, seats - guests.size()):
		var id := _pick_type(stop.guest_weights)
		var type := region.guest_types[id]
		var happy := tables.has(type.favorite)
		guests.append(Guest.new(id, type.purse, type.legs_happy if happy else type.legs_bored))
		guests_carried += 1


func _pick_type(weights: Dictionary) -> StringName:
	var total := 0
	for weight: int in weights.values():
		total += weight
	var roll := rng.randi_range(0, total - 1)
	for id: StringName in weights:
		roll -= weights[id]
		if roll < 0:
			return id
	return &""


## Alle Runden eines Abschnitts in einem Rutsch, je Gast ein Zufallswert.
func _settle_leg(simulation: Simulation, seconds: int) -> void:
	var types := _region(simulation).guest_types
	for guest in guests:
		var type := types[guest.type]
		var happy := tables.has(type.favorite)
		var game := simulation.games[type.favorite if happy else tables[0]]
		var pace := 1.0 if happy else type.bored_pace
		var rounds := int(seconds / type.round_seconds * pace)
		var net := maxi(game.guest_table.net_of_rounds(rounds, type.stake, rng), -guest.purse)
		guest.purse += net
		guest.legs_left -= 1
		till -= net


func _region(simulation: Simulation) -> Region:
	return simulation.regions[REGION]


func save_state() -> Dictionary:
	var saved_guests := []
	for guest in guests:
		saved_guests.append([String(guest.type), guest.purse, guest.legs_left])
	return {
		"phase": phase,
		"stop_index": stop_index,
		"phase_start_usec": phase_start_usec,
		"phase_end_usec": -1 if next_event_usec == NEVER else next_event_usec,
		"guests": saved_guests,
		"till": till,
		"guests_carried": guests_carried,
		"trips_done": trips_done,
		"last_income": last_income,
		"unlocked": unlocked,
	}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	phase = int(data["phase"]) as Phase
	stop_index = int(data["stop_index"])
	phase_start_usec = int(data["phase_start_usec"])
	next_event_usec = NEVER if phase == Phase.WAITING else int(data["phase_end_usec"])
	guests.clear()
	for entry: Array in data["guests"]:
		guests.append(Guest.new(StringName(entry[0]), int(entry[1]), int(entry[2])))
	till = int(data["till"])
	guests_carried = int(data["guests_carried"])
	trips_done = int(data["trips_done"])
	last_income = int(data["last_income"])
	unlocked = data["unlocked"]


class Guest:
	extends RefCounted
	var type: StringName
	var purse: int
	var legs_left: int  ## so viele Abschnitte bleibt der Gast noch

	func _init(guest_type: StringName, start_purse: int, legs: int) -> void:
		type = guest_type
		purse = start_purse
		legs_left = legs
