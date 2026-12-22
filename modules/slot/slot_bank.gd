extends GuestTable
## Drei kleine Automaten für Gäste, jeder mit eigenem Hebel. Was dort gewonnen wird, ist reine
## Zierde, die Einnahmen rechnet TripSim.

const GAP := 0.82
const STOOL := preload("res://app/props/metal_stool_01.res")

## Ablauf einer Runde in Sekunden: greifen, ziehen, loslassen, Ergebnis. Danach Pause.
const GRAB := 0.7
const PULLED := 1.05
const RESULT := 3.4
const ROUND := 5.0
const WIN_CHANCE := 0.3
const LEVER := Vector3(0.37, 1.02, 0.12)  ## vor der Rückwand, Seite je Platz
const LEVER_LENGTH := 0.27
const SEAT_Z := -0.9
const COUNTER := Vector2(-1.34, 0.805)  ## vordere Kante, z und Höhe

var _clock := 0.0
var _screens: Array[MeshInstance3D] = []
var _levers: Array[Node3D] = []
var _sides: Array[float] = []
var _begins := PackedFloat32Array()  ## Beginn der Runde je Platz
var _wins: Array[bool] = [false, false, false]
var _told: Array[bool] = [true, true, true]
var _on := Shapes.glowing(Color(1.0, 0.46, 0.18), 1.3)
var _won := Shapes.glowing(Color(1.0, 0.72, 0.3), 3.0)
var _off := Shapes.matte(Color(0.05, 0.04, 0.035))


func build(variant: int) -> void:
	var bank := TinMesh.new()
	for i in 3:
		var x := (i - 1) * GAP
		var look := i + variant * 3
		var color: Color = [Color(0.55, 0.16, 0.12), Color(0.3, 0.36, 0.3), Color(0.5, 0.33, 0.16)][look % 3]
		var crooked := Vector3(0, 0, [1.5, -1.0, 0.6][look % 3])
		bank.box(Vector3(0.68, 0.76, 0.56), [Color(0.2, 0.3, 0.25), Color(0.3, 0.2, 0.16)][look % 2], Vector3(x, 0.38, WALL_Z - 0.1))
		bank.box(Vector3(0.6, 0.72, 0.42), color, Vector3(x, 1.12, WALL_Z - 0.1), crooked)
		bank.cylinder(0.3, 0.3, 0.42, color, Vector3(x, 1.48, WALL_Z - 0.1), Vector3(90, 0, 0), TinMesh.Finish.LACQUER, 24)
		bank.ring(0.27, 0.32, Figures.BRASS, Vector3(x, 1.48, WALL_Z + 0.12), Vector3(90, 0, 0))
		bank.box(Vector3(0.66, 0.05, 0.52), Figures.BRASS, Vector3(x, 0.78, WALL_Z - 0.08), Vector3.ZERO, TinMesh.Finish.METAL)
		bank.box(Vector3(0.46, 0.32, 0.03), Figures.IRON, Vector3(x, 1.22, WALL_Z + 0.115), crooked)
		var side := 1.0 if look % 2 == 0 else -1.0
		bank.sphere(0.04, Figures.IRON, Vector3(x + side * (LEVER.x - 0.03), LEVER.y, WALL_Z + LEVER.z), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL, 10)
		var lever := Node3D.new()
		lever.position = Vector3(x + side * LEVER.x, LEVER.y, WALL_Z + LEVER.z)
		add_child(lever)
		TinMesh.new() \
			.cylinder(0.016, 0.013, LEVER_LENGTH, Figures.IRON, Vector3(0, LEVER_LENGTH / 2.0, 0), Vector3.ZERO, TinMesh.Finish.METAL, 8) \
			.sphere(0.042, Color(0.8, 0.2, 0.14), Vector3(0, LEVER_LENGTH, 0), Vector3.ONE, Vector3.ZERO, TinMesh.Finish.LACQUER, 10) \
			.build(lever)
		_levers.append(lever)
		_sides.append(side)
		_begins.append(INF)
		bank.prop(STOOL, Vector3(x, 0.02, SEAT_Z), Vector3(0, look * 37, 0), 0.82)
		var screen := Shapes.box(self, Vector3(0.4, 0.26, 0.02), _off, Vector3(x, 1.22, WALL_Z + 0.13), crooked)
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		screen.layers = Patina.INSIDE_LAYER
		_screens.append(screen)
		seats.append(Vector3(x, 0, SEAT_Z))
		turns.append(180.0 + [-13.0, 7.0, 15.0, -5.0][look % 4])
		focuses.append(screen.position)
		ledges.append(Vector2(SEAT_Z - COUNTER.x, COUNTER.y))
	neighbours = [Vector2i(0, 1), Vector2i(1, 2)]
	bank.build(self)


func _is_idle(seat: int) -> bool:
	return _begins[seat] == INF or _begins[seat] > _clock


func refresh(clock: float, players: Array[Figure]) -> void:
	_clock = clock
	mingle(clock, players)
	for i in _screens.size():
		var player := players[i]
		_screens[i].material_override = _off if player == null else _on
		if not GuestTable.plays(player):
			_begins[i] = INF
			_levers[i].rotation.x = 0.0
			continue
		if _begins[i] == INF:
			_begins[i] = clock + randf_range(0.5, 4.0)
		if is_chatting(i):
			_begins[i] = maxf(_begins[i], clock + 0.4)  # erst reden, dann weiterspielen
		_play(i, clock - _begins[i], clock, player)


func _play(i: int, now: float, clock: float, player: Figure) -> void:
	var pull := smoothstep(GRAB, PULLED, now) * (1.0 - smoothstep(PULLED + 0.1, PULLED + 0.6, now))
	_levers[i].rotation.x = 0.95 * pull
	var hand := 0 if _sides[i] > 0.0 else 1
	if now < 0.0:
		player.release(hand)
		# Wer gerade raucht oder trinkt, lässt sich Zeit.
		if now > -0.1 and player.is_acting():
			_begins[i] = clock + 0.6
		return
	player.watch(in_room(_screens[i].position))
	if now < PULLED + 0.25:
		player.hold(hand, in_room(_levers[i].transform * Vector3(0, LEVER_LENGTH, 0)))
		_told[i] = false
		return
	player.release(hand)
	if now >= RESULT:
		if not _told[i]:
			_told[i] = true
			_wins[i] = randf() < WIN_CHANCE
			# Die meisten Nieten nimmt man hin, sonst wäre hier nie Ruhe.
			if _wins[i]:
				player.react(randf_range(0.3, 0.9))
			elif randf() < 0.25:
				player.react(-randf_range(0.4, 1.0))
		if _wins[i] and fmod(now, 0.36) < 0.2:
			_screens[i].material_override = _won
	elif fmod(now, 0.14) < 0.05:
		_screens[i].material_override = _off  # Walzen laufen
	if now >= ROUND:
		_begins[i] = clock + randf_range(1.0, 7.0)
