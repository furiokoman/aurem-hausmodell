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
var is_clone := false
var _skirt: Node3D
var _m := {}               # Farben, die mit den Formen wechseln
var _sword: Node3D
var _back_sword: Node3D
var _fists: Array[Node3D] = []
var _chains: Array[MeshInstance3D] = []
var _antlers: Node3D
var _mode_key := "?"
var _t := 0.0
var _shield: MeshInstance3D
var _shield_mat: StandardMaterial3D
var shield := 0.0


func _ready() -> void:
	build(0.92, 0.53, 0.22, 0.28, 0.27, 0.43, 0.095)
	var coat := mat(coat_color)
	var dark := mat(coat_color.darkened(0.45))
	var trim := mat(trim_color, 0.05, 0.008, 3)
	var skin := mat(skin_color, 0.0, 0.01, 1)
	var hair := mat(hair_color, 0.0, 0.012, 2)
	var boots := mat(Color(0.22, 0.14, 0.12), 0.0, 0.014, 4)
	var glove := mat(skin_color, 0.0, 0.01, 1)
	var scarf := mat(scarf_color, 0.04, 0.01)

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
	var eye := mat(Color(0.05, 0.05, 0.1), 0.0, 0.0, 5)
	var shine := mat(Color(1, 1, 1), 0.7, 0.0, 5)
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
	_fists = [Kit.part(hand_l, Kit.ball(0.052, 1.15), glove, Vector3(0, -0.02, 0)), Kit.part(hand_r, Kit.ball(0.054), glove)]

	# Schwert
	var sword := Kit.joint(hand_r)
	_sword = sword
	sword.rotation_degrees.x = -90.0
	var steel := mat(blade_color, 0.12, 0.01, 3)
	Kit.part(sword, Kit.loft([[Vector3(0, -0.16, 0), 0.026, 0.026], [Vector3(0, -0.13, 0), 0.018, 0.018], [Vector3(0, 0.08, 0), 0.018, 0.018]], 8), boots)
	Kit.part(sword, Kit.loft([[Vector3(0, 0.08, 0), 0.03, 0.10], [Vector3(0, 0.115, 0), 0.026, 0.12]], 10), trim)
	Kit.part(sword, Kit.loft([
		[Vector3(0, 0.11, 0), 0.009, 0.034], [Vector3(0, 0.7, 0), 0.009, 0.036],
		[Vector3(0, BLADE_LEN - 0.10, 0), 0.008, 0.032], [Vector3(0, BLADE_LEN + 0.05, 0.02), 0.0, 0.0]], 4), steel)
	blade_low = Kit.joint(sword, Vector3(0, 0.45, 0))
	blade_tip = Kit.joint(sword, Vector3(0, BLADE_LEN + 0.04, 0))
	trail = SlashTrail.new()
	add_child(trail)
	# Beim Faustkampf steckt es auf dem Rücken.
	_back_sword = Kit.joint(j.torso, Vector3(-0.16, 0.56, 0.17))
	_back_sword.rotation_degrees = Vector3(0, 0, -145)
	Kit.part(_back_sword, Kit.loft([[Vector3(0, -0.16, 0), 0.02, 0.02], [Vector3(0, 0.08, 0), 0.02, 0.02]], 8), boots)
	Kit.part(_back_sword, Kit.loft([[Vector3(0, 0.08, 0), 0.10, 0.03], [Vector3(0, 0.115, 0), 0.12, 0.026]], 10), trim)
	Kit.part(_back_sword, Kit.loft([[Vector3(0, 0.11, 0), 0.05, 0.03], [Vector3(0, 0.95, 0), 0.045, 0.028]], 8), dark)
	_back_sword.visible = false
	# Geweih aus Licht (Wurzelwacht)
	_antlers = Kit.joint(h, Vector3(0, 0.28, 0))
	var light := Kit.light(Color(0.7, 1.0, 0.45, 0.95))
	for s: float in [-1.0, 1.0]:
		for q: Array in [[0.07, 0.0, 0.26, 28], [0.17, 0.2, 0.24, -8], [0.12, 0.12, 0.18, 70], [0.17, 0.3, 0.15, 55]]:
			Kit.part(_antlers, Kit.spike(q[2], 0.022), light, Vector3(s * q[0], q[1], 0), Vector3(0, 0, -s * q[3]))
	_antlers.visible = false
	_m = {"coat": coat, "dark": dark, "trim": trim, "scarf": scarf, "glove": glove, "steel": steel}

	# Schal: Wulst um den Hals und zwei wehende Enden
	Kit.part(j.torso, Kit.loft([
		[Vector3(0, 0.445, 0), 0.11, 0.095], [Vector3(0, 0.485, -0.01), 0.135, 0.125],
		[Vector3(0, 0.535, -0.01), 0.125, 0.115], [Vector3(0, 0.565, 0), 0.085, 0.08]], 14), scarf)
	var flat := mat(scarf_color, 0.04, 0.0)
	_m.flat = flat
	for q: Array in [[0.06, 9, 0.17], [-0.05, 7, 0.14]]:
		var r := Ribbon.new()
		r.setup(Kit.joint(j.torso, Vector3(q[0], 0.50, 0.11)), flat, q[1], 0.12, q[2])
		add_child(r)
	var tail := Ribbon.new()
	tail.setup(Kit.joint(h, Vector3(0, 0.20, 0.15)), mat(hair_color, 0.0, 0.0, 2), 5, 0.085, 0.085)
	tail.sway = 0.4
	add_child(tail)

	# Block: durchscheinender Bogen vor der Figur
	_shield_mat = Kit.light(Color(0.55, 0.8, 1.0, 0.0))
	_shield = Kit.part(self, _arc_mesh(), _shield_mat)
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	_colors(p)
	var climb: bool = p.climbing
	var rise: float = -p._vel.y / 50.0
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
		_ when climb:
			phase += delta * 10.0
			var c := sin(phase)
			target = {"torso": Vector3(-6, c * 10.0, 0), "head": Vector3(24, 0, 0), "arm_r": Vector3(150 + c * 28.0, 0, 14), "fore_r": Vector3(26, 0, 0),
				"arm_l": Vector3(150 - c * 28.0, 0, -14), "fore_l": Vector3(26, 0, 0), "leg_r": Vector3(46 - c * 30.0, 0, 12), "shin_r": Vector3(-62, 0, 0),
				"leg_l": Vector3(46 + c * 30.0, 0, -12), "shin_l": Vector3(-62, 0, 0), "blade": Vector3(0.2, -0.9, 0.5)}
			rate = 18.0
		_ when p.flying and p.state == Player.State.NORMAL and not p.charging:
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
				var up := clampf(rise / 9.0, -1.0, 1.0)
				target = {"torso": Vector3(-10 - up * 6.0, 0, 0), "head": Vector3(6, 0, 0),
					"arm_r": Vector3(-20, 0, 45 - up * 18.0), "fore_r": Vector3(25, 0, 0),
					"arm_l": Vector3(20, 0, -50 + up * 20.0), "fore_l": Vector3(30, 0, 0),
					"leg_l": Vector3(48 + up * 14.0, 0, -3), "shin_l": Vector3(-70, 0, 0),
					"leg_r": Vector3(-8, 0, 3), "shin_r": Vector3(-38 + up * 12.0, 0, 0), "blade": Vector3(0.4, -0.35, 0.75)}
				rate = 13.0
			elif speed > 0.6:
				var dir := -1.0 if local.z > speed * 0.35 else 1.0
				phase += delta * (4.6 + speed * 1.25) * dir
				var k := clampf(speed * 50.0 / PlayerData.MOVEMENT.run_speed, 0.25, 1.0)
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
	if p.charging and p.state == Player.State.NORMAL:
		_charge_pose(target, p)
		rate = 24.0
	elif p.guard and p.guard.active:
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
	elif p.guard and p.guard.helpless():
		target = {"hips_at": Vector3(0, -0.30, 0), "torso": Vector3(-34, 0, sin(_t * 9.0) * 5.0), "head": Vector3(-22, 0, 0),
			"arm_r": Vector3(20, 0, 14), "arm_l": Vector3(30, 0, -14), "leg_l": Vector3(62, 0, -5), "shin_l": Vector3(-84, 0, 0),
			"leg_r": Vector3(-8, 0, 5), "shin_r": Vector3(-68, 0, 0), "blade": Vector3(0.2, -0.95, -0.3)}
		rate = 14.0
	blend(target, rate, delta)
	_finish(delta, p, speed)


