class_name MaskenTeile
## Was die Gegnerarten und Bosse über dem Körper des Maskenkriegers tragen.


static func add_to(g: GruntLook, kind: String) -> void:
	var metal := g.mat(Color(0.55, 0.60, 0.70), 0.1, 0.01)
	var gold := g.mat(Color(0.90, 0.70, 0.30), 0.15, 0.01)
	var dark := g.mat(g.body_color.darkened(0.55), 0.0, 0.012)
	var glow := g.mat(g.accent, 1.6, 0.0)
	var cloth := g.mat(g.accent.darkened(0.45), 0.0, 0.01)
	var head: Node3D = g.j.head
	var torso: Node3D = g.j.torso
	match kind:
		"archer":
			# Bogen in der linken Hand
			for i in 9:
				var a := lerpf(-1.1, 1.1, i / 8.0)
				Kit.part(g.hand_l, Kit.ball(0.028), dark if i % 4 else glow, Vector3(0, sin(a) * 0.55, -cos(a) * 0.3))
			Kit.part(torso, Kit.box(Vector3(0.14, 0.42, 0.1)), dark, Vector3(0.05, 0.3, 0.2), Vector3(0, 0, 20))
		"brute":
			for s: float in [-1.0, 1.0]:
				Kit.part(torso, Kit.ball(0.17, 0.8), metal, Vector3(s * 0.27, 0.46, 0))
				Kit.part(torso, Kit.spike(0.2, 0.05), metal, Vector3(s * 0.3, 0.54, 0), Vector3(0, 0, -s * 35))
			Kit.part(torso, Kit.loft([[Vector3(0, 0.08, 0), 0.23, 0.19], [Vector3(0, 0.3, 0), 0.29, 0.23], [Vector3(0, 0.42, 0), 0.24, 0.19]], 12), metal)
		"runner":
			for s: float in [-1.0, 1.0]:
				Kit.part(head, Kit.spike(0.34, 0.04), glow, Vector3(s * 0.08, 0.26, 0.05), Vector3(50, 0, -s * 20))
		"flyer":
			for s: float in [-1.0, 1.0]:
				for i in 3:
					var w := Kit.part(torso, Kit.spike(0.85 - i * 0.16, 0.10), cloth, Vector3(s * 0.12, 0.4 - i * 0.08, 0.1), Vector3(-25, 0, -s * (62 + i * 24)))
					w.scale.z = 0.25
					w.set_meta("wing", s)
		"vael":
			_sword(g, metal, glow, 1.5)
			_coat(g, dark, gold)
			for i in 9:
				var a := TAU * i / 9.0
				Kit.part(head, Kit.spike(0.26, 0.05), g.mat(Color(0.86, 0.86, 0.92), 0.05, 0.01), Vector3(sin(a) * 0.09, 0.3, 0.05 + cos(a) * 0.09), Vector3(cos(a) * 60.0 + 25.0, 0, -sin(a) * 60.0))
		"korrag":
			# Anker
			var h := Kit.joint(g.hand_r)
			h.rotation_degrees.x = -90
			Kit.part(h, Kit.loft([[Vector3(0, -0.3, 0), 0.04, 0.04], [Vector3(0, 1.25, 0), 0.05, 0.05]], 8), metal)
			for s: float in [-1.0, 1.0]:
				Kit.part(h, Kit.spike(0.62, 0.09), metal, Vector3(0, 1.2, 0), Vector3(0, 0, s * 118))
			Kit.part(h, Kit.ball(0.12), gold, Vector3(0, 1.25, 0))
			_coat(g, g.mat(Color(0.12, 0.2, 0.34)), gold)
			Kit.part(head, Kit.loft([[Vector3(0, 0.27, 0.02), 0.27, 0.2], [Vector3(0, 0.32, 0.02), 0.26, 0.19], [Vector3(0, 0.33, 0.03), 0.16, 0.15], [Vector3(0, 0.47, 0.03), 0.18, 0.16]], 14), dark)
			Kit.part(head, Kit.loft([[Vector3(0, -0.24, -0.13), 0.02, 0.02], [Vector3(0, -0.05, -0.13), 0.11, 0.06], [Vector3(0, 0.05, -0.11), 0.12, 0.07]], 10), g.mat(Color(0.2, 0.42, 0.36)))
		"sarukh":
			_coat(g, g.mat(Color(0.62, 0.40, 0.16)), gold)
			var disc := Kit.joint(torso, Vector3(0, 0.62, 0.24))
			for i in 12:
				var a := TAU * i / 12.0
				Kit.part(disc, Kit.spike(0.24, 0.05), glow if i % 2 else gold, Vector3(sin(a) * 0.4, cos(a) * 0.4, 0), Vector3(0, 0, -rad_to_deg(a)))
				Kit.part(disc, Kit.box(Vector3(0.24, 0.06, 0.05)), gold, Vector3(sin(a) * 0.38, cos(a) * 0.38, 0), Vector3(0, 0, -rad_to_deg(a)))
		"ren":
			_sword(g, metal, glow, 1.1)
			var low := Kit.joint(g.hand_l)
			low.rotation_degrees.x = -90
			Kit.part(low, Kit.loft([[Vector3(0, 0, 0), 0.012, 0.05], [Vector3(0, 0.7, 0), 0.01, 0.045], [Vector3(0, 0.85, 0), 0.0, 0.0]], 4), metal)
			Kit.part(head, Kit.loft([[Vector3(0, 0.22, 0), 0.40, 0.40], [Vector3(0, 0.24, 0), 0.40, 0.40], [Vector3(0, 0.46, 0), 0.02, 0.02]], 18), g.mat(Color(0.62, 0.50, 0.30), 0.0, 0.012))
			_coat(g, g.mat(Color(0.2, 0.32, 0.2)), cloth)
		"nihil":
			_coat(g, dark, glow)
			for i in 9:
				var a := TAU * i / 9.0
				Kit.part(head, Kit.spike(0.42 if i % 2 else 0.28, 0.04), gold, Vector3(sin(a) * 0.15, 0.28, 0.03 + cos(a) * 0.15), Vector3(cos(a) * 14.0, 0, -sin(a) * 14.0))
			for i in 5:
				var a := TAU * i / 5.0
				Kit.part(torso, Kit.ball(0.07, 1.5), glow, Vector3(sin(a) * 0.62, 0.7 + cos(a) * 0.3, 0.3))
			for s: float in [-1.0, 1.0]:
				Kit.part(torso, Kit.spike(0.5, 0.08), dark, Vector3(s * 0.24, 0.46, 0.02), Vector3(0, 0, -s * 52))


