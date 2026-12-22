class_name WindowStates
extends Node
## Fensterzustände und ihre Drosselung. Betrifft nur die Darstellung, nie die Simulation.

signal changed(state: State)

enum State { LARGE, SMALL, MINIMIZED }

const NAMES: Dictionary[State, String] = {
	State.LARGE: "gross",
	State.SMALL: "klein",
	State.MINIMIZED: "minimiert",
}
const MAX_FPS: Dictionary[State, int] = {State.LARGE: 60, State.SMALL: 15, State.MINIMIZED: 4}
const PHYSICS_TICKS: Dictionary[State, int] = {State.LARGE: 60, State.SMALL: 15, State.MINIMIZED: 1}
const SMALL_SIZE := Vector2i(480, 270)
const SMALL_MARGIN := 24
const DRAG_FPS := 60  ## nur solange das kleine Fenster gezogen wird

var state := State.LARGE
var always_on_top := true  ## gilt nur für das kleine Fenster

var _small := false
var _small_position := Vector2i.MIN
var _large_rect: Rect2i
var _large_maximized := false
var _drag_offset := Vector2i.ZERO
var _dragging := false

@onready var _window := get_window()


func start(initial: State) -> void:
	if initial == State.SMALL:
		toggle_small()
	elif initial == State.MINIMIZED:
		minimize()
	_apply(initial)


func toggle_small() -> void:
	if state == State.MINIMIZED:
		return
	_dragging = false
	if _small:
		_leave_small()
	else:
		_enter_small()
	_apply(State.SMALL if _small else State.LARGE)


func toggle_always_on_top() -> void:
	always_on_top = not always_on_top
	_window.always_on_top = _small and always_on_top


func minimize() -> void:
	_dragging = false
	_window.mode = Window.MODE_MINIMIZED


func _process(_delta: float) -> void:
	# Minimieren und Zurückholen läuft meist über die Taskleiste, dafür gibt es kein Signal.
	var minimized := _window.mode == Window.MODE_MINIMIZED and DisplayServer.get_name() != "headless"
	if minimized != (state == State.MINIMIZED):
		_apply(State.MINIMIZED if minimized else (State.SMALL if _small else State.LARGE))
	if _dragging:
		_drag()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB:
				toggle_small()
			KEY_T:
				toggle_always_on_top()
			KEY_M:
				minimize()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _small:
		_dragging = true
		_drag_offset = DisplayServer.mouse_get_position() - _window.position
		Engine.max_fps = DRAG_FPS


func _drag() -> void:
	if DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT:
		_window.position = DisplayServer.mouse_get_position() - _drag_offset
	else:
		_dragging = false
		Engine.max_fps = MAX_FPS[state]


func _enter_small() -> void:
	_large_maximized = _window.mode == Window.MODE_MAXIMIZED
	_window.mode = Window.MODE_WINDOWED
	_large_rect = Rect2i(_window.position, _window.size)
	if _small_position == Vector2i.MIN:
		var area := DisplayServer.screen_get_usable_rect(_window.current_screen)
		_small_position = area.end - SMALL_SIZE - Vector2i.ONE * SMALL_MARGIN
	_small = true
	_window.borderless = true
	_window.size = SMALL_SIZE
	_window.position = _small_position
	_window.always_on_top = always_on_top


func _leave_small() -> void:
	_small_position = _window.position
	_small = false
	_window.always_on_top = false
	_window.borderless = false
	_window.size = _large_rect.size
	_window.position = _large_rect.position
	if _large_maximized:
		_window.mode = Window.MODE_MAXIMIZED


func _apply(new_state: State) -> void:
	state = new_state
	Engine.max_fps = MAX_FPS[state]
	Engine.physics_ticks_per_second = PHYSICS_TICKS[state]
	RenderingServer.render_loop_enabled = state != State.MINIMIZED
	changed.emit(state)
