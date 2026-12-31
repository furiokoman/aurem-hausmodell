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
const PLOT := [-5.5, 9.1, -4.6, 33.8]
const DAY := 1500.0        # Sekunden für einen Tag

static var info := {}
## Das eine Haus: bleibt stehen, wenn main.tscn neu geladen wird.
static var keep: Haus

var floor_now := ""        # K, E, O, D oder "" für draußen
var hour := 16.5
var player: Node3D
var gras: Gras
var bruch: Bruch
var _occ: Array[OccluderInstance3D] = []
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
## Läuft die große Darstellung (Forward+)?
var rich := false
var probe: ReflectionProbe
var _probe_at := Vector3.INF
var _sun_was := Vector3.ZERO
var _slow := 0.0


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
	rich = RenderingServer.get_current_rendering_method() == "forward_plus" and DisplayServer.get_name() != "headless"
	bruch = Bruch.new()
	bruch.haus = self
	add_child(bruch)
	_make_mats()
	for f in ["gelaende", "carport", "garten", "huette", "hdach", "hinhalt", "dach", "sK", "sE", "sO", "sD", "mK", "mE", "mO", "mD"]:
		_zone(f)
	_light()
	_borders()
	_occluders()
	gras = Gras.new()
	gras.haus = self
	add_child(gras)
	apply_quality()
	Settings.changed.connect(apply_quality)


## Schatten, Gras, Spiegelungen und Auflösung nach Settings.quality:
## 0 sparsam, 1 ausgewogen, 2 schön, 3 Ultra. Am PC läuft Forward+ (rich) mit
## Umgebungslicht, Spiegelungen und Dunst; am Handy die einfache Darstellung.
func apply_quality() -> void:
	var q: int = Settings.quality
	var mobile := GameInput.touch_device()
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if rich and q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q >= 2 or rich else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 240.0 if rich and q >= 2 else 190.0 if q >= 2 or rich else 60.0
	env.glow_enabled = q >= 2 or rich
	env.ssao_enabled = rich and q >= 1
	env.ssil_enabled = rich and q >= 2
	env.ssr_enabled = rich and q >= 2
	env.volumetric_fog_enabled = rich and q >= 2
	env.sdfgi_enabled = rich and q >= 3
	probe.visible = rich and q >= 2
	gras.reach = [0, 2, 5, 6][q] if not rich else [1, 4, 6, 7][q]
	gras.blades = [0, 260, 420, 420][q] if not rich else [200, 380, 620, 900][q]
	gras.refresh()
	for k: String in _mats:
		_mats[k].set_shader_parameter("fein", q >= (1 if rich else 2) and not mobile)
	for f: String in _lamps:
		for l: OmniLight3D in _lamps[f].get_children():
			l.shadow_enabled = rich and q >= 2
			l.distance_fade_shadow = 45.0 if q == 2 else 75.0
	RenderingServer.global_shader_parameter_set("kontur", 0.0 if rich and q >= 2 else 0.3 if rich else 0.6)
	var v := get_viewport()
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X if mobile or rich else Viewport.MSAA_4X, Viewport.MSAA_4X][q]
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if rich and q >= 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	v.scaling_3d_scale = [0.6, 0.8, 1.0, 1.0][q] if mobile else [0.7, 1.0, 1.0, 1.0][q]
	if rich:
		v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	_slow = 0.0


## Wer die Stufe nicht selbst gewählt hat, bekommt eine, die flüssig läuft.
func _watch_speed(delta: float) -> void:
	if not Settings.quality_auto or Settings.quality <= 0 or get_tree().paused or delta > 0.5 or not get_window().has_focus():
		return
	if delta > 1.0 / 34.0:
		_slow += delta
		if _slow > 6.0:
			Settings.change("quality", Settings.quality - 1)
	else:
		_slow = maxf(0.0, _slow - delta * 2.0)


