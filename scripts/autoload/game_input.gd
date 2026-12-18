extends Node
## Registers the game's input actions in code, so controls live in one readable place.
## Controls: WASD move, LMB fire, RMB or Left Shift zoom (first-person sight), F ability.

const KEY_ACTIONS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"turn_left": [KEY_A, KEY_LEFT],
	"turn_right": [KEY_D, KEY_RIGHT],
	"ability": [KEY_F],
	"pause": [KEY_ESCAPE],
	"scoreboard": [KEY_TAB],
}

## Keys that only count on the left side of the keyboard (laptops: Left Shift = sight).
const LEFT_KEY_ACTIONS := {
	"zoom": [KEY_SHIFT],
}

const MOUSE_ACTIONS := {
	"fire": MOUSE_BUTTON_LEFT,
	"zoom": MOUSE_BUTTON_RIGHT,
}


## Touch screens (Android build, or the web build on a phone/tablet). TouchControls writes
## these; PlayerController and TankCamera read them. TOUCH_TEST=1 forces touch mode on desktop.
var touch_mode := false
var touch_live := false ## deployed (touch has no mouse capture, so this replaces it)
var touch_move := Vector2.ZERO ## stick: x = steer, y = -throttle
var touch_fire := false
var touch_zoom := false
var touch_ability := false ## set by the POWER button, cleared once read
## Finger drags on the screen while a guided missile flies (Daniel, 2026-12-17: steer by dragging,
## like looking around, not with the stick). GuidedMissile reads and clears it every frame.
var touch_look := Vector2.ZERO


## True while the player is in control: mouse captured, or deployed on touch.
func is_live() -> bool:
	if touch_mode:
		return touch_live
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	touch_mode = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
		or OS.get_environment("TOUCH_TEST") == "1"
	for action: String in KEY_ACTIONS:
		_ensure(action)
		for key: Key in KEY_ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action: String in LEFT_KEY_ACTIONS:
		_ensure(action)
		for key: Key in LEFT_KEY_ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			ev.location = KEY_LOCATION_LEFT
			InputMap.action_add_event(action, ev)
	for action: String in MOUSE_ACTIONS:
		_ensure(action)
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_ACTIONS[action]
		InputMap.action_add_event(action, mb)


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
