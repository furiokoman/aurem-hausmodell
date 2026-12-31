extends Blatt
## Der Strahl der Sonnenlanze (und der Kerne): eine Röhre aus Licht im Raum,
## mit weißem Kern, Blitzen darum, einer Sonne an der Hand und einem Einschlag
## am Ende. Er beleuchtet das Zimmer.
## Instant beams fade out over `life` seconds. A held beam (`hold = true`)
## stays at full strength and follows the player until release() is called.
## tier: 0 Sonnenlanze, 1 Gleißende Lanze (Ringe laufen mit), 2 Zenitlanze
## (Blitze), 3 Urlicht. The hitbox never grows with the tier; only the glow does.

var facing := 1.0
var length := 900.0
var height := 60.0
var color := Color(1.0, 0.78, 0.28)
var core := Color.WHITE
var tier := 0
var hold := false
var life := LIFE
var _t := 0.0
var _anim := 0.0
const LIFE := 0.45
## Outer glow size (x thickness) per tier.
const GLOW := [1.5, 1.9, 2.4, 2.9]

var _root3: Node3D
var _outer: MeshInstance3D
var _inner: MeshInstance3D
var _bend: MeshInstance3D
var _sun: MeshInstance3D
var _hit: MeshInstance3D
var _rings: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _sparks: GPUParticles3D
var _zap := 0.0


func _ready() -> void:
	z_index = 35
	_root3 = Node3D.new()
	_root3.top_level = true
	add_child(_root3)
	_outer = Wucht.piece(_root3, "rohr", Wucht.energy(Wucht.BEAM, color, core, 2.6))
	_inner = Wucht.piece(_root3, "rohr", Wucht.energy(Wucht.BEAM, core, Color.WHITE, 7.0))
	_sun = Wucht.piece(_root3, "ball", Wucht.energy(Wucht.BALL, color, core, 2.4))
	_hit = Wucht.piece(_root3, "ball", Wucht.energy(Wucht.BALL, color, core, 2.4))
	if Wucht.rich() and Wucht.level() >= 2:
		var bm := ShaderMaterial.new()
		bm.shader = Wucht.BEND
		bm.set_shader_parameter("kraft", 0.05)
		_bend = Wucht.piece(_root3, "rohr", bm)
	for i in tier * 2:
		var r := Wucht.piece(_root3, "scheibe", Wucht.energy(Wucht.GROUND, color, Color.WHITE, 3.0))
		r.rotation.x = PI * 0.5
		_rings.append(r)
	var n: int = [1, 2, 3, 4][Wucht.level()]
	for i in n:
		_lights.append(Wucht.glow(_root3, color, 10.0 + 3.0 * tier, 7.0 if i < 2 else 4.5, i == 0))
	_sparks = Wucht.spray(_root3, "funken", color.lerp(Color.WHITE, 0.4), 40 + 14 * tier, 1.1, false, Vector3.BACK)
	_place()


func release() -> void:
	hold = false
	_t = 0.0
	life = LIFE
	if _sparks:
		_sparks.emitting = false


func _process(delta: float) -> void:
	_anim += delta
	if not hold:
		_t += delta
		if _t >= life:
			queue_free()
			return
	_place()
	_zap -= delta
	if _zap <= 0.0 and Wucht.level() > 0:
		_zap = [0.3, 0.16, 0.09, 0.05][clampi(tier, 0, 3)]
		var b := _root3.global_basis.orthonormalized()
		var o := _root3.global_position
		var l := length / PX
		var a := randf() * l * 0.8
		var r := height / PX * 0.7
		var around := func() -> Vector3: return (b.x * (randf() - 0.5) + b.y * (randf() - 0.5)).normalized() * r
		Wucht.bolt(o - b.z * a + around.call(), o - b.z * minf(l, a + 2.0 + randf() * 5.0) + around.call(), color, 0.03 + 0.01 * tier, 0.12)


func _place() -> void:
	var k := 0.0 if hold else _t / life
	var a := 1.0 - k * k
	var r := height * 0.5 / PX * (1.0 - 0.75 * k)
	if hold:
		r *= 1.0 + 0.07 * sin(_anim * 41.0) + 0.04 * sin(_anim * 97.0)
	var l := length / PX
	var way := ((plane.a * cos(rot) + Vector3.DOWN * sin(rot)) * facing).normalized()
	var up := Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT
	_root3.global_transform = Transform3D(Basis.looking_at(way, up), global_position)
	var glow: float = GLOW[clampi(tier, 0, GLOW.size() - 1)]
	_outer.scale = Vector3(r * glow, r * glow, l)
	_inner.scale = Vector3(r * 0.62, r * 0.62, l)
	for m: MeshInstance3D in [_outer, _inner]:
		m.material_override.set_shader_parameter("weit", l)
		m.material_override.set_shader_parameter("fade", a)
	if _bend:
		_bend.scale = Vector3(r * glow * 1.7, r * glow * 1.7, l)
		_bend.material_override.set_shader_parameter("fade", a)
	_sun.position = Vector3(0, 0, -r * 1.3)
	_sun.scale = Vector3.ONE * r * (1.25 + 0.15 * tier)
	_sun.rotation = Vector3(_anim * 2.0, _anim * 3.1, 0)
	_sun.material_override.set_shader_parameter("fade", a)
	_hit.position = Vector3(0, 0, -l)
	_hit.scale = Vector3.ONE * r * (1.9 + 0.3 * tier + 0.3 * sin(_anim * 53.0))
	_hit.rotation = Vector3(-_anim * 5.0, _anim * 2.0, 0)
	_hit.material_override.set_shader_parameter("fade", a)
	for i in _rings.size():
		var q := fmod(_anim * 1.5 + float(i) / _rings.size(), 1.0)
		_rings[i].position = Vector3(0, 0, -l * q)
		_rings[i].scale = Vector3.ONE * r * glow * (1.2 + 0.9 * sin(q * PI))
		_rings[i].material_override.set_shader_parameter("fade", a * sin(q * PI))
	for i in _lights.size():
		var at := l if i == 1 else 0.6 if i == 0 else l * (0.33 if i == 2 else 0.66)
		_lights[i].position = Vector3(0, 0, -maxf(0.4, at - 0.5))
		_lights[i].light_energy = (7.0 if i < 2 else 4.5) * Wucht._hdr() * a * (0.85 + 0.15 * sin(_anim * 60.0 + i))
	if _sparks:
		_sparks.position = Vector3(0, 0, -l + 0.15)
