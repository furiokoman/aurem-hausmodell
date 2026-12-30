extends Node
## Autoload "GameInput": legt alle Tasten an und merkt sich, ob zuletzt
## Tastatur/Maus oder ein Controller benutzt wurde.

signal device_changed

const BINDINGS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"dash": [KEY_SHIFT],
	"attack": [KEY_J],
	"guard": [KEY_E],
	"lock": [KEY_Q],
	"pause": [KEY_ESCAPE],
	"interact": [KEY_F],
	"potion": [KEY_C],
	"map": [KEY_M, KEY_TAB],
	"skill_1": [KEY_1, KEY_KP_1],
	"skill_2": [KEY_2, KEY_KP_2],
	"skill_3": [KEY_3, KEY_KP_3],
	"skill_4": [KEY_4, KEY_KP_4],
	"skill_5": [KEY_5, KEY_KP_5],
	"fullscreen": [KEY_F11],
}
const MOUSE := {
	"attack": MOUSE_BUTTON_LEFT,
	"guard": MOUSE_BUTTON_RIGHT,
	"lock": MOUSE_BUTTON_MIDDLE,
}
const BUTTONS := {
	"jump": JOY_BUTTON_A,
	"dash": JOY_BUTTON_B,
	"attack": JOY_BUTTON_X,
	"lock": JOY_BUTTON_RIGHT_STICK,
	"pause": JOY_BUTTON_START,
	"interact": JOY_BUTTON_Y,
	"map": JOY_BUTTON_BACK,
	"potion": JOY_BUTTON_DPAD_DOWN,
	"skill_1": JOY_BUTTON_RIGHT_SHOULDER,
	"skill_2": JOY_BUTTON_LEFT_SHOULDER,
	"skill_4": JOY_BUTTON_DPAD_UP,
	"skill_5": JOY_BUTTON_DPAD_LEFT,
}
## Aktion -> [Achse, Richtung]
const AXES := {
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0],
	"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0],
	"look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"guard": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"skill_3": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}

var pad := false


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action: String in BINDINGS.keys() + AXES.keys() + BUTTONS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
	for action: String in BINDINGS:
		for key: Key in BINDINGS[action]:
			var ev := InputEventKey.new()
			# Nach Lage auf der Tastatur, damit WASD überall passt.
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action: String in MOUSE:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE[action]
		InputMap.action_add_event(action, ev)
	for action: String in BUTTONS:
		var ev := InputEventJoypadButton.new()
		ev.button_index = BUTTONS[action]
		ev.device = -1
		InputMap.action_add_event(action, ev)
	for action: String in AXES:
		var ev := InputEventJoypadMotion.new()
		ev.axis = AXES[action][0]
		ev.axis_value = AXES[action][1]
		ev.device = -1
		InputMap.action_add_event(action, ev)


func _input(event: InputEvent) -> void:
	var now := pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		now = true
	elif event is InputEventKey or event is InputEventMouseButton:
		now = false
	if now != pad:
		pad = now
		device_changed.emit()


func vibrate(strength: float, time := 0.12) -> void:
	if pad:
		for id in Input.get_connected_joypads():
			Input.start_joy_vibration(id, strength * 0.6, strength, time)


const NAMES := {
	"interact": ["F", "Y"], "potion": ["C", "Kreuz unten"], "map": ["M", "View"],
	"skill_1": ["1", "RB"], "skill_2": ["2", "LB"], "skill_3": ["3", "RT"], "skill_4": ["4", "Kreuz oben"], "skill_5": ["5", "Kreuz links"],
}


## Name der Taste auf dem Gerät, das gerade benutzt wird.
func key(action: String) -> String:
	return NAMES[action][1 if pad else 0]
