class_name HeroLook
extends Rig
## Die Wacht: dunkler Mantel, goldener Gürtel, roter Schal, braunes Haar mit
## Zopf und ein langes Schwert. Farben wie im 2D-Spiel (player.gd).

var coat_color := Color(0.13, 0.25, 0.34)
var trim_color := Color(0.86, 0.68, 0.32)
var skin_color := Color(1.0, 0.80, 0.64)
var hair_color := Color(0.58, 0.32, 0.18)
var scarf_color := Color(0.92, 0.17, 0.22)
var blade_color := Color(0.82, 0.89, 1.0)
const BLADE_LEN := 1.18

var trail: SlashTrail
var blade_low: Node3D
var blade_tip: Node3D
var phase := 0.0
var _skirt: Node3D
var _t := 0.0
var _sail: MeshInstance3D
var _shield: MeshInstance3D
var _shield_mat: StandardMaterial3D
var shield := 0.0


func _ready() -> void:
	build(0.92, 0.53, 0.22, 0.28, 0.27, 0.43, 0.095)
	var coat := mat(coat_color)
	var dark := mat(coat_color.darkened(0.45))
	var trim := mat(trim_color, 0.1, 0.008)
	var skin := mat(skin_color, 0.0, 0.01)
	var hair := mat(hair_color, 0.0, 0.012)
	var boots := mat(Color(0.22, 0.14, 0.12))
	var scarf := mat(scarf_color, 0.12, 0.01)

	# Rumpf mit breiten Schultern, Kragen, Gürtel
	Kit.part(j.torso, Kit.loft([
		[Vector3(0, -0.04, 0), 0.135, 0.105], [Vector3(0, 0.08, 0), 0.13, 0.10],
		[Vector3(0, 0.28, 0), 0.19, 0.13], [Vector3(0, 0.41, 0), 0.20, 0.125],
		[Vector3(0, 0.48, 0), 0.12, 0.09], [Vector3(0, 0.54, 0), 0.065, 0.065]], 16), coat)
	Kit.part(j.torso, Kit.loft([[Vector3(0, 0.02, 0), 0.145, 0.115], [Vector3(0, 0.075, 0), 0.143, 0.113]], 16), trim)
	Kit.part(j.torso, Kit.box(Vector3(0.07, 0.07, 0.03)), trim, Vector3(0, 0.05, -0.12))
	# Goldene Naht auf der Brust
	Kit.part(j.torso, Kit.box(Vector3(0.022, 0.30, 0.012)), trim, Vector3(0, 0.26, -0.122), Vector3(5, 0, 0))
	# Mantelschoß, schwingt mit
	_skirt = Kit.joint(j.hips, Vector3(0, 0.03, 0))
	Kit.part(_skirt, Kit.loft([
		[Vector3(0, -0.40, 0.03), 0.27, 0.235], [Vector3(0, -0.385, 0.03), 0.268, 0.233],
		[Vector3(0, -0.15, 0), 0.19, 0.16], [Vector3(0, 0.02, 0), 0.138, 0.108]], 16), coat)
	Kit.part(_skirt, Kit.loft([[Vector3(0, -0.405, 0.03), 0.274, 0.239], [Vector3(0, -0.375, 0.03), 0.27, 0.235]], 16), trim)

	# Kopf, Gesicht, Haar
	var h: Node3D = j.head
	Kit.part(h, Kit.limb(0.06, 0.055, 0.055), skin, Vector3(0, 0.04, 0))
	Kit.part(h, Kit.loft([
		[Vector3(0, 0.035, -0.03), 0.045, 0.05], [Vector3(0, 0.075, -0.015), 0.095, 0.105],
		[Vector3(0, 0.15, 0), 0.128, 0.13], [Vector3(0, 0.23, 0), 0.125, 0.128],
		[Vector3(0, 0.29, 0), 0.08, 0.085], [Vector3(0, 0.31, 0), 0.02, 0.02]], 16), skin)
	var eye := mat(Color(0.05, 0.05, 0.1), 0.0, 0.0)
	var shine := mat(Color(1, 1, 1), 0.7, 0.0)
	for s: float in [-1.0, 1.0]:
		Kit.part(h, Kit.ball(0.022, 1.7), eye, Vector3(s * 0.050, 0.155, -0.118), Vector3(0, -s * 16, 0), Vector3(0.9, 1, 0.45))
		Kit.part(h, Kit.ball(0.007), shine, Vector3(s * 0.050 + 0.008, 0.17, -0.130))
		Kit.part(h, Kit.box(Vector3(0.055, 0.012, 0.012)), hair, Vector3(s * 0.052, 0.208, -0.124), Vector3(0, -s * 18, s * 10))
		Kit.part(h, Kit.ball(0.028), skin, Vector3(s * 0.128, 0.15, 0.005))
	Kit.part(h, Kit.loft([
		[Vector3(0, 0.10, 0.075), 0.085, 0.05], [Vector3(0, 0.17, 0.045), 0.137, 0.105],
		[Vector3(0, 0.235, 0.012), 0.146, 0.143], [Vector3(0, 0.30, 0.005), 0.115, 0.12],
		[Vector3(0, 0.345, 0.02), 0.04, 0.05]], 16), hair)
	for q: Array in [[-0.09, 0.27, -0.085, -128, 28, 0.13], [-0.03, 0.285, -0.105, -138, 10, 0.12],
			[0.045, 0.285, -0.10, -132, -16, 0.14], [0.105, 0.265, -0.065, -122, -38, 0.12],
			[-0.10, 0.31, 0.03, 40, 24, 0.17], [0.0, 0.335, 0.02, 55, 0, 0.21], [0.10, 0.31, 0.03, 40, -24, 0.17],
			[-0.11, 0.22, 0.07, 95, 24, 0.15], [0.11, 0.22, 0.07, 95, -24, 0.15], [0.0, 0.26, 0.09, 80, 0, 0.18]]:
		Kit.part(h, Kit.spike(q[5], 0.045), hair, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], 0))
	Kit.part(h, Kit.ball(0.034), trim, Vector3(0, 0.20, 0.15))

	# Arme und Beine
	for s: String in ["r", "l"]:
		Kit.part(j["arm_" + s], Kit.ball(0.082), coat)
		Kit.part(j["arm_" + s], Kit.limb(0.28, 0.068, 0.055), coat)
		Kit.part(j["fore_" + s], Kit.limb(0.22, 0.056, 0.05), dark)
		Kit.part(j["fore_" + s], Kit.loft([[Vector3(0, -0.225, 0), 0.062, 0.062], [Vector3(0, -0.18, 0), 0.066, 0.066]]), trim)
		Kit.part(j["leg_" + s], Kit.limb(0.43, 0.088, 0.066), dark)
		Kit.part(j["shin_" + s], Kit.limb(0.40, 0.067, 0.056), boots)
		Kit.part(j["shin_" + s], Kit.loft([
			[Vector3(0, -0.49, -0.055), 0.058, 0.125], [Vector3(0, -0.455, -0.05), 0.062, 0.12],
			[Vector3(0, -0.40, -0.01), 0.055, 0.065]], 12), boots)
		Kit.part(j["shin_" + s], Kit.loft([[Vector3(0, -0.10, 0), 0.075, 0.075], [Vector3(0, -0.055, 0), 0.078, 0.078]]), trim)
	Kit.part(hand_l, Kit.ball(0.052, 1.15), skin, Vector3(0, -0.02, 0))
	Kit.part(hand_r, Kit.ball(0.054), skin)

	# Schwert
	var sword := Kit.joint(hand_r)
	sword.rotation_degrees.x = -90.0
	var steel := mat(blade_color, 0.35, 0.01)
	Kit.part(sword, Kit.loft([[Vector3(0, -0.16, 0), 0.026, 0.026], [Vector3(0, -0.13, 0), 0.018, 0.018], [Vector3(0, 0.08, 0), 0.018, 0.018]], 8), boots)
	Kit.part(sword, Kit.loft([[Vector3(0, 0.08, 0), 0.03, 0.10], [Vector3(0, 0.115, 0), 0.026, 0.12]], 10), trim)
	Kit.part(sword, Kit.loft([
		[Vector3(0, 0.11, 0), 0.009, 0.034], [Vector3(0, 0.7, 0), 0.009, 0.036],
		[Vector3(0, BLADE_LEN - 0.10, 0), 0.008, 0.032], [Vector3(0, BLADE_LEN + 0.05, 0.02), 0.0, 0.0]], 4), steel)
	blade_low = Kit.joint(sword, Vector3(0, 0.45, 0))
	blade_tip = Kit.joint(sword, Vector3(0, BLADE_LEN + 0.04, 0))
	trail = SlashTrail.new()
	add_child(trail)

	# Schal: Wulst um den Hals und zwei wehende Enden
	Kit.part(j.torso, Kit.loft([
		[Vector3(0, 0.445, 0), 0.11, 0.095], [Vector3(0, 0.485, -0.01), 0.135, 0.125],
		[Vector3(0, 0.535, -0.01), 0.125, 0.115], [Vector3(0, 0.565, 0), 0.085, 0.08]], 14), scarf)
	var flat := mat(scarf_color, 0.12, 0.0)
	for q: Array in [[0.06, 9, 0.17], [-0.05, 7, 0.14]]:
		var r := Ribbon.new()
		r.setup(Kit.joint(j.torso, Vector3(q[0], 0.50, 0.11)), flat, q[1], 0.12, q[2])
		add_child(r)
	var tail := Ribbon.new()
	tail.setup(Kit.joint(h, Vector3(0, 0.20, 0.15)), mat(hair_color, 0.0, 0.0), 5, 0.085, 0.085)
	tail.sway = 0.4
	add_child(tail)

	_sail = Kit.part(j.torso, _sail_mesh(), mat(scarf_color, 0.25, 0.0), Vector3(0, 0.52, 0.12))
	_sail.scale = Vector3.ONE * 0.01

	# Block: durchscheinender Bogen vor der Figur
	_shield_mat = Kit.light(Color(0.55, 0.8, 1.0, 0.0))
	_shield = Kit.part(self, _arc_mesh(), _shield_mat)
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Der Schal als Segel zum Gleiten
func _sail_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [1.0, -1.0]:
		for i in 8:
			for k in 2:
				var at := func(u: float, v: float) -> Vector3:
					return Vector3((u - 0.5) * 1.9, sin(u * PI) * 0.42 - absf(u - 0.5) * 0.1 + v * 0.12, (v - 0.35) * 0.95 * (0.35 + sin(u * PI)))
				var a: Vector3 = at.call(i / 8.0, k / 2.0)
				var b: Vector3 = at.call((i + 1) / 8.0, k / 2.0)
				var c: Vector3 = at.call((i + 1) / 8.0, (k + 1) / 2.0)
				var d: Vector3 = at.call(i / 8.0, (k + 1) / 2.0)
				for q: Vector3 in ([a, b, c, a, c, d] if side > 0.0 else [a, c, b, a, d, c]):
					st.add_vertex(q)
	st.generate_normals()
	return st.commit()


