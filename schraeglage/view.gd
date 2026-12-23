extends Node3D
## Zeichnet den Stand der Fahrt. Beim Gastgeber kommt er aus world.gd, bei allen anderen vom Netz.
## Entscheidet nichts.

const World := preload("world.gd")
const Route := preload("route.gd")
const Snapshot := preload("snapshot.gd")
const Actor := preload("actor.gd")
const Puppet := preload("puppet.gd")
const Model := preload("wagon_model.gd")
const Scenery := preload("scenery.gd")

const SYMBOLS := ["7", "$", "*", "%", "&", "#"]

var names: Dictionary[int, String] = {}
var puppets: Dictionary[int, Puppet] = {}
var camera := Camera3D.new()
var tilt := 0.0
var _way := 0.0
var _route: Route
var _route_key := Vector2i(-1, -1)
var _scenery := Scenery.new()
var _things: Dictionary[int, MeshInstance3D] = {}
var _goals: Dictionary[int, Transform3D] = {}
var _bottle_meshes: Array[Mesh] = []
var _ball: MeshInstance3D
var _piano: Node3D
var _bucket: Node3D
var _bet := Label3D.new()
var _reels := Label3D.new()
var _straps: Array[Node3D] = []
var _lamps: Array[Light3D] = []
var _energies: Array[float] = []
var _haze: Haze
var _surroundings := Environment.new()
var _dark := 0.0
var _flames: Array[Node3D] = []
var _flame_lights: Array[OmniLight3D] = []
var _flyers: Array[Dictionary] = []
var _shake := 0.0
var _swing := 0.0
var _swing_speed := 0.0
var _clock := 0.0
var _wear := 1.0


func _ready() -> void:
	add_child(_scenery)
	Model.shell().build(self)
	Model.furniture().build(self)
	Model.table().build(self)
	_piano = Node3D.new()
	Model.piano().build(_piano)
	add_child(_piano)
	_bucket = Node3D.new()
	Model.bucket().build(_bucket)
	add_child(_bucket)
	for i in 3:
		_bottle_meshes.append(Model.bottle(i).mesh())
	_ball = TinMesh.new().sphere(0.12, Color(0.95, 0.9, 0.8), Vector3.ZERO, Vector3.ONE, Vector3.ZERO, TinMesh.Finish.METAL, 16).build(self)
	var strap := TinMesh.new()
	strap.box(Vector3(0.05, 0.4, 0.016), Color(0.2, 0.12, 0.07), Vector3(0, -0.2, 0), Vector3.ZERO, TinMesh.Finish.LEATHER)
	strap.ring(0.06, 0.09, Color(0.26, 0.17, 0.1), Vector3(0, -0.48, 0), Vector3(90, 0, 0), TinMesh.Finish.WOOD, 14)
	var strap_mesh := strap.mesh()
	for i in 12:
		var hung := TinMesh.place_mesh(self, strap_mesh, Vector3((i - 5.5) * 1.35, 3.25, 0.4))
		hung.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_straps.append(hung)
	for label: Label3D in [_bet, _reels]:
		label.font = Hud.FONT if label == _bet else Hud.TEXT_FONT
		label.font_size = 96
		label.pixel_size = 0.0045
		label.outline_size = 22
		label.outline_modulate = Color(0.03, 0.015, 0.01, 0.95)
		add_child(label)
	_bet.no_depth_test = true
	_bet.position = World.TABLE + Vector3(0, 2.05, -1.2)
	_bet.line_spacing = -12
	_reels.font_size = 72
	_reels.modulate = Hud.GOLD
	_reels.position = World.REELS + Vector3(0, 1.42, 0.27)
	_light()
	camera.fov = 33.0
	add_child(camera)
	for i in 7:
		_flames.append(_make_flame())