func _finish(delta: float, p: Player, speed: float) -> void:
	_skirt.rotation_degrees.x = lerpf(_skirt.rotation_degrees.x, clampf(speed * 2.6, 0, 24) + clampf(p._vel.y / 50.0 * 1.5, -12, 14), 1.0 - exp(-12.0 * delta))
	_skirt.scale.y = lerpf(_skirt.scale.y, 0.8 if p._vel.y > 100.0 else 1.0, 0.1)
	shield = move_toward(shield, 1.0 if p.guard and p.guard.active else 0.0, delta * 9.0)
	_shield_mat.albedo_color.a = shield * (0.35 + 0.6 * clampf((p.guard._flash * 5.0 if p.guard else 0.0), 0.0, 1.0))
	_shield.visible = shield > 0.01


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
	var move: Dictionary = p._move()
	var t: float = p._attack_time
	var air := not p.is_on_floor()
	var start: float = move.startup
	if p.is_fist():
		_punch(delta, p, move, t, air)
		return
	var index: int = mini(p._combo_index, SWINGS.size() - 1)
	if t < start:
		_swing_k = 0.0
		blend(_swing_pose(index, 0.0, air), 34.0, delta)
		return
	var k := clampf((t - start) / float(move.active), 0.0, 1.0)
	k = 1.0 - pow(1.0 - k, 2.2)
	if _swing_k < 1.0:
		var aura: Color = p.aura_sheet._aura()
		trail.color = Color(1.0, 0.72, 0.3) if p._combo_index == p._combo().size() - 1 else Color(0.5, 0.8, 1.0)
		if p.skills.has_mode("bankai"):
			trail.color = Color(1.0, 0.42, 0.1)
		elif aura.a > 0.0:
			trail.color = aura.lerp(trail.color, 0.5)
		if _swing_k == 0.0:
			trail.cut()
		for i in range(1, 7):
			pose = _with_all(_swing_pose(index, lerpf(_swing_k, k, i / 6.0), air))
			apply()
			trail.add(blade_low.global_position, blade_tip.global_position, delta * (1.0 - i / 6.0))
		_swing_k = k
	else:
		blend(_swing_pose(index, 1.0, air), 20.0, delta)


