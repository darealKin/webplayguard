extends CanvasLayer
## Full-screen "click to play" overlay. Emits [signal clicked] from inside the
## first real input event so the browser counts it as a user gesture.

signal clicked

var _done := false


func _init() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color(0.0, 0.0, 0.0, 0.85)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var label := Label.new()
	label.text = ProjectSettings.get_setting("webplayguard/click_to_play/text", "Click to play")
	label.add_theme_font_size_override("font_size", 32)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.add_child(label)


func _input(event: InputEvent) -> void:
	if _done:
		return
	var is_gesture := false
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		is_gesture = event.pressed
	elif event is InputEventKey:
		is_gesture = event.pressed and not event.echo
	if not is_gesture:
		return
	_done = true
	get_viewport().set_input_as_handled()
	clicked.emit()
	queue_free()
