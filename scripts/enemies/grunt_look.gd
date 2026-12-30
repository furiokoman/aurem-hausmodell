class_name GruntLook
extends Rig
## Maskenkrieger: gebückte Gestalt in zerfetzter Robe, Knochenmaske mit
## glühenden Sehschlitzen, ein großer Klauenarm.

var body_color := Color(0.36, 0.16, 0.24)
var accent := Color(1.0, 0.25, 0.2)
var mask := Color(0.93, 0.89, 0.80)

var size := 1.0
var kind := "grunt"
var phase := randf() * TAU
var _t := randf() * 9.0
var _eyes: ShaderMaterial
var _claws: ShaderMaterial
var _trail: SlashTrail
var _claw_low: Node3D
var _claw_tip: Node3D
var _jolt := 0.0
var _swing_k := 0.0
var _gone := false


func _ready() -> void:
	build(0.86, 0.52, 0.23, 0.30, 0.30, 0.41, 0.11)
	var body := mat(body_color)
	var dark := mat(body_color.darkened(0.5))
	var bone := mat(mask, 0.12, 0.012)
	_eyes = mat(accent, 1.8, 0.0)
	_claws = mat(accent, 0.5, 0.008)
	var rope := mat(Color(0.62, 0.48, 0.30), 0.0, 0.008)

	Kit.part(j.torso, Kit.loft([
		[Vector3(0, -0.05, 0), 0.15, 0.12], [Vector3(0, 0.12, 0), 0.16, 0.13],
		[Vector3(0, 0.33, 0.02), 0.235, 0.165], [Vector3(0, 0.45, 0.03), 0.21, 0.15],
		[Vector3(0, 0.55, 0), 0.09, 0.09]], 14), body)
	Kit.part(j.torso, Kit.loft([[Vector3(0, 0.0, 0), 0.168, 0.138], [Vector3(0, 0.055, 0), 0.17, 0.14]], 14), rope)
	# Robe: Fetzen rundum
	for i in 9:
		var a := TAU * i / 9.0
		var len := 0.42 + 0.16 * absf(sin(i * 2.7))
		var strip := Kit.joint(j.hips, Vector3(sin(a) * 0.13, 0.02, cos(a) * 0.105))
		strip.rotation = Vector3(0, a, 0)
		Kit.part(strip, Kit.loft([
			[Vector3(0, -len, 0.10), 0.012, 0.008], [Vector3(0, -len * 0.55, 0.075), 0.062, 0.014],
			[Vector3(0, 0, 0), 0.062, 0.02]], 8), body if i % 2 == 0 else dark)
	# Zerfetzter Kragen
	for i in 7:
		var a := TAU * i / 7.0 + 0.2
		Kit.part(j.torso, Kit.spike(0.20, 0.055), dark, Vector3(sin(a) * 0.15, 0.45, cos(a) * 0.11), Vector3(48, rad_to_deg(a), 0))

	# Kopf: dunkle Kapuze, davor die Maske
	var h: Node3D = j.head
	Kit.part(h, Kit.loft([
		[Vector3(0, 0.0, 0.03), 0.10, 0.10], [Vector3(0, 0.12, 0.035), 0.165, 0.165],
		[Vector3(0, 0.25, 0.04), 0.155, 0.16], [Vector3(0, 0.34, 0.07), 0.08, 0.09], [Vector3(0, 0.42, 0.14), 0.01, 0.01]], 14), dark)
	Kit.part(h, Kit.loft([
		[Vector3(0, -0.015, -0.115), 0.035, 0.03], [Vector3(0, 0.05, -0.105), 0.085, 0.06],
		[Vector3(0, 0.15, -0.095), 0.122, 0.082], [Vector3(0, 0.24, -0.085), 0.108, 0.075], [Vector3(0, 0.29, -0.07), 0.04, 0.03]], 16), bone)
	for s: float in [-1.0, 1.0]:
		Kit.part(h, Kit.ball(0.032), _eyes, Vector3(s * 0.050, 0.165, -0.168), Vector3(0, -s * 20, s * 24), Vector3(1.25, 0.42, 0.45))
		Kit.part(h, Kit.spike(0.20, 0.03), bone, Vector3(s * 0.085, 0.25, -0.06), Vector3(-18, 0, -s * 34))
	for i in 5:
		Kit.part(h, Kit.box(Vector3(0.008, 0.035, 0.012)), dark, Vector3((i - 2) * 0.019, 0.055, -0.166))
	Kit.part(h, Kit.box(Vector3(0.018, 0.09, 0.012)), _eyes, Vector3(0, 0.235, -0.158), Vector3(12, 0, 0))

	for s: String in ["r", "l"]:
		var big := 1.0 if s == "r" else 0.72
		Kit.part(j["arm_" + s], Kit.ball(0.10 * big), body)
		Kit.part(j["arm_" + s], Kit.limb(0.30, 0.078 * big, 0.062 * big), body)
		Kit.part(j["fore_" + s], Kit.limb(0.28, 0.066 * big, 0.082 * big), dark)
		for i in 3:
			Kit.part(j["fore_" + s], Kit.loft([[Vector3(0, -0.05, 0), 0.075 * big, 0.075 * big], [Vector3(0, -0.02, 0), 0.075 * big, 0.075 * big]]), rope, Vector3(0, -0.07 * i, 0))
		Kit.part(j["leg_" + s], Kit.limb(0.41, 0.095, 0.07), dark)
		Kit.part(j["shin_" + s], Kit.limb(0.36, 0.07, 0.055), dark)
		Kit.part(j["shin_" + s], Kit.loft([
			[Vector3(0, -0.45, -0.05), 0.065, 0.125], [Vector3(0, -0.41, -0.045), 0.065, 0.115], [Vector3(0, -0.35, 0), 0.05, 0.055]], 10), dark)
	# Klauen
	var claw := Kit.joint(hand_r)
	claw.rotation_degrees.x = -90.0
	Kit.part(claw, Kit.ball(0.10), dark)
	for i in 4:
		var x := (i - 1.5) * 0.055
		Kit.part(claw, Kit.loft([
			[Vector3(x, 0.02, 0), 0.026, 0.026], [Vector3(x * 1.7, 0.22, 0.05), 0.024, 0.024],
			[Vector3(x * 1.9, 0.46, -0.02), 0.0, 0.0]], 7), _claws)
	Kit.part(hand_l, Kit.ball(0.06), dark)
	_claw_low = Kit.joint(claw, Vector3(0, 0.0, 0))
	_claw_tip = Kit.joint(claw, Vector3(0, 0.55, 0))
	_trail = SlashTrail.new()
	_trail.color = accent
	add_child(_trail)

	scale = Vector3.ONE * 0.05
	MaskenTeile.add_to(self, kind)