## Faustkampf: abwechselnd rechts und links, die Faust fliegt an der Kette.
func _punch(delta: float, p: Player, move: Dictionary, t: float, air: bool) -> void:
	var start: float = move.startup
	var left: bool = p._combo_index % 2 == 1
	var high: float = float(move.get("punch", 0.0)) * 26.0
	var k := 0.0 if t < start else 1.0 - pow(1.0 - clampf((t - start) / float(move.active), 0.0, 1.0), 3.0)
	var hit := {"arm": Vector3(86.0 + high, 0, 0), "fore": Vector3(4, 0, 0)}
	var guard_arm := {"arm": Vector3(48, 0, 0), "fore": Vector3(98, 0, 0)}
	var out := {"torso": Vector3(-8 - 10.0 * k, (-30.0 if left else 30.0) * (2.0 * k - 0.6), 0), "head": Vector3(6, (20.0 if left else -20.0) * k, 0)}
	var a: Vector3 = guard_arm.arm.lerp(hit.arm, k)
	var f: Vector3 = guard_arm.fore.lerp(hit.fore, k)
	out["arm_l" if left else "arm_r"] = a
	out["fore_l" if left else "fore_r"] = f
	out["arm_r" if left else "arm_l"] = guard_arm.arm + Vector3(0, 0, 14.0 if left else -14.0)
	out["fore_r" if left else "fore_l"] = guard_arm.fore
	if air:
		out.merge({"leg_l": Vector3(55, 0, 0), "shin_l": Vector3(-80, 0, 0), "leg_r": Vector3(-15, 0, 0), "shin_r": Vector3(-50, 0, 0)})
	else:
		out.merge({"hips_at": Vector3(0, -0.1, 0), "leg_l": Vector3(38, 0, -4), "shin_l": Vector3(-42, 0, 0), "leg_r": Vector3(-28, 0, 5), "shin_r": Vector3(-16, 0, 0)})
	blend(out, 46.0, delta)
	# Je mehr Faustkampf, desto weiter fliegt sie.
	var reach := maxf(0.0, 40.0 * p.stat("reach_mult") * p.fist_reach() - 34.0) / 50.0 * k * (1.0 if t < start + float(move.active) + 0.05 else 0.4)
	var fist: Node3D = _fists[0 if left else 1]
	fist.top_level = reach > 0.05
	if reach > 0.05:
		var hand: Node3D = hand_l if left else hand_r
		var dir := p.ahead() + Vector3.UP * float(move.get("punch", 0.0)) * 0.4
		fist.global_position = hand.global_position + dir * reach
		trail.color = Color(1.0, 0.85, 0.5)
		if _swing_k == 0.0:
			trail.cut()
		_swing_k = 1.0
		trail.add(fist.global_position + Vector3.DOWN * 0.08, fist.global_position + Vector3.UP * 0.08)
	else:
		_swing_k = 0.0


func _charge_pose(target: Dictionary, p: Player) -> void:
	var up := rad_to_deg(p.skills.aim)
	if p.skills.charge_skill == "getsuga" and not p.skills.beam_on:
		target.torso = Vector3(6, -44, 0)
		target.head = Vector3(0, 40, 0)
		target.arm_r = Vector3(150 + up * 0.4, -60, 0)
		target.fore_r = Vector3(40, 0, 0)
		target.arm_l = Vector3(70 + up, 20, 0)
		target.blade = Vector3(-0.2, 0.9, 0.5)
	else:
		target.torso = Vector3(-14, 0, 0)
		target.arm_r = Vector3(84 + up, 14, 0)
		target.fore_r = Vector3(12, 0, 0)
		target.arm_l = Vector3(84 + up, -14, 0)
		target.fore_l = Vector3(12, 0, 0)
		target.blade = Vector3(0.7, -0.2, 0.6)
	target.hips_at = Vector3(0, -0.12, 0)
	target.leg_l = Vector3(38, 6, -6)
	target.shin_l = Vector3(-46, 0, 0)
	target.leg_r = Vector3(-20, -12, 8)
	target.shin_r = Vector3(-30, 0, 0)


