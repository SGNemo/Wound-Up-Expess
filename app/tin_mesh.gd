class_name TinMesh
extends RefCounted
## Fügt viele kleine Teile zu einem Mesh mit einem einzigen Zeichenaufruf zusammen.
## Farbe, Sorte und Rostneigung stecken in den Eckpunkten, den Rest macht Patina.

## Reihenfolge wie in patina.gdshaderinc.
enum Finish { LACQUER, METAL, WOOD, CLOTH, LEATHER, VELVET, GLOW, PLAIN, PLANKS }
## Wie ein Blech befestigt ist, siehe patina.gdshaderinc.
enum Joint { NONE, RIVETS_LEVEL, RIVETS, RIVETS_SIDES, RIVETS_DOUBLE, WELD }

const RUSTS: Array[float] = [0.5, 0.36, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

## Gilt für alle folgenden Teile, siehe with_rust.
var _rust := -1.0
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _kinds := PackedVector2Array()
var _indices := PackedInt32Array()
var _tangents := PackedFloat32Array()
var _plates := PackedFloat32Array()  ## Lage auf dem Blech und seine halbe Größe
var _joints := PackedFloat32Array()
var _joint := Joint.NONE
var _rivet := 0.014
static var _blank := PackedFloat32Array([1.0, 0.0, 0.0, 1.0])  ## Tangenten für Teile ohne Blechlage
var _parts := 0
var _standing := -1.0  ## ab 0 fest vorgegeben, sonst aus der Lage


## Anteil der Fläche, der bei voller Abnutzung rostet; -1 = üblich für die Sorte.
func with_rust(share: float) -> TinMesh:
	_rust = share
	return self


## Naht für alle folgenden Bleche. radius ist der einer Niete oder die Länge einer Schweißschuppe.
func with_joint(joint: Joint, radius := 0.014) -> TinMesh:
	_joint = joint
	_rivet = radius
	return self


func box(size: Vector3, color: Color, position: Vector3, rotation := Vector3.ZERO, finish := Finish.LACQUER) -> TinMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var tangents := PackedVector3Array()
	var plates := PackedVector4Array()
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var up := Vector3.UP if axis != 1 else Vector3.BACK
			var right := up.cross(out)
			var half := Vector2(absf(right.dot(size)), absf(up.dot(size))) / 2.0
			# Holz läuft immer längs.
			if finish in [Finish.WOOD, Finish.PLANKS] and half.y > half.x:
				var swap := right
				right = up
				up = -swap
				half = Vector2(half.y, half.x)
			var first := points.size()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				points.append(out * absf(out.dot(size)) / 2.0 + right * corner.x * half.x + up * corner.y * half.y)
				normals.append(out)
				tangents.append(right)
				plates.append(Vector4(corner.x * half.x, corner.y * half.y, half.x, half.y))
			for k: int in [0, 2, 1, 0, 3, 2]:
				indices.append(first + k)
	return _append(points, normals, indices, _place(position, rotation, Vector3.ONE), color, finish, tangents, plates)


func cylinder(bottom: float, top: float, height: float, color: Color, position: Vector3, rotation := Vector3.ZERO, finish := Finish.LACQUER, segments := 20) -> TinMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return add(mesh, color, position, rotation, Vector3.ONE, finish)


func sphere(radius: float, color: Color, position: Vector3, stretch := Vector3.ONE, rotation := Vector3.ZERO, finish := Finish.LACQUER, segments := 20) -> TinMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = segments / 2
	return add(mesh, color, position, rotation, stretch, finish)


func ring(inner: float, outer: float, color: Color, position: Vector3, rotation := Vector3.ZERO, finish := Finish.METAL, segments := 20) -> TinMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = segments
	mesh.ring_segments = 8
	return add(mesh, color, position, rotation, Vector3.ONE, finish)


func add(mesh: PrimitiveMesh, color: Color, position: Vector3, rotation: Vector3, stretch: Vector3, finish: Finish) -> TinMesh:
	var arrays := mesh.get_mesh_arrays()
	return _append(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX],
		_place(position, rotation, stretch), color, finish)


