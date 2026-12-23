extends RefCounted
## Wer im Waggon herumläuft: Mannschaft, Gäste, Diebe und Kurt. Fallen, fliegen und getragen
## werden sie alle nach denselben Regeln (world.gd).

enum Role { CREW, GUEST, FOX, BRAWLER, KURT }
enum Item { NONE, BOTTLE, BUCKET }
enum State { NORMAL, HANGING, OUT, CARRIED, DRIVING, HOLDING, CARRYING, FLYING }

var id := 0
var role := Role.CREW
var look := 0
var place := Vector3.ZERO
var speed := Vector3.ZERO
var heading := 0.0  ## Bogenmaß, 0 = zur Kamera
var lying := 0.0  ## so lange liegt er noch
var side := 1.0
var flying := false
var carrier: RefCounted
var carries: RefCounted
var hanging := 0.0
var climbed := 0.0
var out := 0.0
var load := 0
var item := Item.NONE
var slipping := 0.0

# Diebe
var plan := 0  ## 0 kommt, 1 stiehlt, 2 flieht
var wait := 0.0

# Mannschaft: was der Spieler gerade drückt
var bot: RefCounted
var move := Vector2.ZERO
var hold := false
var presses := 0  ## E, gezählt, damit kein Druck im Netz verloren geht
var calls := 0  ## Q
var vote := -1
var done_presses := 0
var done_calls := 0
var offer := 0


func is_free() -> bool:
	return lying <= 0.0 and not flying and carrier == null and hanging <= 0.0 and out <= 0.0


func flat() -> Vector2:
	return Vector2(place.x, place.z)


func state(driving: bool) -> State:
	if out > 0.0:
		return State.OUT
	if hanging > 0.0:
		return State.HANGING
	if carrier != null:
		return State.CARRIED
	if flying:
		return State.FLYING
	if driving:
		return State.DRIVING
	if carries != null:
		return State.CARRYING
	return State.HOLDING if hold and lying <= 0.0 and role == Role.CREW else State.NORMAL
