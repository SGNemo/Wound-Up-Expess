class_name Mold
## Gussform: sammelt Klötze, Rohre und Kugeln nach Material und gießt daraus wenige Meshes.
## Alles Feste gehört hier hinein, sonst kostet jede Latte einen eigenen Zeichenaufruf.

var base := Transform3D()  ## gilt für alles, was danach kommt
var parent: Node3D

var _tools: Dictionary[Material, SurfaceTool] = {}
static var _balls: Dictionary[int, SphereMesh] = {}
static var _tubes: Dictionary[Vector2, CylinderMesh] = {}


func _init(where: Node3D) -> void:
	parent = where


func at(spot: Vector3, turn := 0.0) -> Mold:
	base = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), spot)
	return self


func add(mesh: Mesh, place: Transform3D, material: Material) -> void:
	if not _tools.has(material):
		_tools[material] = SurfaceTool.new()
		_tools[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in mesh.get_surface_count():
		_tools[material].append_from(mesh, i, base * place)


static func _turned(turn: Vector3) -> Basis:
	return Basis.from_euler(turn * PI / 180.0)


func box(size: Vector3, spot: Vector3, material: Material, turn := Vector3.ZERO) -> void:
	add(Kit.box_mesh(size), Transform3D(_turned(turn), spot), material)


func tube(radius: float, height: float, spot: Vector3, material: Material, turn := Vector3.ZERO, top := -1.0, sides := 12) -> void:
	var share := 1.0 if top < 0.0 else snappedf(top / radius, 0.01)
	var key := Vector2(share, sides)
	if not _tubes.has(key):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = 1.0
		mesh.top_radius = share
		mesh.height = 1.0
		mesh.radial_segments = sides
		mesh.rings = 1
		_tubes[key] = mesh
	add(_tubes[key], Transform3D(_turned(turn) * Basis.from_scale(Vector3(radius, height, radius)), spot), material)


func ball(radius: float, spot: Vector3, material: Material, squash := Vector3.ONE, detail := 12) -> void:
	add(sphere(detail), Transform3D(Basis.from_scale(squash * radius), spot), material)


static func sphere(detail: int) -> SphereMesh:
	if not _balls.has(detail):
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = detail
		mesh.rings = detail / 2
		_balls[detail] = mesh
	return _balls[detail]


## Stab von Punkt zu Punkt.
func rod(from: Vector3, to: Vector3, radius: float, material: Material, sides := 6) -> void:
	var gap := to - from
	if gap.length() < 0.001:
		return
	var up := gap.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
	var key := Vector2(1.0, sides)
	if not _tubes.has(key):
		tube(0.0001, 0.0001, from, material, Vector3.ZERO, -1.0, sides)
	add(_tubes[key], Transform3D(Basis(side * radius, gap, side.cross(up) * radius), (from + to) / 2.0), material)


## Fläche aus Punkten im Kreis, von beiden Seiten zu sehen, wenn das Material es zulässt.
func sheet(points: PackedVector3Array, material: Material) -> void:
	if not _tools.has(material):
		_tools[material] = SurfaceTool.new()
		_tools[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var normal := -(points[1] - points[0]).cross(points[2] - points[0]).normalized()
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(normal)
	var index := PackedInt32Array()
	for i in range(1, points.size() - 1):
		index.append_array([0, i, i + 1])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tools[material].append_from(mesh, 0, base)


## Glied mit runden Enden, unten dick, oben dünn (oder umgekehrt).
func limb(from: Vector3, to: Vector3, first: float, second: float, material: Material, sides := 10) -> void:
	ball(first, from, material, Vector3.ONE, sides)
	ball(second, to, material, Vector3.ONE, sides)
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
	var turned := Basis(side, up, side.cross(up))
	var rows: Array[PackedVector3Array] = []
	for end in 2:
		var row := PackedVector3Array()
		for i in sides + 1:
			var angle := -i * TAU / sides
			row.append((from if end == 0 else to) + turned * Vector3(sin(angle), 0, cos(angle)) * (first if end == 0 else second))
		rows.append(row)
	surface(rows, material)


## Fläche aus Punktreihen. Außen ist, wo Reihe kreuz Spalte hinzeigt. hard: jede Reihe hat ihre eigene Kante.
func surface(rows: Array[PackedVector3Array], material: Material, hard := false, flip := false) -> void:
	var spots := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	var wide := rows[0].size()
	for i in rows.size() - 1:
		for end in 2:
			var here := i + end
			var low := i if hard else maxi(here - 1, 0)
			var high := i + 1 if hard else mini(here + 1, rows.size() - 1)
			for k in wide:
				var left := maxi(k - 1, 0)
				var right := mini(k + 1, wide - 1)
				var across := rows[here][right] - rows[here][left]
				if across.length_squared() < 0.000001:
					across = rows[low if here == high else high][right] - rows[low if here == high else high][left]
				if rows[here][0].is_equal_approx(rows[here][wide - 1]) and (k == 0 or k == wide - 1):  # geschlossener Ring
					across = rows[here][1] - rows[here][wide - 2]
				var normal := (rows[high][k] - rows[low][k]).cross(across).normalized()
				spots.append(rows[here][k])
				normals.append(-normal if flip else normal)
		var first := i * wide * 2
		for k in wide - 1:
			var a := first + k
			var b := first + wide + k
			index.append_array([a, b, a + 1, a + 1, b, b + 1] if flip else [a, a + 1, b, a + 1, b + 1, b])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	add(mesh, Transform3D(), material)


## Gedrehtes Teil: Umriss (Radius, Höhe) von unten nach oben zeigt nach außen, von oben nach unten nach innen.
func lathe(outline: Array[Vector2], spot: Vector3, material: Material, sides := 16, hard := true, turn := Vector3.ZERO, from := 0.0, to := TAU) -> void:
	var turned := _turned(turn)
	var rows: Array[PackedVector3Array] = []
	for point in outline:
		var row := PackedVector3Array()
		for i in sides + 1:
			var angle := -(from + (to - from) * i / sides)
			row.append(spot + turned * Vector3(sin(angle) * point.x, point.y, cos(angle) * point.x))
		rows.append(row)
	surface(rows, material, hard)


## Zeltdach aus Stoffbahnen mit Zacken am Rand.
func canopy(far: float, low: float, high: float, stripes: int, cloths: Array, belly := 1.4, skirt := 0.32, spot := Vector3.ZERO) -> void:
	for i in stripes:
		var a := (i - 0.5) * TAU / stripes
		var b := (i + 0.5) * TAU / stripes
		var cloth: Material = cloths[i % cloths.size()]
		var rows: Array[PackedVector3Array] = []
		for step in 6:
			var share := step / 5.0
			var out := far * (1.0 - share) + 0.03
			var tall := lerpf(low, high, pow(share, belly))
			rows.append(PackedVector3Array([spot + Vector3(sin(b) * out, tall, cos(b) * out), spot + Vector3(sin(a) * out, tall, cos(a) * out)]))
		surface(rows, cloth, true)
		if skirt > 0.0:
			var points := PackedVector3Array()
			var left := spot + Vector3(sin(a) * far, low, cos(a) * far)
			var right := spot + Vector3(sin(b) * far, low, cos(b) * far)
			points.append(right)
			points.append(left)
			for k in 7:
				var share := k / 6.0
				points.append(left.lerp(right, share) - Vector3(0, skirt * (0.55 + 0.45 * sin(share * PI)), 0))
			sheet(points, cloth)


## Vordach aus Stoffbahnen: hinten hoch, vorn tief, mit Zacken.
func awning(wide: float, back: Vector3, front: Vector3, stripes: int, cloths: Array, skirt := 0.28) -> void:
	var each := wide / stripes
	for i in stripes:
		var left := -wide / 2.0 + i * each
		var cloth: Material = cloths[i % cloths.size()]
		var rows: Array[PackedVector3Array] = []
		for step in 4:
			var share := step / 3.0
			var here := front.lerp(back, share) - Vector3(0, sin(share * PI) * 0.09, 0)
			rows.append(PackedVector3Array([here + Vector3(left + each, 0, 0), here + Vector3(left, 0, 0)]))
		surface(rows, cloth, true)
		var points := PackedVector3Array([front + Vector3(left + each, 0, 0), front + Vector3(left, 0, 0)])
		for k in 6:
			var share := k / 5.0
			points.append(front + Vector3(left + each * share, -skirt * (0.5 + 0.5 * sin(share * PI)), 0))
		sheet(points, cloth)


## Durchhängende Leine mit Birnen. sag in Metern.
func bulbs(from: Vector3, to: Vector3, cable: Material, glow: Material, sag := 1.0, gap := 0.9, size := 0.075) -> void:
	var count := maxi(2, int(from.distance_to(to) / gap))
	var last := from
	for i in range(1, count + 1):
		var share := float(i) / count
		var spot := from.lerp(to, share) - Vector3(0, sin(share * PI) * sag, 0)
		rod(last, spot, 0.018, cable, 4)
		if i < count:
			ball(size, spot - Vector3(0, size * 1.4, 0), glow, Vector3(1, 1.25, 1), 8)
		last = spot


## Wimpelkette.
func flags(from: Vector3, to: Vector3, cable: Material, cloths: Array[Material], sag := 0.7) -> void:
	var count := maxi(3, int(from.distance_to(to) / 0.42))
	var last := from
	for i in range(1, count + 1):
		var share := float(i) / count
		var spot := from.lerp(to, share) - Vector3(0, sin(share * PI) * sag, 0)
		rod(last, spot, 0.012, cable, 4)
		sheet(PackedVector3Array([last.lerp(spot, 0.1), last.lerp(spot, 0.9), last.lerp(spot, 0.5) - Vector3(0, 0.38, 0)]), cloths[i % cloths.size()])
		last = spot


func done(shadow := true) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for material in _tools:
		var node := MeshInstance3D.new()
		node.mesh = _tools[material].commit()
		node.material_override = material
		if not shadow:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
		out.append(node)
	_tools.clear()
	return out


## Fasst alle unbewegten Meshes je Knoten zusammen. Was sich einzeln bewegt, trägt die Gruppe „einzeln“.
static func bake(node: Node) -> void:
	for child in node.get_children():
		bake(child)
	var loose: Array[MeshInstance3D] = []
	for child in node.get_children():
		var piece := child as MeshInstance3D
		if piece != null and piece.get_child_count() == 0 and piece.visible and piece.get_script() == null and not piece.is_in_group(&"einzeln") and piece.material_override != null and piece.mesh != null:
			loose.append(piece)
	if loose.size() < 3 or not node is Node3D:
		return
	var mold := Mold.new(node as Node3D)
	for piece in loose:
		mold.add(piece.mesh, piece.transform, piece.material_override)
		piece.queue_free()
	mold.done()


## Gießt alle Teile eines Knotens zu einem einzigen Mesh, die Farbe steckt in den Eckpunkten. Für alles, wovon es viele gibt.
static func tint(node: Node3D) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for child in node.get_children():
		var piece := child as MeshInstance3D
		if piece == null:
			continue
		var look := piece.material_override as StandardMaterial3D
		for surface in piece.mesh.get_surface_count():
			var arrays := piece.mesh.surface_get_arrays(surface)
			var first := points.size()
			var place := piece.transform
			points.append_array(place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			var straight := place.basis.inverse().transposed()
			for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
				normals.append((straight * normal).normalized())
				colors.append(look.albedo_color)
			for corner: int in arrays[Mesh.ARRAY_INDEX]:
				index.append(first + corner)
		piece.free()
	if points.is_empty():
		return
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	Kit.show(node, mesh, Vector3.ZERO, Kit.colored())
