class_name Factory
extends Node3D
## Raster aus Bändern und Maschinen, je Feld ein Meter. Dinge auf Bändern bleiben echte Körper.

const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const TOP := 0.5  ## Höhe der Bänder über dem Boden
const SPEED := 1.9

class Piece extends Node3D:
	var kind: StringName
	var cell: Vector2i
	var way := 0
	var fixed := false
	var data := {}
	var body: StaticBody3D

	func ahead() -> Vector2i:
		return cell + WAYS[way]

	func forward() -> Vector3:
		return Vector3(WAYS[way].x, 0, WAYS[way].y)

var demo: Demo
var kinds: Dictionary[StringName, Dictionary] = {}  ## title, cost, make(piece), takes(piece, item), tick(piece, delta), hint(piece), use(piece)
var cells: Dictionary[Vector2i, Piece] = {}
var allowed: Callable
var stopped := false

static var _stripes: ShaderMaterial


func add_kind(kind: StringName, title: String, cost: int, make: Callable, more := {}) -> void:
	kinds[kind] = {"title": title, "cost": cost, "make": make}.merged(more)


func add_belt(cost: int, color := Color(0.16, 0.17, 0.2)) -> void:
	add_kind(&"band", "Band", cost, func(piece: Piece) -> void:
		Kit.box(piece, Vector3(1.0, 0.12, 0.86), Vector3(0, TOP - 0.07, 0), Kit.paint(color, 0.5, 0.4))
		Kit.box(piece, Vector3(0.12, TOP - 0.1, 0.12), Vector3(0, TOP / 2.0 - 0.06, 0.3), Kit.paint(color, 0.5, 0.5))
		Kit.box(piece, Vector3(0.12, TOP - 0.1, 0.12), Vector3(0, TOP / 2.0 - 0.06, -0.3), Kit.paint(color, 0.5, 0.5))
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.0, 0.72)
		Kit.show(piece, plane, Vector3(0, TOP + 0.002, 0), stripes()))


static func stripes() -> ShaderMaterial:
	if _stripes == null:
		var shader := Shader.new()
		shader.code = """shader_type spatial;
void fragment() {
	float x = UV.x * 2.0 - TIME * 1.9 * 2.0 + abs(UV.y - 0.5) * 1.2;
	float line = smoothstep(0.30, 0.36, abs(fract(x) - 0.5));
	ALBEDO = mix(vec3(0.05, 0.05, 0.06), vec3(0.8, 0.42, 0.07), line * 0.8);
	EMISSION = vec3(1.0, 0.5, 0.08) * line * 0.08;
	ROUGHNESS = 0.7;
}"""
		_stripes = ShaderMaterial.new()
		_stripes.shader = shader
	return _stripes


func cell_at(spot: Vector3) -> Vector2i:
	return Vector2i(roundi(spot.x - global_position.x), roundi(spot.z - global_position.z))


func spot_of(cell: Vector2i, height := 0.0) -> Vector3:
	return global_position + Vector3(cell.x, height, cell.y)


func may_build(cell: Vector2i) -> bool:
	return not cells.has(cell) and (not allowed.is_valid() or allowed.call(cell))


func place(kind: StringName, cell: Vector2i, way: int, fixed := false) -> Piece:
	var piece := _raise(kind, cell, way)
	piece.fixed = fixed
	var tall: float = kinds[kind].get("tall", TOP)
	piece.body = Kit.solid(piece, Vector3(1.0, tall, 1.0) if kind == &"band" else Vector3(0.98, tall, 0.98), Vector3(0, tall / 2.0, 0))
	piece.body.set_meta(&"piece", piece)
	if kinds[kind].has("use"):
		Kit.usable(piece.body, kinds[kind]["hint"].bind(piece), func(_player: Player) -> void: kinds[kind]["use"].call(piece))
	cells[cell] = piece
	return piece


func _raise(kind: StringName, cell: Vector2i, way: int) -> Piece:
	var piece := Piece.new()
	piece.kind = kind
	piece.cell = cell
	piece.way = way
	piece.position = Vector3(cell.x, 0, cell.y)
	piece.rotation.y = -way * PI / 2.0
	add_child(piece)
	kinds[kind]["make"].call(piece)
	return piece


