extends GuestTable
## Drei kleine Automaten für Gäste, jeder mit eigenem Umriss und Hebel. Was dort gewonnen wird,
## ist reine Zierde, die Einnahmen rechnet TripSim. Blech ist ein Zeichenaufruf, alles Glas
## der drei zusammen auch (slot_bank.gdshader), dazu kommt, was der Ausbau wegnimmt oder bringt.

const GAP := 0.82
const STOOL := preload("res://app/props/metal_stool_01.res")
const SYMBOLS := preload("res://modules/slot/symbols.svg")

## Ablauf einer Runde in Sekunden: greifen, ziehen, loslassen, Ergebnis. Danach Pause.
const GRAB := 0.7
const PULLED := 1.05
const STOPS: Array[float] = [1.95, 2.55, 3.25]  ## dann steht je eine Walze
const RESULT := 3.4
const ROUND := 5.0
const WIN_CHANCE := 0.3
const LEVER := Vector3(0.37, 1.02, 0.12)  ## vor der Rückwand, Seite je Platz
const LEVER_LENGTH := 0.27
const SEAT_Z := -0.9
const COUNTER := Vector2(-1.34, 0.805)  ## vordere Kante, z und Höhe

const FRONT := WALL_Z + 0.11  ## Vorderseite des Gehäuses
const REELS := Vector2(0.48, 0.3)
const REELS_Y := 1.5  ## hoch genug, dass man sie über die Hüte der Gäste sieht
const SHOULDER := 1.71  ## darüber sitzt der Aufsatz
const EMBLEM_Y := 1.875
const EMBLEM_RADIUS := 0.125
const STANDBY := 0.3  ## so hell bleibt ein Automat, an dem keiner sitzt

## Symbole auf jedem Walzenband, Nummern wie in symbols.svg. Nachbarn sind verschieden.
const STRIP: Array[int] = [7, 0, 3, 5, 2, 6, 1, 4, 3, 0, 8, 2]
const EMBLEMS: Array[int] = [SlotGame.SEVEN, SlotGame.LANTERN, SlotGame.BELL]
const PAINTS: Array[Color] = [Color(0.42, 0.09, 0.075), Color(0.14, 0.26, 0.19), Color(0.5, 0.31, 0.11)]
const BRASS := Color(0.5, 0.35, 0.18)  ## matter als am Lokkessel, der soll der Star bleiben
const STEEL := Color(0.11, 0.095, 0.088)
const TOPS: Array[float] = [2.02, 2.08, 2.04]

## Bis zu dieser Abnutzung sind die Flicken ab, ab jener kommt der Schmuck (Stufen des Zugs).
const PATCHED_ABOVE := 0.66
const FINE_BELOW := 0.19

const Finish := TinMesh.Finish
const Joint := TinMesh.Joint

enum Glass { REELS, EMBLEM, AWARDS, LAMP }

var _clock := 0.0
var _levers: Array[Node3D] = []
var _sides: Array[float] = []
var _begins := PackedFloat32Array()  ## Beginn der Runde je Platz
var _wins: Array[bool] = [false, false, false]
var _told: Array[bool] = [true, true, true]
var _rolling: Array[bool] = [false, false, false]
var _from: Array[Vector3] = []  ## Stand der Walzen vor und nach dem Dreh
var _to: Array[Vector3] = []
var _look := ShaderMaterial.new()
var _power := Vector3.ONE * STANDBY
var _shown_win := Vector3.ZERO
var _patches: Node3D
var _finery: Node3D
var _shown_wear := -1.0