## Zylindermantel mit Blechlage: u läuft um den Umfang, v nach oben. Deckel aus add.
func barrel(radius: float, length: float, color: Color, position: Vector3, rotation := Vector3.ZERO, finish := Finish.LACQUER, segments := 32, sheets := 1) -> TinMesh:
	for sheet in sheets:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		var tangents := PackedVector3Array()
		var plates := PackedVector4Array()
		var steps := maxi(2, segments / sheets)
		var arc := TAU / sheets
		var half := Vector2(arc * radius, length) / 2.0
		for i in steps + 1:
			var share := float(i) / steps
			var angle := (sheet + share) * arc
			var out := Vector3(cos(angle), 0, -sin(angle))
			for side: float in [-1.0, 1.0]:
				points.append(out * radius + Vector3(0, side * half.y, 0))
				normals.append(out)
				tangents.append(Vector3(-sin(angle), 0, -cos(angle)))
				plates.append(Vector4((share * 2.0 - 1.0) * half.x, side * half.y, half.x, half.y))
			if i < steps:
				for k: int in [0, 3, 1, 0, 2, 3]:
					indices.append(i * 2 + k)
		_append(points, normals, indices, _place(position, rotation, Vector3.ONE), color, finish, tangents, plates)
	return self


## Liegendes gewölbtes Blech entlang Z, von Winkel zu Winkel (Grad, 0 = +X, 90 = oben).
## v läuft zum höheren Rand hin, damit Rost nach unten läuft. wave wellt es wie Wellblech.
func curved(radius: Vector2, length: float, from: float, to: float, color: Color, position: Vector3, finish := Finish.LACQUER, segments := 12, wave := 0.0, waves := 20, rotation := Vector3.ZERO) -> TinMesh:
	if sin(deg_to_rad(to)) < sin(deg_to_rad(from)):
		var swap := from
		from = to
		to = swap
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var tangents := PackedVector3Array()
	var plates := PackedVector4Array()
	var long := waves * 8 if wave > 0.0 else 1
	var half := Vector2(length, absf(deg_to_rad(to - from)) * (radius.x + radius.y) / 2.0) / 2.0
	for i in segments + 1:
		var angle := deg_to_rad(lerpf(from, to, float(i) / segments))
		var out := Vector3(cos(angle) / radius.x, sin(angle) / radius.y, 0).normalized()
		var way := Vector3(-sin(angle) * radius.x, cos(angle) * radius.y, 0).normalized() * signf(to - from)
		var right := way.cross(out)
		for k in long + 1:
			var share := float(k) / long * 2.0 - 1.0
			var phase := (share + 1.0) / 2.0 * waves * TAU
			var lift := wave * sin(phase)
			var slope := wave * cos(phase) * waves * TAU / length if wave > 0.0 else 0.0
			points.append(Vector3(cos(angle) * radius.x, sin(angle) * radius.y, 0) + out * lift + right * share * half.x)
			normals.append((out - right * slope).normalized())
			tangents.append((right + out * slope).normalized())
			plates.append(Vector4(share * half.x, (float(i) / segments * 2.0 - 1.0) * half.y, half.x, half.y))
	for i in segments:
		for k in long:
			var a := i * (long + 1) + k
			for j: int in [0, 1, long + 2, 0, long + 2, long + 1]:
				indices.append(a + j)
	_standing = 1.0
	_append(points, normals, indices, _place(position, rotation, Vector3.ONE), color, finish, tangents, plates)
	_standing = -1.0
	return self


## Kesselschuss: rechts und links je ein Blech, die sich oben und unten treffen.
func drum(radius: float, length: float, color: Color, position: Vector3, finish := Finish.LACQUER, segments := 16) -> TinMesh:
	curved(Vector2.ONE * radius, length, -90, 90, color, position, finish, segments)
	return curved(Vector2.ONE * radius, length, 270, 90, color, position, finish, segments)


## Runde Scheibe oder Ring mit Rand, Blick nach -Z.
func disc(radius: float, thick: float, color: Color, position: Vector3, finish := Finish.LACQUER, segments := 28) -> TinMesh:
	return cylinder(radius, radius, thick, color, position, Vector3(90, 0, 0), finish, segments)


## Schweißraupe von a nach b.
func weld(a: Vector3, b: Vector3, radius := 0.012) -> TinMesh:
	var was := _joint
	var size := _rivet
	with_joint(Joint.WELD, radius * 1.3)
	var way := b - a
	var basis := Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.9 else Vector3.RIGHT)
	var turn := basis.get_euler() * (180.0 / PI)
	curved(Vector2.ONE * radius, way.length(), 0, 90, Color(0.4, 0.36, 0.33), (a + b) / 2.0, Finish.METAL, 3, 0.0, 1, turn)
	curved(Vector2.ONE * radius, way.length(), 180, 90, Color(0.4, 0.36, 0.33), (a + b) / 2.0, Finish.METAL, 3, 0.0, 1, turn)
	return with_joint(was, size)