func jolt(_dir: Vector3) -> void:
	_jolt = 1.0


const COIL := {"arm_r": Vector3(150, -75, 0), "fore_r": Vector3(55, 0, 0), "torso": Vector3(4, -52, 0), "head": Vector3(4, 46, 0),
	"arm_l": Vector3(55, 20, -10), "fore_l": Vector3(40, 0, 0), "hips_at": Vector3(0, -0.16, 0.06),
	"leg_l": Vector3(38, 0, -8), "shin_l": Vector3(-52, 0, 0), "leg_r": Vector3(-6, -20, 12), "shin_r": Vector3(-34, 0, 0)}
const SLAM := {"arm_r": Vector3(52, 48, 0), "fore_r": Vector3(8, 0, 0), "torso": Vector3(-36, 40, 0), "head": Vector3(24, -30, 0),
	"arm_l": Vector3(-40, 0, -35), "fore_l": Vector3(20, 0, 0), "hips_at": Vector3(0, -0.20, -0.05),
	"leg_l": Vector3(58, 0, -6), "shin_l": Vector3(-56, 0, 0), "leg_r": Vector3(-38, 0, 8), "shin_r": Vector3(-18, 0, 0)}


func _claw_pose(k: float) -> Dictionary:
	var out := {}
	for n: String in COIL:
		out[n] = COIL[n].lerp(SLAM[n], k)
	var arm := Basis.from_euler(out.arm_r * (PI / 180.0)) * Basis.from_euler(out.fore_r * (PI / 180.0))
	out.blade = (arm * Vector3(0, -1, -0.4 * (1.0 - k))).normalized()
	return out


