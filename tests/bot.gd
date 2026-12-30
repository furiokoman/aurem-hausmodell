class_name Bot
## Drückt Tasten wie ein Mensch: gleiche Funktionen wie Input.

var move := Vector2.ZERO
var held := {}
var fresh := {}


func press(a: String) -> void:
	held[a] = true
	fresh[a] = Engine.get_physics_frames() + 1


func release(a: String) -> void:
	held.erase(a)


func get_vector(_a: String, _b: String, _c: String, _d: String) -> Vector2:
	return move


func is_action_pressed(a: String) -> bool:
	return held.has(a)


func is_action_just_pressed(a: String) -> bool:
	return fresh.get(a, -1) == Engine.get_physics_frames()
