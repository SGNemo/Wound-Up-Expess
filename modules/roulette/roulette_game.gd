class_name RouletteGame
extends GameRules
## Regeln des Kurvenroulettes: ein Rad mit 19 Fächern (0 bis 18), sonst wie im Casino.
## Der Zug-Dreh: Jede Runde glühen fünf Fächer außen im Waggon. Fährt der Zug beim Fallen
## der Kugel durch eine Kurve, landet sie dort leichter.

## Reihenfolge auf dem Rad. Rot und Schwarz wechseln, ungerade Zahlen sind rot.
const WHEEL: Array[int] = [0, 11, 4, 17, 8, 1, 14, 5, 10, 15, 2, 7, 18, 9, 12, 3, 16, 13, 6]
const POCKETS := 19
const SECTOR := 5  ## glühende Fächer
const PULL := 0.13  ## so viel leichter fällt die Kugel bei voller Schräglage hinein

## Setzfelder: 0 bis 18 sind die Zahlen selbst.
enum { RED = 19, BLACK, LOW, HIGH, FIRST, SECOND, THIRD, FIELDS }

const NAMES: Dictionary[int, String] = {
	RED: "Rot", BLACK: "Schwarz", LOW: "1–9", HIGH: "10–18", FIRST: "1–6", SECOND: "7–12", THIRD: "13–18",
}

const GUESTS := {2: 400, 3: 47}  ## zahlt 94 % zurück, wie das Rad


func _init() -> void:
	title = "Roulette"
	guest_table = PayTable.new(GUESTS)


static func covers(field: int, number: int) -> bool:
	if field <= 18 or number == 0:
		return field == number
	match field:
		RED: return number % 2 == 1
		BLACK: return number % 2 == 0
		LOW: return number <= 9
		HIGH: return number >= 10
	return (number - 1) / 6 == field - FIRST


## Auszahlung für einen Chip, der gewinnt, samt Einsatz.
static func pays(field: int) -> int:
	return 18 if field <= 18 else 2 if field <= HIGH else 3


## bets: Setzfeld -> Zahl der Chips. Ergebnis in Chips.
static func payout(bets: Dictionary[int, int], number: int) -> int:
	var sum := 0
	for field in bets:
		if covers(field, number):
			sum += bets[field] * pays(field)
	return sum


static func in_sector(pocket: int, sector: int) -> bool:
	return posmod(pocket - sector, POCKETS) < SECTOR


## Fach, in das die Kugel fällt. lean: Schräglage des Waggons, 0 bis 1.
static func draw(rng: RandomNumberGenerator, sector: int, lean: float) -> int:
	var extra := PULL * lean
	var roll := rng.randf() * (POCKETS + SECTOR * extra)
	for pocket in POCKETS:
		roll -= 1.0 + extra if in_sector(pocket, sector) else 1.0
		if roll < 0.0:
			return pocket
	return POCKETS - 1
