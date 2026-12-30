class_name SlashTrail
extends MeshInstance3D
## Leuchtende Bahn der Klinge. add() bekommt Griff- und Spitzenpunkt.

const LIFE := 0.16

var color := Color(0.6, 0.85, 1.0)
var _p: Array[Array] = []   # [unten, oben, Alter]


func _ready() -> void:
	top_level = true
	mesh = ImmediateMesh.new()
	material_override = Kit.light(Color.WHITE)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func cut() -> void:
	_p.clear()


func add(low: Vector3, high: Vector3, age := 0.0) -> void:
	_p.append([low, high, age])


func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	for q in _p:
		q[2] += delta
	while not _p.is_empty() and _p[0][2] > LIFE:
		_p.pop_front()
	var im: ImmediateMesh = mesh
	im.clear_surfaces()
	if _p.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for q in _p:
		var k := 1.0 - clampf(q[2] / LIFE, 0.0, 1.0)
		im.surface_set_color(Color(color, 0.0))
		im.surface_add_vertex(q[0])
		im.surface_set_color(Color(color.lerp(Color.WHITE, 0.55 * k), k * 0.9))
		im.surface_add_vertex(q[1])
	im.surface_end()
