extends MeshInstance3D
## Strahlenkranz bei einem Treffer: ein paar helle Spitzen, die auseinander
## fliegen. Leuchtet, wirft kein Licht.

const LIFE := 0.24

static var _mat: StandardMaterial3D

var _rays: Array[Dictionary] = []
var _color := Color.WHITE
var _t := 0.0
var big := 0.0
var way := Vector3.ZERO


func setup(dir: Vector3, color: Color, size: float) -> void:
	_color = color
	big = size
	way = dir
	for i in 11:
		var d := (Vector3(randf_range(-1, 1), randf_range(-0.7, 1), randf_range(-1, 1)).normalized() + dir.normalized() * 0.8).normalized()
		_rays.append({"d": d, "l": randf_range(0.5, 1.5) * size, "w": randf_range(0.03, 0.08) * size})
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.vertex_color_use_as_albedo = true
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		if Haus.keep and Haus.keep.rich:
			_mat.albedo_color = Color(4, 4, 4)
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh = ImmediateMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ready() -> void:
	# Kräftige Treffer blitzen auf und werfen Funken in den Raum.
	if big >= 1.0 and GameFeel.quiet == 0:
		Wucht.impact(global_position, way, _color, clampf(big * 0.6, 0.5, 1.4))


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	var k := _t / LIFE
	var cam := get_viewport().get_camera_3d()
	var view := (cam.global_position - global_position).normalized() if cam else Vector3.BACK
	var im: ImmediateMesh = mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	for r in _rays:
		var d: Vector3 = r.d
		var side: Vector3 = d.cross(view).normalized() * float(r.w) * (1.0 - k)
		var a := d * float(r.l) * (1.0 - pow(1.0 - k, 3.0)) * 0.7
		var b := d * float(r.l) * (1.0 - pow(1.0 - k, 2.0) * 0.6)
		for p: Vector3 in [a - side, a + side, b]:
			im.surface_set_color(_color.lerp(Color.WHITE, 0.6 * (1.0 - k)))
			im.surface_add_vertex(p)
	im.surface_end()