func animate(delta: float, e: Enemy) -> void:
	_t += delta
	if e is Boss and e.ai == Enemy.AI.MOVE:
		_special(delta, e)
		return
	_jolt = maxf(0.0, _jolt - delta * 4.0)
	var glow := 1.8
	match e.ai:
		Enemy.AI.SPAWN:
			var k := clampf(e.time / 0.45, 0.0, 1.0)
			scale = Vector3.ONE * size * maxf(0.05, 1.0 - pow(1.0 - k, 3.0))
			blend(_stand(), 12.0, delta)
		Enemy.AI.CHASE, Enemy.AI.IDLE, Enemy.AI.MOVE:
			scale = Vector3.ONE * size
			var v := e.global_basis.inverse() * e.velocity
			var speed := Vector2(v.x, v.z).length()
			if speed > 0.4:
				var dir := -1.0 if v.z > speed * 0.4 else 1.0
				phase += delta * (3.8 + speed * 1.5) * dir / size
				var pose_now := Rig.run_pose(phase, clampf(speed / 3.6, 0.3, 0.85))
				pose_now.hips.y += rad_to_deg(atan2(-v.x * dir, -v.z * dir)) * 0.6
				pose_now.torso += Vector3(-20, 0, 0)
				pose_now.head += Vector3(20, 0, 0)
				pose_now.arm_r = Vector3(24 - sin(phase) * 18.0, 0, 24)
				pose_now.fore_r = Vector3(48, 0, 0)
				pose_now.blade = Vector3(0.1, -0.5, -0.85)
				blend(pose_now, 16.0, delta)
			else:
				blend(_stand(), 9.0, delta)
		Enemy.AI.WINDUP:
			var k: float = clampf(e.time / float(e.data.windup), 0.0, 1.0)
			glow = 1.8 + 5.0 * k
			var p := _claw_pose(0.0)
			p.torso += Vector3(0, sin(_t * 55.0) * 1.6 * k, 0)
			blend(p, 11.0, delta)
			_swing_k = 0.0
		Enemy.AI.ATTACK:
			glow = 6.0
			var k := 1.0 - pow(1.0 - clampf(e.time / float(e.data.active), 0.0, 1.0), 2.0)
			for i in range(1, 6):
				var q := _claw_pose(lerpf(_swing_k, k, i / 5.0))
				for n: String in pose:
					pose[n] = q.get(n, Vector3.ZERO)
				apply()
				_trail.add(_claw_low.global_position, _claw_tip.global_position, delta * (1.0 - i / 5.0))
			_swing_k = k
		Enemy.AI.RECOVER:
			blend(_claw_pose(1.0) if e.time < 0.3 else _stand(), 10.0, delta)
		Enemy.AI.HURT:
			blend({"torso": Vector3(26, 22, 0), "head": Vector3(24, 10, 0), "arm_r": Vector3(40, 0, 60), "arm_l": Vector3(50, 0, -60),
				"fore_r": Vector3(30, 0, 0), "fore_l": Vector3(30, 0, 0), "leg_l": Vector3(30, 0, -8), "shin_l": Vector3(-34, 0, 0),
				"leg_r": Vector3(-14, 0, 8), "shin_r": Vector3(-28, 0, 0), "hips_at": Vector3(0, -0.08, 0)}, 30.0, delta)
		Enemy.AI.STUNNED:
			glow = 0.3
			blend({"torso": Vector3(-30, sin(_t * 6.0) * 10.0, sin(_t * 7.0) * 8.0), "head": Vector3(-24, 0, sin(_t * 7.0 + 1.0) * 14.0),
				"arm_r": Vector3(26, 0, 8), "arm_l": Vector3(26, 0, -8), "hips_at": Vector3(0, -0.24, 0), "leg_l": Vector3(52, 0, -10),
				"shin_l": Vector3(-74, 0, 0), "leg_r": Vector3(-4, 0, 10), "shin_r": Vector3(-58, 0, 0), "blade": Vector3(0.1, -1, -0.2)}, 12.0, delta)
		Enemy.AI.DEAD:
			glow = 0.0
			blend({"hips": Vector3(84, 0, 0), "hips_at": Vector3(0, -0.68, 0), "torso": Vector3(10, 0, 0), "head": Vector3(10, 26, 0), "arm_r": Vector3(30, 0, 75),
				"arm_l": Vector3(20, 0, -70), "leg_r": Vector3(10, 0, 12), "leg_l": Vector3(24, 0, -10), "shin_l": Vector3(-30, 0, 0), "blade": Vector3(0.8, 0.3, 0.3)}, 9.0, delta)
			if e.time > 0.55 and not _gone:
				_gone = true
				Smoke.puff(GameFeel.fx_root, e.global_position + Vector3.UP * 0.4)
			if e.time > 0.55:
				scale = Vector3.ONE * size * maxf(0.02, 1.0 - (e.time - 0.55) / 0.35)
	_eyes.set_shader_parameter("glow", glow)
	_claws.set_shader_parameter("glow", maxf(0.0, glow * 0.4 - 0.3))