## Aufgesetzter Flicken an einer Seitenwand (side = ±1), genietet oder geschweißt.
func patch(at: Vector3, size: Vector2, side: float, color: Color, tilt := 0.0, welded := false) -> TinMesh:
	var was := _joint
	var radius := _rivet
	with_joint(Joint.NONE if welded else Joint.RIVETS, radius)
	box(Vector3(0.014, size.y, size.x), color, at, Vector3(tilt, 0, 0))
	with_joint(was, radius)
	if welded:
		var turn := Basis.from_euler(Vector3(deg_to_rad(tilt), 0, 0))
		var c: Array[Vector3] = []
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			c.append(at + turn * Vector3(side * 0.004, k.y * size.y / 2.0, k.x * size.x / 2.0))
		for k in 4:
			weld(c[k], c[(k + 1) % 4], 0.013)
	return self


## Rohr durch mehrere Punkte mit runden Ecken.
func pipe(points: Array[Vector3], radius: float, color: Color, finish := Finish.LACQUER) -> TinMesh:
	for i in points.size() - 1:
		var way := points[i + 1] - points[i]
		var up := Vector3.UP if absf(way.normalized().y) < 0.9 else Vector3.RIGHT
		var turn := (Basis.looking_at(way, up) * Basis(Vector3.RIGHT, PI / 2.0)).get_euler() * (180.0 / PI)
		barrel(radius, way.length(), color, (points[i] + points[i + 1]) / 2.0, turn, finish, 10)
		if i > 0:
			sphere(radius * 1.02, color, points[i], Vector3.ONE, Vector3.ZERO, finish, 10)
	return self


## Dünner Draht: wenige Kanten, keine runden Ecken.
func wire(points: Array[Vector3], radius: float, color: Color) -> TinMesh:
	for i in points.size() - 1:
		var way := points[i + 1] - points[i]
		var turn := (Basis.looking_at(way) * Basis(Vector3.RIGHT, PI / 2.0)).get_euler() * (180.0 / PI)
		barrel(radius, way.length(), color, (points[i] + points[i + 1]) / 2.0, turn, Finish.METAL, 4)
	return self


## Schlauch durch eine Reihe von Ringen, jeder [Mitte: Vector3, Breite, Tiefe]. folds legt
## unten Falten wie bei einem Mantel, dents verbeult die Fläche. Nahe der Ringe gerundet.
func tube(rings: Array, color: Color, finish: Finish, folds := 0.0, dents := 0.0, position := Vector3.ZERO, rotation := Vector3.ZERO, segments := 18) -> TinMesh:
	if dents > 0.0:
		rings = _refine(rings)
	var points := PackedVector3Array()
	var last := rings.size() - 1
	for r in rings.size():
		var ring: Array = rings[r]
		var middle: Vector3 = ring[0]
		var ahead: Vector3 = ((rings[mini(r + 1, last)][0] as Vector3) - (rings[maxi(r - 1, 0)][0] as Vector3)).normalized()
		var right := Vector3.RIGHT if absf(ahead.x) < 0.9 else Vector3.FORWARD
		var front := right.cross(ahead).normalized()
		right = ahead.cross(front).normalized()
		for i in segments + 1:
			var angle := TAU * i / segments
			var swell := 1.0 + folds * (1.0 - float(r) / last) * (sin(angle * 6.0 + 1.0) * 0.6 + sin(angle * 4.0) * 0.4)
			if dents > 0.0:
				swell += dents * _dent(cos(angle), (middle.y + middle.z) * 6.0 + rings.size(), sin(angle))
			points.append(middle + right * cos(angle) * ring[1] * swell + front * sin(angle) * ring[2] * swell)
	return _grid(points, segments + 1, _place(position, rotation, Vector3.ONE), color, finish)


## Gewölbte Blechschale vor +Z, zum Beispiel eine Maske: rows = [Höhe, halbe Breite, Tiefe].
func shell(rows: Array, color: Color, finish: Finish, position := Vector3.ZERO, rotation := Vector3.ZERO, span := 100.0, segments := 14) -> TinMesh:
	var points := PackedVector3Array()
	for row: Array in rows:
		for i in segments + 1:
			var angle := deg_to_rad(lerpf(span, -span, float(i) / segments))
			var swell := 1.0 + 0.06 * _dent(sin(angle), row[0] * 9.0, cos(angle))
			points.append(Vector3(sin(angle) * row[1] * swell, row[0], cos(angle) * row[2] * swell))
	return _grid(points, segments + 1, _place(position, rotation, Vector3.ONE), color, finish)


