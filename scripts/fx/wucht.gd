class_name Wucht
extends Node3D
## Was die Fähigkeiten im Raum anrichten: Feuerbälle, Druckwellen, Blitze,
## Funken, Rauch, Brandspuren und Licht, das die Zimmer wirklich beleuchtet.
## Nur Schau: Schaden, Reichweite und Zeiten stehen in den Regeln (scripts/player).
##
##   Wucht.blast(ort, umkreis, farbe, stark)     Explosion
##   Wucht.wave(ort, umkreis, farbe)             Druckwelle (Wille der Wacht)
##   Wucht.impact(ort, richtung, farbe, größe)   Einschlag
##   Wucht.glow(an, farbe, umkreis)              Licht, das mitwandert

const ENERGY := preload("res://assets/shaders/energie.gdshader")
const BEND := preload("res://assets/shaders/verzerrung.gdshader")
const BALL := 0
const BEAM := 1
const AURA := 2
const CUT := 3
const WHIRL := 4
const SHOCK := 5
const GROUND := 6

static var _alive: Array[Wucht] = []
static var _noise: ImageTexture
static var _dot: GradientTexture2D
static var _puff: GradientTexture2D
static var _scorch: ImageTexture
static var _meshes := {}
static var _pm := {}
static var _draw_mats := {}

var life := 0.5
var step := Callable()      # (Anteil 0..1, Sekunden)
var _t := 0.0


# --- Stufen -----------------------------------------------------------------

static func rich() -> bool:
	return Haus.keep != null and Haus.keep.rich


## 0 wenig (Handy, sparsam) bis 3 alles
static func level() -> int:
	return clampi(Settings.quality + (0 if rich() else -1), 0, 3)


static func _hdr() -> float:
	return (1.0 if rich() else 0.55) * (0.5 if Settings.reduce_flashes else 1.0)


static func _root() -> Node3D:
	return GameFeel.fx_root


static func _make(at: Vector3, seconds: float) -> Wucht:
	var root := _root()
	if root == null or not at.is_finite():
		return null
	_alive = _alive.filter(func(w: Variant) -> bool: return is_instance_valid(w) and not w.is_queued_for_deletion())
	var cap: int = [6, 12, 22, 34][level()]
	while _alive.size() >= cap:
		_alive.pop_front().queue_free()
	var w := Wucht.new()
	w.life = seconds
	root.add_child(w)
	w.global_position = at
	_alive.append(w)
	return w


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	if step.is_valid():
		step.call(_t / life, _t)


# --- Bausteine --------------------------------------------------------------

static func noise() -> Texture2D:
	if _noise == null:
		var f := FastNoiseLite.new()
		f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		f.frequency = 0.022
		f.fractal_octaves = 4
		var img := f.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


static func energy(form: int, color: Color, kern := Color.WHITE, hell := 3.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ENERGY
	m.set_shader_parameter("rauschen", noise())
	m.set_shader_parameter("form", form)
	m.set_shader_parameter("color", Color(color, 1.0))
	m.set_shader_parameter("kern", Color(kern, 1.0))
	m.set_shader_parameter("hell", hell * _hdr())
	return m


static func mesh(what: String) -> Mesh:
	if _meshes.has(what):
		return _meshes[what]
	var m: Mesh
	match what:
		"ball":
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 40
			s.rings = 20
			m = s
		"rohr":     # liegt auf der Achse -Z, Länge 1
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var rows := 12
			for r in rows:
				for i in 24:
					for q: Array in [[r, i], [r + 1, i], [r + 1, i + 1], [r, i], [r + 1, i + 1], [r, i + 1]]:
						var a: float = TAU * q[1] / 24.0
						st.set_normal(Vector3(cos(a), sin(a), 0))
						st.set_uv(Vector2(q[1] / 24.0, q[0] / float(rows)))
						st.add_vertex(Vector3(cos(a), sin(a), -q[0] / float(rows)))
			m = st.commit()
		"mantel":   # Flammenhülle um eine Figur, Höhe 1, unten auf 0
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var row := func(k: float) -> float: return 0.30 + 0.24 * sin(minf(k * 1.5, 1.0) * PI * 0.62) - 0.40 * maxf(0.0, k - 0.45)
			for r in 10:
				for i in 24:
					for q: Array in [[r, i], [r + 1, i], [r + 1, i + 1], [r, i], [r + 1, i + 1], [r, i + 1]]:
						var a: float = TAU * q[1] / 24.0
						var k: float = q[0] / 10.0
						st.set_normal(Vector3(cos(a), 0.1, sin(a)).normalized())
						st.set_uv(Vector2(q[1] / 24.0, 1.0 - k))
						st.add_vertex(Vector3(cos(a) * row.call(k), k, sin(a) * row.call(k)))
			m = st.commit()
		"sichel":   # Schneide nach -Z, Länge entlang X (-1..1)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var at := func(i: int, back: bool) -> Vector3:
				var k := i / 28.0 * 2.0 - 1.0
				var z := k * k * 0.75 + (0.55 * (1.0 - k * k) + 0.02 if back else 0.0)
				return Vector3(k, 0.0, z)
			for i in 28:
				for q: Array in [[i, false], [i, true], [i + 1, true], [i, false], [i + 1, true], [i + 1, false]]:
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(0.0 if q[1] else 1.0, q[0] / 28.0))
					st.add_vertex(at.call(q[0], q[1]))
			m = st.commit()
		_:
			var p := PlaneMesh.new()
			p.size = Vector2(2, 2)
			m = p
	_meshes[what] = m
	return m


