class_name Demo
extends Node3D
## Gemeinsames für alle Demos: Geld, Dinge, Aufgaben, Anzeige, Pause.

var title := ""
var currency := "Geld"
var unit := "%d €"
var accent := Color(1.0, 0.7, 0.2)
var player := Player.new()
var factory := Factory.new()
var items: Array[Item] = []
var build_list: Array[StringName] = []
var money := 0
var earned := 0
var steps: Array[Array] = []  ## Text oder Funktion, dazu Bedingung
var step := 0
var paused := false
var clock := 0.0
var done := false
var hud := Hud.new()
var quality: Quality


func _ready() -> void:
	factory.demo = self
	player.demo = self
	add_child(factory)
	add_child(player)
	Kit.usables.clear()
	Kit.seats.clear()
	setup()
	player.position = player.home
	hud.demo = self
	if DisplayServer.get_name() != "headless":
		quality = Quality.new()
		add_child(quality)
	add_child(hud)
	pause(false)
	say("WASD laufen, E greifen, Rechtsklick werfen", 4.0)


func setup() -> void:
	pass


func tick(_delta: float) -> void:
	pass


## Zusätzliche Zeile oben, etwa Bestellungen.
func status() -> String:
	return ""


## Tasten, während die Figur irgendwo mitfährt.
func on_seat_key(_code: Key) -> void:
	pass


## Taste F: Wer oder was steht vor einem?
func shove() -> void:
	pass


func on_fall() -> void:
	player.position = player.home
	player.velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if frozen():
		return
	clock += delta
	factory.advance(delta)
	tick(delta)
	for item: Item in items.duplicate():
		if not item.held and not item.wild and item.global_position.y < -8.0:
			drop(item)
	if step < steps.size() and steps[step][1].call():
		step += 1
		Kit.noise(self, "ding", -4.0)
		if step == steps.size():
			done = true
			on_done()


func on_done() -> void:
	pass


func goal() -> String:
	if step >= steps.size():
		return "Geschafft! Spiel ruhig weiter, Esc führt zur Auswahl."
	var text: Variant = steps[step][0]
	return text.call() if text is Callable else text


## ---- Geld und Dinge ----

func earn(amount: int, at := Vector3.INF) -> void:
	money += amount
	earned += amount
	show_money(amount, at)


func show_money(amount: int, at: Vector3) -> void:
	if at != Vector3.INF:
		var label := Kit.sign(self, "+" + unit % amount, at, 0.22, accent)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		var tween := label.create_tween()
		tween.tween_property(label, "position:y", at.y + 0.9, 0.9)
		tween.parallel().tween_property(label, "modulate:a", 0.0, 0.9)
		tween.tween_callback(label.queue_free)


func spend(amount: int) -> void:
	money -= amount


func add_item(item: Item, at: Vector3) -> Item:
	add_child(item)
	item.global_position = at
	items.append(item)
	return item


func drop(item: Item) -> void:
	items.erase(item)
	if item.held:
		player.let_go(item)
	item.queue_free()


## Diese Sitze gibt es gleich nicht mehr.
func clear_seats(seats: Array[Node3D]) -> void:
	if player.seat in seats:
		player.stand()


func say(text: String, seconds := 3.0) -> void:
	hud.say(text, seconds)


## Im Coop erledigt der Gastgeber, was die Welt verändert. true heißt: schon weitergegeben.
func elsewhere(_what: StringName, _target: Variant = null) -> bool:
	return false


func frozen() -> bool:
	return paused


func pause(on: bool) -> void:
	paused = on
	get_tree().paused = on
	hud.show_pause(on)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func leave() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://auswahl.tscn")


func again() -> void:
	get_tree().paused = false
	var fresh: Demo = (get_script() as GDScript).new()
	get_parent().add_child(fresh)
	queue_free()