func ghost(kind: StringName) -> Piece:
	var piece := _raise(kind, Vector2i.ZERO, 0)
	piece.set_process(false)
	for part: Node in piece.find_children("*", "", true, false):
		if part is Light3D:
			part.visible = false
		if part is CollisionObject3D:
			part.queue_free()
	return piece


func remove(piece: Piece) -> void:
	cells.erase(piece.cell)
	piece.queue_free()


func count(kind: StringName) -> int:
	var sum := 0
	for cell in cells:
		if cells[cell].kind == kind:
			sum += 1
	return sum


## Legt eine Maschine etwas vor sich ab.
func give(piece: Piece, item: Item, way := -1) -> void:
	var side := WAYS[piece.way if way < 0 else way % 4]
	item.global_position = piece.global_position + Vector3(side.x, 0, side.y) * 0.72 + Vector3(0, TOP + item.size + 0.06, 0)
	item.linear_velocity = Vector3(side.x, 0.3, side.y)


func is_free(piece: Piece, way := -1) -> bool:
	var side := WAYS[piece.way if way < 0 else way % 4]
	var spot := piece.global_position + Vector3(side.x, 0, side.y) * 0.72 + Vector3(0, TOP + 0.3, 0)
	for item in demo.items:
		if not item.held and item.global_position.distance_to(spot) < 0.55:
			return false
	return true


func offer(cell: Vector2i, item: Item) -> bool:
	var piece: Piece = cells.get(cell)
	if piece == null or not kinds[piece.kind].has("takes"):
		return false
	return kinds[piece.kind]["takes"].call(piece, item)


func advance(delta: float) -> void:
	var there: Dictionary[Vector2i, Array] = {}
	for item in demo.items:
		if item.held or item.wild or item.freeze:
			continue
		var cell := cell_at(item.global_position)
		if not there.has(cell):
			there[cell] = []
		there[cell].append(item)
	for cell in there:
		var piece: Piece = cells.get(cell)
		for item: Item in there[cell].duplicate():
			if piece == null or piece.kind != &"band":
				# Geworfenes, das eine Maschine trifft
				if item.linear_velocity.length() > 1.0 or piece != null:
					for side: Vector2i in [Vector2i.ZERO, WAYS[0], WAYS[1], WAYS[2], WAYS[3]]:
						if cells.has(cell + side) and cells[cell + side].kind != &"band" and item.global_position.distance_to(cells[cell + side].global_position + Vector3(0, 0.7, 0)) < 0.95:
							if offer(cell + side, item):
								break
				continue
			if stopped:
				continue
			var height := item.global_position.y - global_position.y
			if height < TOP - 0.05 or height > TOP + item.size + 0.35:
				continue
			var forward := piece.forward()
			var off := item.global_position - piece.global_position
			off.y = 0.0
			var along := off.dot(forward)
			var speed := SPEED
			if along > 0.02 and cells.has(piece.ahead()) and cells[piece.ahead()].kind != &"band":
				if offer(piece.ahead(), item):
					continue
				if along > 0.44 - item.size:
					speed = 0.0
			for near: Vector2i in [cell, piece.ahead()]:
				for other: Item in there.get(near, []):
					if other == item or not is_instance_valid(other):
						continue
					var gap := other.global_position - item.global_position
					var front := gap.dot(forward)
					if front > 0.0 and front < item.size + other.size + 0.08 and absf(gap.dot(forward.cross(Vector3.UP))) < 0.3 and absf(gap.y) < 0.4:
						speed = 0.0
			var side := off - forward * along
			item.linear_velocity = forward * speed - side * 6.0 + Vector3(0, minf(item.linear_velocity.y, 0.5), 0)
			item.angular_velocity *= 0.8
			item.sleeping = false
	if stopped:
		return
	for cell: Vector2i in cells.keys():
		var piece: Piece = cells.get(cell)
		if piece != null and kinds[piece.kind].has("tick"):
			kinds[piece.kind]["tick"].call(piece, delta)