func _stand() -> Dictionary:
	var b := sin(_t * 2.6)
	return {"hips_at": Vector3(0, -0.07 + b * 0.012, 0), "torso": Vector3(-22 + b * 1.5, -8, 0), "head": Vector3(20, 8, 0),
		"arm_r": Vector3(26, 0, 22 + b * 3.0), "fore_r": Vector3(42, 0, 0), "arm_l": Vector3(16, 0, -20 - b * 3.0), "fore_l": Vector3(40, 0, 0),
		"leg_l": Vector3(26, 0, -8), "shin_l": Vector3(-36, 0, 0), "leg_r": Vector3(-4, 0, 9), "shin_r": Vector3(-28, 0, 0), "blade": Vector3(0.1, -0.7, -0.7)}


## Haltungen für die besonderen Angriffe der Bosse
func _special(delta: float, b: Boss) -> void:
	var p := {}
	match b._move:
		"faecher", "regen":
			var k := sin(_t * 9.0) * 6.0
			p = {"torso": Vector3(8, 0, 0), "head": Vector3(8, 0, 0), "arm_r": Vector3(118 + k, 0, 26), "fore_r": Vector3(18, 0, 0), "arm_l": Vector3(118 - k, 0, -26),
				"fore_l": Vector3(18, 0, 0), "leg_l": Vector3(16, 0, -10), "leg_r": Vector3(-8, 0, 12), "blade": Vector3(0, 0.6, -0.8)}
		"welle", "rufen":
			p = _claw_pose(0.0 if b.time < 0.5 else 1.0)
			p.arm_l = Vector3(160, 0, -20)
		"sprung":
			p = {"torso": Vector3(-20, 0, 0), "arm_r": Vector3(190, 0, 10), "fore_r": Vector3(30, 0, 0), "arm_l": Vector3(190, 0, -10), "fore_l": Vector3(30, 0, 0),
				"leg_l": Vector3(70, 0, -8), "shin_l": Vector3(-90, 0, 0), "leg_r": Vector3(30, 0, 8), "shin_r": Vector3(-80, 0, 0), "blade": Vector3(0, 0.8, 0.5)}
		_:
			p = {"torso": Vector3(-44, 0, 0), "head": Vector3(34, 0, 0), "arm_r": Vector3(-50, 0, 30), "arm_l": Vector3(-50, 0, -30), "leg_l": Vector3(64, 0, 0),
				"shin_l": Vector3(-60, 0, 0), "leg_r": Vector3(-38, 0, 0), "shin_r": Vector3(-20, 0, 0), "hips_at": Vector3(0, -0.2, 0), "blade": Vector3(0.2, 0.1, 1.0)}
	blend(p, 16.0, delta)
	_eyes.set_shader_parameter("glow", 5.0)