func build(variant: int) -> void:
	var bank := TinMesh.new()
	var patches := TinMesh.new()
	var finery := TinMesh.new()
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var emblems := Vector3i.ZERO
	for i in 3:
		var x := (i - 1) * GAP
		var look := i + variant * 3
		var model := (i + variant) % 3
		var side := 1.0 if look % 2 == 0 else -1.0
		emblems[i] = EMBLEMS[model]
		_add_base(bank, x, PAINTS[model].darkened(0.25))
		_add_case(bank, x, PAINTS[model])
		_add_crown(bank, x, model)
		_add_patches(patches, x, look)
		_add_finery(finery, x, model)
		_add_glass(glass, x, i, model)
		_add_lever(bank, x, side)
		bank.prop(STOOL, Vector3(x, 0.02, SEAT_Z), Vector3(0, look * 37, 0), 0.82)
		_begins.append(INF)
		var rest := Vector3(randi() % STRIP.size(), randi() % STRIP.size(), randi() % STRIP.size())
		_from.append(rest)
		_to.append(rest)
		seats.append(Vector3(x, 0, SEAT_Z))
		turns.append(180.0 + [-13.0, 7.0, 15.0, -5.0][look % 4])
		focuses.append(Vector3(x, REELS_Y, FRONT))
		ledges.append(Vector2(SEAT_Z - COUNTER.x, COUNTER.y))
	neighbours = [Vector2i(0, 1), Vector2i(1, 2)]
	bank.build(self)
	_patches = patches.build(self)
	_finery = finery.build(self)
	_look.shader = preload("res://modules/slot/slot_bank.gdshader")
	_look.set_shader_parameter("symbols", SYMBOLS)
	_look.set_shader_parameter("symbol_count", float(SYMBOLS.get_height()) / SYMBOLS.get_width())
	_look.set_shader_parameter("surfaces", Patina.SURFACES)
	_look.set_shader_parameter("strip", PackedInt32Array(STRIP))
	_look.set_shader_parameter("emblem", emblems)
	_look.set_shader_parameter("power", _power)
	var panes := Shapes.add_mesh(self, glass.commit(), _look, Vector3.ZERO)
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panes.layers = Patina.INSIDE_LAYER
	_turn_reels()
	_age()


## Unterschrank mit Tür, Münzschale und Ablage.
func _add_base(tin: TinMesh, x: float, paint: Color) -> void:
	var z := WALL_Z - 0.1
	var front := z + 0.27
	tin.box(Vector3(0.7, 0.09, 0.58), STEEL, Vector3(x, 0.045, z))
	tin.with_joint(Joint.RIVETS, 0.011).box(Vector3(0.64, 0.68, 0.54), paint, Vector3(x, 0.43, z))
	tin.with_joint(Joint.RIVETS, 0.008).box(Vector3(0.42, 0.36, 0.02), paint.lightened(0.08), Vector3(x, 0.31, front + 0.008))
	tin.with_joint(Joint.NONE)
	for edge: float in [-1.0, 1.0]:
		tin.cylinder(0.015, 0.015, 0.66, BRASS, Vector3(x + edge * 0.318, 0.42, front - 0.006), Vector3.ZERO, Finish.METAL, 10)
		tin.box(Vector3(0.02, 0.08, 0.03), Figures.IRON, Vector3(x - 0.215, 0.31 + edge * 0.11, front + 0.015), Vector3.ZERO, Finish.METAL)
	tin.cylinder(0.02, 0.02, 0.02, BRASS, Vector3(x + 0.16, 0.33, front + 0.022), Vector3(90, 0, 0), Finish.METAL, 10)
	# Münzschale: dunkles Maul, davor eine Lippe aus Messing
	tin.box(Vector3(0.36, 0.13, 0.02), Figures.SOOT, Vector3(x, 0.62, front + 0.004), Vector3.ZERO, Finish.PLAIN)
	_add_slat(tin, Vector3(0.4, 0.02, 0.045), BRASS, Vector3(x, 0.695, front + 0.016))
	tin.curved(Vector2(0.05, 0.06), 0.38, 180, 360, BRASS, Vector3(x, 0.6, front + 0.012), Finish.METAL, 6, 0.0, 1, Vector3(0, 90, 0))
	# Ablage mit rundem Wulst
	_add_slat(tin, Vector3(0.7, 0.045, 0.53), STEEL, Vector3(x, 0.7825, z + 0.02))
	tin.cylinder(0.019, 0.019, 0.7, BRASS, Vector3(x, 0.782, COUNTER.x - 0.017), Vector3(0, 0, 90), Finish.METAL, 10)


