class_name Player
extends CharacterBody3D
## Ich-Figur: laufen, springen, greifen, stapeln, werfen, bauen.

const WALK := 5.0
const RUN := 7.5

var demo: Demo
var hands: Array[Item] = []
var capacity := 3
var reach := 3.2
var far_reach := 0.0  ## so weit holt die Hand Wildes heran, 0 heißt nie
var home := Vector3.ZERO
var bottom := -6.0
var camera := Camera3D.new()
var shake := 0.0
var gravity := 14.0

var tool: Object  ## Werkzeug in der Hand, bekommt Maus und Tasten zuerst (handle, hint, stop_building)
var seat: Node3D  ## sitzt hier, etwa im Karussell; Sitze sehen nach +z
var seat_yaw := PI
var seat_speed := Vector3.ZERO
var wade := 0.0  ## steht im Wasser
var flying := false  ## rausgeworfen, bis zur Landung

var building := &""
var way := 0
var ghost: Factory.Piece
var aim_piece: Factory.Piece
var aim_item: Item
var aim_body: CollisionObject3D

var _pitch := 0.0
var _bob := 0.0
var _slot := Node3D.new()
var _step := 0.0


func _init() -> void:
	var shape := CollisionShape3D.new()
	var form := CapsuleShape3D.new()
	form.radius = 0.32
	form.height = 1.75
	shape.shape = form
	shape.position.y = 0.875
	add_child(shape)
	camera.position.y = 1.6
	camera.fov = 78
	camera.near = 0.04
	camera.far = 400
	add_child(camera)
	camera.add_child(_slot)
	_slot.position = Vector3(0.0, -0.55, -0.95)
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.3


func _unhandled_input(event: InputEvent) -> void:
	if tool != null and not event is InputEventMouseMotion and (event is InputEventKey or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) and tool.call(&"handle", event):
		return
	if seat != null and event is InputEventKey:
		if event.pressed and not event.echo:
			demo.on_seat_key(event.physical_keycode)
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if seat != null:
			seat_yaw -= event.relative.x * 0.0023
		else:
			rotation.y -= event.relative.x * 0.0023
		_pitch = clampf(_pitch - event.relative.y * 0.0023, -1.5, 1.5)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if building != &"":
					build()
				elif aim_item != null or aim_body != null:
					use()
				else:
					throw()
			MOUSE_BUTTON_RIGHT:
				if building != &"":
					tear_down()
				else:
					throw()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				turn_piece()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				use()
			KEY_Q:
				throw()
			KEY_R:
				turn_piece()
			KEY_X:
				tear_down()
			KEY_F:
				if not demo.paused:
					Kit.noise(demo, "swish", -10.0, 0.8)
					if not demo.elsewhere(&"schubsen"):
						demo.shove()
			_:
				var number: int = event.physical_keycode - KEY_1
				var list := demo.build_list
				if number >= 0 and number < list.size():
					choose(&"" if building == list[number] else list[number])


func look(yaw: float, pitch: float) -> void:
	rotation.y = yaw
	_pitch = pitch


func sit(on: Node3D) -> void:
	choose(&"")
	seat = on
	seat_speed = Vector3.ZERO
	velocity = Vector3.ZERO
	seat_yaw = PI
	_pitch = 0.0
	global_position = on.global_position
	Kit.noise(demo, "knock")


## Aufstehen. Wer in voller Fahrt loslässt, fliegt.
func stand(push := Vector3.ZERO) -> void:
	var ahead := -global_basis.z
	seat = null
	rotation = Vector3(0, atan2(-ahead.x, -ahead.z), 0)
	velocity = seat_speed + push
	flying = velocity.length() > 4.0


func _ride(delta: float) -> void:
	var before := global_position
	global_transform = Transform3D(seat.global_basis.orthonormalized() * Basis(Vector3.UP, seat_yaw), seat.global_position)
	seat_speed = seat_speed.lerp((global_position - before) / delta, 0.4)
	shake = move_toward(shake, clampf(seat_speed.length() / 60.0 - 0.1, 0.0, 0.35), delta * 1.2)
	camera.position = Vector3(0, 1.25, 0)
	camera.rotation = Vector3(_pitch + randf_range(-1, 1) * shake * 0.05, 0, randf_range(-1, 1) * shake * 0.05)
	aim_item = null
	aim_body = null