func _arc_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 25:
		var a := lerpf(-1.15, 1.15, i / 24.0)
		var d := Vector3(sin(a), 0, -cos(a)) * 0.85
		var fade := cos(a * 1.35)
		for y: float in [0.35, 1.6]:
			st.set_color(Color(1, 1, 1, maxf(0.0, fade) * (0.25 if y < 1.0 else 1.0)))
			st.add_vertex(d + Vector3(0, y, 0))
	return st.commit()


## Haltung für diesen Moment. v = Tempo aus Sicht der Figur (x rechts, z hinten).
func animate(delta: float, p: Player) -> void:
	_t += delta
	var local := p.look_velocity()
	var speed := Vector2(local.x, local.z).length()
	var target := {}
	var rate := 16.0
	var idle := {
		"hips_at": Vector3(0, -0.035 + sin(_t * 2.2) * 0.008, 0),
		"torso": Vector3(-4, -14, 0), "head": Vector3(2, 14, 0), "hips": Vector3(0, -12, 0),
		"arm_r": Vector3(8, 0, 20 + sin(_t * 2.2) * 2.0), "fore_r": Vector3(30, 0, 0),
		"arm_l": Vector3(10, 0, -14 - sin(_t * 2.2) * 2.0), "fore_l": Vector3(28, 0, 0),
		"leg_l": Vector3(16, 8, -5), "shin_l": Vector3(-20, 0, 0),
		"leg_r": Vector3(-10, -14, 6), "shin_r": Vector3(-14, 0, 0),
		"blade": Vector3(0.35, -0.55, -0.75),
	}
	match p.state:
		Player.State.DEAD:
			target = {"hips_at": Vector3(0, -0.74, 0.1), "hips": Vector3(82, 0, 0), "torso": Vector3(4, 6, 0), "head": Vector3(8, 30, 0),
				"arm_r": Vector3(20, 0, 60), "arm_l": Vector3(10, 0, -55), "fore_l": Vector3(20, 0, 0),
				"leg_r": Vector3(4, 0, 10), "leg_l": Vector3(12, 0, -8), "shin_l": Vector3(-20, 0, 0), "blade": Vector3(0.9, -0.3, 0.1)}
			rate = 9.0
		Player.State.HURT:
			target = {"hips_at": Vector3(0, -0.08, 0.05), "torso": Vector3(24, 18, 0), "head": Vector3(18, 0, 0),
				"arm_r": Vector3(35, 0, 50), "fore_r": Vector3(30, 0, 0), "arm_l": Vector3(40, 0, -55), "fore_l": Vector3(40, 0, 0),
				"leg_l": Vector3(34, 0, -6), "shin_l": Vector3(-30, 0, 0), "leg_r": Vector3(-12, 0, 8), "shin_r": Vector3(-24, 0, 0), "blade": Vector3(0.6, 0.2, -0.6)}
			rate = 30.0
		Player.State.DASH:
			target = {"hips_at": Vector3(0, -0.26, 0), "torso": Vector3(-42, 10, 0), "head": Vector3(32, 0, 0),
				"arm_r": Vector3(-45, 0, 25), "fore_r": Vector3(10, 0, 0), "arm_l": Vector3(-50, 0, -25), "fore_l": Vector3(20, 0, 0),
				"leg_l": Vector3(70, 0, 0), "shin_l": Vector3(-75, 0, 0), "leg_r": Vector3(-35, 0, 0), "shin_r": Vector3(-20, 0, 0), "blade": Vector3(0.25, 0.1, 1.0)}
			rate = 38.0
		Player.State.CLIMB:
			phase += delta * p.velocity.length() * 2.2
			var c := sin(phase)
			target = {"torso": Vector3(-6, c * 10.0, 0), "head": Vector3(24, 0, 0), "arm_r": Vector3(150 + c * 28.0, 0, 14), "fore_r": Vector3(26, 0, 0),
				"arm_l": Vector3(150 - c * 28.0, 0, -14), "fore_l": Vector3(26, 0, 0), "leg_r": Vector3(46 - c * 30.0, 0, 12), "shin_r": Vector3(-62, 0, 0),
				"leg_l": Vector3(46 + c * 30.0, 0, -12), "shin_l": Vector3(-62, 0, 0), "blade": Vector3(0.2, -0.9, 0.5)}
			rate = 18.0
		Player.State.GLIDE:
			var w := sin(_t * 5.0) * 3.0
			target = {"torso": Vector3(-34, 0, w), "head": Vector3(26, 0, 0), "arm_r": Vector3(24, 0, 128 + w), "fore_r": Vector3(18, 0, 0),
				"arm_l": Vector3(24, 0, -128 + w), "fore_l": Vector3(18, 0, 0), "leg_r": Vector3(-26, 0, 8), "shin_r": Vector3(-26, 0, 0),
				"leg_l": Vector3(-14, 0, -8), "shin_l": Vector3(-44, 0, 0), "blade": Vector3(0.6, 0.1, 0.8)}
			rate = 12.0
		Player.State.ATTACK:
			_attack(delta, p)
			_finish(delta, p, speed)
			return
		_:
			if not p.is_on_floor():
				var up := clampf(p.velocity.y / 9.0, -1.0, 1.0)
				target = {"torso": Vector3(-10 - up * 6.0, 0, 0), "head": Vector3(6, 0, 0),
					"arm_r": Vector3(-20, 0, 45 - up * 18.0), "fore_r": Vector3(25, 0, 0),
					"arm_l": Vector3(20, 0, -50 + up * 20.0), "fore_l": Vector3(30, 0, 0),
					"leg_l": Vector3(48 + up * 14.0, 0, -3), "shin_l": Vector3(-70, 0, 0),
					"leg_r": Vector3(-8, 0, 3), "shin_r": Vector3(-38 + up * 12.0, 0, 0), "blade": Vector3(0.4, -0.35, 0.75)}
				rate = 13.0
			elif speed > 0.6:
				var dir := -1.0 if local.z > speed * 0.35 else 1.0
				phase += delta * (4.6 + speed * 1.25) * dir
				var k := clampf(speed / PlayerData.MOVEMENT.run_speed, 0.25, 1.0)
				target = Rig.run_pose(phase, k)
				target.torso.x *= dir
				target.arm_r = Vector3(-28 - sin(phase) * 12.0, 0, 22)
				target.fore_r = Vector3(22, 0, 0)
				target.blade = Vector3(0.35, -0.25, 0.85)
				# Seitwärts und schräg: die Hüfte dreht sich in die Laufrichtung.
				target.hips.y += rad_to_deg(atan2(-local.x * dir, -local.z * dir)) * 0.6
				target.torso.y -= rad_to_deg(atan2(-local.x * dir, -local.z * dir)) * 0.5
				rate = 22.0
			else:
				target = idle
				rate = 11.0
	if p.guarding:
		target.torso = Vector3(-8, 24, 0)
		target.head = Vector3(4, -20, 0)
		target.arm_r = Vector3(62, 38, 0)
		target.fore_r = Vector3(58, 0, 0)
		target.arm_l = Vector3(66, -30, 0)
		target.fore_l = Vector3(70, 0, 0)
		target.blade = Vector3(-0.82, 0.55, -0.12)
		if speed < 0.6:
			target.hips_at = Vector3(0, -0.12, 0)
			target.leg_l = Vector3(38, 6, -6)
			target.shin_l = Vector3(-46, 0, 0)
			target.leg_r = Vector3(-16, -12, 8)
			target.shin_r = Vector3(-34, 0, 0)
		rate = 30.0
	elif p.broken > 0.0:
		target = {"hips_at": Vector3(0, -0.30, 0), "torso": Vector3(-34, 0, sin(_t * 9.0) * 5.0), "head": Vector3(-22, 0, 0),
			"arm_r": Vector3(20, 0, 14), "arm_l": Vector3(30, 0, -14), "leg_l": Vector3(62, 0, -5), "shin_l": Vector3(-84, 0, 0),
			"leg_r": Vector3(-8, 0, 5), "shin_r": Vector3(-68, 0, 0), "blade": Vector3(0.2, -0.95, -0.3)}
		rate = 14.0
	blend(target, rate, delta)
	_finish(delta, p, speed)


