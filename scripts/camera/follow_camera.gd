class_name FollowCamera
extends Node3D
## Verfolgerkamera: Maus oder rechter Stick dreht, bei anvisiertem Gegner
## hält sie Figur und Ziel im Bild. Weicht vor Wänden aus.

const SENS := 0.0026
const STICK := 3.0
const DISTANCE := 5.2
const HEIGHT := 1.55

var target: Player
var yaw := 0.0
var pitch := -0.26
var cam: Camera3D
var _arm: SpringArm3D
var _shake := 0.0
var _punch := 0.0
var _wide := 62.0
var _side := 0.0
var _t := 0.0
var wanted := DISTANCE
var _focus := Vector3.ZERO
var _look := Vector2.ZERO


func _ready() -> void:
	add_to_group("camera")
	_arm = SpringArm3D.new()
	_arm.collision_mask = 1
	_arm.margin = 0.2
	var s := SphereShape3D.new()
	s.radius = 0.25
	_arm.shape = s
	_arm.spring_length = DISTANCE
	add_child(_arm)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.08
	cam.far = 900.0
	_arm.add_child(cam)
	cam.make_current()


## Stoß durch eine große Kraft: Das Bild reißt kurz auf.
func punch(degrees: float) -> void:
	_punch = maxf(_punch, degrees)


func snap() -> void:
	_focus = target.global_position + Vector3(0, HEIGHT, 0)


func add_shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


## Der Finger am Handy dreht den Blick.
func turn(by: Vector2) -> void:
	_look += by


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look += event.relative * SENS * Settings.mouse_speed


func _physics_process(delta: float) -> void:
	if target == null or delta <= 0.0:
		return
	_t += delta
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_look += stick * stick.length() * STICK * delta
	var goal := target.global_position + Vector3(0, HEIGHT, 0)
	var foe := target.lock_target
	if foe and is_instance_valid(foe):
		var d := foe.global_position - target.global_position
		if Vector2(d.x, d.z).length() > 0.4:
			yaw = lerp_angle(yaw, atan2(-d.x, -d.z) + 0.16, 1.0 - exp(-6.0 * delta))
		pitch = lerpf(pitch, -0.30, 1.0 - exp(-4.0 * delta))
		goal += d.limit_length(6.0) * 0.22
		_look = Vector2.ZERO
	yaw -= _look.x
	pitch = clampf(pitch - _look.y, -1.25, 0.75)
	# Im Kampf gegen Große, beim Klettern und Gleiten mehr Übersicht
	var far := wanted
	if foe and is_instance_valid(foe):
		far += maxf(0.0, float(foe.data.size.y) / 90.0 - 1.0) * 1.8
	if target.flying or target.climbing:
		far += 1.8
	_arm.spring_length = lerpf(_arm.spring_length, far, 1.0 - exp(-3.0 * delta))
	_look = Vector2.ZERO
	var flat := 1.0 - exp(-14.0 * delta)
	_focus.x = lerpf(_focus.x, goal.x, flat)
	_focus.z = lerpf(_focus.z, goal.z, flat)
	_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-8.0 * delta))
	global_position = _focus
	rotation = Vector3(pitch, yaw, 0)
	# Beim Aufladen rückt alles zusammen, beim Loslassen reißt es auf
	var fov := 62.0
	if target.skills:
		if target.skills.beam_on:
			fov = 69.0
		elif target.skills.charge_t > 0.3:
			fov = 62.0 - minf(target.skills.charge_t * 3.0, 6.0)
		elif target.skills.powering_up():
			fov = 55.0
	_wide = lerpf(_wide, fov, 1.0 - exp(-7.0 * delta))
	_punch = move_toward(_punch, 0.0, delta * (4.0 + _punch * 6.0))
	cam.fov = _wide + _punch
	# Über die Schulter: So sieht man den Strahl von der Seite
	var aside: bool = target.skills != null and (target.skills.beam_on or target.skills.charge_t > 0.3)
	_side = lerpf(_side, 1.0 if aside else 0.0, 1.0 - exp(-5.0 * delta))
	_shake = move_toward(_shake, 0.0, delta * (0.5 + _shake * 4.0))
	cam.h_offset = _side * 1.5 + sin(_t * 71.0) * _shake * 0.6
	cam.v_offset = _side * 0.35 + cos(_t * 83.0) * _shake * 0.6