func _physics_process(delta: float) -> void:
	if seat != null:
		_ride(delta)
		return
	var wish := Vector2.ZERO
	if not demo.paused:
		wish = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
	var speed := RUN if Input.is_physical_key_pressed(KEY_SHIFT) else WALK
	speed *= 1.0 - 0.6 * wade
	var goal := basis * Vector3(wish.x, 0, wish.y) * speed
	if is_on_floor() and flying and velocity.y <= 0.0:
		flying = false
		shake = 0.8
		Kit.noise(demo, "hammer", -2.0, 0.7)
	var grip := 12.0 if is_on_floor() else (0.15 if flying else 3.0)
	velocity.x = lerpf(velocity.x, goal.x, 1.0 - exp(-grip * delta))
	velocity.z = lerpf(velocity.z, goal.z, 1.0 - exp(-grip * delta))
	if is_on_floor():
		if Input.is_physical_key_pressed(KEY_SPACE) and not demo.paused:
			velocity.y = 5.2
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i).get_collider() as RigidBody3D
		if hit != null:
			hit.apply_central_impulse(-get_slide_collision(i).get_normal() * 0.4)
	if position.y < bottom:
		demo.on_fall()
	var pace := Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		_bob += pace * delta * 1.9
		_step += pace * delta
		if _step > 2.3:
			_step = 0.0
			Kit.noise(demo, "knock", -17.0, 0.8)
	shake = move_toward(shake, 0.0, delta * 1.2)
	camera.position = Vector3(cos(_bob * 0.5) * 0.02, lerpf(camera.position.y, 1.6 - 0.75 * wade + sin(_bob) * 0.03, minf(delta * 12.0, 1.0)), 0)
	camera.rotation = Vector3(_pitch + randf_range(-1, 1) * shake * 0.05, 0, randf_range(-1, 1) * shake * 0.05)
	for i in hands.size():
		var goal_at := _slot.global_transform * Vector3((i % 2) * 0.12 - 0.06, _stack_height(i), 0)
		hands[i].global_position = hands[i].global_position.lerp(goal_at, 1.0 - exp(-24.0 * delta))
		hands[i].global_rotation = Vector3(0, global_rotation.y + 0.3 * (i % 3), 0)
	_find_aim()
	_show_ghost()


func _stack_height(which: int) -> float:
	var sum := 0.0
	for i in which:
		sum += hands[i].size * 1.6
	return minf(sum, 0.75)


func _find_aim() -> void:
	aim_item = null
	aim_body = null
	aim_piece = null
	var from := camera.global_position
	var ahead := -camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(from, from + ahead * reach, 3)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var blocked := reach
	if not hit.is_empty():
		var what: Object = hit["collider"]
		blocked = from.distance_to(hit["position"])
		if what is Item:
			aim_item = what
		elif what.has_meta(&"use") and hint_of(what) != "":
			aim_body = what
		if what.has_meta(&"piece"):
			aim_piece = what.get_meta(&"piece")
			if aim_body == null and not hands.is_empty() and demo.factory.kinds[aim_piece.kind].has("takes"):
				aim_body = what
	if aim_item == null and aim_body == null and building == &"":
		var best := 0.985
		for item in demo.items:
			if item.held:
				continue
			var way_to := item.global_position - from
			var far := way_to.length()
			if far > (maxf(far_reach, reach) if item.wild else minf(reach, blocked + 0.6)):
				continue
			var fit := way_to.normalized().dot(ahead) + minf(item.size / far, 0.03)
			if fit > best:
				best = fit
				aim_item = item


func hint_of(body: Object) -> String:
	var hint: Variant = body.get_meta(&"hint")
	return hint.call() if hint is Callable else str(hint)


