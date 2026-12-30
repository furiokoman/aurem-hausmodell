class_name Griffe
extends RefCounted
## Die Hände der Wacht: liest Tasten, Stick und Touch und gibt sie an die
## Regeln weiter, als wäre es das 2D-Spiel. "move_left / move_right" ist dort
## die eigene Achse, hier also: läuft sie, und wohin zeigt die Achse.

const HOLD_TO_FLY := 0.32

var who                       # player_body.gd
## Für Tests: gehaltene Aktionen und Laufrichtung statt der echten Eingabe.
var bot := false
var held := {}
var _prev := {}
var wish := Vector3.ZERO      # Laufwunsch in der Welt, Länge 0..1
var _jump_t := 0.0


func press(now: Dictionary, dir := Vector3.ZERO) -> void:
	_prev = held
	held = now
	wish = dir


## Einmal je Schritt, bevor die Figur dran ist.
func tick(delta: float) -> void:
	if not bot:
		var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var yaw: float = who.camera.yaw if who.camera else 0.0
		wish = Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
	_jump_t = _jump_t + delta if is_action_pressed("jump") else 0.0


func is_action_pressed(a, _exact := false) -> bool:
	if String(a) == "fly_up" and _jump_t > HOLD_TO_FLY and who.may_rise():
		return true
	return held.has(String(a)) if bot else Input.is_action_pressed(a)


func is_action_just_pressed(a, _exact := false) -> bool:
	return held.has(String(a)) and not _prev.has(String(a)) if bot else Input.is_action_just_pressed(a)


func is_action_just_released(a, _exact := false) -> bool:
	return _prev.has(String(a)) and not held.has(String(a)) if bot else Input.is_action_just_released(a)


func get_axis(neg, pos) -> float:
	if String(neg) == "move_left":
		return who.along_wish(wish)
	return (1.0 if is_action_pressed(pos) else 0.0) - (1.0 if is_action_pressed(neg) else 0.0)