func _light() -> void:
	var surroundings := _surroundings
	surroundings.background_mode = Environment.BG_COLOR
	surroundings.background_color = Color(0.05, 0.045, 0.05)
	surroundings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.ambient_light_color = Color(0.7, 0.66, 0.62)
	surroundings.ambient_light_energy = 0.55
	surroundings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	surroundings.glow_enabled = true
	surroundings.glow_intensity = 0.6
	surroundings.glow_hdr_threshold = 0.95
	surroundings.fog_enabled = true
	surroundings.fog_light_color = Color(0.17, 0.13, 0.12)
	surroundings.fog_density = 0.011
	var world := WorldEnvironment.new()
	world.environment = surroundings
	add_child(world)
	# Draußen: eine Lampe hoch oben im Haus und blaues Licht aus der Luke
	var house := DirectionalLight3D.new()
	house.rotation_degrees = Vector3(-48, 40, 0)
	house.light_color = Color(1.0, 0.84, 0.66)
	house.light_energy = 0.9
	house.light_cull_mask = 1
	_add_lamp(house)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-30, -140, 0)
	moon.light_color = Color(0.5, 0.64, 1.0)
	moon.light_energy = 0.5
	moon.light_cull_mask = 1
	_add_lamp(moon)
	# Drinnen: von vorn oben mit Schatten, dazu drei Hängelampen
	var key := SpotLight3D.new()
	key.position = Vector3(2.0, 11.0, 12.5)
	key.rotation_degrees = Vector3(-42, 8, 0)
	key.light_color = Color(1.0, 0.87, 0.72)
	key.light_energy = 15.0
	key.spot_range = 34.0
	key.spot_angle = 44.0
	key.spot_attenuation = 0.5
	key.shadow_enabled = true
	key.shadow_blur = 1.2
	key.shadow_bias = 0.05
	key.light_cull_mask = Patina.INSIDE_LAYER
	_add_lamp(key)
	var shades := TinMesh.new()
	var beams := CylinderMesh.new()
	beams.top_radius = 0.14
	beams.bottom_radius = 1.7
	beams.height = 2.7
	beams.radial_segments = 32
	beams.cap_top = false
	beams.cap_bottom = false
	beams.material = ShaderMaterial.new()
	(beams.material as ShaderMaterial).shader = preload("res://app/beam.gdshader")
	for x: float in [-6.0, World.TABLE.x, 5.0]:
		var at := Vector3(x, 4.1, -0.3)
		shades.prop(preload("res://app/props/hanging_industrial_lamp.res"), at, Vector3(0, x * 40.0, 0), 0.95)
		var spot := SpotLight3D.new()
		spot.position = at + Vector3(0, -1.0, 0.3)
		spot.rotation_degrees.x = -90
		spot.light_color = Color(1.0, 0.78, 0.52)
		spot.light_energy = 11.0
		spot.spot_range = 7.0
		spot.spot_angle = 60.0
		spot.light_cull_mask = Patina.INSIDE_LAYER
		_add_lamp(spot)
		var beam := MeshInstance3D.new()
		beam.mesh = beams
		beam.position = at + Vector3(0, -2.4, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
	shades.build(self)
	var glow := OmniLight3D.new()
	glow.position = World.STOVE + Vector3(0.1, 0.6, 0.8)
	glow.light_color = Color(1.0, 0.42, 0.13)
	glow.light_energy = 3.5
	glow.omni_range = 3.4
	glow.light_cull_mask = Patina.INSIDE_LAYER
	add_child(glow)
	var puffs := []
	for i in 9:
		puffs.append([Vector3(-7.6 + i * 1.9, 2.75 + 0.25 * sin(i * 2.4), -1.0 + 0.3 * sin(i * 1.7)), 2.6 + 0.7 * sin(i * 1.3), 0.2, 0.0])
	_haze = Haze.new(puffs, Color(0.42, 0.34, 0.27), Patina.INSIDE_LAYER)
	add_child(_haze)


func _add_lamp(lamp: Light3D) -> void:
	add_child(lamp)
	_lamps.append(lamp)
	_energies.append(lamp.light_energy)


## smooth: Der Stand kommt stoßweise vom Netz und wird geglättet.
func show_state(state: Snapshot, delta: float, smooth: bool, menu := false) -> void:
	var v := state.values
	_clock += delta
	var key := Vector2i(int(v[&"seed"]), int(v[&"leg"]))
	if key != _route_key:
		_route_key = key
		_route = Route.new(key.x, key.y)
		_way = v[&"way"]
	_way = v[&"way"] if not smooth or absf(_way - v[&"way"]) > 2.0 else _way + v[&"speed"] * delta + (v[&"way"] - _way) * minf(1.0, delta * 3.0)
	tilt = v[&"tilt"] if not smooth else lerpf(tilt, v[&"tilt"], 1.0 - exp(-14.0 * delta))
	_dark = move_toward(_dark, v[&"dark"], delta * 2.2)
	_scenery.show_way(_route, _way, _dark)
	_age(maxf(0.12, 1.0 - 0.17 * (v[&"leg"] - 1.0)), delta)
	_show_lamps()
	_show_table(v)
	_show_piano(v, delta, smooth)
	_show_figures(state, delta, 1.0 if not smooth else 1.0 - exp(-22.0 * delta))
	_show_things(state, 1.0 if not smooth else 1.0 - exp(-20.0 * delta))
	_show_fires(state)
	_show_flyers(delta)
	_haze.advance(delta)
	# Die Schlaufen hängen immer lotrecht und pendeln nach.
	_swing_speed += (tilt - _swing) * 40.0 * delta
	_swing_speed *= exp(-2.5 * delta)
	_swing += _swing_speed * delta
	for strap in _straps:
		strap.rotation.z = deg_to_rad(clampf(_swing, -45.0, 45.0))
	_place_camera(delta, menu)


func _place_camera(delta: float, menu: bool) -> void:
	_shake = maxf(0.0, _shake - delta)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.14
	var room := get_viewport().get_visible_rect().size
	var wide := clampf(1.78 / maxf(room.x / room.y, 0.1), 1.0, 1.6)
	camera.position = Vector3(sin(_clock * 0.15) * 1.2 if menu else 0.0, 7.4, (17.0 + absf(tilt) * 0.12) * wide) + jolt
	camera.look_at(Vector3(0, 1.75, 0) + jolt * 0.5)
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(tilt))


