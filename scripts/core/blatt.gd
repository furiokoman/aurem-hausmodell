class_name Blatt
extends Node3D
## Was im 2D-Spiel ein gezeichneter Node2D war: Geschosse, Strahlen, Ringe,
## Zeichen über den Köpfen. Die Zeichenbefehle (draw_arc, draw_line, Ink ...)
## landen hier auf einer leuchtenden Fläche im Raum, die sich zur Kamera dreht.
##
## `flat_mode`: "bild" schaut immer zur Kamera, "achse" dreht sich nur um die
## Flugrichtung (Strahlen, Schnitte), "boden" liegt am Boden.

const PX := Flat.PX

var plane: Flat.Ebene
var flat_mode := "bild"
## Drehung auf der Fläche (2D-rotation): hebt oder senkt die Achse.
var rot := 0.0
var z_index := 0
var modulate := Color.WHITE
## Halbe Breite, die ein Treffer zur Seite reicht, in px.
var slim := 22.0
var follow: Node3D         # hängt an dieser Figur (Block, Wachten)

var _im: ImmediateMesh
var _mi: MeshInstance3D
var _dirty := true
var _open := false
var _xf := Transform2D.IDENTITY
var _pos := Vector2.ZERO
var _has_pos := false
var _labels: Array[Label3D] = []
var _words := 0
var _z := 0.0
## "wand": Die Zeichnung steht quer im Weg und ist so breit (px je Seite).
var deep := 0.0

static var _mat: StandardMaterial3D


func _init() -> void:
	plane = Flat.eye.copy()
	plane.who = null
	plane.round = false
	plane.slim = slim
	plane.mid = Flat.eye.base()


var gp: Vector2:
	get:
		if not is_inside_tree():
			return _pos
		if Flat.eye == plane:
			return Vector2((global_position - plane.o).dot(plane.a) * PX, -global_position.y * PX)
		return Flat.see(global_position, self)
	set(v):
		_pos = v
		_has_pos = true
		var p: Vector3
		if Flat.eye == plane:
			p = plane.o + plane.a * (v.x / PX)
			p.y = -v.y / PX
		else:
			p = Flat.at(v)
			_shift(p)
		if is_inside_tree():
			global_position = p
		else:
			position = p


## Legt die eigene Ebene durch einen Punkt der Welt, ohne das eigene x zu ändern.
func _shift(p: Vector3) -> void:
	var x := (p - plane.o).dot(plane.a)
	var q := p
	q.y = 0.0
	plane.o = q - plane.a * x
	plane.mid = p


## Neue Flugrichtung (waagrecht) bei gleichem Ort.
func aim_axis(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	var p := global_position if is_inside_tree() else position
	var x := (p - plane.o).dot(plane.a)
	plane.a = dir.normalized()
	p.y = 0.0
	plane.o = p - plane.a * x


func see() -> void:
	plane.slim = slim
	plane.mid = global_position
	Flat.enter(plane)


func _enter_tree() -> void:
	_im = ImmediateMesh.new()
	_mi = MeshInstance3D.new()
	_mi.mesh = _im
	_mi.top_level = true
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_mi, false, Node.INTERNAL_MODE_BACK)
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.vertex_color_use_as_albedo = true
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.albedo_texture = Ink.picture()
		_mat.disable_fog = true
		if Haus.keep and Haus.keep.rich:
			_mat.albedo_color = Color(1.9, 1.9, 1.9)
	RenderingServer.frame_pre_draw.connect(_paint)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_paint)
	if _mi:
		_mi.queue_free()
		_mi = null


func queue_redraw() -> void:
	_dirty = true


func _paint() -> void:
	if _mi == null or not is_visible_in_tree():
		if _mi:
			_mi.visible = false
		return
	_mi.visible = true
	_place_picture()
	if not _dirty:
		return
	_dirty = false
	_im.clear_surfaces()
	_open = false
	_words = 0
	_xf = Transform2D.IDENTITY
	if has_method("_draw"):
		call("_draw")
	if _open:
		_im.surface_end()
	for i in range(_words, _labels.size()):
		_labels[i].visible = false


## Rechte Achse der Fläche: die Flugrichtung.
func _axis3() -> Vector3:
	var a := plane.a if follow == null or not follow is Figur else (follow as Figur).plane.a
	return a


func _place_picture() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var a := _axis3()
	var p := global_position
	var x: Vector3
	var y: Vector3
	match flat_mode:
		"boden":
			x = a
			y = Vector3.UP.cross(a).normalized()
			if y.dot(cam.global_basis.y) < 0.0:
				y = -y
			p.y += 0.06
		"wand":
			x = a
			y = Vector3.UP
		"achse":
			x = (a * cos(rot) + Vector3.DOWN * sin(rot)).normalized()
			var to := (cam.global_position - p).normalized()
			y = to.cross(x)
			if y.length() < 0.05:
				y = cam.global_basis.y
			y = y.normalized()
			if y.y < -0.001:
				y = -y
		_:
			x = cam.global_basis.x
			if x.dot(a) < 0.0:
				x = -x
			y = cam.global_basis.y
			if rot != 0.0:
				var q := x
				x = q * cos(rot) - y * sin(rot)
				y = q * sin(rot) + y * cos(rot)
	_mi.global_transform = Transform3D(Basis(x / PX, -y / PX, x.cross(y).normalized() / PX), p)


# --- Zeichnen (Koordinaten wie im 2D-Spiel, px) ------------------------------

func _begin() -> void:
	if not _open:
		_open = true
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)


func _v(p: Vector2, c: Color, uv := Vector2(0.5, 0.5)) -> void:
	var q := _xf * p
	_im.surface_set_color(c * modulate)
	_im.surface_set_uv(uv)
	_im.surface_add_vertex(Vector3(q.x, q.y, _z))


