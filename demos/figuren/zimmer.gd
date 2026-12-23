class_name Zimmer
extends Node3D
## Ein leeres Zimmer und vier Zottel. Kein Spiel, nur die Frage: Machen die Figuren Spaß?

const NAMES: Dictionary[String, String] = {"lulatsch": "Lulatsch", "kugel": "Kugel", "birne": "Birne", "schrank": "Schrank"}
const ORDER: Array[String] = ["lulatsch", "kugel", "birne", "schrank"]
const HAIR: Array[int] = [20, 14, 10, 7]  ## Fellschichten je Grafikstufe

var all: Array[Puppe] = []
var minds: Dictionary[Puppe, Laune] = {}
var me: Puppe
var cam := Camera3D.new()
var turn := PI  ## Blickrichtung der Kamera
var pitch := -0.12
var far := 3.4
var inside := false  ## aus den Augen der Figur
var paused := false
var quality: Quality
var voice := Stimme.new()

var _pivot := Vector3(0, 1, 0)
var _room := 3.4  # so weit weg ist die Kamera gerade
var _scream := false
var _screamed := 0.0
var _shove := 0.0
var _down: Dictionary[Puppe, bool] = {}
var _hint: Label
var _name: Label
var _menu := CenterContainer.new()
var _next_act := 0
var _next_part := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(Raum.new(true))
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	add_child(cam)
	cam.fov = 48.0
	cam.near = 0.03
	add_child(voice)
	for i in ORDER.size():
		var one := Puppe.new(ORDER[i])
		add_child(one)
		one.set_process(false)
		var at := Vector3(-1.8 + i * 1.2, 0, 0.3 * (i % 2))
		one.place(at, 0.0)
		all.append(one)
		minds[one] = Laune.new(one)
		_down[one] = false
	_screen()
	choose(1)
	if DisplayServer.get_name() != "headless":
		Quality.smooth = true
		quality = Quality.new()
		add_child(quality)
	pause(false)


func _exit_tree() -> void:
	Quality.smooth = false
	get_viewport().use_taa = false


func choose(i: int) -> void:
	if me != null:
		minds[me] = Laune.new(me)
	me = all[i]
	me.face_to = INF
	me.open = 0.0
	me.talking = 0.0
	_shove = 0.0
	_name.text = NAMES[me.kind]


func _process(delta: float) -> void:
	if quality != null and Zottel.thin(HAIR[quality.level]):
		for one in all:
			one.refit()
	if paused:
		return
	delta = minf(delta, 0.05)
	_steer(delta)
	for one in all:
		if one != me:
			minds[one].think(delta, all, _eye_on(one))
	var parts := ceili(delta / 0.02)
	for k in parts:
		for one in all:
			one.advance(delta / parts)
		Puppe.mingle(all)
		for one in all:
			_wall(one)
	for one in all:
		var lies := one.state == Puppe.State.DOWN
		if lies and not _down[one]:
			Kit.noise(self, "bumm", -14.0, 1.5 / Puppe.WEIGHT[one.kind] ** 0.4, one.pos)
		_down[one] = lies
	_film(delta)


## Sieht die Kamera dieser Figur gerade ins Gesicht? Dann der Ort der Augen, die sie ansehen.
func _eye_on(one: Puppe) -> Vector3:
	var gap := one.points[Puppe.HEAD] - cam.global_position
	if gap.length() > (3.6 if inside else 5.0) or _screamed > 0.0:
		return Vector3.INF
	if (-cam.global_basis.z).angle_to(gap) > atan(0.32 / gap.length()):
		return Vector3.INF
	return cam.global_position


func _steer(delta: float) -> void:
	var push := Vector3(Input.get_axis(&"ui_left", &"ui_right"), 0, Input.get_axis(&"ui_up", &"ui_down"))
	if push == Vector3.ZERO:
		push = Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0,
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	push = push.limit_length(1.0).rotated(Vector3.UP, turn)
	me.wish = push * (2.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	me.crouch = move_toward(me.crouch, 1.0 if Input.is_physical_key_pressed(KEY_CTRL) else 0.0, delta * 5.0)
	var ahead := Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, turn)
	var forward := Basis(Vector3.UP, me.yaw).z
	if inside:
		me.face_to = turn + PI
		me.gaze = cam.global_position + ahead * 4.0
	else:
		me.face_to = INF
		# Schaut man die eigene Figur von vorn an, schaut sie zurück.
		me.gaze = cam.global_position if ahead.dot(forward) < -0.25 else me.points[Puppe.HEAD] + ahead * 4.0
	me.open = maxf(voice.loud, 1.0 if _scream else 0.0)
	me.mood["up"] = lerpf(me.mood["up"], 0.35 if _scream else 0.0, 1.0 - exp(-14.0 * delta))
	me.mood["low"] = lerpf(me.mood["low"], 0.0, 1.0 - exp(-14.0 * delta))
	me.mood["pupil"] = lerpf(me.mood["pupil"], 0.26 if _scream else 0.42, 1.0 - exp(-14.0 * delta))
	me.mood["head"] = (me.mood["head"] as Vector3).lerp(Vector3(-0.2, 0, 0) if _scream else Vector3.ZERO, 1.0 - exp(-14.0 * delta))
	me.mood["tilt"] = lerpf(me.mood["tilt"], 0.0, 1.0 - exp(-14.0 * delta))
	_screamed = maxf(_screamed - delta, 0.0)
	_reach(delta)


