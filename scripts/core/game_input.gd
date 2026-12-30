extends Node
## Autoload "GameInput": alle Tasten an einer Stelle.
##
## Die Aktionen heißen wie im 2D-Spiel (attack, skill_1 ... ultimate), dazu
## kommen Blick, vor und zurück. Touch-Knöpfe und Controller drücken dieselben
## Aktionen, das Spiel merkt keinen Unterschied.

const GamepadScript := preload("res://scripts/core/gamepad.gd")

const BINDINGS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"fly_up": [KEY_V],
	"fly_down": [KEY_C, KEY_CTRL],
	"dash": [KEY_SHIFT],
	"attack": [KEY_J],
	"guard": [KEY_E],
	"skill_1": [KEY_1, KEY_K],
	"skill_2": [KEY_2, KEY_L],
	"skill_3": [KEY_3, KEY_I],
	"skill_4": [KEY_4, KEY_O],
	"skill_5": [KEY_5, KEY_P],
	"potion": [KEY_F],
	"switch_style": [KEY_Q],
	"clones_dismiss": [KEY_X],
	"ultimate": [KEY_U, KEY_6],
	"lock": [KEY_R],
	"interact": [KEY_G],
	"map": [KEY_M],
	"skill_tree": [KEY_TAB],
	"pause": [KEY_ESCAPE],
	"mute": [KEY_T],
	"testmenu": [KEY_F2],
	"restart": [KEY_N],
}
const MOUSE := {
	"attack": MOUSE_BUTTON_LEFT,
	"guard": MOUSE_BUTTON_RIGHT,
	"lock": MOUSE_BUTTON_MIDDLE,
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
}

const KEY_NAMES := {
	KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓",
	KEY_SPACE: "Leertaste", KEY_SHIFT: "Shift", KEY_TAB: "Tab",
	KEY_ESCAPE: "Esc", KEY_CTRL: "Strg",
}
## Wie die Knöpfe am Bildschirm heißen.
const TOUCH_NAMES := {"ultimate": "U", "skill_tree": "BAUM", "guard": "BLOCK", "potion": "TRANK", "attack": "SCHLAG",
	"jump": "SPRUNG", "dash": "DASH", "lock": "ZIEL", "map": "KARTE", "switch_style": "STIL", "interact": "REDEN"}

static var keys: Dictionary = BINDINGS.duplicate(true)
static var key_labels := {}


## Spielt gerade jemand mit den Knöpfen am Bildschirm?
static func touch_ui() -> bool:
	return touch_device() and not GamepadScript.active


static func touch_device() -> bool:
	if OS.get_environment("AUREM_TOUCH") == "1":
		return true
	return OS.has_feature("mobile") and not GamepadScript.on_deck


static func button_name(action: String) -> String:
	if GamepadScript.active:
		return GamepadScript.label(action)
	if touch_ui():
		return touch_name(action)
	return key_name(keys[action][0])


static func touch_name(action: String) -> String:
	return TOUCH_NAMES.get(action, action.trim_prefix("skill_"))


static func key_name(code: int) -> String:
	if KEY_NAMES.has(code):
		return KEY_NAMES[code]
	var label: int = key_labels.get(code, KEY_NONE)
	if label == KEY_NONE and OS.has_feature("pc") and DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_label_from_physical(code as Key)
	return OS.get_keycode_string(label if label != KEY_NONE else code)


func key_names(actions: Array) -> Array[String]:
	var out: Array[String] = []
	for i in 2:
		for a: String in actions:
			if i < keys[a].size():
				out.append(key_name(keys[a][i]))
	return out


## Kurz rütteln, am Handy und am Controller.
func vibrate(ms: int) -> void:
	if not Settings.vibration:
		return
	if GamepadScript.active:
		Gamepad.vibrate(ms)
	elif touch_device():
		Input.vibrate_handheld(ms)


func _enter_tree() -> void:
	_register()


static func _register() -> void:
	for action: String in keys.keys() + AXES.keys():
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.2)
	for action: String in keys:
		for code: int in keys[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code as Key
			InputMap.action_add_event(action, key)
	for action: String in MOUSE:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE[action]
		ev.device = -1
		InputMap.action_add_event(action, ev)
	for action: String in AXES:
		var ev := InputEventJoypadMotion.new()
		ev.axis = AXES[action][0]
		ev.axis_value = AXES[action][1]
		ev.device = -1
		InputMap.action_add_event(action, ev)


## Binds a key to an action. An action that had this key gets the old one in
## return, so no action ever loses its key.
static func rebind(action: String, slot: int, code: int, label := KEY_NONE) -> void:
	var old: int = keys[action][slot]
	for other: String in keys:
		var i: int = keys[other].find(code)
		if i >= 0:
			keys[other][i] = old
	keys[action][slot] = code
	if label != KEY_NONE:
		key_labels[code] = label
	_register()


static func reset_keys() -> void:
	keys = BINDINGS.duplicate(true)
	key_labels = {}
	_register()


## Saved keys: action -> list. Takes them only if they fit the actions of
## this version and no key is used twice; otherwise the standard stays.
static func load_keys(saved: Dictionary) -> void:
	var out: Dictionary = BINDINGS.duplicate(true)
	for action: String in saved:
		if out.has(action) and saved[action] is Array and saved[action].size() == out[action].size():
			out[action] = saved[action]
	# Saved before there was the key for potions: it takes a free one.
	if not saved.is_empty() and not saved.has("potion"):
		for code: int in [KEY_F, KEY_H, KEY_G, KEY_V, KEY_C]:
			if not saved.values().any(func(l: Variant) -> bool: return l is Array and l.has(code)):
				out.potion = [code]
				break
	var used := {}
	for action: String in out:
		for code: Variant in out[action]:
			if not code is int or used.has(code):
				return
			used[code] = true
	keys = out