## Flaches Blechstück mit Umriss gegen den Uhrzeigersinn, zum Beispiel ein Ohr.
func plate(outline: Array[Vector2], depth: float, color: Color, position: Vector3, rotation := Vector3.ZERO, finish := Finish.LACQUER) -> TinMesh:
	var shape := PackedVector2Array(outline)
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var fill := Geometry2D.triangulate_polygon(shape)
	for side: float in [1.0, -1.0]:
		var first := points.size()
		for point in shape:
			points.append(Vector3(point.x, point.y, side * depth / 2.0))
			normals.append(Vector3(0, 0, side))
		for i in range(0, fill.size(), 3):
			for k: int in [0, 1, 2]:
				indices.append(first + fill[i + k])
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var out := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		var first := points.size()
		for corner: Vector3 in [Vector3(a.x, a.y, depth / 2.0), Vector3(b.x, b.y, depth / 2.0), Vector3(b.x, b.y, -depth / 2.0), Vector3(a.x, a.y, -depth / 2.0)]:
			points.append(corner)
			normals.append(out)
		for k: int in [0, 1, 2, 0, 2, 3]:
			indices.append(first + k)
	return _append(points, normals, indices, _place(position, rotation, Vector3.ONE), color, finish)


## Zweites TinMesh einfügen, zum Beispiel eine Maske auf einen Kopf.
func merge(other: TinMesh, position: Vector3, rotation := Vector3.ZERO) -> TinMesh:
	var place := _place(position, rotation, Vector3.ONE)
	var first := _vertices.size()
	_vertices.append_array(place * other._vertices)
	_normals.append_array(Transform3D(place.basis, Vector3.ZERO) * other._normals)
	_colors.append_array(other._colors)
	_plates.append_array(other._plates)
	_joints.append_array(other._joints)
	for i in range(0, other._tangents.size(), 4):
		var along := place.basis * Vector3(other._tangents[i], other._tangents[i + 1], other._tangents[i + 2])
		_tangents.append_array([along.x, along.y, along.z, other._tangents[i + 3]])
	_kinds.append_array(other._kinds)
	for index in other._indices:
		_indices.append(first + index)
	return self


