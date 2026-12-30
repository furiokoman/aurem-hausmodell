class_name Relief
extends Node3D
## Macht aus den gezeichneten Figuren des 2D-Spiels feste Körper: Ein Kreis
## wird zur Kugel, eine Linie zum runden Stab, eine Fläche zur dicken Platte.
## Was später gezeichnet wird, liegt außen auf (Augen, Masken, Gürtel), und
## zwar auf beiden Seiten. Durchscheinendes leuchtet.
##
## Die Zeichenbefehle heißen wie in Godot, siehe enemy_art.gd und boss_art.gd.

const PX := Flat.PX
const MAX_EDGE := 0.62       # so weit darf man die Figur von der Kante sehen

var who                        # Figur, oder etwas mit einer plane (Dorf, Eule)
## So dick darf eine Platte höchstens werden (px je Seite).
var fat := 17.0
var _mi: MeshInstance3D
var _mesh := ArrayMesh.new()
var _xf := Transform2D.IDENTITY
var _solid := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
var _soft := [PackedVector3Array(), PackedColorArray()]
var _seen: Array = []        # [Art, Mitte/Punkte, Halbmaß, Tiefe]
var _axis := Vector3.ZERO

static var _mat: ShaderMaterial
static var _glow: StandardMaterial3D
static var _ball: Array = []
static var _ball_small: Array = []
static var _tube: Array = []


func _ready() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://assets/shaders/relief.gdshader")
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.vertex_color_use_as_albedo = true
		_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ball = _sphere(12, 8)
		_ball_small = _sphere(7, 5)
		_tube = _pipe(8)
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	_mi.scale = Vector3.ONE / PX
	add_child(_mi)


static func _sphere(seg: int, rings: int) -> Array:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = seg
	m.rings = rings
	return _flat(m)


## Stab von x = 0 bis 1 mit Halbmaß 1, runde Enden.
static func _pipe(seg: int) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var rows := [[0.0, 0.0, -1.0], [0.0, 1.0, 0.0], [1.0, 1.0, 0.0], [1.0, 0.0, 1.0]]
	for i in seg:
		var a := TAU * i / seg
		var b := TAU * (i + 1) / seg
		for r in 3:
			var p: Array = rows[r]
			var q: Array = rows[r + 1]
			for c: Array in [[p, a], [q, a], [q, b], [p, a], [q, b], [p, b]]:
				var row: Array = c[0]
				var d := Vector3(0, cos(c[1]), sin(c[1]))
				v.append(Vector3(row[0], 0, 0) + d * row[1])
				n.append((d + Vector3(row[2] * (0.0 if row[1] > 0.5 else 1.0), 0, 0)).normalized())
	return [v, n]


static func _flat(m: Mesh) -> Array:
	var a := m.surface_get_arrays(0)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i: int in a[Mesh.ARRAY_INDEX]:
		v.append(a[Mesh.ARRAY_VERTEX][i])
		n.append(a[Mesh.ARRAY_NORMAL][i])
	return [v, n]


# --- Bild für Bild -----------------------------------------------------------

func begin() -> void:
	_xf = Transform2D.IDENTITY
	for a: Array in [_solid, _soft]:
		for i in a.size():
			a[i].clear()
	_seen.clear()


func finish() -> void:
	_mesh.clear_surfaces()
	if not _solid[0].is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _solid[0]
		a[Mesh.ARRAY_NORMAL] = _solid[1]
		a[Mesh.ARRAY_COLOR] = _solid[2]
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_mesh.surface_set_material(_mesh.get_surface_count() - 1, _mat)
	if not _soft[0].is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _soft[0]
		a[Mesh.ARRAY_COLOR] = _soft[1]
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_mesh.surface_set_material(_mesh.get_surface_count() - 1, _glow)


## Dreht die Figur in ihre Laufrichtung, aber nie ganz auf die Kante.
func _process(delta: float) -> void:
	if who == null:
		return
	var a: Vector3 = who.plane.a
	var cam := get_viewport().get_camera_3d()
	if cam:
		var view := cam.global_position - global_position
		view.y = 0.0
		if view.length() > 0.1:
			view = view.normalized()
			var across := view.cross(Vector3.UP)
			var d := a.dot(view)
			if absf(d) > MAX_EDGE:
				var s := a.dot(across)
				# Nahe an der Kante bleibt sie auf der Seite, auf der sie war.
				if absf(s) < 0.35 and _axis != Vector3.ZERO:
					s = _axis.dot(across)
				s = 1.0 if s >= 0.0 else -1.0
				a = view * MAX_EDGE * signf(d) + across * s * sqrt(1.0 - MAX_EDGE * MAX_EDGE)
	if _axis == Vector3.ZERO:
		_axis = a
	var ang := _axis.signed_angle_to(a, Vector3.UP)
	_axis = _axis.rotated(Vector3.UP, ang * (1.0 - exp(-16.0 * delta))).normalized()
	global_basis = Basis(_axis, Vector3.DOWN, _axis.cross(Vector3.DOWN)).orthonormalized()