func quad(p: PackedVector2Array, c: PackedColorArray, uv: PackedVector2Array) -> void:
	_begin()
	for i: int in [0, 1, 2, 0, 2, 3]:
		_v(p[i], c[i], uv[i])


func draw_primitive(p: PackedVector2Array, c: PackedColorArray, uv: PackedVector2Array, _tex = null) -> void:
	quad(p, c, uv)


func draw_set_transform(at: Vector2, r := 0.0, s := Vector2.ONE) -> void:
	_xf = Transform2D(r, s, 0.0, at)


func draw_set_transform_matrix(m: Transform2D) -> void:
	_xf = m


func draw_circle(at: Vector2, r: float, c: Color, filled := true, w := 2.0, _aa := false) -> void:
	if filled:
		Ink.disc(self, at, r, c)
	else:
		draw_arc(at, r, 0.0, TAU, 32, c, w)


func draw_line(a: Vector2, b: Vector2, c: Color, w := 1.0, _aa := false) -> void:
	Ink.line(self, a, b, c, maxf(w, 1.0))


func draw_rect(r: Rect2, c: Color, filled := true, w := 2.0, _aa := false) -> void:
	if filled:
		Ink.rect(self, r, c)
	else:
		draw_polyline(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]), c, w)


## Flächen, die sich entlang eines Linienzugs quer durch den Weg ziehen.
func _wall_strip(p: PackedVector2Array, c: Color, w := 0.0) -> void:
	_begin()
	for i in p.size() - 1:
		var a := p[i]
		var b := p[i + 1]
		if w > 0.0:
			var side := (b - a).normalized().orthogonal() * w * 0.5
			a += side
			b += side
		for q: Array in [[a, -deep], [b, -deep], [b, deep], [a, -deep], [b, deep], [a, deep]]:
			_z = q[1]
			_v(q[0], c)
	_z = 0.0


func draw_colored_polygon(p: PackedVector2Array, c: Color, _uv = null, _tex = null) -> void:
	if flat_mode == "wand":
		var r := p.duplicate()
		r.append(p[0])
		_wall_strip(r, Color(c, c.a * 0.6))
		for z: float in [-deep, deep]:
			_z = z
			Ink.poly(self, p, c)
		_z = 0.0
		return
	Ink.poly(self, p, c)


func draw_polygon(p: PackedVector2Array, c: PackedColorArray, _uv = null, _tex = null) -> void:
	var idx := Geometry2D.triangulate_polygon(p)
	_begin()
	for i in idx:
		_v(p[i], c[i] if i < c.size() else c[0])


func draw_polyline(p: PackedVector2Array, c: Color, w := 1.0, _aa := false) -> void:
	if p.size() < 2:
		return
	if flat_mode == "wand":
		_wall_strip(p, c, w)
		return
	_begin()
	w = maxf(w, 1.0) * 0.5
	var was := []
	for i in p.size():
		var d := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal() * w
		var now := [p[i] + d, p[i] - d]
		if i > 0:
			for q: Vector2 in [was[0], now[0], now[1], was[0], now[1], was[1]]:
				_v(q, c)
		was = now


func draw_arc(at: Vector2, r: float, from: float, to: float, n: int, c: Color, w := 1.0, _aa := false) -> void:
	var p := PackedVector2Array()
	n = maxi(n, 2)
	for i in n:
		p.append(at + Vector2.from_angle(lerpf(from, to, i / float(n - 1))) * r)
	draw_polyline(p, c, w)


## Dreiecke einer fertigen Form, gestreckt und gedreht.
func draw_tris(p: PackedVector2Array, t: Transform2D, c: Color) -> void:
	_begin()
	for q in p:
		_v(t * q, c)


## Biegt eine Flugrichtung im Raum zu einem Ziel (höchstens `most` rad). Die
## Ebene dreht sich mit, zurück kommt das neue Tempo darauf.
func bend(v: Vector2, to: Vector3, most: float) -> Vector2:
	var way := plane.a * v.x + Vector3.DOWN * v.y
	var speed := way.length()
	if speed < 0.01 or to.length() < 0.01:
		return v
	way /= speed
	to = to.normalized()
	var ang := way.angle_to(to)
	if ang > 0.001:
		var ax := way.cross(to)
		if ax.length() < 0.001:
			ax = Vector3.UP
		way = way.rotated(ax.normalized(), minf(ang, most))
	var s := 1.0 if v.x >= 0.0 else -1.0
	var flat := Vector3(way.x, 0, way.z)
	if flat.length() > 0.02:
		aim_axis(flat * s)
	return Vector2(flat.length() * s, -way.y) * speed


## Schrift: steht immer lesbar zur Kamera.
func draw_string(_f, at: Vector2, s: String, _al := 0, _wd := -1.0, sz := 16, c := Color.WHITE) -> void:
	if _words >= _labels.size():
		var n := Label3D.new()
		n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		n.outline_modulate = Color(0.04, 0.03, 0.08)
		n.no_depth_test = true
		n.render_priority = 6
		n.outline_render_priority = 5
		n.top_level = true
		add_child(n)
		_labels.append(n)
	var l := _labels[_words]
	_words += 1
	l.visible = true
	l.text = s
	l.font_size = sz * 4
	l.outline_size = sz
	l.pixel_size = 0.25 / PX
	l.modulate = c
	l.outline_modulate.a = c.a
	var w := ThemeDB.fallback_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var q := _xf * (at + Vector2(w * 0.5, -sz * 0.35))
	l.global_position = _mi.global_transform * Vector3(q.x, q.y, 0)


func draw_string_outline(_f, _at: Vector2, _s: String, _al := 0, _wd := -1.0, _sz := 16, _o := 1, _c := Color.WHITE) -> void:
	pass
