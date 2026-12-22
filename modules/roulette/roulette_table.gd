extends GuestTable
## Kleiner Roulettetisch für drei Gäste: ein altes Fass, darauf Filz und ein Rad.

const TOP := 0.95
const ROUND := 8.0  ## Sekunden
const FALLEN := 0.8  ## Anteil der Runde, nach dem die Kugel liegt
const MIDDLE := Vector3(0, 0, -0.82)
const STOOL := preload("res://app/props/metal_stool_01.res")

static var _material: ShaderMaterial

var _rotor: Node3D
var _ball: Node3D
var _speed := 0.0
var _last := 0.0
var _bets: Array[bool] = [false, false, false]  ## setzt diese Runde mit
var _round := 0
var _delays: Array[float] = [0.02, 0.06, 0.1]  ## wann er setzt, Anteil der Runde
var _told := true


func build(variant: int) -> void:
	# Zwei sitzen vorn schräg am Tisch, einer steht dahinter. Alle schauen aufs Rad.
	seats = [Vector3(-0.84, 0, -0.37), Vector3(0.0, 0, -1.72), Vector3(0.84, 0, -0.37)]
	turns = [118.0, 0.0, -118.0]
	for seat in seats:
		focuses.append(MIDDLE + Vector3(0, TOP, 0))
		ledges.append(Vector2(Vector2(seat.x, seat.z - MIDDLE.z).length() - 0.7, TOP + 0.01))
	neighbours = [Vector2i(0, 1), Vector2i(1, 2)]
	var brass := Figures.BRASS
	var metal := TinMesh.Finish.METAL
	var table := TinMesh.new()
	table.prop(preload("res://app/props/barrel_02.res"), MIDDLE + Vector3(0, 0.02, 0), Vector3(0, variant * 70, 0), 0.95, Color(1.5, 0.75, 0.4))
	table.cylinder(0.66, 0.62, 0.08, Color(0.33, 0.22, 0.15), MIDDLE + Vector3(0, TOP - 0.05, 0), Vector3.ZERO, TinMesh.Finish.WOOD, 32)
	table.ring(0.62, 0.7, brass, MIDDLE + Vector3(0, TOP - 0.02, 0), Vector3.ZERO, metal, 36)
	table.cylinder(0.6, 0.6, 0.02, Color(0.13, 0.24, 0.16), MIDDLE + Vector3(0, TOP, 0), Vector3.ZERO, TinMesh.Finish.CLOTH, 32)
	for i in 18:
		var angle := TAU * i / 18.0
		table.sphere(0.018, brass, MIDDLE + Vector3(cos(angle) * 0.645, TOP + 0.005, sin(angle) * 0.645), Vector3.ONE, Vector3.ZERO, metal, 6)
	table.ring(0.33, 0.39, brass, MIDDLE + Vector3(0, TOP + 0.05, 0), Vector3.ZERO, metal, 32)
	table.cylinder(0.36, 0.36, 0.07, Color(0.28, 0.17, 0.11), MIDDLE + Vector3(0, TOP + 0.02, 0), Vector3.ZERO, TinMesh.Finish.WOOD, 28)
	# Chips vor jedem Platz
	for i in 3:
		var turn := deg_to_rad(turns[i])
		var stack := MIDDLE + Vector3(-sin(turn) * 0.49, TOP + 0.01, -cos(turn) * 0.49)
		for k in 2 + (i + variant) % 3:
			table.cylinder(0.035, 0.035, 0.014, [Color(0.6, 0.16, 0.1), Color(0.8, 0.66, 0.42), Color(0.16, 0.14, 0.13)][(k + i) % 3], stack + Vector3(0.012 * (k % 2), 0.012 + k * 0.016, 0), Vector3.ZERO, TinMesh.Finish.LACQUER, 12)
	for i: int in [0, 2]:
		table.prop(STOOL, seats[i] + Vector3(0, 0.02, 0), Vector3(0, i * 50, 0), 0.82)
	table.build(self)

	if _material == null:
		_material = RouletteWheel.make_material()
	_rotor = Node3D.new()
	_rotor.position = MIDDLE + Vector3(0, TOP + 0.065, 0)
	_rotor.rotation_degrees.x = -90
	add_child(_rotor)
	RouletteWheel.disc(_rotor, 0.33, _material)
	var hub := TinMesh.new()
	hub.cylinder(0.13, 0.05, 0.05, Color(0.3, 0.18, 0.12), Vector3(0, 0, 0.025), Vector3(90, 0, 0), TinMesh.Finish.WOOD, 16)
	hub.cylinder(0.02, 0.02, 0.1, brass, Vector3(0, 0, 0.08), Vector3(90, 0, 0), metal, 8)
	for i in 2:
		hub.box(Vector3(0.16, 0.018, 0.018), brass, Vector3(0, 0, 0.1), Vector3(0, 0, i * 90 + 45), metal)
	hub.build(_rotor)
	_ball = TinMesh.new().sphere(0.022, Color(0.85, 0.82, 0.76), Vector3.ZERO, Vector3.ONE, Vector3.ZERO, metal, 8).build(self)