static func piece(parent: Node3D, what: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(what)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi


static func glow(parent: Node3D, color: Color, reach: float, power := 4.0, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(color, 1.0).lerp(Color.WHITE, 0.15)
	l.light_energy = power * _hdr()
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.shadow_enabled = shadow and rich() and level() >= 2
	l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	l.light_volumetric_fog_energy = 2.0
	parent.add_child(l)
	return l


static func _round(soft: bool) -> Texture2D:
	var t := _puff if soft else _dot
	if t == null:
		t = GradientTexture2D.new()
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.offsets = [0.0, 0.35 if soft else 0.2, 1.0]
		g.colors = [Color(1, 1, 1, 0.7 if soft else 1.0), Color(1, 1, 1, 0.3 if soft else 0.6), Color(1, 1, 1, 0)]
		t.gradient = g
		if soft:
			_puff = t
		else:
			_dot = t
	return t


## Teilchen. kind: "funken" (Striche), "glut" (Punkte, steigen), "rauch", "sog" (zur Mitte)
static func spray(parent: Node3D, kind: String, color: Color, count: int, size := 1.0, once := true, way := Vector3.ZERO) -> GPUParticles3D:
	count = int(count * [0.35, 0.6, 1.0, 1.5][level()])
	if count < 1:
		return null
	var key := "%s %s %.1f %v" % [kind, color.to_html(), size, way.snappedf(0.5)]
	if _pm.size() > 80:
		_pm.clear()
	if not _pm.has(key):
		_pm[key] = _process_of(kind, color, size, way)
	var p := GPUParticles3D.new()
	p.process_material = _pm[key]
	p.amount = count
	p.one_shot = once
	p.explosiveness = 0.95 if once else 0.0
	p.lifetime = {"funken": 0.55, "glut": 1.1, "rauch": 1.6, "sog": 0.55}[kind]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3.ONE * -16.0, Vector3.ONE * 32.0)
	p.draw_pass_1 = _drawn(kind)
	if kind in ["funken", "sog"]:
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	parent.add_child(p)
	p.emitting = true
	return p


static func _drawn(kind: String) -> Mesh:
	if _draw_mats.has(kind):
		return _draw_mats[kind]
	var q := QuadMesh.new()
	q.size = {"funken": Vector2(0.045, 0.6), "glut": Vector2(0.11, 0.11), "rauch": Vector2(1, 1), "sog": Vector2(0.05, 0.5)}[kind]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _round(kind == "rauch")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind == "rauch":
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.roughness = 1.0
		m.proximity_fade_enabled = rich()
		m.proximity_fade_distance = 0.8
	else:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
		var e := 5.0 if rich() else 1.6
		m.albedo_color = Color(e, e, e, 1.0)
		if kind == "glut":
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	_draw_mats[kind] = q
	return q


static func _fade(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p: Vector2 in points:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t


static func _process_of(kind: String, color: Color, size: float, way: Vector3) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.color = color
	m.direction = way if way != Vector3.ZERO else Vector3.UP
	m.spread = 38.0 if way != Vector3.ZERO else 180.0
	var ramp := Gradient.new()
	match kind:
		"funken":
			m.emission_sphere_radius = 0.2 * size
			m.initial_velocity_min = 5.0 * size
			m.initial_velocity_max = 19.0 * size
			m.gravity = Vector3(0, -16, 0)
			m.damping_min = 4.0
			m.damping_max = 12.0
			m.scale_min = 0.5
			m.scale_max = 1.3 * sqrt(size)
			ramp.offsets = [0.0, 0.3, 1.0]
			ramp.colors = [Color(1, 1, 1, 1), Color(1, 1, 1, 0.9), Color(1, 0.5, 0.3, 0)]
			m.scale_curve = _fade([Vector2(0, 1), Vector2(1, 0.2)])
			m.collision_mode = ParticleProcessMaterial.COLLISION_DISABLED
		"glut":
			m.emission_sphere_radius = 0.75 * size
			m.initial_velocity_min = 0.4
			m.initial_velocity_max = 2.4 * size
			m.gravity = Vector3(0, 2.6, 0)
			m.turbulence_enabled = level() >= 2
			m.turbulence_noise_strength = 2.2
			m.turbulence_noise_scale = 2.0
			m.scale_min = 0.5
			m.scale_max = 1.8
			ramp.offsets = [0.0, 0.15, 0.7, 1.0]
			ramp.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 0.8, 0.6, 0.8), Color(1, 0.3, 0.2, 0)]
		"rauch":
			m.emission_sphere_radius = 0.5 * size
			m.initial_velocity_min = 0.6 * size
			m.initial_velocity_max = 3.0 * size
			m.damping_min = 1.5
			m.damping_max = 3.0
			m.gravity = Vector3(0, 0.9, 0)
			m.angle_max = 360.0
			m.angular_velocity_min = -40.0
			m.angular_velocity_max = 40.0
			m.scale_min = 0.8 * size
			m.scale_max = 2.0 * size
			m.scale_curve = _fade([Vector2(0, 0.3), Vector2(0.3, 0.8), Vector2(1, 1.3)])
			ramp.offsets = [0.0, 0.12, 0.5, 1.0]
			ramp.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)]
		"sog":
			m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
			m.emission_sphere_radius = 1.9 * size
			m.initial_velocity_min = 0.0
			m.initial_velocity_max = 0.1
			m.gravity = Vector3.ZERO
			m.radial_accel_min = -14.0 * size
			m.radial_accel_max = -9.0 * size
			m.tangential_accel_min = 4.0
			m.tangential_accel_max = 8.0
			m.scale_min = 0.5
			m.scale_max = 1.0
			ramp.offsets = [0.0, 0.4, 0.9, 1.0]
			ramp.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 1), Color(1, 1, 1, 0)]
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	m.color_ramp = rt
	return m


