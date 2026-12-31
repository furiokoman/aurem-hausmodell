class_name Kit
## Baukasten für alle Formen. Das Spiel hat keine Modelldateien: Figuren und
## Bauten entstehen hier aus Ringen, Kisten und Kegeln.

const TOON := preload("res://assets/shaders/toon.gdshader")
const OUTLINE := preload("res://assets/shaders/outline.gdshader")

static var _outlines := {}


static func toon(color: Color, glow := 0.0, line := 0.014, rim := 0.25, art := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("rim_strength", rim)
	m.set_shader_parameter("art", art)
	if line > 0.0:
		m.next_pass = outline(line)
	return m


static func outline(width: float) -> ShaderMaterial:
	if not _outlines.has(width):
		var m := ShaderMaterial.new()
		m.shader = OUTLINE
		m.set_shader_parameter("width", width)
		_outlines[width] = m
	return _outlines[width]


## Selbstleuchtend, durchscheinend (Spuren, Flammen, Markierungen).
static func light(color: Color, add := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		if Haus.keep and Haus.keep.rich:      # heller als weiß: glüht im Bild
			m.albedo_color = Color(color.r * 2.4, color.g * 2.4, color.b * 2.4, color.a)
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


static func part(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = size
	parent.add_child(mi)
	return mi


static func joint(parent: Node3D, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## Körper aus Ringen: jeder Ring ist [Mitte: Vector3, Radius x, Radius z].
## Von unten nach oben angeben. Weiche Normalen, damit die Tuschelinie hält.
static func loft(rings: Array, seg := 12) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var pts: Array[PackedVector3Array] = []
	for r: Array in rings:
		var row := PackedVector3Array()
		for i in seg:
			var a := TAU * i / seg
			row.append(r[0] + Vector3(cos(a) * r[1], 0, sin(a) * r[2]))
		pts.append(row)
	for k in rings.size() - 1:
		for i in seg:
			var j := (i + 1) % seg
			_quad(st, pts[k][i], pts[k][j], pts[k + 1][j], pts[k + 1][i])
	for i in seg:
		var j := (i + 1) % seg
		_tri(st, rings[0][0], pts[0][j], pts[0][i])
		_tri(st, rings[-1][0], pts[-1][i], pts[-1][j])
	st.generate_normals()
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	if (b - a).cross(c - a).length_squared() < 1e-12:
		return
	for p: Vector3 in [a, b, c]:
		st.add_vertex(p)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


## Gliedmaße, hängt vom Gelenk nach unten.
static func limb(length: float, top: float, bottom: float) -> ArrayMesh:
	return loft([
		[Vector3(0, -length - bottom * 0.5, 0), bottom * 0.55, bottom * 0.55],
		[Vector3(0, -length, 0), bottom, bottom],
		[Vector3(0, -length * 0.35, 0), lerpf(top, bottom, 0.25), lerpf(top, bottom, 0.25)],
		[Vector3(0, 0, 0), top, top],
		[Vector3(0, top * 0.6, 0), top * 0.6, top * 0.6]], 10)


static func ball(r: float, sy := 1.0) -> ArrayMesh:
	var rings := []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		rings.append([Vector3(0, sin(a) * r * sy, 0), maxf(cos(a) * r, 0.0), maxf(cos(a) * r, 0.0)])
	return loft(rings, 14)


## Spitze, zeigt nach oben.
static func spike(length: float, r: float, seg := 7) -> ArrayMesh:
	return loft([[Vector3.ZERO, r * 0.7, r * 0.7], [Vector3(0, length * 0.25, 0), r, r], [Vector3(0, length, 0), 0.0, 0.0]], seg)


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b
