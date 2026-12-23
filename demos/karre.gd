class_name Cart
extends CharacterBody3D
## Etwas zum Herumfahren: Motorsofa, Raketenrollstuhl. Wer vorn sitzt, rechnet selbst, damit das Lenken sofort greift.
## Alle anderen sehen den Stand, den der Gastgeber verteilt.

const GRAVITY := 16.0

var title := ""
var top := 9.0
var push := 7.0
var turning := 2.1
var home := Vector3.ZERO
var home_yaw := 0.0
var seats: Array[Node3D] = []
var speed := 0.0
var goal := Transform3D()  ## Stand vom Gastgeber
var honk := "summer"
var steer := 0.0  ## Eingaben: von Tasten oder vom Test
var gas := 0.0
var wet_for := 0.0

var _lean := Node3D.new()
var _hum: AudioStreamPlayer3D
var _smoke: CPUParticles3D


func _init(name_shown: String, size: Vector3, places: Array[Vector3]) -> void:
	title = name_shown
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	shape.shape = form
	shape.position.y = size.y / 2.0 + 0.12
	add_child(shape)
	collision_layer = 1
	collision_mask = 1
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.25
	add_child(_lean)
	for place in places:
		var seat := Node3D.new()
		seat.position = place
		add_child(seat)
		seats.append(seat)
		seat.set_meta(&"cart", self)
		Kit.seats.append(seat)


func look() -> Node3D:
	return _lean


func exhaust(at: Vector3, fire := false) -> void:
	_smoke = CPUParticles3D.new()
	_smoke.position = at
	_smoke.amount = 26
	_smoke.lifetime = 0.45 if fire else 1.1
	_smoke.local_coords = false
	_smoke.direction = Vector3(0, 0.25, -1)
	_smoke.spread = 12
	_smoke.gravity = Vector3(0, 0.6, 0)
	_smoke.initial_velocity_min = 1.5
	_smoke.initial_velocity_max = 3.0
	_smoke.color = Color(1.0, 0.55, 0.15, 0.9) if fire else Color(0.45, 0.43, 0.42, 0.35)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (0.4 if fire else 0.55)
	_smoke.mesh = quad
	_smoke.material_override = Kit.puff(fire)
	add_child(_smoke)


func reset() -> void:
	position = home
	rotation = Vector3(0, home_yaw, 0)
	velocity = Vector3.ZERO
	speed = 0.0
	goal = transform


func _ready() -> void:
	reset()
	_hum = Kit.hum(self, "motor", -14.0, 28.0) as AudioStreamPlayer3D


## Vom Fahrer in jedem Rechenschritt, egal auf welchem Rechner.
func drive(delta: float) -> void:
	var grip := is_on_floor()
	var limit := top * (0.3 if wet_for > 0.0 else 1.0)
	if wet_for > 0.0:
		speed = move_toward(speed, 0.0, 12.0 * delta)
	if grip:
		speed = move_toward(speed, gas * (limit if gas > 0.0 else limit * 0.45), push * delta * (1.0 if gas != 0.0 else 0.55))
		rotation.y -= steer * turning * delta * clampf(speed / 3.5, -1.0, 1.0)
	var ahead := global_basis.z * speed
	var side := 1.0 - exp(-(5.0 if grip else 0.3) * delta)  # rutscht ein bisschen
	velocity.x = lerpf(velocity.x, ahead.x, side)
	velocity.z = lerpf(velocity.z, ahead.z, side)
	velocity.y = velocity.y - GRAVITY * delta if not grip else -1.0
	var before := velocity
	move_and_slide()
	if is_on_wall():
		var flat_ := Vector2(velocity.x, velocity.z).length()
		if speed > 4.0 and flat_ < speed * 0.5:
			speed *= -0.25
			Kit.noise(get_parent(), "hammer", 0.0, 0.8)
	if grip and not is_on_floor() and before.y > -2.0:
		velocity.y = maxf(velocity.y, get_real_velocity().y)
	goal = transform


## Bei allen anderen.
func chase(delta: float) -> void:
	var fit := 1.0 - exp(-14.0 * delta)
	if position.distance_to(goal.origin) > 7.0:
		transform = goal
	else:
		position = position.lerp(goal.origin, fit)
		rotation = Vector3(lerp_angle(rotation.x, goal.basis.get_euler().x, fit), lerp_angle(rotation.y, goal.basis.get_euler().y, fit), 0)


## Steht unbemannt herum und rollt aus.
func idle(delta: float) -> void:
	gas = 0.0
	steer = 0.0
	if absf(speed) > 0.05 or not is_on_floor():
		drive(delta)


func show_motion(delta: float, manned: bool) -> void:
	var pace := absf(speed)
	_lean.rotation.z = lerpf(_lean.rotation.z, steer * pace * 0.018, minf(delta * 6.0, 1.0))
	_lean.rotation.x = lerpf(_lean.rotation.x, -gas * 0.05, minf(delta * 5.0, 1.0))
	_lean.position.y = sin(Time.get_ticks_msec() * 0.05) * 0.008 * float(manned)
	if _hum != null:
		if manned != _hum.playing:
			_hum.playing = manned
		_hum.pitch_scale = 0.7 + pace * 0.09
	if _smoke != null:
		_smoke.emitting = manned and pace > 0.4