# --- Körper ------------------------------------------------------------------

func _add(shape: Array, t: Transform3D, c: Color) -> void:
	var v: PackedVector3Array = t * (shape[0] as PackedVector3Array)
	var cols := PackedColorArray()
	cols.resize(v.size())
	cols.fill(c)
	if c.a < 0.93:
		_soft[0].append_array(v)
		_soft[1].append_array(cols)
		return
	_solid[0].append_array(v)
	_solid[1].append_array(Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (shape[1] as PackedVector3Array))
	_solid[2].append_array(cols)


## Wie dick ist das bisher Gezeichnete an dieser Stelle?
func _depth(p: Vector2) -> float:
	var z := 0.0
	for s: Array in _seen:
		if s[3] <= z:
			continue
		match s[0]:
			0:
				var d: float = p.distance_squared_to(s[1]) / (s[2] * s[2])
				if d < 1.0:
					z = maxf(z, s[3] * sqrt(1.0 - d))
			1:
				var q := Geometry2D.get_closest_point_to_segment(p, s[1][0], s[1][1])
				var d: float = p.distance_squared_to(q) / (s[2] * s[2])
				if d < 1.0:
					z = maxf(z, s[3] * sqrt(1.0 - d))
			2:
				if s[2].has_point(p) and Geometry2D.is_point_in_polygon(p, s[1]):
					z = s[3]
	return z


func _disc(at: Vector2, rx: float, ry: float, turn: float, c: Color) -> void:
	var r := minf(rx, ry)
	if r < 0.3:
		return
	var shape := _ball if r > 7.0 else _ball_small
	var own := r * (0.86 if r < 30.0 else 0.6)
	var low := _depth(at) if c.a >= 0.93 else 0.0
	var b := Basis(Vector3(0, 0, 1), turn)
	if low < own * 0.98:
		_add(shape, Transform3D(b * Basis.from_scale(Vector3(rx, ry, own)), Vector3(at.x, at.y, 0)), c)
	else:
		for s: float in [-1.0, 1.0]:
			_add(shape, Transform3D(b * Basis.from_scale(Vector3(rx, ry, maxf(1.2, own * 0.3))), Vector3(at.x, at.y, low * s)), c)
		own = low + maxf(1.2, own * 0.3)
	if c.a >= 0.93:
		_seen.append([0, at, r, own])