func use() -> void:
	if (aim_item != null or aim_body != null) and demo.elsewhere(&"nehmen", aim_item if aim_item != null else aim_body):
		return
	if aim_item != null:
		grab(aim_item)
	elif aim_body != null:
		if aim_body.has_meta(&"piece") and not hands.is_empty():
			var piece: Factory.Piece = aim_body.get_meta(&"piece")
			var given := 0
			for item: Item in hands.duplicate():
				if demo.factory.offer(piece.cell, item):
					given += 1
			if given > 0:
				return
		if aim_body.has_meta(&"use") and hint_of(aim_body) != "":
			(aim_body.get_meta(&"use") as Callable).call(self)


func grab(item: Item) -> void:
	if hands.size() >= capacity:
		demo.say("Hände voll")
		return
	item.held = true
	item.wild = false
	item.rest(true)
	hands.append(item)
	Kit.noise(demo, "plopp", -6.0, 0.9 + hands.size() * 0.08)


## Aus der Hand nehmen, ohne zu werfen.
func let_go(item: Item) -> void:
	hands.erase(item)
	item.held = false


func throw() -> void:
	if hands.is_empty() or demo.paused or demo.elsewhere(&"werfen"):
		return
	var item: Item = hands.pop_back()
	item.held = false
	item.global_position = camera.global_position - camera.global_basis.z * 0.75 - Vector3(0, 0.15, 0)
	item.rest(false)
	item.linear_velocity = -camera.global_basis.z * 9.0 + velocity * 0.6 + Vector3(0, 1.4, 0)
	item.angular_velocity = Vector3(randf(), randf(), randf()) * 5.0
	Kit.noise(demo, "swish", -8.0, 1.2)


## ---- Bauen ----

func choose(kind: StringName) -> void:
	building = kind
	if ghost != null:
		ghost.queue_free()
		ghost = null
	if kind != &"":
		ghost = demo.factory.ghost(kind)
	Kit.noise(demo, "switch", -8.0)


func turn_piece() -> void:
	way = (way + 1) % 4
	if building != &"":
		Kit.noise(demo, "knock", -8.0, 1.3)


func aim_cell() -> Vector2i:
	var from := camera.global_position
	var ahead := -camera.global_basis.z
	var ground := demo.factory.global_position.y + 0.1
	var far := 4.0
	if ahead.y < -0.05:
		far = minf((ground - from.y) / ahead.y, 5.0 / maxf(0.15, Vector2(ahead.x, ahead.z).length()))
	return demo.factory.cell_at(from + ahead * far)


func _show_ghost() -> void:
	if ghost == null:
		return
	var cell := aim_cell()
	ghost.position = Vector3(cell.x, 0.01, cell.y)
	ghost.rotation.y = -way * PI / 2.0
	var good := can_build(cell)
	var tint := Kit.paint(Color(0.3, 1.0, 0.45, 0.45) if good else Color(1.0, 0.2, 0.15, 0.4), 0.5, 0.0, 0.6)
	for part: Node in ghost.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_override = tint
	if building == &"band":  # Pfeile zeigen, wohin es läuft
		(ghost.get_child(ghost.get_child_count() - 1) as MeshInstance3D).material_override = Factory.stripes()


func can_build(cell: Vector2i) -> bool:
	return demo.factory.may_build(cell) and demo.money >= demo.factory.kinds[building]["cost"] and demo.factory.cell_at(global_position) != cell


func build() -> void:
	var cell := aim_cell()
	if not can_build(cell):
		if demo.money < demo.factory.kinds[building]["cost"]:
			demo.say("Dafür fehlt dir noch etwas %s" % demo.currency)
		Kit.noise(demo, "summer", -16.0)
		return
	demo.spend(demo.factory.kinds[building]["cost"])
	demo.factory.place(building, cell, way)
	Kit.noise(demo, "hammer", -6.0, 1.3)


func tear_down() -> void:
	if aim_piece == null or aim_piece.fixed:
		return
	demo.money += demo.factory.kinds[aim_piece.kind]["cost"]
	Kit.noise(demo, "scrap", -2.0)
	demo.factory.remove(aim_piece)
	aim_piece = null
