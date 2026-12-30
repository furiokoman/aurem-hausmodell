class_name Ribbon
extends MeshInstance3D
## Stoffband (Schal, Haarband): eine Kette von Punkten, die dem Anker folgt.

var anchor: Node3D
var body_mat: Material
var points: PackedVector3Array = []
var old: PackedVector3Array = []
var seg := 0.13
var width := 0.12
var sway := 1.0
var _t := randf() * 9.0


func setup(to: Node3D, material: Material, count: int, seg_len: float, w: float) -> void:
	anchor = to
	body_mat = material
	seg = seg_len
	width = w
	points.resize(count)
	mesh = ImmediateMesh.new()
	top_level = true


func _process(delta: float) -> void:
	if anchor == null or not anchor.is_inside_tree() or delta <= 0.0:
		return
	global_transform = Transform3D.IDENTITY
	_t += delta
	var a := anchor.global_position
	var back := anchor.global_basis.z.normalized()
	var side := anchor.global_basis.x.normalized()
	if old.is_empty() or points[0].distance_to(a) > 3.0:
		for i in points.size():
			points[i] = a + back * seg * i
		old = points.duplicate()
	var dt := minf(delta, 0.033)
	points[0] = a
	for i in range(1, points.size()):
		var p := points[i]
		var wind := back * 5.0 + side * sin(_t * 5.0 - i * 0.9) * 7.0 * sway + Vector3.UP * (cos(_t * 6.3 - i) * 3.0 - 6.0)
		points[i] = p + (p - old[i]) * 0.9 + wind * dt * dt
		old[i] = p
	for n in 3:
		for i in range(1, points.size()):
			var d := points[i] - points[i - 1]
			points[i] = points[i - 1] + d.normalized() * seg
	var im: ImmediateMesh = mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, body_mat)
	for i in points.size():
		var dir := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var w := (Vector3.UP * 0.8 + side * 0.6).slide(dir).normalized() * width * 0.5 * (1.0 - 0.25 * float(i) / points.size())
		var n := dir.cross(w).normalized()
		im.surface_set_normal(n)
		im.surface_add_vertex(points[i] + w)
		im.surface_set_normal(n)
		im.surface_add_vertex(points[i] - w)
	im.surface_end()