func scream(on: bool) -> void:
	_scream = on and me.state == Puppe.State.UP
	if not _scream:
		return
	_screamed = 1.3
	for one in all:
		if one != me and one.pos.distance_to(me.pos) < 3.0:
			minds[one].scare(me.points[Puppe.HEAD])


## Wer steht vor mir?
func before_me() -> Puppe:
	var forward := Basis(Vector3.UP, me.yaw).z
	var best: Puppe = null
	var near := 1.25
	for one in all:
		var gap := (one.pos - me.pos) * Vector3(1, 0, 1)
		var free := gap.length() - me.girth() - one.girth()
		if one != me and free < near and gap.normalized().dot(forward) > 0.35:
			near = free
			best = one
	return best


func shove() -> void:
	if me.state == Puppe.State.UP and _shove <= 0.0:
		_shove = 0.42


## Arme vor, dann der Stoß. Leichte fliegen, der Schrank wackelt nur.
func _reach(delta: float) -> void:
	me.reach_l = Vector3.INF
	me.reach_r = Vector3.INF
	if _shove <= 0.0:
		return
	var was := _shove
	_shove -= delta
	if me.state != Puppe.State.UP:
		_shove = 0.0
		return
	var basis_ := Basis(Vector3.UP, me.yaw)
	var out := smoothstep(0.42, 0.24, _shove) * me._reach()
	for i in 2:
		var hand := me.points[Puppe.SH_L + i] + basis_.z * out + Vector3.DOWN * 0.06
		if i == 0:
			me.reach_l = hand
		else:
			me.reach_r = hand
	if was > 0.24 and _shove <= 0.24:
		Kit.noise(self, "swish", -16.0, 0.8, me.pos)
		var hit := before_me()
		if hit != null:
			var force := 3.0 * sqrt(Puppe.WEIGHT[me.kind] / Puppe.WEIGHT[hit.kind])
			hit.shove(((hit.pos - me.pos) * Vector3(1, 0, 1)).normalized() * clampf(force, 1.2, 4.2) + Vector3.UP * 0.6, force > 2.1)
			if force < 1.8:  # der Klügere fällt um
				me.shove(-basis_.z * 1.8, force < 1.6)


## Tauscht reihum Fell, Ohren und Hände mit dem, der vor einem steht.
func swap() -> void:
	var other := before_me()
	if other == null:
		return
	Zottel.swap(me, other, Zottel.PARTS[_next_part % Zottel.PARTS.size()])
	_next_part += 1
	_startle(other)


## Rupft den vor einem kahl. Wer schon kahl ist, bekommt sein eigenes Fell zurück.
func pluck() -> void:
	var other := before_me()
	if other == null:
		return
	other.wear(&"fell", "" if other.wears[&"fell"] != "" else other.kind)
	_startle(other)


func _startle(other: Puppe) -> void:
	Kit.noise(self, "swish", -14.0, 1.5, other.pos)
	other.hop(1.6)
	minds[other].scare(me.points[Puppe.HEAD])


func gesture() -> void:
	var known := Puppe.ACTS.keys()
	me.act(known[_next_act % known.size()])
	_next_act += 1


## Wer gegen die Wand rennt, liegt.
func _wall(one: Puppe) -> void:
	for i in one.points.size():  # auch wer liegt, ragt nicht durch die Wand
		var at := one.points[i]
		var flat := Vector2(at.x, at.z)
		var edge := Raum.WIDE + 0.6
		if flat.length() > edge:
			var side := flat.normalized()
			one.points[i] = Vector3(side.x * edge, at.y, side.y * edge)
			var outward := maxf(one.speeds[i].dot(Vector3(side.x, 0, side.y)), 0.0)
			one.speeds[i] -= Vector3(side.x, 0, side.y) * outward
	var out := one.pos * Vector3(1, 0, 1)
	var room := Raum.WIDE - one.girth()
	if out.length() <= room:
		return
	var way := out.normalized()
	one.pos -= way * (out.length() - room)
	var speed := one.vel.dot(way)
	if speed <= 0.0 or one.state != Puppe.State.UP:
		return
	one.vel -= way * speed
	if speed > float(one.way["run"]) * 0.7:
		one.shove(-way * speed * 0.9 + Vector3.UP * 0.8, true)