## Jede geschaffte Etappe macht den Waggon ein Stück ansehnlicher.
func _age(goal: float, delta: float) -> void:
	if absf(goal - _wear) > 0.005 or _wear == 1.0:
		_wear = move_toward(_wear, goal, delta * 0.2)
		Patina.set_wear(_wear)


func _show_lamps() -> void:
	_surroundings.ambient_light_energy = lerpf(0.55, 0.2, _dark)
	var flicker := 1.0 - 0.06 * absf(sin(_clock * 13.0)) * float(sin(_clock * 0.7) > 0.6)
	for i in _lamps.size():
		_lamps[i].light_energy = _energies[i] * lerpf(1.0, [0.06, 0.06, 0.16, 0.5, 0.5, 0.5][i], _dark) * (flicker if i > 1 else 1.0)


func _show_table(v: Dictionary) -> void:
	_ball.position = World.TABLE + Vector3(v[&"ball_x"], 0.14, v[&"ball_y"])
	var side: float = v[&"bet_side"]
	var guests := World.side_name(side)
	var ours := World.side_name(-side)
	match int(v[&"phase"]):
		World.Phase.BET:
			_bet.text = "%s: %d auf %s\nIhr braucht %s" % ["Herr Marder" if v[&"badger"] > 0.5 else "Gäste", v[&"stake"], guests, ours]
			_bet.modulate = Color(1.0, 0.42, 0.28) if side > 0.0 else Color(0.8, 0.86, 1.0)
		World.Phase.ROLLS:
			_bet.text = "%s!  %d" % [ours, ceili(v[&"ball_rest"])]
		World.Phase.RESULT:
			var landed: float = signf(v[&"ball_x"])
			_bet.text = World.side_name(landed)
			_bet.modulate = Color(1.0, 0.42, 0.28) if landed < 0.0 else Color(0.8, 0.86, 1.0)
		_:
			_bet.text = ""
	_bet.visible = v[&"game"] == World.Game.RIDE
	var spin: float = v[&"reels"]
	if spin > 0.0:
		var text := ""
		for i in 3:
			text += SYMBOLS[(int(_clock * 17.0) * (i + 2) + i) % SYMBOLS.size()] + ("  " if i < 2 else "")
		_reels.text = text
	else:
		_reels.text = "E: 10"


