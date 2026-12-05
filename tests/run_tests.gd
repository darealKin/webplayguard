extends SceneTree
## Run with: godot --headless --path . -s tests/run_tests.gd

const GUARD_SCRIPT := "res://addons/webplayguard/web_play_guard.gd"
const OVERLAY_SCRIPT := "res://addons/webplayguard/click_overlay.gd"

var _passed := 0
var _failed := 0
var _signal_log: Array = []


func _init() -> void:
	# Nodes only enter the tree once the main loop has started.
	await process_frame
	test_desktop_noop()
	test_pause_and_restore()
	test_keeps_game_pause()
	test_keeps_game_mute()
	test_respects_settings()
	test_idempotent()
	test_start_idempotent()
	test_pause_until_click()
	test_overlay_clicks()
	test_setting_defaults()
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(test_name: String, condition: bool) -> void:
	if condition:
		_passed += 1
		print("PASS ", test_name)
	else:
		_failed += 1
		print("FAIL ", test_name)


func _make_guard(web := true) -> Node:
	var guard: Node = load(GUARD_SCRIPT).new()
	guard.force_web = web
	return guard


func _dispose(guard: Node) -> void:
	paused = false
	AudioServer.set_bus_mute(0, false)
	if guard.get_parent() != null:
		root.remove_child(guard)
	guard.free()


func _with_setting(key: String, value: Variant, body: Callable) -> void:
	var full := "webplayguard/" + key
	var had := ProjectSettings.has_setting(full)
	var old: Variant = ProjectSettings.get_setting(full) if had else null
	ProjectSettings.set_setting(full, value)
	body.call()
	ProjectSettings.set_setting(full, old if had else null)


func test_desktop_noop() -> void:
	var guard := _make_guard(false)
	root.add_child(guard)
	guard.handle_visibility_changed(true)
	_check("desktop no-op pause", not paused)
	_check("desktop no-op mute", not AudioServer.is_bus_mute(0))
	_dispose(guard)


func test_pause_and_restore() -> void:
	var guard := _make_guard()
	root.add_child(guard)
	guard.start()
	_signal_log.clear()
	guard.pause_state_changed.connect(func(p: bool) -> void: _signal_log.append(p))
	guard.handle_visibility_changed(true)
	_check("hidden pauses and mutes", paused and AudioServer.is_bus_mute(0))
	guard.handle_visibility_changed(false)
	_check("visible restores", not paused and not AudioServer.is_bus_mute(0))
	_check("pause_state_changed true then false", _signal_log == [true, false])
	_dispose(guard)


func test_keeps_game_pause() -> void:
	var guard := _make_guard()
	root.add_child(guard)
	guard.start()
	paused = true
	guard.handle_visibility_changed(true)
	guard.handle_visibility_changed(false)
	_check("keeps game-owned pause", paused)
	_dispose(guard)


func test_keeps_game_mute() -> void:
	var guard := _make_guard()
	root.add_child(guard)
	guard.start()
	AudioServer.set_bus_mute(0, true)
	guard.handle_visibility_changed(true)
	guard.handle_visibility_changed(false)
	_check("keeps game-owned mute", AudioServer.is_bus_mute(0))
	_dispose(guard)


func test_respects_settings() -> void:
	var guard := _make_guard()
	root.add_child(guard)
	guard.start()
	_with_setting("focus/pause_on_blur", false, func() -> void:
		_with_setting("focus/mute_on_blur", false, func() -> void:
			guard.handle_visibility_changed(true)
			_check("settings off: no pause", not paused)
			_check("settings off: no mute", not AudioServer.is_bus_mute(0))
			guard.handle_visibility_changed(false)))
	_dispose(guard)


func test_idempotent() -> void:
	var guard := _make_guard()
	root.add_child(guard)
	guard.start()
	guard.handle_visibility_changed(true)
	guard.handle_visibility_changed(true)
	guard.handle_visibility_changed(false)
	_check("repeated hidden restores fully", not paused and not AudioServer.is_bus_mute(0))
	_dispose(guard)


func test_start_idempotent() -> void:
	var guard := _make_guard()
	root.add_child(guard)
	var count := [0]
	guard.started.connect(func() -> void: count[0] += 1)
	guard.start()
	guard.start()
	_check("start idempotent", guard.is_started() and count[0] == 1)
	_dispose(guard)


func test_pause_until_click() -> void:
	var guard := _make_guard()
	root.add_child(guard)
	_check("overlay pauses tree", paused and not guard.is_started())
	guard.handle_visibility_changed(true)
	_check("blur ignored while overlay pending", not AudioServer.is_bus_mute(0))
	guard.start()
	_check("start unpauses", not paused and guard.is_started())
	_dispose(guard)


func test_overlay_clicks() -> void:
	var overlay: Node = load(OVERLAY_SCRIPT).new()
	root.add_child(overlay)
	var count := [0]
	overlay.clicked.connect(func() -> void: count[0] += 1)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	overlay._input(event)
	overlay._input(event)
	_check("overlay emits clicked once", count[0] == 1)
	root.remove_child(overlay)
	overlay.free()


func test_setting_defaults() -> void:
	var defaults := {
		"click_to_play/enabled": true,
		"click_to_play/text": "Click to play",
		"click_to_play/pause_until_click": true,
		"click_to_play/fullscreen_on_click": false,
		"click_to_play/capture_mouse_on_click": false,
		"focus/pause_on_blur": true,
		"focus/mute_on_blur": true,
		"desktop/show_overlay": false,
	}
	var guard := _make_guard()
	var ok := true
	for key: String in defaults:
		ok = ok and guard._setting(key, defaults[key]) == defaults[key]
	_check("setting defaults when keys absent", ok)
	guard.free()
