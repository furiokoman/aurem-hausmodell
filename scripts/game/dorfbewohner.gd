class_name Dorfbewohner
extends Rig
## Ein Mensch aus Ascheheim, der am Kamin steht. Aussehen: data/orte.gd (PEOPLE).

var data: Dictionary
var _t := randf() * 9.0


func _ready() -> void:
	var o: Dictionary = data.look
	build(0.9, 0.52, 0.21, 0.27, 0.26, 0.42, 0.09)
	scale = Vector3.ONE * float(o.get("size", 1.0))
	var coat := mat(o.coat)
	var dark := mat(Color(o.coat).darkened(0.45))
	var skin := mat(Color(0.96, 0.77, 0.62), 0.0, 0.01)
	var hair := mat(o.hair, 0.0, 0.012)
	var apron := mat(Color(0.88, 0.82, 0.70), 0.0, 0.008)
	Kit.part(j.torso, Kit.loft([[Vector3(0, -0.04, 0), 0.15, 0.12], [Vector3(0, 0.25, 0), 0.185, 0.135], [Vector3(0, 0.42, 0), 0.19, 0.125], [Vector3(0, 0.54, 0), 0.065, 0.065]], 14), coat)
	Kit.part(j.hips, Kit.loft([[Vector3(0, -0.62, 0), 0.25, 0.23], [Vector3(0, -0.3, 0), 0.2, 0.17], [Vector3(0, 0.03, 0), 0.15, 0.12]], 14), dark)
	Kit.part(j.hips, Kit.loft([[Vector3(0, -0.5, -0.17), 0.13, 0.05], [Vector3(0, -0.2, -0.1), 0.13, 0.06], [Vector3(0, 0.05, -0.06), 0.12, 0.07]], 10), apron)
	var h: Node3D = j.head
	Kit.part(h, Kit.loft([[Vector3(0, 0.03, -0.03), 0.05, 0.05], [Vector3(0, 0.08, -0.01), 0.1, 0.105], [Vector3(0, 0.17, 0), 0.13, 0.13], [Vector3(0, 0.26, 0), 0.11, 0.115], [Vector3(0, 0.31, 0), 0.03, 0.03]], 14), skin)
	Kit.part(h, Kit.loft([[Vector3(0, 0.06, 0.08), 0.1, 0.05], [Vector3(0, 0.18, 0.045), 0.142, 0.11], [Vector3(0, 0.26, 0.01), 0.145, 0.14], [Vector3(0, 0.34, 0.01), 0.06, 0.07]], 14), hair)
	if data.id == "brann":
		Kit.part(h, Kit.loft([[Vector3(0, -0.06, -0.1), 0.03, 0.03], [Vector3(0, 0.05, -0.08), 0.1, 0.07], [Vector3(0, 0.12, -0.07), 0.12, 0.08]], 10), hair)
	elif data.id != "tilo":
		Kit.part(h, Kit.ball(0.07), hair, Vector3(0, 0.3, 0.1))
	var eye := mat(Color(0.05, 0.05, 0.1), 0.0, 0.0)
	for s: float in [-1.0, 1.0]:
		Kit.part(h, Kit.ball(0.02, 1.6), eye, Vector3(s * 0.05, 0.165, -0.118))
	for s: String in ["r", "l"]:
		Kit.part(j["arm_" + s], Kit.limb(0.27, 0.07, 0.055), coat)
		Kit.part(j["fore_" + s], Kit.limb(0.22, 0.055, 0.045), coat)
		Kit.part(j["leg_" + s], Kit.limb(0.42, 0.085, 0.065), dark)
		Kit.part(j["shin_" + s], Kit.limb(0.42, 0.065, 0.06), dark)
	Kit.part(hand_r, Kit.ball(0.05), skin)
	Kit.part(hand_l, Kit.ball(0.05), skin)
	var wood := mat(Color(0.42, 0.28, 0.18), 0.0, 0.008)
	var iron := mat(Color(0.6, 0.63, 0.7), 0.1, 0.008)
	var item := Kit.joint(hand_r)
	item.rotation_degrees.x = -90
	match o.get("item", ""):
		"stick":
			Kit.part(item, Kit.loft([[Vector3(0, -0.8, 0), 0.02, 0.02], [Vector3(0, 0.5, 0), 0.025, 0.025], [Vector3(0, 0.6, 0), 0.05, 0.05]], 8), wood)
		"hammer":
			Kit.part(item, Kit.loft([[Vector3(0, -0.15, 0), 0.018, 0.018], [Vector3(0, 0.4, 0), 0.018, 0.018]], 8), wood)
			Kit.part(item, Kit.box(Vector3(0.12, 0.12, 0.26)), iron, Vector3(0, 0.42, 0))
		"bottle":
			Kit.part(item, Kit.loft([[Vector3(0, 0, 0), 0.05, 0.05], [Vector3(0, 0.12, 0), 0.055, 0.055], [Vector3(0, 0.17, 0), 0.02, 0.02], [Vector3(0, 0.24, 0), 0.022, 0.022]], 10), mat(Color(0.4, 0.9, 0.55), 0.4, 0.008))
		"wrench":
			Kit.part(item, Kit.loft([[Vector3(0, -0.1, 0), 0.02, 0.012], [Vector3(0, 0.34, 0), 0.02, 0.012]], 6), iron)
			for s: float in [-1.0, 1.0]:
				Kit.part(item, Kit.box(Vector3(0.03, 0.09, 0.03)), iron, Vector3(s * 0.04, 0.38, 0))


func _process(delta: float) -> void:
	super(delta)
	_t += delta
	var b := sin(_t * 1.9)
	var stick: bool = data.look.get("item", "") == "stick"
	blend({"torso": Vector3(-3 + b, 0, 0), "head": Vector3(2, sin(_t * 0.7) * 12.0, 0), "arm_r": Vector3(38 if stick else 26, 0, 10), "fore_r": Vector3(58, 0, 0),
		"arm_l": Vector3(6 + b * 2.0, 0, -9), "fore_l": Vector3(16, 0, 0), "blade": Vector3(0, 1, -0.1)}, 8.0, delta)
	var p: Player = GameFeel.player
	if p and p.global_position.distance_to(global_position) < 7.0:
		var d := p.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-4.0 * delta))
