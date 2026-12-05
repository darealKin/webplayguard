@tool
extends EditorPlugin

const AUTOLOAD_NAME := "WebPlayGuard"
const AUTOLOAD_PATH := "res://addons/webplayguard/web_play_guard.gd"

const SETTINGS: Array[Dictionary] = [
	{"name": "webplayguard/click_to_play/enabled", "type": TYPE_BOOL, "default": true},
	{"name": "webplayguard/click_to_play/text", "type": TYPE_STRING, "default": "Click to play"},
	{"name": "webplayguard/click_to_play/pause_until_click", "type": TYPE_BOOL, "default": true},
	{"name": "webplayguard/click_to_play/fullscreen_on_click", "type": TYPE_BOOL, "default": false},
	{"name": "webplayguard/click_to_play/capture_mouse_on_click", "type": TYPE_BOOL, "default": false},
	{"name": "webplayguard/focus/pause_on_blur", "type": TYPE_BOOL, "default": true},
	{"name": "webplayguard/focus/mute_on_blur", "type": TYPE_BOOL, "default": true},
	{"name": "webplayguard/desktop/show_overlay", "type": TYPE_BOOL, "default": false},
]


func _enter_tree() -> void:
	for setting: Dictionary in SETTINGS:
		var key: String = setting["name"]
		if not ProjectSettings.has_setting(key):
			ProjectSettings.set_setting(key, setting["default"])
		ProjectSettings.set_initial_value(key, setting["default"])
		ProjectSettings.add_property_info({"name": key, "type": setting["type"]})
	add_autoload_singleton(AUTOLOAD_NAME, AUTOLOAD_PATH)


func _exit_tree() -> void:
	remove_autoload_singleton(AUTOLOAD_NAME)
