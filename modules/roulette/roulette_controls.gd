class_name RouletteControls
extends RefCounted
## Die gezeichneten Teile der Roulette-Tafel: Filz, Rundkurs und die letzten Zahlen.

const HISTORY := 9


static func paint_of(number: int) -> Color:
	return Color(0.13, 0.32, 0.17) if number == 0 else Color(0.55, 0.13, 0.07) if number % 2 == 1 else Color(0.09, 0.075, 0.07)


## Der Filz: 0, die Zahlen 1 bis 18, Drittel und einfache Felder. Links setzt, rechts nimmt weg.
class Board:
	extends Control
	signal clicked(field: int, amount: int)
	const CELL := Vector2(56, 34)
	const ZERO := 42.0
	const SIDE := 94.0
	var _areas: Array[Rect2] = []
	var _bets: Dictionary[int, int] = {}
	var _sector := 0
	var _winner := -1
	var _hover := -1

	func _init() -> void:
		_areas.resize(RouletteGame.FIELDS)
		_areas[0] = Rect2(0, 0, ZERO, CELL.y * 3)
		for number in range(1, 19):
			_areas[number] = Rect2(ZERO + CELL.x * ((number - 1) / 3), CELL.y * (2 - (number - 1) % 3), CELL.x, CELL.y)
		for i in 3:
			_areas[RouletteGame.FIRST + i] = Rect2(ZERO + CELL.x * 2 * i, CELL.y * 3, CELL.x * 2, CELL.y)
		var side := ZERO + CELL.x * 6 + 8
		var around: Array[int] = [RouletteGame.RED, RouletteGame.BLACK, RouletteGame.LOW, RouletteGame.HIGH]
		for i in 4:
			_areas[around[i]] = Rect2(side + SIDE * (i % 2), CELL.y * 2 * (i / 2), SIDE, CELL.y * 2)
		custom_minimum_size = Vector2(side + SIDE * 2, CELL.y * 4)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_exited.connect(func() -> void:
			_hover = -1
			queue_redraw())

	func show_bets(bets: Dictionary[int, int], sector: int, winner: int) -> void:
		if bets == _bets and sector == _sector and winner == _winner:
			return
		_bets = bets.duplicate()
		_sector = sector
		_winner = winner
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouse:
			var field := -1
			for i in _areas.size():
				if _areas[i].has_point(event.position):
					field = i
			if field != _hover:
				_hover = field
				queue_redraw()
			if field >= 0 and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				clicked.emit(field, 1 if event.button_index == MOUSE_BUTTON_LEFT else -1)
				accept_event()

	func _draw() -> void:
		for field in _areas.size():
			var area := _areas[field].grow(-1.5)
			var fill := Color(0.1, 0.13, 0.1)
			if field <= 18:
				fill = RouletteControls.paint_of(field)
			elif field in [RouletteGame.RED, RouletteGame.BLACK]:
				fill = RouletteControls.paint_of(1 if field == RouletteGame.RED else 2)
			var hot := field <= 18 and RouletteGame.in_sector(RouletteGame.WHEEL.find(field), _sector)
			var won := _winner >= 0 and RouletteGame.covers(field, _winner)
			if won:
				fill = fill.lerp(Hud.GOLD, 0.55)
			elif field == _hover:
				fill = fill.lightened(0.14)
			draw_rect(area, fill)
			draw_rect(area.grow(-1), Hud.GLOW if hot else Hud.EDGE, false, 3.0 if hot else 1.0)
		for field in _areas.size():  # Schrift am Stück, das spart Zeichenaufrufe
			var area := _areas[field]
			if field in range(1, 19) and _bets.has(field):
				area.size.x -= 24.0  # Platz für den Chip
			Hud.write(self, RouletteGame.NAMES.get(field, str(field)), area, 19 if field <= 18 else 18)
		for field in _bets:
			_draw_chip(Vector2(_areas[field].end.x - 14, _areas[field].position.y + 17), _bets[field])

	func _draw_chip(at: Vector2, count: int) -> void:
		draw_circle(at + Vector2(1, 2), 12.5, Color(0, 0, 0, 0.5))
		draw_circle(at, 12.0, Hud.GOLD)
		for i in 6:
			draw_arc(at, 10.0, TAU * i / 6.0, TAU * (i + 0.5) / 6.0, 4, Hud.RED, 4.0)
		draw_circle(at, 7.5, Hud.SHADE)
		Hud.write(self, str(count), Rect2(at - Vector2(12, 12), Vector2(24, 24)), 14, Hud.GOLD)


## Der Rundkurs von oben: wo der Waggon ist und wo er sein wird, wenn die Kugel fällt.
class Track:
	extends Control
	const SIZE := Vector2(214, 126)
	const STEPS := 72
	var _now := Vector2.ZERO
	var _fall := Vector2.ZERO
	var _driving := false
	var _lean := 0.0

	func _init() -> void:
		custom_minimum_size = SIZE
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_way(now: Vector2, fall: Vector2, driving: bool, lean: float) -> void:
		if now.is_equal_approx(_now) and fall.is_equal_approx(_fall) and driving == _driving:
			return
		_now = now
		_fall = fall
		_driving = driving
		_lean = lean
		queue_redraw()

	func _spot(point: Vector2) -> Vector2:
		return SIZE / 2.0 + (point - TrackPath.MIDDLE) * 3.4

	func _draw() -> void:
		for i in STEPS:
			var from := TrackPath.LENGTH * i / STEPS
			var here := TrackPath.point_at(from)
			var curve := TrackPath.is_curve(from)
			draw_line(_spot(here), _spot(TrackPath.point_at(from + TrackPath.LENGTH / STEPS)), Hud.GLOW if curve else Hud.EDGE, 6.0 if curve else 4.0)
		if _driving:
			var at := _spot(_fall)
			draw_circle(at, 9.0, Hud.SHADE)
			draw_arc(at, 9.0, 0, TAU, 20, Hud.GOLD if _lean > 0.5 else Hud.DIM, 2.5)
			draw_circle(at, 3.5, Hud.CREAM)
		draw_circle(_spot(_now), 7.0, Hud.SHADE)
		draw_circle(_spot(_now), 5.5, Hud.CREAM)
		if _driving:
			Hud.write(self, "hier fällt sie", Rect2(Vector2(8, SIZE.y / 2 - 1), Vector2(SIZE.x, 20)), 16, Hud.DIM)
			draw_arc(Vector2(SIZE.x / 2 - 53, SIZE.y / 2 + 9), 6.0, 0, TAU, 16, Hud.DIM, 2.0)
		else:
			Hud.write(self, "Zug steht", Rect2(Vector2(0, SIZE.y / 2 - 1), Vector2(SIZE.x, 20)), 16, Hud.DIM)


## Die letzten Zahlen, neueste links.
class LastNumbers:
	extends Control
	var _numbers: Array[int] = []

	func _init() -> void:
		custom_minimum_size = Vector2(HISTORY * 30, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func push(number: int) -> void:
		_numbers.push_front(number)
		if _numbers.size() > HISTORY:
			_numbers.pop_back()
		queue_redraw()

	func replace(number: int) -> void:
		_numbers[0] = number
		queue_redraw()

	func _draw() -> void:
		for i in _numbers.size():
			var area := Rect2(i * 30, 2, 27, 27)
			draw_rect(area, RouletteControls.paint_of(_numbers[i]))
			draw_rect(area, Hud.GOLD if i == 0 else Hud.EDGE, false, 2.0 if i == 0 else 1.0)
			Hud.write(self, str(_numbers[i]), area, 16, Hud.CREAM if i == 0 else Hud.DIM)