## Brandspur auf dem, was getroffen wurde (nur Forward+).
static func scorch(at: Vector3, r: float, color: Color) -> void:
	if not rich() or level() < 1 or _root() == null:
		return
	if _scorch == null:
		var img := Image.create(128, 128, true, Image.FORMAT_RGBA8)
		var n := noise().get_image()
		for y in 128:
			for x in 128:
				var q := Vector2(x - 64, y - 64) / 64.0
				var a := 1.0 - q.length() - (n.get_pixel(x * 2, y * 2).r - 0.4) * 0.9
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a * 1.8, 0.0, 1.0)))
		img.generate_mipmaps()
		_scorch = ImageTexture.create_from_image(img)
	var w := _make(at, 9.0)
	if w == null:
		return
	var d := Decal.new()
	d.texture_albedo = _scorch
	d.texture_emission = _scorch
	d.size = Vector3(r * 1.9, r * 1.6, r * 1.9)
	d.rotation.y = randf() * TAU
	d.modulate = Color(0.03, 0.025, 0.02, 0.9)
	d.albedo_mix = 0.85
	d.upper_fade = 0.6
	d.lower_fade = 0.6
	w.add_child(d)
	w.step = func(k: float, t: float) -> void:
		d.emission_energy = 0.0
		d.modulate = Color(0.03 + color.r * 0.9 * exp(-t * 2.2), 0.025 + color.g * 0.6 * exp(-t * 2.8), 0.02 + color.b * 0.5 * exp(-t * 3.0), 0.9)
		d.emission_energy = 3.0 * exp(-t * 2.0)
		d.albedo_mix = 0.85 * smoothstep(1.0, 0.7, k)


# --- Fertige Wirkungen ------------------------------------------------------