## Reine Zierde: Das Rad dreht, die Kugel läuft und fällt, solange jemand spielt.
## Jeder setzt vor dem Wurf, dann schauen alle der Kugel nach.
func refresh(clock: float, players: Array[Figure]) -> void:
	var delta := clampf(clock - _last, 0.0, 0.1)
	_last = clock
	mingle(clock, players)
	_speed = move_toward(_speed, 1.5 if players.any(GuestTable.plays) else 0.0, delta)
	_rotor.rotation.z -= _speed * delta
	_material.set_shader_parameter("aged", 0.3)
	var rounds := clock / ROUND + position.x
	var beat := rounds - floorf(rounds)
	var fallen := smoothstep(0.6, FALLEN, beat) if _speed > 0.0 else 1.0
	var angle := -_rotor.rotation.z + 11.0 * ease(1.0 - minf(beat / FALLEN, 1.0), 2.0) * (1.0 if _speed > 0.0 else 0.0)
	var flat := RouletteWheel.at(angle, lerpf(0.35, 0.33 * RouletteWheel.PITS, fallen))
	_ball.position = MIDDLE + Vector3(flat.x, TOP + lerpf(0.1, 0.085, fallen), -flat.y)
	if int(floorf(rounds)) != _round:
		_round = int(floorf(rounds))
		_told = false
		for i in players.size():
			_bets[i] = GuestTable.plays(players[i]) and not is_chatting(i) and not players[i].is_acting() and randf() < 0.75
			_delays[i] = randf_range(0.01, 0.2)
	for i in players.size():
		if GuestTable.plays(players[i]):
			_guide(players[i], i, beat)
	if beat >= FALLEN:
		_told = true


func _guide(player: Figure, i: int, beat: float) -> void:
	var hand := i % 2
	var late := _delays[i]  # nicht alle zugleich
	if _bets[i] and beat > late and beat < late + 0.17:
		var turn := deg_to_rad(turns[i])
		player.hold(hand, in_room(MIDDLE + Vector3(-sin(turn) * 0.46, TOP + 0.11, -cos(turn) * 0.46)))
	else:
		player.release(hand)
	if _bets[i]:
		# Der Kopf folgt der Kugel nur ein Stück, sonst nickte er bei jeder Runde mit.
		var chase := smoothstep(0.25, 0.7, beat) * 0.6
		if beat > late + 0.17 and not is_chatting(i):
			player.watch(in_room((MIDDLE + Vector3(0, TOP, 0)).lerp(_ball.position, chase)))
		if beat >= FALLEN and not _told:
			if randf() < 0.3:
				player.react(randf_range(0.3, 0.9))
			elif randf() < 0.3:
				player.react(-randf_range(0.4, 1.0))