## Fertiges Modell aus app/props einfügen. Farben und Sorten bringt es mit.
func prop(model: Mesh, position: Vector3, rotation := Vector3.ZERO, size := 1.0, tint := Color.WHITE) -> TinMesh:
	var place := _place(position, rotation, Vector3.ONE * size)
	for surface in model.get_surface_count():
		var arrays := model.surface_get_arrays(surface)
		var first := _vertices.size()
		_vertices.append_array(place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		_normals.append_array(Transform3D(Basis.from_euler(rotation * (PI / 180.0)), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		for color: Color in arrays[Mesh.ARRAY_COLOR]:
			_colors.append(color * tint)
		_kinds.append_array(arrays[Mesh.ARRAY_TEX_UV])
		_fill_plain()
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			_indices.append(first + index)
	return self


## Alle Eckpunkte bisher, für Gelenke (Figures.Rig).
func vertices() -> PackedVector3Array:
	return _vertices


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _kinds
	arrays[Mesh.ARRAY_INDEX] = _indices
	arrays[Mesh.ARRAY_TANGENT] = _tangents
	arrays[Mesh.ARRAY_CUSTOM0] = _plates
	arrays[Mesh.ARRAY_CUSTOM1] = _joints
	var result := ArrayMesh.new()
	var format := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	return result


func build(parent: Node3D, position := Vector3.ZERO, turn := 0.0, use := Patina.Use.INSIDE) -> MeshInstance3D:
	return place_mesh(parent, mesh(), position, turn, use)


## Stellt ein fertiges Mesh auf, auch eines aus app/props.
static func place_mesh(parent: Node3D, ready_mesh: Mesh, position := Vector3.ZERO, turn := 0.0, use := Patina.Use.INSIDE, size := 1.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = ready_mesh
	instance.material_override = Patina.material(use)
	instance.position = position
	instance.rotation_degrees.y = turn
	instance.scale = Vector3.ONE * size
	if use == Patina.Use.INSIDE:
		instance.layers = Patina.INSIDE_LAYER
	parent.add_child(instance)
	return instance


static func _place(position: Vector3, rotation: Vector3, stretch: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(rotation * (PI / 180.0)).scaled_local(stretch), position)


func _append(points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, place: Transform3D, color: Color, finish: Finish, tangents := PackedVector3Array(), plates := PackedVector4Array()) -> TinMesh:
	var first := _vertices.size()
	_wind(points, normals, indices)
	_vertices.append_array(place * points)
	var count := points.size()
	# Am Stück rechnen: Bei gedrehten Teilen ohne Streckung reicht die Drehung selbst.
	if place.basis.is_equal_approx(place.basis.orthonormalized()):
		_normals.append_array(Transform3D(place.basis, Vector3.ZERO) * normals)
	else:
		var turned := place.basis.inverse().transposed()
		for normal in normals:
			_normals.append((turned * normal).normalized())
	for index in indices:
		_indices.append(first + index)
	var tints := PackedColorArray()
	tints.resize(count)
	tints.fill(color)
	_colors.append_array(tints)
	var sorts := PackedVector2Array()
	sorts.resize(count)
	sorts.fill(Vector2(finish, RUSTS[finish] if _rust < 0.0 else _rust))
	_kinds.append_array(sorts)
	_parts += 1
	if plates.is_empty():
		_fill_plain()
		return self
	for i in points.size():
		var along := (place.basis * tangents[i]).normalized()
		var up := (place.basis * normals[i].cross(tangents[i])).normalized()
		var plate := plates[i]
		_tangents.append_array([along.x, along.y, along.z, 1.0])
		_plates.append_array([plate.x, plate.y, plate.z, plate.w])
		_joints.append_array([_joint, _rivet, fposmod(_parts * 0.618 + place.origin.x * 1.7 + place.origin.z * 2.3, 97.0), _standing if _standing >= 0.0 else (1.0 if up.y > 0.6 else 0.0)])
	return self


## Teile ohne Blechlage bekommen Platzhalter.
func _fill_plain() -> void:
	var missing := _vertices.size() * 4 - _tangents.size()
	while _blank.size() < missing:
		_blank.append_array(_blank)
	_tangents.append_array(_blank.slice(0, missing))
	_plates.resize(_vertices.size() * 4)
	_joints.resize(_vertices.size() * 4)


## Dreht Dreiecke um, die nach innen zeigen, damit Rückseiten nicht gezeichnet werden müssen.
static func _wind(points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> void:
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var faces := (points[indices[i + 1]] - a).cross(points[indices[i + 2]] - a)
		if faces.dot(normals[indices[i]] + normals[indices[i + 1]] + normals[indices[i + 2]]) > 0.0:
			var swap := indices[i + 1]
			indices[i + 1] = indices[i + 2]
			indices[i + 2] = swap


## Punkte in Reihen zu einer Fläche mit weichen Normalen. Die Naht liegt doppelt.
func _grid(points: PackedVector3Array, columns: int, place: Transform3D, color: Color, finish: Finish) -> TinMesh:
	var indices := PackedInt32Array()
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for r in points.size() / columns - 1:
		for i in columns - 1:
			var a := r * columns + i
			var corners: Array[int] = [a, a + 1, a + columns + 1, a, a + columns + 1, a + columns]
			for k: int in [0, 3]:
				var normal := (points[corners[k + 2]] - points[corners[k]]).cross(points[corners[k + 1]] - points[corners[k]])
				for j in 3:
					normals[corners[k + j]] += normal
					indices.append(corners[k + j])
	for r in points.size() / columns:
		var from := r * columns
		var to := from + columns - 1
		if points[from].is_equal_approx(points[to]):
			normals[from] += normals[to]
			normals[to] = normals[from]
	for i in normals.size():
		normals[i] = normals[i].normalized()
	return _append(points, normals, indices, place, color, finish)


static func _refine(rings: Array) -> Array:
	var result := []
	for q in rings.size() - 1:
		var steps := 3
		for f in steps:
			var w := float(f) / steps
			var made := [(rings[q][0] as Vector3).lerp(rings[q + 1][0], w)]
			for side: int in [1, 2]:
				made.append(cubic_interpolate(rings[q][side], rings[q + 1][side], rings[maxi(q - 1, 0)][side], rings[mini(q + 2, rings.size() - 1)][side], w))
			result.append(made)
	result.append(rings[-1])
	return result


## Beulen aus ein paar Schwingungen, immer gleich und ohne Zufall.
static func _dent(x: float, y: float, z: float) -> float:
	return (sin(x * 3.1 + y * 1.9) + sin(z * 2.7 - y * 2.3 + 1.7) + sin((x + z) * 4.3 + y * 3.1 + 0.6) * 0.7) / 2.7