func _finish(delta: float, p: Player, speed: float) -> void:
	_skirt.rotation_degrees.x = lerpf(_skirt.rotation_degrees.x, clampf(speed * 2.6, 0, 24) + clampf(-p.velocity.y * 1.5, -12, 14), 1.0 - exp(-12.0 * delta))
	_skirt.scale.y = lerpf(_skirt.scale.y, 0.8 if p.velocity.y < -2.0 else 1.0, 0.1)
	shield = move_toward(shield, 1.0 if p.guarding else 0.0, delta * 9.0)
	_shield_mat.albedo_color.a = shield * (0.35 + 0.6 * clampf(p.guard_flash, 0.0, 1.0))
	_shield.visible = shield > 0.01
	_sail.scale = _sail.scale.lerp(Vector3.ONE * (1.0 if p.state == Player.State.GLIDE else 0.01), 1.0 - exp(-14.0 * delta))
	_sail.visible = _sail.scale.x > 0.05


## Von welcher Haltung in welche ein Hieb geht.
const SWINGS := [
	[{"arm_r": Vector3(118, -120, 0), "fore_r": Vector3(38, 0, 0), "torso": Vector3(-4, -46, 0), "arm_l": Vector3(45, 30, -10)},
	 {"arm_r": Vector3(62, 72, 0), "fore_r": Vector3(6, 0, 0), "torso": Vector3(-14, 46, 0), "arm_l": Vector3(-35, 0, -32)}],
	[{"arm_r": Vector3(70, 88, 0), "fore_r": Vector3(42, 0, 0), "torso": Vector3(-10, 50, 0), "arm_l": Vector3(-20, 0, -30)},
	 {"arm_r": Vector3(106, -100, 0), "fore_r": Vector3(4, 0, 0), "torso": Vector3(-8, -48, 0), "arm_l": Vector3(30, 0, -48)}],
	[{"arm_r": Vector3(205, -8, 0), "fore_r": Vector3(48, 0, 0), "torso": Vector3(20, -14, 0), "arm_l": Vector3(195, 18, 0), "fore_l": Vector3(50, 0, 0)},
	 {"arm_r": Vector3(34, 14, 0), "fore_r": Vector3(4, 0, 0), "torso": Vector3(-44, 8, 0), "arm_l": Vector3(38, -24, 0), "fore_l": Vector3(16, 0, 0)}],
]


