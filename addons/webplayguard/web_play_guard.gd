extends Node
## Makes a web export start and pause correctly in the browser.
##
## Shows a click-to-play overlay so audio, fullscreen and pointer lock get a
## user gesture, and pauses/mutes the game when the tab or iframe loses focus.
## The overlay and the pause/mute handling are no-ops outside the web unless
## [member force_web] is set. The mouse capture helpers work on every platform.

## Emitted once the player has clicked through (or immediately without overlay).
signal started
## Emitted when WebPlayGuard pauses or unpauses the tree because of focus loss.
signal pause_state_changed(is_paused: bool)

const _OVERLAY_SCRIPT := preload("res://addons/webplayguard/click_overlay.gd")

## Treat the platform as web even on desktop. Used by tests; never touches JavaScriptBridge.
var force_web := false

var _started := false
var _overlay: Node
var _paused_for_click := false
var _hidden := false
var _paused_by_blur := false
var _muted_by_blur := false
var _capture_wanted := false

var _document: JavaScriptObject
var _window: JavaScriptObject
var _js_callback: JavaScriptObject


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if OS.has_feature("web"):
		_connect_browser_events()
		get_window().focus_entered.connect(_on_window_focus_changed.bind(false))
		get_window().focus_exited.connect(_on_window_focus_changed.bind(true))

	var show_overlay: bool = _setting("click_to_play/enabled", true) \
			and (is_web() or _setting("desktop/show_overlay", false))
	if not show_overlay:
		start.call_deferred()
		return
	_overlay = _OVERLAY_SCRIPT.new()
	_overlay.clicked.connect(start)
	add_child(_overlay)
	if _setting("click_to_play/pause_until_click", true):
		get_tree().paused = true
		_paused_for_click = true


## Returns true once the player has started the game.
func is_started() -> bool:
	return _started


## Returns true on a web export, or when [member force_web] is set.
func is_web() -> bool:
	return force_web or OS.has_feature("web")


## Marks the game as started, closes the overlay and applies the click settings.
## Fullscreen and immediate mouse capture only apply when called from the overlay
## click; without an overlay, capture happens on the player's next click.
## Safe to call more than once.
func start() -> void:
	if _started:
		return
	_started = true
	# Fullscreen and immediate capture only work inside a real click, so they
	# only happen when this call comes from the overlay.
	var from_click := is_instance_valid(_overlay)
	if from_click:
		_overlay.queue_free()
	_overlay = null
	if _paused_for_click:
		_paused_for_click = false
		get_tree().paused = false
	if from_click and _setting("click_to_play/fullscreen_on_click", false):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	if _setting("click_to_play/capture_mouse_on_click", false):
		request_mouse_capture()
		if from_click:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	started.emit()


## Wants the mouse captured. The capture itself happens on the next mouse
## button press, because browsers only allow pointer lock inside a gesture.
func request_mouse_capture() -> void:
	_capture_wanted = true


## Stops wanting mouse capture and shows the cursor again.
func release_mouse_capture() -> void:
	_capture_wanted = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Pauses and mutes (or restores) the game when the page is hidden or unfocused.
## Only undoes what this node did itself.
func handle_visibility_changed(hidden: bool) -> void:
	if not is_web() or is_instance_valid(_overlay) or hidden == _hidden:
		return
	_hidden = hidden
	var bus := AudioServer.get_bus_index("Master")
	if hidden:
		if _setting("focus/pause_on_blur", true) and not get_tree().paused:
			get_tree().paused = true
			_paused_by_blur = true
			pause_state_changed.emit(true)
		if _setting("focus/mute_on_blur", true) and not AudioServer.is_bus_mute(bus):
			AudioServer.set_bus_mute(bus, true)
			_muted_by_blur = true
	else:
		if _paused_by_blur:
			_paused_by_blur = false
			get_tree().paused = false
			pause_state_changed.emit(false)
		if _muted_by_blur:
			_muted_by_blur = false
			AudioServer.set_bus_mute(bus, false)


func _input(event: InputEvent) -> void:
	if _started and _capture_wanted and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _connect_browser_events() -> void:
	_document = JavaScriptBridge.get_interface("document")
	_window = JavaScriptBridge.get_interface("window")
	_js_callback = JavaScriptBridge.create_callback(_on_browser_event)
	_document.addEventListener("visibilitychange", _js_callback)
	_window.addEventListener("blur", _js_callback)
	_window.addEventListener("focus", _js_callback)


func _on_browser_event(_args: Array) -> void:
	handle_visibility_changed(bool(_document.hidden) or not bool(_document.hasFocus()))


func _on_window_focus_changed(hidden: bool) -> void:
	handle_visibility_changed(hidden)


func _setting(key: String, default: Variant) -> Variant:
	return ProjectSettings.get_setting("webplayguard/" + key, default)
