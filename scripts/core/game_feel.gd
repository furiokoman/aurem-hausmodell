extends Node
## Autoload "GameFeel": one place for all the "juice".
##
##   GameFeel.hitstop(0.05)                 # freeze the game for 50 ms
##   GameFeel.shake(8.0)                    # add screen shake (pixels)
##   GameFeel.damage_number(pos, 42, true)  # floating number, crit style
##   GameFeel.hit_spark(pos, dir, color)    # little burst of lines
##
## Effects are spawned into `fx_root`, which the level sets on startup.

const FloatingText := preload("res://scripts/fx/floating_text.gd")
const HitSpark := preload("res://scripts/fx/hit_spark.gd")

## Node that floating effects get added to (set by main.gd).
var fx_root: Node3D
## Camera that receives shake (set by main.gd).
var camera: Node

## > 0 while a shadow clone acts: no hitstop, shake or text popups, so a
## squad of clones doesn't freeze and rattle the screen on every hit.
var quiet := 0

var _hitstop_until_ms := 0
var _hitstop_token := 0
var _hitstop_end_ms := -100000

## Small freezes (crits, ordinary hits) need this much free play time after
## the last freeze. In big fights dozens of hits land per second, and a freeze
## on each of them made the game stutter.
const HITSTOP_GAP_MS := 220
## Freezes at least this long (finishers, ultimates) always play.
const HITSTOP_BIG := 0.07
## Floating numbers / sparks alive at once; the oldest go first.
const MAX_NUMBERS := 18
const MAX_SPARKS := 24
## Set by a match on a device that can't keep up (match.gd): fewer effects, and
## the other figures change their pose only every second step.
var light := false

var _numbers: Array[Node] = []
var _sparks: Array[Node] = []


## Freezes gameplay for `duration` seconds (real time). Overlapping calls
## extend the freeze instead of stacking it.
func hitstop(duration: float) -> void:
	if quiet > 0 or VersusData.on():
		return   # (a match goes on for everyone else)
	var now := Time.get_ticks_msec()
	if duration < HITSTOP_BIG and (now < _hitstop_until_ms or now - _hitstop_end_ms < HITSTOP_GAP_MS):
		return
	var until := now + int(duration * 1000.0)
	if until <= _hitstop_until_ms:
		return
	_hitstop_until_ms = until
	_hitstop_token += 1
	var token := _hitstop_token
	Engine.time_scale = 0.0
	# ignore_time_scale = true, otherwise the timer would be frozen too.
	await get_tree().create_timer(duration, true, false, true).timeout
	# Only the most recent hitstop may unfreeze the game.
	if token == _hitstop_token:
		Engine.time_scale = 1.0
		_hitstop_until_ms = 0
		_hitstop_end_ms = Time.get_ticks_msec()


func shake(strength: float) -> void:
	if quiet > 0:
		return
	if camera and camera.has_method("add_shake"):
		camera.add_shake(strength * Settings.shake / 60.0)


## Im Raum entscheidet die Grafik selbst, was zu sehen ist.
func on_screen(_pos: Vector2, _reach := 100.0) -> bool:
	return true


func _near(at: Vector3, m: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam == null or cam.global_position.distance_squared_to(at) < m * m


func damage_number(pos: Vector2, amount: int, crit := false, color := Color.WHITE) -> void:
	if not fx_root:
		return
	var at := Flat.at(pos)
	if not _near(at, 60.0):
		return
	var n := FloatingText.new()
	n.setup(str(amount) + ("!" if crit else ""), Color(1.0, 0.8, 0.25) if crit and color == Color.WHITE else color, 0.72 if crit else 0.5)
	_add_capped(n, _numbers, MAX_NUMBERS)
	n.global_position = at


## Floating text (e.g. "Ausgewichen!", "Keine Energie!").
func text_popup(pos: Vector2, text: String, color := Color.WHITE) -> void:
	if not fx_root or quiet > 0:
		return
	var at := Flat.at(pos)
	if not _near(at, 60.0):
		return
	var n := FloatingText.new()
	n.setup(Lang.t(text), color, 0.46)
	n.slow = true
	_add_capped(n, _numbers, MAX_NUMBERS)
	n.global_position = at


func hit_spark(pos: Vector2, direction: float, color := Color.WHITE, size := 1.0) -> void:
	if not fx_root:
		return
	var at := Flat.at(pos)
	if not _near(at, 70.0):
		return
	var s := HitSpark.new()
	s.setup(Flat.eye.a * direction + Vector3.UP * 0.2, color, size * 0.9)
	_add_capped(s, _sparks, MAX_SPARKS)
	s.global_position = at


## Adds a short-lived effect; past `cap` the oldest one is removed, so heavy
## fights don't pile up hundreds of nodes that each redraw every frame.
func _add_capped(node: Node, list: Array[Node], cap: int) -> void:
	var i := 0
	while i < list.size():
		if not is_instance_valid(list[i]) or list[i].is_queued_for_deletion():
			list.remove_at(i)
		else:
			i += 1
	if light:
		cap /= 3
	while list.size() >= cap:
		list.pop_front().queue_free()
	list.append(node)
	fx_root.add_child(node)