func _show_piano(v: Dictionary, delta: float, smooth: bool) -> void:
	_piano.visible = v[&"piano"] > 0.5
	var goal := Vector3(v[&"piano_x"], 0, World.PIANO_Z)
	_piano.position = goal if not smooth else _piano.position.lerp(goal + Vector3(v[&"piano_v"] * 0.05, 0, 0), 1.0 - exp(-16.0 * delta))
	_piano.rotation.z = -v[&"piano_v"] * 0.012
	_bucket.visible = is_finite(v[&"bucket_x"])
	if _bucket.visible:
		_bucket.position = Vector3(v[&"bucket_x"], 0, v[&"bucket_z"])


func _show_figures(state: Snapshot, delta: float, pull: float) -> void:
	var seen: Dictionary[int, bool] = {}
	for at in range(0, state.figures.size(), Snapshot.FIGURE):
		var id := int(state.figures[at])
		var kind := int(state.figures[at + 1])
		seen[id] = true
		var fresh := not puppets.has(id) or puppets[id].kind != kind
		if fresh:
			if puppets.has(id):
				puppets[id].queue_free()
			puppets[id] = Puppet.new(kind, names.get(id, ""))
			add_child(puppets[id])
		puppets[id].read(state.figures, at, fresh)
		puppets[id].thirst(int(state.values[&"wish_guest"]) == id)
		if kind / 10 == Actor.Role.GUEST:
			puppets[id].figure.watch(_ball.position)
	for id: int in puppets.keys():
		if not seen.has(id):
			puppets[id].queue_free()
			puppets.erase(id)
		else:
			puppets[id].advance(delta, tilt, pull)


func _show_things(state: Snapshot, pull: float) -> void:
	var seen: Dictionary[int, bool] = {}
	var bytes := state.things
	for at in range(0, bytes.size(), 14):
		var id := bytes.decode_u16(at)
		var place := Vector3(bytes.decode_half(at + 4), bytes.decode_half(at + 6), bytes.decode_half(at + 8))
		var turn := Quaternion(bytes.decode_s8(at + 10), bytes.decode_s8(at + 11), bytes.decode_s8(at + 12), bytes.decode_s8(at + 13))
		turn = turn.normalized() if turn.length_squared() > 1.0 else Quaternion.IDENTITY
		seen[id] = true
		_goals[id] = Transform3D(Basis(turn), place)
		if not _things.has(id):
			var color := bytes.decode_u8(at + 3)
			var mesh := Puppet._chip_mesh(color) if bytes.decode_u8(at + 2) == Snapshot.Thing.CHIP else _bottle_meshes[color % 3]
			_things[id] = TinMesh.place_mesh(self, mesh, place)
			_things[id].transform = _goals[id]
	for id: int in _things.keys():
		if not seen.has(id):
			_things[id].queue_free()
			_things.erase(id)
			_goals.erase(id)
		else:
			_things[id].transform = _things[id].transform.interpolate_with(_goals[id], pull) if pull < 1.0 else _goals[id]


