class_name Rig
extends Node3D
## Bewegliche Figur mit Gelenken. Vorn ist -Z, die Füße stehen im Ursprung.
## Posen sind Dictionaries: Gelenkname -> Drehung in Grad. Arme und Beine
## hängen nach unten; x > 0 hebt sie nach vorn, y > 0 dreht nach links.
## "hips_at" verschiebt die Hüfte, "blade" ist die Richtung der Waffe,
## gesehen vom Oberkörper.

const JOINTS := ["hips", "torso", "head", "arm_r", "fore_r", "arm_l", "fore_l", "leg_r", "shin_r", "leg_l", "shin_l"]

var j := {}
var pose := {}
var hand_r: Node3D
var hand_l: Node3D
var hip_height := 0.9
var mats: Array[ShaderMaterial] = []
var flash := 0.0
var flash_color := Color.WHITE
var _flash_set := false


func build(hip: float, torso_len: float, shoulder: float, upper: float, fore: float, thigh: float, hip_w: float) -> void:
	hip_height = hip
	j.hips = Kit.joint(self, Vector3(0, hip, 0))
	j.torso = Kit.joint(j.hips)
	j.head = Kit.joint(j.torso, Vector3(0, torso_len, 0))
	for side: Array in [["r", 1.0], ["l", -1.0]]:
		var s: String = side[0]
		j["arm_" + s] = Kit.joint(j.torso, Vector3(side[1] * shoulder, torso_len - 0.09, 0))
		j["fore_" + s] = Kit.joint(j["arm_" + s], Vector3(0, -upper, 0))
		j["leg_" + s] = Kit.joint(j.hips, Vector3(side[1] * hip_w, 0, 0))
		j["shin_" + s] = Kit.joint(j["leg_" + s], Vector3(0, -thigh, 0))
	hand_r = Kit.joint(j.fore_r, Vector3(0, -fore, 0))
	hand_l = Kit.joint(j.fore_l, Vector3(0, -fore, 0))
	for n: String in JOINTS:
		pose[n] = Vector3.ZERO
	pose.hips_at = Vector3.ZERO
	pose.blade = Vector3(0, 0, -1)


func mat(color: Color, glow := 0.0, line := 0.014, art := 0) -> ShaderMaterial:
	var m := Kit.toon(color, glow, line, 0.25, art)
	mats.append(m)
	return m


## Nähert die Haltung der Zielpose an. rate: höher = schneller.
func blend(target: Dictionary, rate: float, delta: float) -> void:
	var k := 1.0 - exp(-rate * delta)
	for n: String in pose:
		var goal: Vector3 = target.get(n, Vector3.ZERO if n != "blade" else Vector3(0.1, -0.5, -0.85))
		pose[n] = pose[n].lerp(goal, k)
	apply()


func apply() -> void:
	for n: String in JOINTS:
		j[n].rotation_degrees = pose[n]
	j.hips.position = Vector3(0, hip_height, 0) + pose.hips_at
	var arm: Basis = j.arm_r.basis * j.fore_r.basis
	var dir: Vector3 = pose.blade
	if dir.length_squared() > 0.001:
		dir = (arm.inverse() * dir).normalized()
		var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.BACK
		hand_r.basis = Basis.looking_at(dir, up)


## Laufzyklus. phase in Bogenmaß, amount 0..1
static func run_pose(phase: float, amount: float) -> Dictionary:
	var s := sin(phase)
	var c := cos(phase)
	return {
		"hips_at": Vector3(0, (absf(c) * 0.07 - 0.07) * amount, 0),
		"hips": Vector3(0, s * 9.0, 0) * amount,
		"torso": Vector3(-15.0, -s * 16.0, 0) * amount,
		"head": Vector3(10.0, s * 7.0, 0) * amount,
		"leg_r": Vector3(8.0 + s * 48.0, 0, 0) * amount,
		"shin_r": Vector3(-18.0 - 72.0 * maxf(0.0, c), 0, 0) * amount,
		"leg_l": Vector3(8.0 - s * 48.0, 0, 0) * amount,
		"shin_l": Vector3(-18.0 - 72.0 * maxf(0.0, -c), 0, 0) * amount,
		"arm_l": Vector3(s * 46.0, 0, -12.0) * amount,
		"fore_l": Vector3(68.0, 0, 0) * amount,
	}


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 7.0)
	if flash > 0.0 or _flash_set:
		for m in mats:
			m.set_shader_parameter("flash", Color(flash_color, minf(flash, 1.0)))
		_flash_set = flash > 0.0


func hit_flash(color := Color.WHITE, amount := 1.0) -> void:
	flash = amount
	flash_color = color


func visuals() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in find_children("*", "MeshInstance3D", true, false):
		if n.is_visible_in_tree() and not n.top_level:
			out.append(n)
	return out
