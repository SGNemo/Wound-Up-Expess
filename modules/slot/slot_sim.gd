class_name SlotSim
extends SimModule
## Der alte Automat, an dem du selbst spielst. In ihm stecken vergessene Knöpfe,
## und mehr als die gibt er nie her. Danach ist er leer.

const HOARD := 800  ## vergessene Knöpfe
const MAX_STAKE := 3
const SPIN_USEC := 3_000_000  ## so lange laufen die Walzen, deckelt das Selbstspielen

var hoard := HOARD
var ready_usec := 0  ## ab dann ist der nächste Dreh möglich
var last_stake := 0
var last_payout := 0
var last_multiplier := 0  ## 0 bei Niete


func is_empty() -> bool:
	return hoard <= 0


## Befehl "spin" mit {"stake": 1 bis MAX_STAKE}. Wer keinen Knopf mehr hat, dreht
## gratis um den kleinsten Einsatz, sonst säße er vor der ersten Abfahrt fest.
func handle(simulation: Simulation, action: StringName, args: Dictionary) -> bool:
	if action != &"spin" or is_empty() or simulation.now_usec < ready_usec:
		return false
	var stake: Variant = args.get("stake")
	if not stake is int or stake < 1 or stake > MAX_STAKE:
		return false
	var free: bool = simulation.buttons == 0 and stake == 1
	if stake > simulation.buttons and not free:
		return false
	var paid: int = 0 if free else stake
	var game: SlotGame = simulation.games[&"slot"]
	last_multiplier = game.lucky_table.draw(rng)
	var payout := mini(stake * last_multiplier, hoard + paid)
	hoard += paid - payout
	simulation.buttons += payout - paid
	ready_usec = simulation.now_usec + SPIN_USEC
	last_stake = paid
	last_payout = payout
	return true


func save_state() -> Dictionary:
	return {"hoard": hoard, "ready_usec": ready_usec}


func load_state(data: Dictionary, _simulation: Simulation) -> void:
	hoard = int(data["hoard"])
	ready_usec = int(data["ready_usec"])