func _make_flame() -> Node3D:
	var flame := Node3D.new()
	var glow := Gradient.new()
	glow.set_color(0, Color(1.0, 0.62, 0.18, 0.5))
	glow.add_point(0.45, Color(0.95, 0.24, 0.03, 0.42))
	glow.set_color(glow.get_point_count() - 1, Color(0.2, 0.05, 0.02, 0.0))
	for smoke in 2:
		var tongues := Haze.plume(22 if smoke == 0 else 9, 0.75 if smoke == 0 else 1.7, 0.75 if smoke == 0 else 1.5, Color(1.0, 0.5, 0.12, 0.95) if smoke == 0 else Color(0.14, 0.12, 0.11, 0.55))
		tongues.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		tongues.emission_sphere_radius = 0.42
		tongues.initial_velocity_min = 1.1
		tongues.initial_velocity_max = 2.0
		if smoke == 0:
			tongues.color_ramp = glow
			var material := (tongues.mesh as QuadMesh).material as StandardMaterial3D
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var shrink := Curve.new()
			shrink.add_point(Vector2(0, 1.0))
			shrink.add_point(Vector2(1, 0.15))
			tongues.scale_amount_curve = shrink
		flame.add_child(tongues)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.12)
	light.omni_range = 4.0
	light.position.y = 0.9
	light.light_cull_mask = Patina.INSIDE_LAYER
	flame.add_child(light)
	_flame_lights.append(light)
	flame.visible = false
	add_child(flame)
	return flame


func _show_fires(state: Snapshot) -> void:
	var count := state.fires.size() / 3
	for i in _flames.size():
		_flames[i].visible = i < count
		for child in _flames[i].get_children():
			if child is CPUParticles3D:
				child.emitting = i < count
		if i < count:
			_flames[i].position = Vector3(state.fires[i * 3], 0.15, state.fires[i * 3 + 1])
			_flames[i].scale = Vector3.ONE * maxf(0.3, state.fires[i * 3 + 2])
			_flame_lights[i].light_energy = 3.0 * (0.8 + 0.2 * sin(_clock * 17.0 + i * 2.0)) if i < 3 else 0.0


## Einmaliges: Gesten, Wasser, Scherben, wer im hohen Bogen hinausfliegt.
func show_event(event: Array) -> void:
	match event[0]:
		&"act":
			if puppets.has(event[1]) and Figure.LENGTHS.has(event[2]):
				puppets[event[1]].figure.perform(event[2])
		&"shake":
			_shake = maxf(_shake, event[1])
		&"splash":
			_burst(event[1], Color(0.55, 0.75, 0.9, 0.9), 26, 3.4, 0.1)
		&"shards":
			_burst(event[1], Color(0.4, 0.7, 0.45, 0.9), 12, 2.0, 0.05)
		&"gone":
			var flyer := Puppet.new(int(event[1]) * 10)
			flyer.position = event[2]
			flyer.target = event[2]
			flyer.state = Actor.State.FLYING
			add_child(flyer)
			_flyers.append({"puppet": flyer, "speed": event[3], "age": 0.0})
			_shake = 0.2


func _burst(at: Vector3, color: Color, amount: int, speed: float, size: float) -> void:
	var drops := CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0
	ball.radial_segments = 6
	ball.rings = 3
	ball.material = Shapes.glowing(color, 0.4)
	drops.mesh = ball
	drops.amount = amount
	drops.lifetime = 0.8
	drops.one_shot = true
	drops.explosiveness = 0.95
	drops.direction = Vector3(0, 1, 0.4)
	drops.spread = 60.0
	drops.initial_velocity_min = speed * 0.5
	drops.initial_velocity_max = speed
	drops.gravity = Vector3(0, -9.0, 0)
	drops.position = at
	add_child(drops)
	drops.emitting = true
	get_tree().create_timer(1.2).timeout.connect(drops.queue_free)


func _show_flyers(delta: float) -> void:
	for i in range(_flyers.size() - 1, -1, -1):
		var flyer := _flyers[i]
		flyer.age += delta
		flyer.speed.y -= 13.0 * delta
		flyer.puppet.target += flyer.speed * delta
		flyer.puppet.advance(delta, tilt, 1.0)
		if flyer.age > 2.0:
			flyer.puppet.queue_free()
			_flyers.remove_at(i)


func clear() -> void:
	for id: int in puppets:
		puppets[id].queue_free()
	puppets.clear()