func _swing_pose(index: int, k: float, air: bool) -> Dictionary:
	var a: Dictionary = SWINGS[index][0]
	var b: Dictionary = SWINGS[index][1]
	var out := {}
	for n: String in ["arm_r", "fore_r", "torso", "arm_l", "fore_l"]:
		out[n] = Vector3(a.get(n, Vector3(35, 0, 0))).lerp(b.get(n, Vector3(35, 0, 0)), k)
	out.head = Vector3(-out.torso.x * 0.7, -out.torso.y * 0.75, 0)
	out.hips = Vector3(0, out.torso.y * 0.3, 0)
	if air:
		out.leg_l = Vector3(55, 0, 0)
		out.shin_l = Vector3(-80, 0, 0)
		out.leg_r = Vector3(-15, 0, 0)
		out.shin_r = Vector3(-50, 0, 0)
	else:
		var deep := 1.0 if index < 2 else lerpf(0.35, 1.5, k)
		out.hips_at = Vector3(0, -0.13 * deep, 0)
		out.leg_l = Vector3(44, 0, -4) * minf(deep, 1.25)
		out.shin_l = Vector3(-46, 0, 0) * minf(deep, 1.25)
		out.leg_r = Vector3(-34, 0, 5) * minf(deep, 1.25)
		out.shin_r = Vector3(-18, 0, 0)
	# Die Klinge verlängert den Arm.
	var arm := Basis.from_euler(out.arm_r * (PI / 180.0)) * Basis.from_euler(out.fore_r * (PI / 180.0))
	out.blade = (arm * Vector3(0, -1, -0.35 * (1.0 - k))).normalized()
	return out


