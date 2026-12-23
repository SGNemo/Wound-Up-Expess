extends SceneTree
## Lässt eine Mannschaft vom Rechner Schräglage fahren und schreibt je Etappe eine Zeile. Zum Einstellen der Zahlen:
##   godot --headless --fixed-fps 60 --script res://tools/schraeglage_bots.gd -- --leute=3 --start=1

const World := preload("res://schraeglage/world.gd")
const Actor := preload("res://schraeglage/actor.gd")
const Bot := preload("res://schraeglage/crew_bot.gd")

var _world: Node3D
var _said := {}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var people := 3
	var start := 1
	for word in OS.get_cmdline_user_args():
		match word.get_slice("=", 0):
			"--leute": people = word.get_slice("=", 1).to_int()
			"--start": start = word.get_slice("=", 1).to_int()
	_world = World.new()
	root.add_child(_world)
	_world.happened.connect(_note)
	var crew: Array[Actor] = []
	for i in people:
		var mate := Actor.new()
		mate.id = i + 1
		mate.look = i
		mate.bot = Bot.new(_world)
		crew.append(mate)
	_world.begin(crew, start)
	var leg := 1
	for step in 60 * 60 * 25:
		await physics_frame
		var before: int = _world.till
		_world.advance(1.0 / 60.0)
		if _world.game != World.Game.RIDE and leg > 0:
			print("leute=%d start=%d etappe=%d kasse=%d rate=%d wuerfe=%d/%d weg=%d diebe=%d gefallen=%d glas=%d bedient=%d %s" % [people, start, leg, maxi(before, _world.till), _world.rate(), _world.wins, _world.throws, _world.lost, _world.foxes, _world.fallen, _world.broken, _world.served, _said])
			leg = -leg
			_said.clear()
		if _world.game == World.Game.OVER:
			break
		if _world.game == World.Game.RIDE and leg < 0:
			leg = -leg + 1
			if leg > 9:
				break
	quit()


func _note(event: Array) -> void:
	if event[0] == &"say":
		var word: String = (event[1] as String).get_slice(" ", 0)
		if word in ["Da", "Gerettet!", "Abgerutscht!", "Umgeschubst!", "Raus", "Der", "Feuer", "Niete.", "Prost!", "Er"]:
			_said[word] = _said.get(word, 0) + 1