func _make_mats() -> void:
	var size := "gross" if ResourceLoader.exists("res://assets/material/farbe_gross.webp") else "klein"
	var stoff: TextureLayered = load("res://assets/material/farbe_%s.webp" % size)
	var relief: TextureLayered = load("res://assets/material/relief_%s.webp" % size)
	if OS.has_environment("AUREM_ROH"):
		# Nur für Testbilder ohne Grafikkarte: gepackte Texturen sind dort zäh.
		stoff = _raw("farbe")
		relief = _raw("relief")
	var solid: Shader = preload("res://assets/shaders/haus.gdshader")
	var glass: Shader = preload("res://assets/shaders/haus_glas.gdshader")
	for k: String in info.mats:
		var d: Dictionary = info.mats[k]
		var see: bool = d.alpha < 1.0 or d.get("see", false)
		var m := ShaderMaterial.new()
		m.shader = glass if see else solid
		m.set_shader_parameter("color", Color(d.color[0], d.color[1], d.color[2]))
		m.set_shader_parameter("rough", d.rough)
		m.set_shader_parameter("kl", int(d.kl))
		m.set_shader_parameter("stoff_farbe", stoff)
		m.set_shader_parameter("stoff_relief", relief)
		bruch.dress(m)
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
	ink.set_shader_parameter("stoff_farbe", stoff)
	ink.set_shader_parameter("stoff_relief", relief)
	bruch.dress(ink)
	_mats.farbe = ink


func _raw(name: String) -> Texture2DArray:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/material/%s_klein.webp" % name))
	img.convert(Image.FORMAT_RGBA8)
	var l: Array[Image] = []
	for i in 20:
		var part := img.get_region(Rect2i(i % 4 * 512, i / 4 * 512, 512, 512))
		part.generate_mipmaps()
		l.append(part)
	var t := Texture2DArray.new()
	t.create_from_images(l)
	return t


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
		mi.extra_cull_margin = 22.0
		n.add_child(mi)
		if k.ends_with("|s"):
			mi.visible = false
			bruch.add_cut(mi)
	bruch.add_solid(r)


func _light() -> void:
	env = Environment.new()
	var sky := Sky.new()
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://assets/shaders/sky.gdshader")
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if rich else Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL if rich else Sky.PROCESS_MODE_QUALITY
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
	if rich:
		_rich_env()
	probe = ReflectionProbe.new()
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.size = Vector3(60, 28, 60)
	probe.max_distance = 60.0
	probe.intensity = 0.8
	probe.enable_shadows = false
	probe.visible = false
	add_child(probe)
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
			l.light_specular = 0.6 if rich else 0.25
			l.light_volumetric_fog_energy = 0.5
			l.light_size = 0.5
			l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
			l.shadow_bias = 0.12
			l.shadow_normal_bias = 2.0
			l.shadow_blur = 1.6
			l.distance_fade_enabled = rich
			l.distance_fade_begin = 90.0
			l.distance_fade_length = 25.0
			g.add_child(l)


## Licht wie in einem Foto: wenig Grundhelligkeit, dafür echte Schatten,
## Abstrahlung von Wänden, Spiegelungen und Staub in der Luft.
func _rich_env() -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.tonemap_agx_contrast = 1.5
	env.ssao_radius = 2.4
	env.ssao_intensity = 2.6
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.15
	env.ssil_radius = 9.0
	env.ssil_intensity = 1.1
	env.ssr_max_steps = 48
	env.ssr_depth_tolerance = 0.6
	env.volumetric_fog_density = 0.0022
	env.volumetric_fog_length = 130.0
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_albedo = Color(0.95, 0.93, 0.9)
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.0
	env.sdfgi_min_cell_size = 0.5
	env.sdfgi_cascades = 4
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 0.9
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12


## Spiegelungen für den Raum, in dem die Wacht gerade ist.
func _move_probe(at: Vector3) -> void:
	if not probe.visible:
		return
	var h := to_house(at)
	var c := at + Vector3.UP * 6.0
	var size := Vector3(80, 40, 80)
	if floor_now != "":
		var best := 1e9
		c = p(4.5, 5.0, FLOOR_Z[floor_now] + 1.1)
		for r: Array in ([] if floor_now == "D" else info.rooms[floor_now].raeume):
			var d := Vector2(float(r[1]) - h.x, float(r[2]) - h.y).length()
			if d < best:
				best = d
				c = p(r[1], r[2], FLOOR_Z[floor_now] + 1.1)
		size = Vector3(56, 27, 56)
	elif _probe_at.distance_to(at) < 30.0 and not probe.interior:
		return
	if c.distance_to(_probe_at) < 1.0:
		return
	_probe_at = c
	probe.interior = floor_now != ""
	probe.box_projection = probe.interior
	probe.size = size
	probe.global_position = c
	probe.update_mode = ReflectionProbe.UPDATE_ONCE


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
	_earth()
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
	_slope(far.material_override)


