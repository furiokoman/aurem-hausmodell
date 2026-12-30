class_name Bot
extends Pruefung
## Ein einfacher Spieler: läuft, springt, schlägt und benutzt Skills.

var held := {}


func press(a: String, on: bool) -> void:
	if on != held.get(a, false):
		held[a] = on
		if on:
			Input.action_press(a)
		else:
			Input.action_release(a)


func let_go() -> void:
	for a: String in held:
		press(a, false)


func look(at: Vector3) -> void:
	var d := at - p.global_position
	main.camera.yaw = atan2(-d.x, -d.z)


## Ein Schritt auf einen Punkt zu. Wer hängen bleibt, springt.
var _last := Vector3.ZERO
var _stuck := 0
func step_to(at: Vector3, near := 0.8) -> bool:
	var d := (at - p.global_position) * Vector3(1, 0, 1)
	if d.length() < near:
		press("move_forward", false)
		return true
	look(at)
	press("move_forward", true)
	_stuck = _stuck + 1 if p.global_position.distance_to(_last) < 0.03 else 0
	_last = p.global_position
	press("jump", _stuck > 4 and (_stuck / 14) % 2 == 0)
	return false


func go(at: Vector3, near := 0.8, limit := 900) -> bool:
	for i in limit:
		if step_to(at, near):
			let_go()
			return true
		await get_tree().physics_frame
	let_go()
	return false


func foes() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return is_instance_valid(e) and e.hp > 0.0 and e.ai != e.AI.DEAD)


func nearest() -> Node3D:
	var best: Node3D = null
	for e: Node3D in foes():
		if best == null or e.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
			best = e
	return best


## Ein Bild lang gegen den Nächsten kämpfen.
func fight_step(e: Node3D, i: int) -> void:
	var d := e.global_position - p.global_position
	if (d * Vector3(1, 0, 1)).length() > 1.6:
		step_to(e.global_position, 1.4)
		press("attack", false)
	else:
		look(e.global_position)
		press("move_forward", false)
		press("jump", d.y > 1.2 and i % 30 < 8)
		press("attack", i % 8 < 3)