## Mantel, Schal, Klinge je nach Pfad und Form, wie im 2D-Spiel (player.gd).
func _colors(p: Player) -> void:
	var modes: Array = p.skills.modes
	var ssj: int = p.skills.ssj_stage
	var path := GameState.dominant_path()
	var fist: bool = p.is_fist()
	var hurt: bool = p.state == Player.State.HURT
	var forged := Economy.weapon("sword")
	var key := "%s%d%s%s%s%s" % [modes, ssj, path, fist, hurt, forged]
	if fist:
		_sword.visible = false
	for i in 2:
		if p.state != Player.State.ATTACK and _fists[i].top_level:
			_fists[i].top_level = false
			_fists[i].transform = Transform3D(Basis(), Vector3(0, -0.02, 0) if i == 0 else Vector3.ZERO)
	if key == _mode_key:
		return
	_mode_key = key
	var coat := coat_color
	var trim := trim_color
	var scarf := scarf_color
	match path:
		"technique": scarf = Color(0.35, 0.75, 0.45)
		"shadow": scarf = Color(0.56, 0.42, 0.85)
		"power": scarf = Color(0.3, 0.5, 0.95)
	var blade := blade_color
	var glow := 0.35
	if forged != "":
		blade = EconomyData.WEAPONS[forged].color
	if ssj > 0:
		trim = Color(1.0, 0.9, 0.5)
		scarf = Color(1.0, 0.8, 0.3) if ssj < 4 else Color(0.95, 0.95, 1.0)
	if "sage" in modes:
		trim = Color(0.65, 0.9, 0.35)
		scarf = Color(0.35, 0.65, 0.25)
	if "gear" in modes:
		trim = Color(0.7, 0.95, 1.0)
		scarf = Color(0.2, 0.6, 0.95)
		coat = coat.lerp(Color(0.15, 0.45, 0.8), 0.55)
		blade = Color(0.35, 0.75, 1.0)
		glow = 0.9
	if "bankai" in modes:
		coat = Color(0.33, 0.31, 0.33)
		scarf = Color(1.0, 0.45, 0.12)
		blade = Color(1.0, 0.42, 0.1)
		glow = 2.2
	if "dusk" in modes:
		scarf = Color(0.56, 0.55, 0.95)
		if modes.size() == 1:
			coat = Color(0.17, 0.15, 0.32)
			trim = Color(0.75, 0.74, 1.0)
	if fist and modes.is_empty():
		coat = coat.lerp(Color(0.35, 0.2, 0.12), 0.6)
	if is_clone:
		coat = coat.lerp(Color(0.62, 0.72, 0.95), 0.6)
		scarf = scarf.lerp(Color(0.7, 0.78, 1.0), 0.6)
		trim = trim.lerp(Color(0.8, 0.86, 1.0), 0.6)
	if hurt:
		coat = coat.lerp(Color(0.9, 0.3, 0.3), 0.6)
	_paint("coat", coat, 0.25 if is_clone else 0.0)
	_paint("dark", coat.darkened(0.45), 0.2 if is_clone else 0.0)
	_paint("trim", trim, 0.1 if modes.is_empty() else 0.7)
	_paint("scarf", scarf, 0.12 if modes.is_empty() else 0.5)
	_paint("flat", scarf, 0.12 if modes.is_empty() else 0.5)
	_paint("steel", blade, glow)
	var iron: bool = GameState.has_perk("fist", "armament") or "gear" in modes
	_paint("glove", Color(0.5, 0.55, 0.62) if iron else skin_color, 0.0)
	for f in _fists:
		f.scale = Vector3.ONE * ((1.7 if "gear" in modes else 1.25) if fist else 1.0)
	_sword.visible = not fist
	_back_sword.visible = fist
	_antlers.visible = "sage" in modes
	_antlers.scale = Vector3.ONE * (0.9 + 0.12 * MasteryData.evo_stage(GameState.prof_level("sage")))


func _paint(what: String, c: Color, glow: float) -> void:
	_m[what].set_shader_parameter("color", c)
	_m[what].set_shader_parameter("glow", glow)


func _with_all(target: Dictionary) -> Dictionary:
	var out := {}
	for n: String in pose:
		out[n] = target.get(n, Vector3.ZERO)
	return out