## Erde unter dem Keller: Wo Mauern standen, bleibt nach einem Abriss Grund.
func _earth() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var size := Vector3(9.6, 0.8, 13.6) * SCALE
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.20, 0.15, 0.11)
	m.roughness = 1.0
	mi.material_override = m
	body.add_child(mi)
	body.position = p(4.45, 6.75, -2.09 - 0.4)
	add_child(body)


## Wiese, die neben der freien Hauswand sanft ausläuft.
func _slope(m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	for j in 41:
		var y := lerpf(-4.6, 34.2, j / 40.0)
		var z := ground(9.0, y) - 0.03
		var row := []
		for k in 9:
			var t := k / 8.0
			row.append(p(9.2 + 9.0 * t, y, lerpf(z, -3.13, t * t * (3.0 - 2.0 * t))))
		rows.append(row)
	for j in 40:
		for k in 8:
			for v: Vector3 in [rows[j][k], rows[j + 1][k], rows[j][k + 1], rows[j][k + 1], rows[j + 1][k], rows[j + 1][k + 1]]:
				st.set_uv(Vector2(v.x, v.z) * 0.02)
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)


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
			_occ.append(o)


## Ein Loch in der Wand: Was dahinter liegt, muss jetzt gezeichnet werden.
func open_view(at: Vector3) -> void:
	for o in _occ:
		if o.visible:
			var q := (o.transform.affine_inverse() * at).abs() - (o.occluder as BoxOccluder3D).size * 0.5
			if maxf(q.x, maxf(q.y, q.z)) < 4.5:
				o.visible = false


func close_view() -> void:
	for o in _occ:
		o.visible = true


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
	if is_instance_valid(player) and player.is_inside_tree():
		RenderingServer.global_shader_parameter_set("wacht", player.global_position)
	_daylight()
	_watch_speed(delta)
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		if is_instance_valid(player) and player.is_inside_tree():
			look_from(player.global_position)
			_move_probe(player.global_position)


func _daylight() -> void:
	var a := (hour - 6.0) / 24.0 * TAU
	var dir := Vector3(-cos(a) * 0.8 - 0.2, sin(a) * 0.85, 0.42).normalized()
	if dir.distance_to(_sun_was) > 0.004:      # jede Änderung rechnet die Spiegelungen neu
		_sun_was = dir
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
	var lamp := 0.95
	if rich:
		# Kräftige Sonne, dafür dunkle Ecken: Den Rest macht abgestrahltes Licht
		var gi: bool = env.sdfgi_enabled
		sun.light_energy *= 2.6 if not night else 1.6
		sun.light_volumetric_fog_energy = 2.2 if inside else 0.5
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if inside else Environment.REFLECTION_SOURCE_SKY
		env.ambient_light_energy = (0.30 if gi else 0.62) if inside else (0.45 if gi else 0.85)
		env.ambient_light_color = Color(0.52, 0.50, 0.50).lerp(Color(0.62, 0.64, 0.68), day) if inside else out
		env.volumetric_fog_density = 0.0017 if inside else 0.00022
		lamp = lerpf(2.6, 1.7, day)
	if gloom > 0.01:
		sun.light_energy *= 1.0 - 0.75 * gloom
		env.ambient_light_energy *= 1.0 - 0.6 * gloom
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.4, 0.35, 0.62), gloom * 0.6)
	if _lamps.has(floor_now):
		for l: OmniLight3D in _lamps[floor_now].get_children():
			l.light_energy = lamp * (1.0 - 0.8 * gloom)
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
		_zones["m" + f].visible = k == i or (stairs and absi(k - i) == 1) or (floor_now == "" and (f in ["E", "O"] or bruch.broken > 40)) or not bruch.open_floor.is_empty()
		_lamps[f].visible = k == i or (stairs and absi(k - i) == 1)
	_zones.hinhalt.visible = floor_now == "" and h.y > 15.0