var _swing_k := 0.0


func _attack(delta: float, p: Player) -> void:
	var move: Dictionary = PlayerData.COMBO[p.combo_index]
	var t := p.attack_time
	var air := not p.is_on_floor()
	if t < move.startup:
		_swing_k = 0.0
		blend(_swing_pose(p.combo_index, 0.0, air), 34.0, delta)
		return
	var k := clampf((t - move.startup) / move.active, 0.0, 1.0)
	k = 1.0 - pow(1.0 - k, 2.2)
	if _swing_k < 1.0:
		trail.color = Color(1.0, 0.72, 0.3) if p.combo_index == 2 else Color(0.5, 0.8, 1.0)
		if _swing_k == 0.0:
			trail.cut()
		# Zwischenschritte, damit die Bahn rund ist.
		for i in range(1, 7):
			pose = _with_all(_swing_pose(p.combo_index, lerpf(_swing_k, k, i / 6.0), air))
			apply()
			trail.add(blade_low.global_position, blade_tip.global_position, delta * (1.0 - i / 6.0))
		_swing_k = k
	else:
		blend(_swing_pose(p.combo_index, 1.0, air), 20.0, delta)


func _with_all(target: Dictionary) -> Dictionary:
	var out := {}
	for n: String in pose:
		out[n] = target.get(n, Vector3.ZERO)
	return out