## Gehäuse mit Gewinntafel, Tasten und Walzenfenster.
func _add_case(tin: TinMesh, x: float, paint: Color) -> void:
	var height := SHOULDER - 0.8
	tin.with_joint(Joint.RIVETS_SIDES, 0.0105).box(Vector3(0.62, height, 0.42), paint, Vector3(x, 0.8 + height / 2.0, WALL_Z - 0.1))
	tin.with_joint(Joint.NONE)
	# schräges Pult mit drei Tasten und Münzschlitz
	_add_slat(tin, Vector3(0.54, 0.14, 0.05), STEEL, Vector3(x, 0.875, FRONT + 0.012), Vector3(-32, 0, 0))
	for k in 3:
		tin.cylinder(0.024, 0.02, 0.022, [Figures.PALE, Color(0.55, 0.08, 0.05), Figures.PALE][k], Vector3(x - 0.15 + k * 0.095, 0.882, FRONT + 0.04), Vector3(58, 0, 0), Finish.PLAIN, 12)
	tin.box(Vector3(0.05, 0.07, 0.016), BRASS, Vector3(x + 0.18, 0.882, FRONT + 0.038), Vector3(-32, 0, 0), Finish.METAL)
	_add_frame(tin, Vector3(x, 1.13, FRONT), Vector2(0.46, 0.17), 0.022, STEEL)
	_add_slat(tin, Vector3(0.6, 0.016, 0.024), BRASS, Vector3(x, 1.275, FRONT + 0.006))
	# Tiefer Rahmen um die Walzen, darin ein schmaler aus Messing
	_add_frame(tin, Vector3(x, REELS_Y, FRONT), REELS + Vector2(0.028, 0.028), 0.036, STEEL, 0.05)
	_add_frame(tin, Vector3(x, REELS_Y, FRONT), REELS, 0.014, BRASS, 0.056)
	_add_slat(tin, Vector3(0.65, 0.024, 0.45), BRASS, Vector3(x, SHOULDER, WALL_Z - 0.09))


func _add_frame(tin: TinMesh, at: Vector3, inner: Vector2, wide: float, color: Color, deep := 0.024) -> void:
	for side: float in [-1.0, 1.0]:
		_add_slat(tin, Vector3(inner.x + wide * 2.0, wide, deep), color, at + Vector3(0, side * (inner.y + wide) / 2.0, deep / 2.0))
		_add_slat(tin, Vector3(wide, inner.y, deep), color, at + Vector3(side * (inner.x + wide) / 2.0, 0, deep / 2.0))


## Schmales Teil ohne Blechlage. Mit ihr wäre es überall Kante und darum fleckig gescheuert.
func _add_slat(tin: TinMesh, size: Vector3, color: Color, at: Vector3, turn := Vector3.ZERO) -> void:
	var slat := BoxMesh.new()
	slat.size = size
	tin.add(slat, color, at, turn, Vector3.ONE, Finish.LACQUER if color == STEEL else Finish.METAL)


## Umriss des Aufsatzes, rechte Hälfte von unten nach oben: Kesselbogen, Stufen, Giebel.
static func _outline(model: int) -> Array[Vector2]:
	var half: Array[Vector2] = []
	match model:
		0:
			for k in 8:
				var angle := PI / 2.0 * k / 7.0
				half.append(Vector2(cos(angle) * 0.3, SHOULDER + sin(angle) * (TOPS[0] - SHOULDER)))
		1:
			half = [Vector2(0.3, SHOULDER), Vector2(0.3, 1.82), Vector2(0.23, 1.82), Vector2(0.23, 1.95), Vector2(0.155, 1.95), Vector2(0.155, TOPS[1]), Vector2(0, TOPS[1])]
		_:
			half = [Vector2(0.27, SHOULDER), Vector2(0.31, 1.85), Vector2(0.15, TOPS[2]), Vector2(0, TOPS[2])]
	var all := half.duplicate()
	for k in range(half.size() - 2, -1, -1):
		all.append(Vector2(-half[k].x, half[k].y))
	return all


