class_name InputSetup
extends RefCounted

## Registers the game's input actions at runtime so the project file stays clean.
## Safe to call more than once.

static func ensure() -> void:
	_add("accelerate", [KEY_W, KEY_UP], [JOY_BUTTON_A])
	_add("brake", [KEY_S, KEY_DOWN], [JOY_BUTTON_B])
	_add("steer_left", [KEY_A, KEY_LEFT], [])
	_add("steer_right", [KEY_D, KEY_RIGHT], [])
	_add("interact", [KEY_E, KEY_ENTER], [JOY_BUTTON_X])
	_add("cycle_camera", [KEY_C], [JOY_BUTTON_LEFT_SHOULDER])
	_add("photo_mode", [KEY_P], [JOY_BUTTON_BACK])
	_add("photo_capture", [KEY_F], [JOY_BUTTON_RIGHT_SHOULDER])
	_add("reset_bike", [KEY_R], [JOY_BUTTON_Y])
	_add("cycle_time", [KEY_T], [])
	_add("toggle_bags", [KEY_B], [])
	_add("cycle_bike", [KEY_TAB], [])
	_add("cycle_gear", [KEY_G], [])
	_add("camp_toggle", [KEY_K], [])
	_add("toggle_snow", [KEY_N], [])
	_add("toggle_mute", [KEY_M], [])
	_add("cycle_location", [KEY_L], [])

static func _add(action: StringName, keys: Array, buttons: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for b in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(action, jb)
