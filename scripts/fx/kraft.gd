class_name Kraft
extends Node3D
## Was eine Kraft um die Wacht herum anrichtet: Flammenhülle, Licht, Glut und
## Blitze je Verwandlung, dazu die Kugel beim Aufladen. Die Zeichen der
## einzelnen Formen (Sonnenringe, Wurzeln, Schatten) malt player/aura_blatt.gd.

var p                      # player.gd
var _shell: MeshInstance3D
var _shell2: MeshInstance3D
var _ring: MeshInstance3D
var _light: OmniLight3D
var _embers: GPUParticles3D
var _ember_key := ""
var _amount := 0.0
var _color := Color.WHITE
var _zap := 0.0
var _crack := 0.0
var _t := 0.0

var _orb: MeshInstance3D
var _orb2: MeshInstance3D
var _orb_light: OmniLight3D
var _pull: GPUParticles3D
var _orb_kind := ""


func _ready() -> void:
	_shell = Wucht.piece(self, "mantel", Wucht.energy(Wucht.AURA, Color.WHITE, Color.WHITE, 2.4))
	_shell2 = Wucht.piece(self, "mantel", Wucht.energy(Wucht.AURA, Color.WHITE, Color.WHITE, 3.4))
	_ring = Wucht.piece(self, "scheibe", Wucht.energy(Wucht.GROUND, Color.WHITE, Color.WHITE, 2.0))
	_ring.position.y = 0.06
	_light = Wucht.glow(self, Color.WHITE, 9.0, 0.0, not p.is_clone)
	_light.position.y = 1.1
	_set_shown(false)


func _set_shown(on: bool) -> void:
	for n: Node3D in [_shell, _shell2, _ring, _light]:
		n.visible = on


func _process(delta: float) -> void:
	if p == null or p.skills == null:
		return
	_t += delta
	var s = p.skills
	var modes: Array = s.modes
	var powering: bool = s.powering_up()
	var ssj: int = s.ssj_stage if "super_saiyan" in modes else 0
	if powering:
		ssj = s.powerup_target
	var goal := 0.0
	var c := Color(0, 0, 0)
	if modes.is_empty() and powering:
		c = SkillData.MODES.super_saiyan.color
	for m: String in modes:
		c += SkillData.MODES[m].color / modes.size()
	if powering:
		goal = 1.35 + 0.15 * ssj
	elif not modes.is_empty():
		goal = 0.8 + 0.14 * ssj
	if p.is_clone:
		goal *= 0.6
	if goal > 0.0:
		_color = c if ssj < 4 else Color(0.86, 0.84, 1.0)
	_amount = move_toward(_amount, goal, delta * 3.5)
	var on: bool = _amount > 0.02 and p.is_alive()
	if on != _shell.visible:
		_set_shown(on)
	if on:
		_tick_aura(delta, powering, ssj, modes)
	elif _embers:
		_embers.queue_free()
		_embers = null
		_ember_key = ""
	_tick_orb()


func _tick_aura(delta: float, powering: bool, ssj: int, modes: Array) -> void:
	var beat := 1.0 + 0.05 * sin(_t * 23.0) + 0.04 * sin(_t * 41.0)
	var h := 2.35 * (0.75 + 0.35 * _amount) * beat
	_shell.scale = Vector3(1.75 * (0.7 + 0.4 * _amount), h, 1.75 * (0.7 + 0.4 * _amount))
	_shell2.scale = _shell.scale * Vector3(0.78, 0.82, 0.78)
	_shell2.rotation.y = -_t * 0.8
	_shell.rotation.y = _t * 0.5
	for m: MeshInstance3D in [_shell, _shell2]:
		m.material_override.set_shader_parameter("color", _color)
		m.material_override.set_shader_parameter("kern", _color.lerp(Color.WHITE, 0.75))
		m.material_override.set_shader_parameter("fade", minf(_amount, 1.0) * (0.9 if powering else 0.55))
		m.material_override.set_shader_parameter("loch", 0.0 if powering else 0.12)
	_ring.visible = powering or ssj >= 3
	_ring.scale = Vector3.ONE * (1.4 + _amount) * beat
	_ring.material_override.set_shader_parameter("color", _color)
	_ring.material_override.set_shader_parameter("fade", 0.7 if powering else 0.35)
	_light.light_color = _color.lerp(Color.WHITE, 0.2)
	_light.omni_range = 6.0 + 4.0 * _amount
	_light.light_energy = (1.6 + 2.6 * _amount * (1.5 if powering else 1.0)) * Wucht._hdr() * beat
	var key := "%s %s" % [_color.to_html(), powering]
	if key != _ember_key:
		_ember_key = key
		if _embers:
			_embers.queue_free()
		_embers = Wucht.spray(self, "glut", _color.lerp(Color.WHITE, 0.25), 46 if powering else 22, 1.0, false)
		if _embers:
			_embers.position.y = 0.7
	# Blitze ab der zweiten Sonnenstufe und beim Verwandeln
	_zap -= delta
	if _zap <= 0.0 and (powering or ssj >= 2) and not p.is_clone and not Settings.reduce_flashes:
		_zap = randf_range(0.04, 0.12) if powering else randf_range(0.9, 1.4) / ssj
		var a := randf() * TAU
		var b := a + randf_range(0.7, 2.4)
		var w := 0.55 + 0.2 * _amount
		var at := global_position
		var far := randf_range(1.5, 3.2) if powering and randf() < 0.4 else 0.0
		Wucht.bolt(at + Vector3(cos(a) * w, randf_range(0.3, 1.9), sin(a) * w), at + Vector3(cos(b) * (w + far), randf_range(0.0, 1.9), sin(b) * (w + far)),
			_color.lerp(Color(0.6, 0.8, 1.0), 0.45), 0.022, 0.13)
	if powering:
		# Unter so viel Kraft reißt der Boden
		_crack -= delta
		if _crack <= 0.0:
			_crack = 0.22
			Bruch.hit(global_position, 1.6 + 0.6 * ssj, p.skills.wreck(0.10))
			if Wucht.level() > 0:
				Wucht.spray(self, "funken", _color.lerp(Color.WHITE, 0.4), 10, 0.7, true, Vector3.UP)
			_sweep()