## Explosion. r in Metern, stark = mit Feuerball, Rauch und Brandspur.
static func blast(at: Vector3, r: float, color: Color, strong := true) -> void:
	var w := _make(at, 0.75 if strong else 0.45)
	if w == null:
		return
	var lv := level()
	var kern := color.lerp(Color.WHITE, 0.8)
	var ball := piece(w, "ball", energy(BALL, color, kern, 5.0))
	ball.rotation = Vector3(randf(), randf(), randf()) * TAU
	var shell := piece(w, "ball", energy(SHOCK, color, kern, 3.0))
	var disc := piece(w, "scheibe", energy(GROUND, color, kern, 3.0))
	var down := _floor_under(at, r * 1.2)
	disc.visible = down != Vector3.INF
	if disc.visible:
		disc.global_position = down + Vector3.UP * 0.07
	var bend: MeshInstance3D = null
	if rich() and lv >= 2 and strong:
		var bm := ShaderMaterial.new()
		bm.shader = BEND
		bend = piece(w, "ball", bm)
	var l := glow(w, color, r * 3.2 + 3.0, 9.0 if strong else 4.0)
	var top := l.light_energy
	w.step = func(k: float, _t2: float) -> void:
		var out := 1.0 - pow(1.0 - k, 3.0)
		ball.scale = Vector3.ONE * r * (0.25 + 0.62 * out)
		ball.material_override.set_shader_parameter("loch", 0.18 + k * 0.85)
		ball.material_override.set_shader_parameter("fade", 0.8 * (1.0 - k))
		shell.scale = Vector3.ONE * r * (0.35 + 0.8 * out)
		shell.material_override.set_shader_parameter("fade", pow(1.0 - k, 2.0))
		disc.scale = Vector3(r, 1.0, r) * (0.3 + 1.15 * out)
		disc.material_override.set_shader_parameter("fade", pow(1.0 - k, 1.5))
		disc.material_override.set_shader_parameter("loch", k)
		if bend:
			bend.scale = Vector3.ONE * r * (0.3 + 1.5 * out)
			bend.material_override.set_shader_parameter("fade", 1.0 - k)
		l.light_energy = top * pow(1.0 - k, 2.2)
	var s := clampf(r * 0.42, 0.5, 2.2)
	spray(w, "funken", color.lerp(Color.WHITE, 0.35), 46 if strong else 18, s)
	if strong:
		var after := _make(at, 2.0)
		if after:
			spray(after, "rauch", Color(0.16, 0.14, 0.14).lerp(color, 0.12), 14, clampf(r * 0.5, 0.6, 2.2))
			spray(after, "glut", color.lerp(Color(1.0, 0.7, 0.4), 0.3), 26, clampf(r * 0.6, 0.6, 2.5))
		if down != Vector3.INF:
			scorch(down, r * 0.8, color)
		if GameFeel.quiet == 0:
			Sfx.play("boom", clampf(1.35 - r * 0.12, 0.55, 1.3))
			_kick(clampf(r * 1.1, 1.5, 7.0))


## Wille der Wacht: eine Kuppel aus Druck, die durch das Zimmer rollt.
static func wave(at: Vector3, r: float, color: Color) -> void:
	var w := _make(at, 1.0)
	if w == null:
		return
	var dome := piece(w, "ball", energy(SHOCK, color, Color.WHITE, 4.0))
	var second := piece(w, "ball", energy(SHOCK, Color(1.0, 0.85, 0.4), Color.WHITE, 3.0))
	var disc := piece(w, "scheibe", energy(GROUND, color, Color.WHITE, 4.0))
	var down := _floor_under(at, 4.0)
	disc.global_position = (down if down != Vector3.INF else at) + Vector3.UP * 0.08
	var bend: MeshInstance3D = null
	if rich() and level() >= 2:
		var bm := ShaderMaterial.new()
		bm.shader = BEND
		bm.set_shader_parameter("kraft", 0.11)
		bend = piece(w, "ball", bm)
	var l := glow(w, color, r * 1.6 + 4.0, 10.0)
	var top := l.light_energy
	w.step = func(k: float, _t2: float) -> void:
		var out := 1.0 - pow(1.0 - k, 2.6)
		dome.scale = Vector3.ONE * r * (0.08 + 1.05 * out)
		dome.material_override.set_shader_parameter("fade", 1.0 - k)
		second.scale = Vector3.ONE * r * (0.02 + 0.7 * smoothstep(0.1, 1.0, k))
		second.material_override.set_shader_parameter("fade", (1.0 - k) * smoothstep(0.08, 0.2, k))
		disc.scale = Vector3(r, 1, r) * (0.1 + 1.1 * out)
		disc.material_override.set_shader_parameter("fade", 1.0 - k)
		if bend:
			bend.scale = Vector3.ONE * r * (0.1 + 1.2 * out)
			bend.material_override.set_shader_parameter("fade", pow(1.0 - k, 1.5))
		l.light_energy = top * pow(1.0 - k, 2.0)
	spray(w, "funken", color.lerp(Color.WHITE, 0.5), 60, 1.6)
	for i in [3, 5, 9, 12][level()]:
		var a := randf() * TAU
		bolt(at, at + Vector3(cos(a), randf_range(-0.15, 0.5), sin(a)) * r * randf_range(0.5, 0.95), color, 0.05, 0.3 + randf() * 0.35)
	if GameFeel.quiet == 0:
		Sfx.play("boom", 0.6)
		Sfx.play("thunder", 0.8)
		_kick(9.0)


