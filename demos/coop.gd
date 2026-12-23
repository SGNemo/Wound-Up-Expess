class_name Coop
extends Node
## Jahrmarkt zu mehreren. Der Gastgeber rechnet die Welt, jeder steuert nur seine eigene Figur.
## Mitspieler schicken, wo sie stehen und was sie anfassen, und bekommen 20-mal je Sekunde den Stand.
## Liegt als „Coop“ direkt unter der Wurzel, damit der Pfad auf allen Rechnern gleich ist.

const VERSION := 2
const RATE := 1.0 / 20.0
const COLORS: Array[Color] = [Color(1.0, 0.75, 0.25), Color(0.35, 0.8, 1.0), Color(1.0, 0.45, 0.7), Color(0.55, 1.0, 0.5)]
const LOOSE := 100  ## Sitz, der zu keiner Bahn gehört, dann zählt die Stelle in Kit.seats
## Diese Klänge macht ein Mitspieler selbst, alle anderen kommen vom Gastgeber.
const OWN_SOUNDS: Array[String] = ["knock", "hammer", "grunt_1", "summer", "winding", "switch", "lever_throw", "swish", "splash", "plopp"]

signal joined
signal failed(why: String)

class Mate:
	var id := 0
	var name := ""
	var player: Player  ## Stellvertreter beim Gastgeber
	var purse := 0
	var seat_ride: Object
	var scare := 0.0
	var sits := 0
	var goal := Vector3.ZERO
	var yaw := 0.0
	var pitch := 0.0
	var seat: Node3D
	var avatar: Folk
	var color := Color.WHITE
	var hat := &""

var net := Net.new()
var hosting := false
var game: Object
var mates := {}  ## Nummer -> Mate, ohne einen selbst
var my_name := "Spieler"
var my_color := COLORS[0]
var where := ""  ## Adresse für Freunde
var applying := false
var largest := 0  ## größter Stand bisher, in Byte
var got := 0  ## empfangene Stände

var _next := 0.0
var _seq := 0
var _plain := 0  ## Größe des Standes vor dem Packen
var _sits := 0
var _goals := {}  ## Nummer eines Besuchers -> [Ort, Drehung, Arme hoch, Sitz]
var _folk := {}
var _things := {}
var _ids := 1


func _ready() -> void:
	net.name = "Netz"
	add_child(net)
	net.address_found.connect(func(address: String, open: bool) -> void:
		var home := " oder ".join(Net.home_addresses())
		where = "Internet: %s" % address if open else "nur im selben WLAN: %s (Router: Port %d UDP freigeben)" % [home, Net.PORT]
		if open and home != "":
			where += "   im WLAN: %s" % home)
	multiplayer.peer_disconnected.connect(_gone)
	multiplayer.connected_to_server.connect(func() -> void: hello.rpc_id(1, VERSION, my_name))
	multiplayer.connection_failed.connect(func() -> void: failed.emit("Keine Verbindung. Stimmt die Adresse?"))
	multiplayer.server_disconnected.connect(func() -> void: failed.emit("Der Gastgeber ist weg."))


func host() -> bool:
	hosting = net.host()
	where = "Adresse wird gesucht"
	return hosting


func me() -> int:
	return multiplayer.get_unique_id()


func quit() -> void:
	Kit.gate = Callable()
	net.leave()
	name = "Alt"
	queue_free()


## Das Spiel meldet sich, sobald es steht.
func begin(what: Object) -> void:
	game = what
	Kit.gate = _gate
	if not hosting:
		ready_to_play.rpc_id(1)


## ---- Beitreten ----