## Einmal gespielte Teilchen wieder wegräumen.
func _sweep() -> void:
	var l: Array[Node] = []
	for n in get_children():
		if n is GPUParticles3D and n.one_shot:
			l.append(n)
	while l.size() > 6:
		l.pop_front().queue_free()


func _tick_orb() -> void:
	var s = p.skills
	var on: bool = s.charge_t >= 0.1 and p.is_alive()
	if not on:
		if _orb:
			for n: Node in [_orb, _orb2, _orb_light, _pull]:
				if n:
					n.queue_free()
			_orb = null
			_orb2 = null
			_orb_light = null
			_pull = null
			_orb_kind = ""
		return
	var kind: String = s.charge_skill
	var c: Color
	var r := 0.3
	var form := Wucht.BALL
	match kind:
		"getsuga":
			c = MasteryData.getsuga_colors(MasteryData.getsuga_tier(GameState.prof_level("getsuga")), s.has_mode("bankai"))[0]
			r = 0.28 * s.shot_preview()
		"rasengan":
			c = SkillData.ras_color(GameState.ras_elements())
			r = MasteryData.RAS_RADIUS * s.shot_preview() / Flat.PX
			form = Wucht.WHIRL
		_:
			c = MasteryData.kame_colors(s.kame_tier())[0]
			r = MasteryData.kame_ball_radius(s.charge_power()) / Flat.PX
	if _orb_kind != kind:
		_orb_kind = kind
		_orb = Wucht.piece(self, "ball", Wucht.energy(form, c, c.lerp(Color.WHITE, 0.7), 2.0))
		_orb2 = Wucht.piece(self, "ball", Wucht.energy(Wucht.SHOCK, c, c.lerp(Color.WHITE, 0.4), 1.6))
		_orb_light = Wucht.glow(self, c, 8.0, 3.0, true)
		_pull = Wucht.spray(self, "sog", c.lerp(Color.WHITE, 0.35), 34, 1.0, false)
	var f: float = p._facing
	var d2: Vector2 = s.aim_dir(f, s.aim)
	var way: Vector3 = p.plane.a * d2.x + Vector3.DOWN * d2.y
	var at := Vector3.UP * 0.96 + way * (0.3 + r)
	var flick := 1.0 + 0.06 * sin(_t * 47.0)
	_orb.position = at
	_orb.rotation = Vector3(_t * 3.0, _t * 9.0, 0.0)
	_orb.scale = Vector3.ONE * r * flick
	_orb2.position = at
	_orb2.scale = Vector3.ONE * r * (1.2 + 0.1 * sin(_t * 9.0))
	_orb_light.position = at + way * 0.3
	_orb_light.omni_range = 6.0 + r * 5.0
	_orb_light.light_energy = minf(2.0 + 3.0 * s.charge_t, 11.0) * Wucht._hdr() * flick
	if _pull:
		_pull.position = at
		_pull.scale = Vector3.ONE * clampf(0.7 + r, 0.7, 2.6)
	if s.charge_t > 0.8 and not Settings.reduce_flashes and randf() < 0.05 + 0.03 * s.charge_t:
		var g := global_position + at
		Wucht.bolt(g, g + (Vector3(randf() - 0.5, randf() - 0.6, randf() - 0.5)).normalized() * (r + randf_range(0.5, 1.6)), c, 0.02, 0.1)