## Einschlag: Funken in eine Richtung, kurzer Blitz.
static func impact(at: Vector3, way: Vector3, color: Color, size := 1.0) -> void:
	var w := _make(at, 0.6)
	if w == null:
		return
	var flash := piece(w, "ball", energy(BALL, color, Color.WHITE, 5.0))
	var l := glow(w, color, 3.0 + size * 3.0, 5.0)
	var top := l.light_energy
	w.step = func(k: float, _t2: float) -> void:
		var q := minf(k * 3.0, 1.0)
		flash.scale = Vector3.ONE * size * (0.15 + 0.5 * q)
		flash.material_override.set_shader_parameter("fade", 1.0 - q)
		flash.material_override.set_shader_parameter("loch", q * 0.8)
		l.light_energy = top * pow(1.0 - k, 3.0)
	spray(w, "funken", color.lerp(Color.WHITE, 0.4), int(20 * size), clampf(size, 0.5, 1.8), true, way.normalized() if way.length() > 0.1 else Vector3.ZERO)


## Blitz zwischen zwei Punkten.
static func bolt(from: Vector3, to: Vector3, color: Color, thick := 0.05, seconds := 0.25) -> void:
	var w := _make(from, seconds)
	if w == null:
		return
	var b := Blitz.new()
	b.ends = [from, to]
	b.color = color
	b.thick = thick
	w.add_child(b)


static func _floor_under(at: Vector3, deep: float) -> Vector3:
	var root := _root()
	if root == null or not root.is_inside_tree():
		return Vector3.INF
	var hit := root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, at + Vector3.DOWN * (deep + 0.8), 1))
	return hit.position if hit else Vector3.INF


static func _kick(by: float) -> void:
	if GameFeel.quiet == 0 and GameFeel.camera and GameFeel.camera.has_method("punch"):
		GameFeel.camera.punch(by * Settings.shake)


# --- Blitz ------------------------------------------------------------------

class Blitz:
	extends MeshInstance3D
	## Gezackte Entladung, springt alle paar Hundertstel um.
	var ends: Array = [Vector3.ZERO, Vector3.UP]
	var color := Color.WHITE
	var thick := 0.05
	var _wait := 0.0
	static var _m: StandardMaterial3D

	func _ready() -> void:
		top_level = true
		mesh = ImmediateMesh.new()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _m == null:
			var e := 6.0 if Wucht.rich() else 1.8
			_m = Kit.light(Color(e, e, e, 1.0))
			_m.disable_fog = true

	func _process(delta: float) -> void:
		_wait -= delta
		if _wait > 0.0:
			return
		_wait = 0.045
		global_transform = Transform3D.IDENTITY
		var im: ImmediateMesh = mesh
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _m)
		_arc(im, ends[0], ends[1], thick, 0.13, 9)
		for i in 2:
			var k := randf_range(0.25, 0.8)
			var p: Vector3 = ends[0].lerp(ends[1], k)
			var l: float = ends[0].distance_to(ends[1]) * randf_range(0.15, 0.35)
			_arc(im, p, p + (Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 2.0).normalized() * l, thick * 0.5, 0.2, 6)
		im.surface_end()

	func _arc(im: ImmediateMesh, a: Vector3, b: Vector3, w: float, wild: float, n: int) -> void:
		var cam := get_viewport().get_camera_3d()
		var eye := cam.global_position if cam else Vector3.ZERO
		var l := a.distance_to(b)
		var was := a
		var knots: Array[Vector3] = [a]
		for i in range(1, n + 1):
			var q := a.lerp(b, float(i) / n)
			if i < n:
				q += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * l * wild
			for j in 2:      # dazwischen noch feiner gezackt
				var mid: Vector3 = knots[-1].lerp(q, 0.4)
				knots.append(mid + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * l * wild * 0.3)
			knots.append(q)
		for i in range(1, knots.size()):
			var k := float(i) / knots.size()
			var p := knots[i]
			var fine := minf(w, eye.distance_to(p) * 0.0045)      # nah am Auge nicht zum Balken werden
			var side := (p - was).cross(eye - p).normalized() * fine * (1.0 - 0.6 * k)
			im.surface_set_color(Color(color.lerp(Color.WHITE, 0.3), 0.9))
			for v: Vector3 in [was - side, was + side, p + side, was - side, p + side, p - side]:
				im.surface_add_vertex(v)
			was = p
