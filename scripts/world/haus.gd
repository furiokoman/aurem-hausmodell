class_name Haus
extends Node3D
## Das Hausmodell als Open World. Die Daten liegen unter res://welt und kommen
## aus dem Projekt "Hausmodell" (tools/haus/export.mjs und bake.gd).
##
## MASSSTAB: Alle Figuren sind im Code normal groß (1,7 m), dafür ist das Haus
## zehnmal so groß. Im Haus gemessen ist die Wacht also 17 cm hoch. Wer das
## ändern will, ändert SCALE: Orte und Bauteile rechnen damit.
##
## Koordinaten im Haus (Meter): x Einfahrt -> Nachbar, y Straße -> Garten,
## z Höhe über der Einfahrt. p() rechnet sie in Spielkoordinaten um.

const SCALE := 10.0
const BAKED := 10.0        # so groß stehen die Netze in den Dateien
const FLOORS := ["K", "E", "O", "D"]
const FLOOR_Z := {"K": -2.0, "E": 0.18, "O": 3.03, "D": 5.9}
const FLOOR_NAMES := {"K": "Keller", "E": "Erdgeschoss", "O": "Obergeschoss", "D": "Dachboden"}
## Sichtweite der kleinen und mittleren Dinge in Räumen
const RANGE := {"k": 55.0, "m": 100.0}
## Grenzen des Grundstücks: x0, x1, y0, y1
const PLOT := [-6.0, 9.35, -5.6, 35.4]
const DAY := 1500.0        # Sekunden für einen Tag

static var info := {}
## Das eine Haus: bleibt stehen, wenn main.tscn neu geladen wird.
static var keep: Haus

var floor_now := ""        # K, E, O, D oder "" für draußen
var hour := 16.5
var player: Node3D
var gras: Gras
var sun: DirectionalLight3D
var env: Environment
var _sky: ShaderMaterial
var _mats := {}
var _zones := {}
var _lamps := {}
var _panes: ShaderMaterial
var _look := 0.0
## 0..1: Der Boss löscht das Licht.
var gloom := 0.0


static func p(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, -y) * SCALE


static func to_house(at: Vector3) -> Vector3:
	return Vector3(at.x, -at.z, at.y) / SCALE


static func load_info() -> Dictionary:
	if info.is_empty():
		info = JSON.parse_string(FileAccess.get_file_as_string("res://welt/haus.json"))
	return info


## In welchem Geschoss liegt ein Punkt? "" = draußen.
static func floor_at(at: Vector3) -> String:
	var h := to_house(at)
	var inside := (h.x > -0.2 and h.x < 9.25 and h.y > -0.05 and h.y < 11.95) or (h.x > 4.8 and h.x < 9.25 and h.y > -1.65 and h.y <= -0.05)
	if not inside:
		return ""
	if h.z < -0.02:
		return "K"
	if h.z < 2.8:
		return "E"
	if h.z < 5.45:
		return "O" if (h.y < 8.5 or h.x < 4.4) else ""
	return "D" if h.y > 1.7 and h.y < 6.75 and h.z < 9.3 - 1.35 * absf(h.y - 4.219) else ""


## Name des Raums oder Gartenteils, für die Anzeige.
static func place(at: Vector3) -> String:
	var f := floor_at(at)
	var h := to_house(at)
	if f == "":
		return Orte.outside(h)
	if f == "D":
		return "Dachboden"
	var best := ""
	var best_d := 1e9
	for r: Array in load_info().rooms[f].raeume:
		var d := Vector2(float(r[1]) - h.x, float(r[2]) - h.y).length()
		if d < best_d:
			best_d = d
			best = r[0]
	return best


func _ready() -> void:
	load_info()
	_make_mats()
	for f in ["gelaende", "carport", "garten", "nachbar", "huette", "hdach", "hinhalt", "dach", "sK", "sE", "sO", "sD", "mK", "mE", "mO", "mD"]:
		_zone(f)
	_light()
	_borders()
	_occluders()
	gras = Gras.new()
	gras.haus = self
	add_child(gras)
	apply_quality()
	Settings.changed.connect(apply_quality)


## Schatten, Gras und Auflösung nach Settings.quality.
func apply_quality() -> void:
	var q: int = Settings.quality
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 190.0 if q == 2 else 60.0
	env.glow_enabled = q == 2
	gras.reach = [0, 2, 5][q]
	gras.blades = [0, 260, 420][q]
	gras.refresh()
	var mobile := GameInput.touch_device()
	get_viewport().msaa_3d = Viewport.MSAA_4X if q == 2 and not mobile else Viewport.MSAA_2X if q > 0 else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = [0.6, 0.8, 1.0][q] if mobile else [0.75, 1.0, 1.0][q]


