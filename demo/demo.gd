extends Control
## Demo scene: shows guard state and a moving box that stops when paused.

var _time := 0.0

@onready var _status: Label = $Status
@onready var _counter: Label = $Counter
@onready var _box: ColorRect = $Box


func _ready() -> void:
	# Keep the status lines updating while the tree is paused; the counter and
	# box below stop on their own so you can see the pause working.
	process_mode = Node.PROCESS_MODE_ALWAYS
	$CaptureButton.pressed.connect(WebPlayGuard.request_mouse_capture)
	$ReleaseButton.pressed.connect(WebPlayGuard.release_mouse_capture)


func _process(delta: float) -> void:
	if not get_tree().paused:
		_time += delta
	_counter.text = "Counter: %d" % int(_time)
	_box.position.x = 24.0 + (sin(_time * 2.0) * 0.5 + 0.5) * 400.0
	var master := AudioServer.get_bus_index("Master")
	_status.text = "\n".join([
		"is_web: %s" % WebPlayGuard.is_web(),
		"started: %s" % WebPlayGuard.is_started(),
		"tree paused: %s" % get_tree().paused,
		"mouse mode: %d" % Input.mouse_mode,
		"master muted: %s" % AudioServer.is_bus_mute(master),
	])