func _add_crown(tin: TinMesh, x: float, model: int) -> void:
	var outline := _outline(model)
	tin.plate(outline, 0.3, PAINTS[model], Vector3(x, 0, FRONT - 0.17))
	var rim: Array[Vector3] = []
	for point in outline:
		rim.append(Vector3(x + point.x, point.y, FRONT - 0.02))
	tin.pipe(rim, 0.012, BRASS, Finish.METAL)
	tin.ring(EMBLEM_RADIUS - 0.006, EMBLEM_RADIUS + 0.022, BRASS, Vector3(x, EMBLEM_Y, FRONT - 0.016), Vector3(90, 0, 0), Finish.METAL, 24)
	if model != 0:
		for side: float in [-1.0, 1.0]:
			tin.sphere(0.013, BRASS, Vector3(x + side * 0.255, 1.765, FRONT - 0.02), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
	# Fassung der Signallampe
	tin.cylinder(0.044, 0.036, 0.035, BRASS, Vector3(x, TOPS[model] + 0.02, FRONT - 0.1), Vector3.ZERO, Finish.METAL, 12)


## Was eine Bruchbude zusammenhält: Flicken, Schweißnähte, ein Brett. Je Automat etwas anderes.
func _add_patches(tin: TinMesh, x: float, look: int) -> void:
	var rusty := Color(0.4, 0.25, 0.16)
	var base := WALL_Z + 0.17
	match look % 3:
		0:
			_add_patch(tin, Vector3(x - 0.13, 0.25, base + 0.022), Vector2(0.24, 0.2), 7.0, rusty)
			tin.weld(Vector3(x + 0.2, 1.31, FRONT + 0.004), Vector3(x + 0.305, 1.08, FRONT + 0.004), 0.009)
			tin.box(Vector3(0.05, 0.27, 0.006), Color(0.45, 0.38, 0.27), Vector3(x + 0.06, EMBLEM_Y, FRONT + 0.012), Vector3(0, 0, -58), Finish.CLOTH)
		1:
			_add_patch(tin, Vector3(x + 0.2, 1.8, FRONT - 0.014), Vector2(0.15, 0.1), -9.0, Color(0.3, 0.29, 0.27))
			tin.box(Vector3(0.74, 0.085, 0.022), Color(0.36, 0.26, 0.18), Vector3(x, 0.44, base + 0.034), Vector3(0, 0, -6), Finish.WOOD)
			for side: float in [-1.0, 1.0]:
				tin.sphere(0.013, Figures.IRON, Vector3(x + side * 0.29, 0.44 - side * 0.03, base + 0.046), Vector3.ONE, Vector3.ZERO, Finish.METAL, 8)
		_:
			_add_patch(tin, Vector3(x + 0.17, 0.42, base + 0.022), Vector2(0.2, 0.27), -5.0, rusty)
			_add_patch(tin, Vector3(x - 0.24, 1.16, FRONT + 0.012), Vector2(0.11, 0.17), 4.0, Color(0.3, 0.29, 0.27))
			# mit Draht festgebunden
			for y: float in [1.29, 1.31]:
				tin.wire([Vector3(x - 0.32, y, FRONT + 0.01), Vector3(x + 0.02, y - 0.012, FRONT + 0.03), Vector3(x + 0.32, y + 0.01, FRONT + 0.01)] as Array[Vector3], 0.004, Figures.IRON)


func _add_patch(tin: TinMesh, at: Vector3, size: Vector2, tilt: float, color: Color) -> void:
	tin.with_joint(Joint.RIVETS, 0.01).box(Vector3(size.x, size.y, 0.012), color, at, Vector3(0, 0, tilt))
	tin.with_joint(Joint.NONE)
	var turn := Basis(Vector3.BACK, deg_to_rad(tilt))
	for side: float in [-1.0, 1.0]:
		tin.weld(at + turn * Vector3(-size.x / 2.0, side * size.y / 2.0, 0.002), at + turn * Vector3(size.x / 2.0, side * size.y / 2.0, 0.002), 0.009)


## Schmuck des Luxuszugs: Perlen am Aufsatz, Zierleisten, Samt auf der Ablage.
func _add_finery(tin: TinMesh, x: float, model: int) -> void:
	var gold := BRASS.lightened(0.2)
	var outline := _outline(model)
	for point in outline.slice(1, -1):
		tin.sphere(0.02, gold, Vector3(x + point.x, point.y, FRONT - 0.016), Vector3.ONE, Vector3.ZERO, Finish.METAL, 10)
	for side: float in [-1.0, 1.0]:
		_add_slat(tin, Vector3(0.012, 0.36, 0.014), gold, Vector3(x + side * 0.297, 1.5, FRONT + 0.004))
		tin.sphere(0.026, gold, Vector3(x + side * 0.316, 0.775, WALL_Z + 0.19), Vector3.ONE, Vector3.ZERO, Finish.METAL, 10)
	var base := WALL_Z + 0.192
	_add_frame(tin, Vector3(x, 0.31, base - 0.002), Vector2(0.33, 0.27), 0.012, gold, 0.008)
	tin.box(Vector3(0.1, 0.1, 0.012), gold, Vector3(x, 0.31, base), Vector3(0, 0, 45), Finish.METAL)
	tin.box(Vector3(0.62, 0.014, 0.1), Color(0.34, 0.03, 0.05), Vector3(x, 0.806, COUNTER.x - 0.075), Vector3.ZERO, Finish.VELVET)


func _add_lever(tin: TinMesh, x: float, side: float) -> void:
	var hub := Vector3(x + side * LEVER.x, LEVER.y, WALL_Z + LEVER.z)
	tin.cylinder(0.05, 0.05, 0.07, Figures.IRON, hub - Vector3(side * 0.04, 0, 0), Vector3(0, 0, 90), Finish.METAL, 14)
	tin.box(Vector3(0.05, 0.13, 0.12), Figures.IRON, hub - Vector3(side * 0.07, 0, 0.05), Vector3.ZERO, Finish.METAL)
	var lever := Node3D.new()
	lever.position = hub
	add_child(lever)
	TinMesh.new() \
		.sphere(0.034, BRASS, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, Finish.METAL, 12) \
		.cylinder(0.016, 0.011, LEVER_LENGTH, Color(0.45, 0.42, 0.4), Vector3(0, LEVER_LENGTH / 2.0, 0), Vector3.ZERO, Finish.METAL, 8) \
		.cylinder(0.018, 0.018, 0.02, BRASS, Vector3(0, LEVER_LENGTH - 0.04, 0), Vector3.ZERO, Finish.METAL, 10) \
		.sphere(0.038, Color(0.5, 0.07, 0.05), Vector3(0, LEVER_LENGTH, 0), Vector3.ONE, Vector3.ZERO, Finish.LACQUER, 14) \
		.build(lever)
	_levers.append(lever)
	_sides.append(side)


func _add_glass(glass: SurfaceTool, x: float, machine: int, model: int) -> void:
	_add_pane(glass, Vector3(x, REELS_Y, FRONT + 0.004), REELS, Glass.REELS, machine)
	_add_pane(glass, Vector3(x, 1.13, FRONT + 0.004), Vector2(0.46, 0.17), Glass.AWARDS, machine)
	_add_pane(glass, Vector3(x, EMBLEM_Y, FRONT - 0.012), Vector2.ONE * EMBLEM_RADIUS * 2.0, Glass.EMBLEM, machine, 24)
	var bulb := SphereMesh.new()
	bulb.radius = 0.034
	bulb.height = 0.09
	bulb.radial_segments = 12
	bulb.rings = 6
	var arrays := bulb.get_mesh_arrays()
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		glass.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
		glass.set_uv(Vector2.ZERO)
		glass.set_uv2(Vector2(Glass.LAMP, machine))
		glass.add_vertex(arrays[Mesh.ARRAY_VERTEX][index] + Vector3(x, TOPS[model] + 0.065, FRONT - 0.1))


## Scheibe nach +Z, viereckig oder mit mehr Ecken rund.
func _add_pane(glass: SurfaceTool, at: Vector3, size: Vector2, kind: Glass, machine: int, corners := 4) -> void:
	var rim: Array[Vector2] = [Vector2(-0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5)]
	if corners > 4:
		rim.clear()
		for k in corners:
			rim.append(Vector2.from_angle(-TAU * k / corners) / 2.0)
	for k in range(1, corners - 1):
		for point: Vector2 in [rim[0], rim[k], rim[k + 1]]:
			glass.set_normal(Vector3.BACK)
			glass.set_uv(Vector2(point.x + 0.5, 0.5 - point.y))
			glass.set_uv2(Vector2(kind, machine))
			glass.add_vertex(at + Vector3(point.x * size.x, point.y * size.y, 0))


## Flicken und Schmuck wechseln mit den Ausbaustufen des Zugs, das Glas wird klarer.
func _age() -> void:
	if Patina.wear == _shown_wear:
		return
	_shown_wear = Patina.wear
	_patches.visible = _shown_wear > PATCHED_ABOVE
	_finery.visible = _shown_wear < FINE_BELOW
	_look.set_shader_parameter("aged", _shown_wear)


func _is_idle(seat: int) -> bool:
	return _begins[seat] == INF or _begins[seat] > _clock


func refresh(clock: float, players: Array[Figure]) -> void:
	var delta := clampf(clock - _clock, 0.0, 0.2)
	_clock = clock
	mingle(clock, players)
	_age()
	var power := _power
	var win := Vector3.ZERO
	for i in _levers.size():
		var player := players[i]
		power[i] = move_toward(power[i], STANDBY if player == null else 1.0, delta * 1.2)
		if not GuestTable.plays(player):
			_begins[i] = INF
			_levers[i].rotation.x = 0.0
			if _rolling[i]:  # mitten im Dreh weggegangen: Die Walzen stehen einfach
				_from[i] = _to[i]
				_rolling[i] = false
				_turn_reels()
			continue
		if _begins[i] == INF:
			_begins[i] = clock + randf_range(0.5, 4.0)
		if is_chatting(i):
			_begins[i] = maxf(_begins[i], clock + 0.4)  # erst reden, dann weiterspielen
		var now := clock - _begins[i]
		_play(i, now, clock, player)
		if _wins[i] and now >= RESULT and now < ROUND:
			win[i] = (0.65 + 0.35 * cos((now - RESULT) * 7.0)) * smoothstep(ROUND, ROUND - 0.5, now)
	if power != _power:
		_power = power
		_look.set_shader_parameter("power", _power)
	if win != _shown_win:
		_shown_win = win
		_look.set_shader_parameter("win", win)
	if true in _rolling:
		_turn_reels()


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
	player.watch(in_room(focuses[i]))
	if now < PULLED:
		_told[i] = false
	elif not _rolling[i] and not _told[i] and now < RESULT:
		_draw_symbols(i)
	if now < PULLED + 0.25:
		player.hold(hand, in_room(_levers[i].transform * Vector3(0, LEVER_LENGTH, 0)))
		return
	player.release(hand)
	if now >= RESULT and not _told[i]:
		_told[i] = true
		_rolling[i] = false
		_from[i] = _to[i]
		_turn_reels()
		# Die meisten Nieten nimmt man hin, sonst wäre hier nie Ruhe.
		if _wins[i]:
			player.react(randf_range(0.3, 0.9))
		elif randf() < 0.25:
			player.react(-randf_range(0.4, 1.0))
	if now >= ROUND:
		_begins[i] = clock + randf_range(1.0, 7.0)


## Zieht aus, was die Walzen gleich zeigen: bei Gewinn dreimal dasselbe, sonst nie.
func _draw_symbols(i: int) -> void:
	_rolling[i] = true
	_wins[i] = randf() < WIN_CHANCE
	var cells: Array[int] = [randi() % STRIP.size(), randi() % STRIP.size(), randi() % STRIP.size()]
	if _wins[i]:
		cells[1] = STRIP.find(STRIP[cells[0]])
		cells[2] = STRIP.rfind(STRIP[cells[0]])
	elif STRIP[cells[0]] == STRIP[cells[1]] and STRIP[cells[1]] == STRIP[cells[2]]:
		cells[2] = (cells[2] + 1) % STRIP.size()
	for reel in 3:
		_from[i][reel] = fposmod(_from[i][reel], STRIP.size())
		# Das Band läuft nach unten. Mitte des Fensters ist Zelle -Stand.
		_to[i][reel] = STRIP.size() * (2 + reel) - cells[reel]


func _turn_reels() -> void:
	var places := PackedVector3Array()
	var smears := PackedVector3Array()
	for i in _from.size():
		var place := _to[i]
		var smear := Vector3.ZERO
		if _rolling[i]:
			for reel in 3:
				var long := STOPS[reel] - PULLED
				var left := clampf((_clock - _begins[i] - PULLED) / long, 0.0, 1.0) - 1.0
				var way := _to[i][reel] - _from[i][reel]
				# Läuft aus und federt am Ende etwas nach.
				place[reel] = _to[i][reel] + way * left * left * (1.25 * left + 0.25)
				smear[reel] = clampf(absf(way * (3.75 * left * left + 0.5 * left)) / long * 0.02, 0.0, 0.8)
		places.append(place)
		smears.append(smear)
	_look.set_shader_parameter("at", places)
	_look.set_shader_parameter("smear", smears)