func _film(delta: float) -> void:
	var look := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, pitch)
	me.visible = not inside
	if inside:
		for one in all:
			one.visible = one != me
		var face := me.points[Puppe.HEAD].lerp(me.points[Puppe.TOP], 0.4)
		cam.global_transform = Transform3D(look, face)
		return
	var high := lerpf(me.points[Puppe.HEAD].y, me.joints["head"].y, 0.35)
	_pivot = _pivot.lerp(Vector3(me.points[Puppe.CORE].x, high * 0.92, me.points[Puppe.CORE].z), 1.0 - exp(-9.0 * delta))
	_room = lerpf(_room, _free(look.z), 1.0 - exp(-7.0 * delta))
	var at := _pivot + look.z * _room
	at.y = maxf(at.y, 0.18)
	var flat := Vector2(at.x, at.z)
	if flat.length() > Raum.WIDE + 0.6:
		flat = flat.normalized() * (Raum.WIDE + 0.6)
		at = Vector3(flat.x, at.y, flat.y)
	cam.global_position = at
	cam.look_at(_pivot)
	for one in all:  # steckt die Linse im Fell, sieht man sonst nur Haare
		one.visible = one == me or ((one.points[Puppe.CORE] - at) * Vector3(1, 0.4, 1)).length() > one.girth() + 0.22


## Steht jemand vor der Linse, rückt die Kamera davor.
func _free(back: Vector3) -> float:
	var room := far
	for one in all:
		var gap := one.points[Puppe.CORE] - _pivot
		var along := gap.dot(back)
		if one != me and along > 0.0 and along < far + one.girth() and (gap - back * along).length() < one.girth() + 0.25:
			room = minf(room, maxf(along - one.girth() - 0.25, 1.1))
	return room


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not paused:
		var move := (event as InputEventMouseMotion).relative
		turn = wrapf(turn - move.x * 0.0032, -PI, PI)
		pitch = clampf(pitch - move.y * 0.0028, -1.1, 0.7)
	elif event is InputEventMouseButton and not paused:
		var click := event as InputEventMouseButton
		match click.button_index:
			MOUSE_BUTTON_LEFT:
				if click.pressed:
					shove()
			MOUSE_BUTTON_RIGHT:
				scream(click.pressed)
			MOUSE_BUTTON_WHEEL_UP:
				far = maxf(far * 0.9, 1.3)
			MOUSE_BUTTON_WHEEL_DOWN:
				far = minf(far * 1.1, 7.0)
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_ESCAPE:
			pause(not paused)
		elif paused:
			return
		elif key >= KEY_1 and key <= KEY_4:
			choose(key - KEY_1)
		match key:
			KEY_SPACE:
				me.hop()
			KEY_R:
				if me.vel.length() > 1.5:
					me.trip()
				else:
					me.fall(Basis(Vector3.UP, me.yaw).z * 1.2)
			KEY_Q:
				gesture()
			KEY_T:
				swap()
			KEY_G:
				pluck()
			KEY_V:
				inside = not inside
			KEY_M:
				voice.switch()
				_tell()
			KEY_H:
				_hint.visible = not _hint.visible


func _screen() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(26, 18)
	layer.add_child(box)
	_name = Hud.text("", 34)
	box.add_child(_name)
	_hint = Hud.text("", 18, Color(1, 1, 1, 0.9))
	box.add_child(_hint)
	_tell()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_menu)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_menu.add_child(column)
	var tint := Color(0.85, 0.62, 0.35)
	column.add_child(Hud.button("Weiter", tint, pause.bind(false)))
	var look := Hud.button("Grafik", tint, _next_quality)
	look.name = "Grafik"
	_menu.visibility_changed.connect(func() -> void:
		if quality != null:
			look.text = quality.label())
	column.add_child(look)
	column.add_child(Hud.button("Zurück zur Auswahl", tint, leave))


func _next_quality() -> void:
	quality.next()
	(_menu.find_child("Grafik", true, false) as Button).text = quality.label()


func _tell() -> void:
	_hint.text = "\n".join([
		"1 bis 4  Figur wechseln",
		"WASD  laufen, Umschalt rennen",
		"Linksklick  schubsen",
		"Rechtsklick  schreien",
		"Leertaste  hüpfen, Strg ducken",
		"R  hinfallen",
		"Q  Quatsch machen",
		"T  Fell, Ohren, Hände tauschen",
		"G  kahl rupfen",
		"V  aus den Augen der Figur",
		"M  Mund folgt dem Mikrofon: %s" % ("an" if voice.on else "aus"),
		"H  Hilfe weg, Esc Menü",
	])


func pause(on: bool) -> void:
	paused = on
	_menu.visible = on
	_scream = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func leave() -> void:
	get_tree().change_scene_to_file("res://auswahl.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not OS.get_cmdline_user_args().has("--ende"):
		pause(true)