func _make_mats() -> void:
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	noise.generate_mipmaps = true
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.035
	n.fractal_octaves = 5
	n.fractal_gain = 0.62
	noise.noise = n
	var solid: Shader = preload("res://assets/shaders/haus.gdshader")
	var glass: Shader = preload("res://assets/shaders/haus_glas.gdshader")
	for k: String in info.mats:
		var d: Dictionary = info.mats[k]
		var see: bool = d.alpha < 1.0 or d.get("see", false)
		var m := ShaderMaterial.new()
		m.shader = glass if see else solid
		m.set_shader_parameter("color", Color(d.color[0], d.color[1], d.color[2]))
		m.set_shader_parameter("rough", d.rough)
		m.set_shader_parameter("korn", noise)
		if see:
			m.set_shader_parameter("alpha", d.alpha)
		if d.tex:
			m.set_shader_parameter("use_tex", true)
			m.set_shader_parameter("tex", load("res://welt/tex/%s.webp" % k))
			var u: Array = d.uv
			m.set_shader_parameter("uv_m", Basis(Vector3(u[0], u[1], u[2]), Vector3(u[3], u[4], u[5]), Vector3(u[6], u[7], u[8])))
		if d.light:
			m.set_shader_parameter("glow", 1.6)
		_mats[k] = m
	_panes = _mats.glas
	var ink := ShaderMaterial.new()
	ink.shader = solid
	ink.set_shader_parameter("use_ink", true)
	ink.set_shader_parameter("korn", noise)
	_mats.farbe = ink


func _zone(key: String) -> void:
	var r: Zone = load("res://welt/%s.res" % key)
	var n := Node3D.new()
	n.name = key
	n.scale = Vector3.ONE * SCALE / BAKED
	add_child(n)
	_zones[key] = n
	for k: String in r.meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = r.meshes[k]
		var size := k.get_slice("|", 1)
		for i in mi.mesh.get_surface_count():
			mi.mesh.surface_set_material(i, _mats[mi.mesh.surface_get_name(i)])
		if RANGE.has(size):
			mi.visibility_range_end = RANGE[size] * SCALE / 10.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	for k: String in r.solid:
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		var tri: PackedVector3Array = r.solid[k]
		if not is_equal_approx(SCALE, BAKED):
			tri = Transform3D(Basis().scaled(Vector3.ONE * SCALE / BAKED)) * tri
		s.set_faces(tri)
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		var c := CollisionShape3D.new()
		c.shape = s
		b.add_child(c)
		add_child(b)


func _light() -> void:
	env = Environment.new()
	var sky := Sky.new()
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://assets/shaders/sky.gdshader")
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.4
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.fog_density = 0.0011
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 0.8
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.18
	sun.directional_shadow_max_distance = 190.0
	sun.directional_shadow_fade_start = 0.85
	add_child(sun)
	for f: String in FLOORS:
		var g := Node3D.new()
		g.visible = false
		add_child(g)
		_lamps[f] = g
		var spots: Array = [["", 1.8, 4.2], ["", 7.0, 4.2]] if f == "D" else info.rooms[f].raeume
		for r: Array in spots:
			var l := OmniLight3D.new()
			l.position = p(r[1], r[2], FLOOR_Z[f] + (1.75 if f != "K" else 1.5))
			l.omni_range = 4.0 * SCALE
			l.omni_attenuation = 0.85
			l.light_color = Color(1.0, 0.86, 0.66) if f != "K" else Color(0.95, 0.9, 0.8)
			l.light_energy = 0.95
			l.light_specular = 0.25
			g.add_child(l)


func _borders() -> void:
	# Unsichtbare Wände ums Grundstück und ein Netz unter der Welt
	var x0: float = PLOT[0]
	var x1: float = PLOT[1]
	var y0: float = PLOT[2]
	var y1: float = PLOT[3]
	for q: Array in [[x0 - 0.5, (y0 + y1) / 2, 1.0, y1 - y0 + 2], [x1 + 0.5, (y0 + y1) / 2, 1.0, y1 - y0 + 2],
			[(x0 + x1) / 2, y0 - 0.5, x1 - x0 + 2, 1.0], [(x0 + x1) / 2, y1 + 0.5, x1 - x0 + 2, 1.0]]:
		_wall(p(q[0], q[1], 9.0), Vector3(q[2], 26.0, q[3]) * SCALE)
	_ladder()
	# Was hinter dem Zaun liegt
	var far := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	far.mesh = plane
	far.position = p(0, 0, -3.1)
	far.material_override = _mats.tRas.duplicate()
	far.material_override.set_shader_parameter("use_tex", false)
	far.material_override.set_shader_parameter("color", Color(0.40, 0.43, 0.27))
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)


## Fuß der Leiter zum Dachboden.
const LADDER := [5.6, 2.2, "O"]


## Für die kleine Wacht liegen die Sprossen so weit auseinander wie Stockwerke:
## Eine unsichtbare Schräge darüber macht die Leiter zur Kletterwand.
func _ladder() -> void:
	var a := p(5.3, 2.36, 3.0)
	var b := p(5.9, 2.36, 3.0)
	var c := p(5.9, 3.5, 5.9)
	var d := p(5.3, 3.5, 5.9)
	var s := ConcavePolygonShape3D.new()
	s.backface_collision = true
	s.set_faces(PackedVector3Array([a, b, c, a, c, d]))
	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = s
	body.add_child(col)
	add_child(body)