func _stick(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.05:
		return
	w = maxf(w * 0.5, 0.7)
	var low := maxf(_depth(a.lerp(b, 0.5)), minf(_depth(a.lerp(b, 0.12)), _depth(a.lerp(b, 0.88)))) if c.a >= 0.93 else 0.0
	var x := Vector3(d.x, d.y, 0)
	var y := Vector3(-d.y, d.x, 0) / l * w
	var own := w * 0.9
	if low < own * 0.98:
		_add(_tube, Transform3D(Basis(x, y, Vector3(0, 0, own)), Vector3(a.x, a.y, 0)), c)
	else:
		for s: float in [-1.0, 1.0]:
			_add(_tube, Transform3D(Basis(x, y, Vector3(0, 0, maxf(1.0, own * 0.4))), Vector3(a.x, a.y, low * s)), c)
		own = low + maxf(1.0, own * 0.4)
	if c.a >= 0.93:
		_seen.append([1, [a, b], w, own])


func _plate(p: PackedVector2Array, c: Color) -> void:
	if p.size() < 3:
		return
	if Geometry2D.is_polygon_clockwise(p):
		p = p.duplicate()
		p.reverse()
	var idx := Geometry2D.triangulate_polygon(p)
	if idx.is_empty():
		return
	var box := Rect2(p[0], Vector2.ZERO)
	var mid := Vector2.ZERO
	for q in p:
		box = box.expand(q)
		mid += q / p.size()
	var area := 0.0
	for i in p.size():
		area += p[i].cross(p[(i + 1) % p.size()]) * 0.5
	var own := clampf(absf(area) / maxf(maxf(box.size.x, box.size.y), 1.0) * 0.36, 1.2, fat)
	if c.a < 0.93:
		for i in idx:
			_soft[0].append(Vector3(p[i].x, p[i].y, 0))
			_soft[1].append(c)
		return
	var low := _depth(mid)
	var sheets := [[-own, own]]
	if low > own * 0.98:
		sheets = [[-low - 1.4, -low * 0.6], [low * 0.6, low + 1.4]]
		own = low + 1.4
	for s: Array in sheets:
		for i in idx:
			_solid[0].append(Vector3(p[i].x, p[i].y, s[1]))
			_solid[1].append(Vector3(0, 0, 1))
			_solid[2].append(c)
		for i in idx:
			_solid[0].append(Vector3(p[i].x, p[i].y, s[0]))
			_solid[1].append(Vector3(0, 0, -1))
			_solid[2].append(c)
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			var n2 := (b - a).orthogonal().normalized()
			var n := Vector3(n2.x, n2.y, 0)
			for q: Vector3 in [Vector3(a.x, a.y, s[0]), Vector3(b.x, b.y, s[0]), Vector3(b.x, b.y, s[1]), Vector3(a.x, a.y, s[0]), Vector3(b.x, b.y, s[1]), Vector3(a.x, a.y, s[1])]:
				_solid[0].append(q)
				_solid[1].append(n)
				_solid[2].append(c)
	_seen.append([2, p, box, own])


# --- Zeichenbefehle ----------------------------------------------------------

func draw_set_transform(at: Vector2, r := 0.0, s := Vector2.ONE) -> void:
	_xf = Transform2D(r, s, 0.0, at)


func draw_set_transform_matrix(m: Transform2D) -> void:
	_xf = m


func _w() -> float:
	return (_xf.x.length() + _xf.y.length()) * 0.5


func draw_circle(at: Vector2, r: float, c: Color, filled := true, w := 2.0, _aa := false) -> void:
	if filled:
		_disc(_xf * at, r * _xf.x.length(), r * _xf.y.length(), _xf.get_rotation(), c)
	else:
		draw_arc(at, r, 0.0, TAU, 20, c, w)


func draw_line(a: Vector2, b: Vector2, c: Color, w := 1.0, _aa := false) -> void:
	_stick(_xf * a, _xf * b, w * _w(), c)


func draw_polyline(p: PackedVector2Array, c: Color, w := 1.0, _aa := false) -> void:
	for i in p.size() - 1:
		draw_line(p[i], p[i + 1], c, w)


func draw_arc(at: Vector2, r: float, from: float, to: float, n: int, c: Color, w := 1.0, _aa := false) -> void:
	n = clampi(n, 3, 18)
	var p := PackedVector2Array()
	for i in n:
		p.append(at + Vector2.from_angle(lerpf(from, to, i / float(n - 1))) * r)
	draw_polyline(p, c, w)


func draw_rect(r: Rect2, c: Color, filled := true, w := 2.0, _aa := false) -> void:
	var p := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	if filled:
		draw_colored_polygon(p, c)
	else:
		p.append(p[0])
		draw_polyline(p, c, w)


func draw_colored_polygon(p: PackedVector2Array, c: Color, _uv = null, _tex = null) -> void:
	_plate(_xf * p, c)


func draw_string(_f, _at: Vector2, _s: String, _al := 0, _wd := -1.0, _sz := 16, _c := Color.WHITE) -> void:
	pass


func draw_string_outline(_f, _at: Vector2, _s: String, _al := 0, _wd := -1.0, _sz := 16, _o := 1, _c := Color.WHITE) -> void:
	pass


## Schrumpft alles bisher Gezeichnete zum Boden hin (Auftauchen, Tod).
func scale_all(k: float) -> void:
	if k < 0.995 and _mi:
		_mi.scale = Vector3.ONE * k / PX
	elif _mi:
		_mi.scale = Vector3.ONE / PX


## Aus MeshBrush (Bauten im Dorf).
func grad(r: Rect2, top: Color, bottom: Color) -> void:
	draw_rect(r, top.lerp(bottom, 0.4))


func draw_polygon(p: PackedVector2Array, c: PackedColorArray, _uv = null, _tex = null) -> void:
	draw_colored_polygon(p, c[0].lerp(c[mini(2, c.size() - 1)], 0.4))


func rock(at: Vector2, rx: float, ry: float, c: Color, _rng = null) -> void:
	_disc(_xf * at, rx, ry, 0.0, c)


func glow(_at: Vector2, _rx: float, _ry: float, _c: Color) -> void:
	pass


func eave(x0: float, x1: float, y: float, h: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x0, y + h), Vector2(x0 + h, y), Vector2(x1 - h, y), Vector2(x1, y + h)]), c)
