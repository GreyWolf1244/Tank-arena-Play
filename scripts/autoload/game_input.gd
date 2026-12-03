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


func _ready() -> void:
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