## Führt der Weg über die Leiter?
static func over_ladder(from: Vector3, to: Vector3) -> bool:
	return floor_at(to) == "D" and floor_at(from) != "D"


## Innenwände verdecken, was dahinter liegt: Dann wird es gar nicht gezeichnet.
## Außenwände nicht, sie haben Fenster. An der Stiege bleibt alles sichtbar.
func _occluders() -> void:
	for f in ["K", "E", "O"]:
		for w: Array in Karte.walls(f):
			var a: Vector2 = w[0]
			var b: Vector2 = w[1]
			var mid := (a + b) * 0.5
			if w[3].contains("x") or a.distance_to(b) < 0.5 or (mid.x > 5.6 and mid.y < 3.2):
				continue
			var box := BoxOccluder3D.new()
			box.size = Vector3(a.distance_to(b), 1.9 if f == "K" else 2.3, w[2] * 0.5) * SCALE
			var o := OccluderInstance3D.new()
			o.occluder = box
			o.position = p(mid.x, mid.y, FLOOR_Z[f] + (0.97 if f == "K" else 1.2))
			o.rotation.y = (b - a).angle()
			add_child(o)


func _wall(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 8     # hält Figuren, nicht die Kamera
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	add_child(b)


## Geländehöhe (Haus-Meter) aus dem Raster des Modells
static func ground(x: float, y: float) -> float:
	var h: Array = load_info().hoehe
	var fx := clampf((x + 5.5) * 2.0, 0.0, 28.99)
	var fy := clampf((y + 4.0) * 2.0, 0.0, 77.99)
	var i := int(fx)
	var j := int(fy)
	var at := func(a: int, b: int) -> float: return float(h[b * 30 + a])
	return lerpf(lerpf(at.call(i, j), at.call(i + 1, j), fx - i), lerpf(at.call(i, j + 1), at.call(i + 1, j + 1), fx - i), fy - j)


func _process(delta: float) -> void:
	hour = fmod(hour + delta * 24.0 / DAY, 24.0)
	_daylight()
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		if is_instance_valid(player) and player.is_inside_tree():
			look_from(player.global_position)


func _daylight() -> void:
	var a := (hour - 6.0) / 24.0 * TAU
	var dir := Vector3(-cos(a) * 0.8 - 0.2, sin(a) * 0.85, 0.42).normalized()
	_sky.set_shader_parameter("sun", dir)
	var day := smoothstep(-0.05, 0.25, dir.y)
	var night := dir.y < 0.0
	var from := dir if not night else (-dir + Vector3(0.2, 0.35, 0.0)).normalized()
	sun.look_at_from_position(from * 100.0, Vector3.ZERO, Vector3.UP if absf(from.y) < 0.98 else Vector3.RIGHT)
	sun.light_color = Color(0.62, 0.72, 1.0) if night else Color(1.0, 0.62, 0.36).lerp(Color(1.0, 0.95, 0.86), smoothstep(0.02, 0.45, dir.y))
	sun.light_energy = (0.42 * smoothstep(0.0, 0.12, -dir.y)) if night else 1.0 * smoothstep(0.0, 0.12, dir.y)
	var out := Color(0.32, 0.36, 0.52).lerp(Color(0.62, 0.66, 0.72), day)
	var inside := floor_now != ""
	env.ambient_light_color = (Color(0.50, 0.45, 0.43) if inside else out)
	env.ambient_light_energy = 0.85 if inside else 0.75
	env.fog_light_color = Color(0.05, 0.06, 0.13).lerp(Color(0.66, 0.75, 0.80), day)
	env.fog_density = 0.0003 if inside else 0.0008
	if gloom > 0.01:
		sun.light_energy *= 1.0 - 0.75 * gloom
		env.ambient_light_energy *= 1.0 - 0.6 * gloom
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.4, 0.35, 0.62), gloom * 0.6)
	if _lamps.has(floor_now):
		for l: OmniLight3D in _lamps[floor_now].get_children():
			l.light_energy = 0.95 * (1.0 - 0.8 * gloom)
	_panes.set_shader_parameter("glow", lerpf(1.1, 0.0, day))
	_panes.set_shader_parameter("color", Color(1.0, 0.78, 0.45).lerp(Color(0.5, 0.6, 0.65), day))


## Zeigt nur, was man von hier sehen kann.
func look_from(at: Vector3) -> void:
	floor_now = floor_at(at)
	var h := to_house(at)
	var stairs := floor_now != "" and h.x > 5.1 and h.x < 9.0 and h.y < 4.5
	var i := FLOORS.find(floor_now)
	for k in FLOORS.size():
		var f: String = FLOORS[k]
		_zones["m" + f].visible = k == i or (stairs and absi(k - i) == 1) or (floor_now == "" and f in ["E", "O"])
		_lamps[f].visible = k == i or (stairs and absi(k - i) == 1)
	_zones.hinhalt.visible = floor_now == "" and h.y > 15.0