@rpc("any_peer", "reliable")
func hello(version: int, name_shown: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not hosting:
		return
	if version != VERSION:
		refused.rpc_id(id, "Verschiedene Versionen. Beide einmal git pull.")
		return
	var mate := Mate.new()
	mate.id = id
	mate.name = name_shown.substr(0, 16)
	mate.color = COLORS[1 + mates.size() % 3]
	mates[id] = mate
	welcome.rpc_id(id)


@rpc("authority", "reliable")
func welcome() -> void:
	joined.emit()


@rpc("authority", "reliable")
func refused(why: String) -> void:
	failed.emit(why)


@rpc("any_peer", "reliable")
func ready_to_play() -> void:
	var mate: Mate = mates.get(multiplayer.get_remote_sender_id())
	if mate == null or mate.player != null or game == null:
		return
	var body := Player.new()
	body.demo = game
	game.add_child(body)
	body.set_physics_process(false)
	body.set_process_unhandled_input(false)
	body.capacity = 3
	body.position = game.player.home
	mate.goal = body.position
	mate.player = body
	game.say("%s ist da!" % mate.name, 4.0)


func _gone(id: int) -> void:
	if not mates.has(id):
		return
	var mate: Mate = mates[id]
	mates.erase(id)
	if mate.avatar != null:
		mate.avatar.queue_free()
	if mate.player != null and game != null:
		for item: Item in mate.player.hands.duplicate():
			mate.player.let_go(item)
			item.rest(false)
		game.purse += mate.purse
		mate.player.queue_free()
		game.say.call_deferred("%s ist weg." % mate.name, 4.0)


func playing() -> Array:
	var there := multiplayer.get_peers()
	return mates.values().filter(func(mate: Mate) -> bool: return mate.player != null and mate.id in there)


## ---- Was Mitspieler tun ----

func ask(what: StringName, value: Variant = null) -> void:
	act.rpc_id(1, what, value)


@rpc("any_peer", "reliable")
func act(what: StringName, value: Variant) -> void:
	var mate: Mate = mates.get(multiplayer.get_remote_sender_id())
	if not hosting or mate == null or mate.player == null:
		return
	game.act_as(mate, func() -> void: _do(mate, what, value))


func _do(mate: Mate, what: StringName, value: Variant) -> void:
	match what:
		&"ding":
			for item: Item in game.items:
				if item.no == value and not item.held and item.global_position.distance_to(mate.player.position) < 6.0:
					mate.player.grab(item)
					return
		&"griff":
			if not value is int or value < 0 or value >= Kit.usables.size():
				return
			var body: CollisionObject3D = Kit.usables[value]
			if body.global_position.distance_to(mate.player.position) > 7.0 or here(body) or mate.player.hint_of(body) == "":
				return
			(body.get_meta(&"use") as Callable).call(mate.player)
		&"werfen":
			mate.player.throw()
		&"taste":
			if mate.player.seat != null:
				game.on_seat_key(value)
		&"stellen":
			if value is Array and value[0] >= 0 and value[0] < game.cargo.size():
				var piece: Object = game.cargo[value[0]]
				if piece.owned and not piece.out and not piece.busy and not game.driving and game.fits(piece, value[1]):
					game.unpack(piece, value[1])
		&"schiene":
			game.coaster.plan(value)
			game.coaster.place()
		&"looping":
			game.coaster.looping()
		&"zurueck":
			game.coaster.undo()
		&"schubsen":
			game.shove()
		&"unfug":
			if value == &"burg":
				game.toys.did(value)


## Werkzeuge nimmt jeder bei sich in die Hand, erst das Ergebnis geht zum Gastgeber.
static func here(body: Object) -> bool:
	return body.has_meta(&"here") and (body.get_meta(&"here") as Callable).call()


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func take_me(at: Vector3, speed: Vector3, yaw: float, pitch: float) -> void:
	var mate: Mate = mates.get(multiplayer.get_remote_sender_id())
	if mate == null or mate.player == null:
		return
	mate.goal = at
	mate.yaw = yaw
	mate.pitch = pitch
	mate.player.rotation = Vector3(0, yaw, 0)
	mate.player.camera.rotation = Vector3(pitch, 0, 0)
	if mate.player.seat == null:
		mate.player.position = at
		mate.player.velocity = speed


## Wer am Steuer sitzt, sagt, wo das Ding ist.
@rpc("any_peer", "unreliable_ordered", "call_remote", 3)
func take_cart(which: int, place: Transform3D, speed: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not hosting or game == null or which < 0 or which >= game.toys.carts.size():
		return
	var cart: Cart = game.toys.carts[which]
	if game.toys.driver_of(cart) == id:
		cart.goal = place
		cart.speed = clampf(speed, -20.0, 20.0)


@rpc("authority", "reliable")
func cart_home(which: int) -> void:
	game.toys.carts[which].reset()


@rpc("authority", "reliable")
func shoved(push: Vector3) -> void:
	game.fling(game.player, push)


## Vom Gastgeber: Du sitzt nicht mehr.
@rpc("authority", "reliable")
func stood(push: Vector3, sits: int) -> void:
	_sits = maxi(_sits, sits)
	if game != null and game.player.seat != null:
		game.leave_seat_here(push)


## ---- Klänge, Funken, Meldungen ----

func _gate(kind: StringName, args: Array) -> bool:
	if hosting:
		if not (kind == &"ton" and args[1] < -16.0) and not playing().is_empty():
			tell(kind, args)
		return true
	return kind == &"ton" and not applying and args[0] in OWN_SOUNDS


func tell(kind: StringName, args: Array) -> void:
	for mate: Mate in playing():
		happened.rpc_id(mate.id, kind, args)


@rpc("authority", "reliable")
func happened(kind: StringName, args: Array) -> void:
	if game == null:
		return
	Kit.gate = Callable()
	match kind:
		&"ton":
			Kit.noise(game as Node, args[0], args[1], args[2], args[3] if args.size() > 3 else Vector3.INF)
		&"funken":
			Kit.pop(game as Node3D, args[0], args[1], args[2], args[3])
		&"sagen":
			game.hud.say(args[0], args[1])
		&"blase":
			if _folk.has(args[0]):
				(_folk[args[0]] as Folk).speak(args[1])
		&"sahne":
			game.hud.cream()
		&"geld":
			game.show_money(args[0], args[1])
	Kit.gate = _gate


## ---- Stand ----

func _physics_process(delta: float) -> void:
	if game == null:
		return
	_next -= delta
	var due := _next <= 0.0
	if due:
		_next = RATE
	if hosting:
		for mate: Mate in playing():
			mate.seat = mate.player.seat
			if mate.seat != null:
				mate.player.global_position = mate.seat.global_position
			for i in mate.player.hands.size():
				mate.player.hands[i].global_position = mate.player.position + mate.player.basis * Vector3(0.1, 1.0 + i * 0.22, -0.5)
			_show(mate, delta)
		if due and not playing().is_empty():
			_seq += 1
			var bytes := pack_state()
			var plain := _plain
			var things := pack_things()
			var toys := var_to_bytes(game.toys.write()) if game.place == 0 else PackedByteArray()
			var small := toys.compress(FileAccess.COMPRESSION_ZSTD) if not toys.is_empty() else toys
			largest = maxi(largest, maxi(things.size(), small.size()))
			for mate: Mate in playing():
				take_state.rpc_id(mate.id, bytes, plain)
				take_things.rpc_id(mate.id, things)
				if not small.is_empty():
					take_toys.rpc_id(mate.id, small, toys.size())
	else:
		for mate: Mate in mates.values():
			_show(mate, delta)
		_show_folk(delta)
		if due and multiplayer.get_unique_id() != 1 and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			var player: Player = game.player
			take_me.rpc_id(1, player.position, player.velocity, player.rotation.y, player._pitch)
			for i in game.toys.carts.size():
				var cart: Cart = game.toys.carts[i]
				if player.seat == cart.seats[0]:
					take_cart.rpc_id(1, i, cart.transform, cart.speed)


func _show(mate: Mate, delta: float) -> void:
	if mate.avatar == null:
		mate.avatar = Folk.new(mate.color, mate.hat)
		mate.avatar.scale = Vector3.ONE * 1.12
		game.add_child(mate.avatar)
		mate.avatar.position = mate.goal
		Kit.sign(mate.avatar, mate.name, Vector3(0, 2.35, 0), 0.24, mate.color, Vector3.ZERO, 1.5).billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var body := mate.avatar
	if body.hat != mate.hat:
		body.wear(mate.hat)
	if mate.seat != null:
		body.global_transform = Transform3D(mate.seat.global_basis.orthonormalized(), mate.seat.global_position)
		body.arms_up = not mate.seat in Kit.seats
		body.pose = &"spielt" if mate.seat.has_meta(&"musik") else &"sitzt"
		body.stride(delta, 0.0)
		return
	body.arms_up = false
	body.pose = &""
	var before := body.position
	body.position = body.position.lerp(mate.goal, 1.0 - exp(-14.0 * delta)) if body.position.distance_to(mate.goal) < 8.0 else mate.goal
	body.rotation = Vector3(0, lerp_angle(body.rotation.y, mate.yaw + PI, 1.0 - exp(-14.0 * delta)), 0)
	body.scale = Vector3.ONE * 1.12
	body.stride(delta, ((body.position - before) * Vector3(1, 0, 1)).length())


func pack_state() -> PackedByteArray:
	var plain := var_to_bytes(write())
	_plain = plain.size()
	var small := plain.compress(FileAccess.COMPRESSION_ZSTD)
	largest = maxi(largest, small.size())
	return small


func _seat_of(seat: Node3D) -> Vector2i:
	if seat != null:
		for i in game.rides.size():
			var which: int = game.rides[i].seats.find(seat)
			if which >= 0:
				return Vector2i(i, which)
		if seat in Kit.seats:
			return Vector2i(LOOSE, Kit.seats.find(seat))
	return Vector2i(-1, -1)


func _seat_at(which: Vector2i) -> Node3D:
	if which.x < 0:
		return null
	return Kit.seats[which.y] if which.x == LOOSE else game.rides[which.x].seats[which.y]


func write() -> Dictionary:
	var people := [[1, my_name, game.player.position, game.player.rotation.y, _seat_of(game.player.seat), 0, 0, COLORS[0], Fun.HATS.find(game.my_hat)]]
	for mate: Mate in playing():
		people.append([mate.id, mate.name, mate.goal, mate.yaw, _seat_of(mate.player.seat), mate.sits, mate.purse, mate.color, Fun.HATS.find(mate.hat)])
	var folk := StreamPeerBuffer.new()
	for guest: Folk in game.guests + ([game.officer] if game.officer != null else []):
		if not guest.data.has("no"):
			_ids += 1
			guest.data["no"] = _ids
		var seat := Vector2i(-1, -1)
		var ride: Object = guest.data.get("ride")
		if ride != null and guest in ride.riders:
			seat = _seat_of(guest.data["seat"])
		folk.put_u16(guest.data["no"] % 65536)
		for i in 3:
			folk.put_16(clampi(roundi(guest.position[i] * 200.0), -32768, 32767))
		for i in 3:
			folk.put_u8(int(fposmod(guest.rotation[i], TAU) / TAU * 255.0))
		for part: float in [guest.tint.h, guest.tint.s, guest.tint.v]:
			folk.put_u8(int(part * 255.0))
		folk.put_u8(Folk.HATS.find(guest.hat) + 16 * int(guest.arms_up) + 32 * int(guest == game.officer) + 64 * int(guest.messy()))
		folk.put_u8(Folk.POSES.find(guest.pose))
		folk.put_8(seat.x)
		folk.put_8(seat.y)
	var cargo := []
	for piece: Object in game.cargo:
		cargo.append([piece.owned, piece.up, piece.grade, piece.spot])
	var rides := []
	for ride: Object in game.rides:
		rides.append([ride.level, ride.box, ride.broken, ride.wired, ride.turn])
	return {"nr": _seq, "leute": people, "gaeste": folk.data_array, "wagen": cargo, "bahnen": rides,
		"muenzen": game.coins.map(func(coin: Dictionary) -> Vector3: return coin["node"].position),
		"dosen": game._cans.map(func(can: RigidBody3D) -> Transform3D: return can.global_transform) if game.cargo[1].out else [],
		"strecke": game.coaster.recipe, "zug": [game.coaster.head, game.coaster.speed, game.coaster.running],
		"walzen": game.wheel_texts.map(func(label: Label3D) -> String: return label.text),
		"werte": game.values(), "fahrt": [game.driving, game.travel, game.way], "ort": game.place, "tarnung": game.covered, "quatsch": game.fun}


@rpc("authority", "unreliable_ordered", "call_remote", 2)
func take_state(bytes: PackedByteArray, plain: int) -> void:
	if game == null or plain <= 0 or plain > 400000:
		return
	var state: Variant = bytes_to_var(bytes.decompress(plain, FileAccess.COMPRESSION_ZSTD))
	if state is Dictionary:
		applying = true
		read(state)
		applying = false
		got += 1


func read(state: Dictionary) -> void:
	game.follow(state)
	_read_people(state["leute"])
	_read_folk(state["gaeste"])


func _read_people(list: Array) -> void:
	var there := {}
	for entry: Array in list:
		var id: int = entry[0]
		var which: Vector2i = entry[4]
		var seat := _seat_at(which)
		if id == me():
			game.purse = entry[6]
			my_color = entry[7]
			game.my_hat = Fun.HATS[entry[8]]
			if seat != null and entry[5] > _sits:
				_sits = entry[5]
				game.sit_here(game.rides[which.x] if which.x != LOOSE else null, seat)
			continue
		there[id] = true
		if not mates.has(id):
			var fresh := Mate.new()
			fresh.id = id
			fresh.name = entry[1]
			fresh.color = entry[7]
			fresh.goal = entry[2]
			mates[id] = fresh
		var mate: Mate = mates[id]
		mate.goal = entry[2]
		mate.yaw = entry[3]
		mate.seat = seat
		mate.hat = Fun.HATS[entry[8]]
	for id: int in mates.keys():
		if not there.has(id):
			if mates[id].avatar != null:
				mates[id].avatar.queue_free()
			mates.erase(id)


## Je Besucher 18 Byte, damit ein Stand in ein Netzpaket passt.
func _read_folk(bytes: PackedByteArray) -> void:
	var list := StreamPeerBuffer.new()
	list.data_array = bytes
	var there := {}
	while list.get_position() + 18 <= list.get_size():
		var id := list.get_u16()
		var at := Vector3(list.get_16(), list.get_16(), list.get_16()) / 200.0
		var turn := Vector3(list.get_u8(), list.get_u8(), list.get_u8()) / 255.0 * TAU
		var color := Color.from_hsv(list.get_u8() / 255.0, list.get_u8() / 255.0, list.get_u8() / 255.0)
		var bits := list.get_u8()
		var pose := list.get_u8()
		var seat := Vector2i(list.get_8(), list.get_8())
		there[id] = true
		if not _folk.has(id):
			var guest: Folk = game.make_officer() if bits & 32 else Folk.new(color, Folk.HATS[mini(bits & 15, Folk.HATS.size() - 1)])
			if not bits & 32:
				game.add_child(guest)
				game.guests.append(guest)
				if game.fun.has(&"kopf"):
					guest.big_head(2.2)
			guest.position = at
			_folk[id] = guest
		_goals[id] = [at, turn, bits & 16 != 0, seat, Folk.POSES[mini(pose, Folk.POSES.size() - 1)]]
		_folk[id].splat(bits & 64 != 0)
	for id: int in _folk.keys():
		if not there.has(id):
			var guest: Folk = _folk[id]
			game.guests.erase(guest)
			if game.officer == guest:
				game.officer = null
			guest.queue_free()
			_folk.erase(id)
			_goals.erase(id)


func _show_folk(delta: float) -> void:
	for id: int in _folk:
		var guest: Folk = _folk[id]
		var goal: Array = _goals[id]
		guest.arms_up = goal[2]
		guest.pose = goal[4]
		if goal[3].x >= 0:
			var seat := _seat_at(goal[3])
			guest.global_transform = Transform3D(seat.global_basis.orthonormalized(), seat.global_position)
			guest.stride(delta, 0.0)
			continue
		var before := guest.position
		guest.position = guest.position.lerp(goal[0], 1.0 - exp(-12.0 * delta)) if guest.position.distance_to(goal[0]) < 6.0 else goal[0]
		var fit := 1.0 - exp(-14.0 * delta)
		for i in 3:
			guest.rotation[i] = lerp_angle(guest.rotation[i], goal[1][i], fit)
		guest.stride(delta, ((guest.position - before) * Vector3(1, 0, 1)).length())


## Alles Herumliegende, je Ding 14 Byte, in einem eigenen Paket.
func pack_things() -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	for item: Item in game.items:
		var holder := 0
		if item.held:
			holder = 1 if item in game.player.hands else 0
			for mate: Mate in playing():
				if item in mate.player.hands:
					holder = 2 + playing().find(mate)
		out.put_u16(item.no % 65536)
		out.put_u8(Fun.KINDS.find(item.kind))
		out.put_u8(holder)
		for i in 3:
			out.put_16(clampi(roundi(item.global_position[i] * 200.0), -32768, 32767))
		var turn := item.quaternion
		for part: float in [turn.x, turn.y, turn.z, turn.w]:
			out.put_8(roundi(part * 127.0))
	var ids := PackedInt32Array(playing().map(func(mate: Mate) -> int: return mate.id))
	var tail := StreamPeerBuffer.new()
	tail.put_u8(ids.size())
	for id in ids:
		tail.put_32(id)
	return tail.data_array + out.data_array


@rpc("authority", "unreliable_ordered", "call_remote", 4)
func take_things(bytes: PackedByteArray) -> void:
	if game == null:
		return
	applying = true
	_read_things(bytes)
	applying = false


@rpc("authority", "unreliable_ordered", "call_remote", 5)
func take_toys(bytes: PackedByteArray, plain: int) -> void:
	if game == null or plain <= 0 or plain > 100000:
		return
	var state: Variant = bytes_to_var(bytes.decompress(plain, FileAccess.COMPRESSION_ZSTD))
	if state is Array:
		applying = true
		game.toys.read(state)
		applying = false


func _read_things(bytes: PackedByteArray) -> void:
	var list := StreamPeerBuffer.new()
	list.data_array = bytes
	var ids := []
	for i in list.get_u8():
		ids.append(list.get_32())
	var there := {}
	var mine: Array[Item] = []
	while list.get_position() + 14 <= list.get_size():
		var no := list.get_u16()
		var kind := Fun.KINDS[mini(list.get_u8(), Fun.KINDS.size() - 1)]
		var holder := list.get_u8()
		var at := Vector3(list.get_16(), list.get_16(), list.get_16()) / 200.0
		var turn := Quaternion(list.get_8() / 127.0, list.get_8() / 127.0, list.get_8() / 127.0, list.get_8() / 127.0)
		there[no] = true
		var item: Item = _things.get(no)
		if item == null:
			item = game.make_item(kind)
			item.no = no
			game.add_item(item, at)
			item.freeze = true
			_things[no] = item
		item.held = holder != 0
		item.collision_layer = 0 if item.held else 2
		if holder >= 2 and holder - 2 < ids.size() and ids[holder - 2] == me():
			mine.append(item)
		else:
			item.global_position = item.global_position.lerp(at, 0.6) if item.global_position.distance_to(at) < 3.0 else at
			item.quaternion = turn.normalized() if turn.length() > 0.1 else Quaternion()
	for no: int in _things.keys():
		if not there.has(no):
			game.items.erase(_things[no])
			_things[no].queue_free()
			_things.erase(no)
	if game.player.hands != mine:
		game.player.hands = mine
