extends Node3D
## Somebody who lives in the village: stands or strolls about, turns to the
## player who comes close. Das Bild kommt aus villager.gd.

const Villager := preload("res://scripts/world/villager.gd")

var def: Dictionary
var plane := Flat.Ebene.new()
var body: Relief
var _t := randf() * 10.0
var _facing := 1.0
var _home := Vector3.ZERO
var _wait := 0.0


func _ready() -> void:
	plane.who = self
	plane.a = Vector3.BACK
	body = Relief.new()
	body.who = self
	add_child(body)


func put(at: Vector3) -> void:
	global_position = at
	_home = at


func height() -> float:
	return 74.0 if def.look.get("kind", "") == "owl" else 92.0 * float(def.look.get("size", 1.0))


func _process(delta: float) -> void:
	_t += delta
	_wait -= delta
	var walking := false
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var to := player.global_position - global_position if player else Vector3.ZERO
	to.y = 0.0
	if player and to.length() < 3.8:
		if to.length() > 0.3:
			_look(to)
	elif float(def.get("walk", 0.0)) > 0.0:
		var goal := _home + Vector3.BACK * sin(_t * 0.5) * 1.2
		var way := goal - global_position
		way.y = 0.0
		walking = way.length() > 0.02
		if walking:
			_look(way)
			var next := global_position + way.limit_length(1.8 * delta)
			if Flat.clear(global_position + Vector3.UP * 0.7, next + way.normalized() * 0.4 + Vector3.UP * 0.7):
				global_position = next
	# Wer weit weg ist oder nur atmet, braucht nicht jedes Bild neu.
	if not walking and _wait > 0.0:
		return
	_wait = 0.05 if to.length() < 14.0 else 0.3
	body.begin()
	Villager.paint(body, def.look, _t, _facing, walking)
	body.finish()


func _look(d: Vector3) -> void:
	plane.a = d.normalized()
	_facing = 1.0