static func _sword(g: GruntLook, blade: Material, glow: Material, length: float) -> void:
	var h := Kit.joint(g.hand_r)
	h.rotation_degrees.x = -90
	Kit.part(h, Kit.loft([[Vector3(0, -0.2, 0), 0.025, 0.025], [Vector3(0, 0.1, 0), 0.025, 0.025]], 8), glow)
	Kit.part(h, Kit.loft([[Vector3(0, 0.1, 0), 0.03, 0.13], [Vector3(0, 0.14, 0), 0.03, 0.13]], 8), blade)
	Kit.part(h, Kit.loft([[Vector3(0, 0.12, 0), 0.012, 0.05], [Vector3(0, length * 0.7, 0), 0.012, 0.055], [Vector3(0, length, 0.03), 0.0, 0.0]], 4), blade)


static func _coat(g: GruntLook, cloth: Material, trim: Material) -> void:
	Kit.part(g.j.hips, Kit.loft([[Vector3(0, -0.62, 0.05), 0.32, 0.29], [Vector3(0, -0.6, 0.05), 0.32, 0.29], [Vector3(0, -0.2, 0.01), 0.21, 0.18], [Vector3(0, 0.06, 0), 0.17, 0.14]], 14), cloth)
	Kit.part(g.j.hips, Kit.loft([[Vector3(0, -0.64, 0.05), 0.33, 0.30], [Vector3(0, -0.59, 0.05), 0.328, 0.298]], 14), trim)
	Kit.part(g.j.torso, Kit.loft([[Vector3(0, 0.40, 0.03), 0.25, 0.19], [Vector3(0, 0.52, 0.03), 0.2, 0.17], [Vector3(0, 0.6, 0.06), 0.19, 0.16]], 14), cloth)
