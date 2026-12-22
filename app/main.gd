extends Node3D
## Verbindet Uhr, Simulation, Ansichten und Fensterzustand.

var simulation := ModuleRegistry.create_simulation()

var _views: Array[ModuleView] = []
var _options: LaunchOptions
var _start_usec := 0
var _physics_ticks := 0

@onready var window_states: WindowStates = $WindowStates


func _ready() -> void:
	_options = LaunchOptions.parse(OS.get_cmdline_user_args())
	_views = ModuleRegistry.create_views(simulation)
	for view in _views:
		add_child(view)
	print("renderer=%s treiber=%s grafik=%s" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name(),
	])
	window_states.changed.connect(_on_state_changed)
	window_states.start(_options.state)
	_start_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	simulation.advance_to(Time.get_ticks_usec() - _start_usec)
	if window_states.state != WindowStates.State.MINIMIZED:
		for view in _views:
			view.refresh()
	var seconds := simulation.now_usec / 1_000_000.0
	if _options.screenshot != "" and seconds >= LaunchOptions.SCREENSHOT_SECONDS:
		_save_screenshot(_options.screenshot)
		_options.screenshot = ""
	if _options.duration > 0.0 and seconds >= _options.duration:
		_print_summary(seconds)
		get_tree().quit()


func _physics_process(_delta: float) -> void:
	_physics_ticks += 1


func _on_state_changed(state: WindowStates.State) -> void:
	print("zustand=%s fenster=%s" % [WindowStates.NAMES[state], get_window().size])


func _save_screenshot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Screenshot fehlgeschlagen: %s" % error_string(error))


func _print_summary(seconds: float) -> void:
	print("ende sekunden=%.1f durchlaeufe=%d bilder=%d physik=%d strecke=%.3f" % [
		seconds, Engine.get_process_frames(), Engine.get_frames_drawn(), _physics_ticks,
		(simulation.get_module(&"train") as TrainSim).distance,
	])
