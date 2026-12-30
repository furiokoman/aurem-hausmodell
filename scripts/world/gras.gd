class_name Gras
extends Node3D
## Grashalme auf dem Rasen. Für die Wacht sind sie hüfthoch. Gezeichnet wird
## nur rund um sie: Felder wandern mit, die Halme eines Feldes sind immer gleich.

const FIELD := 9.0
var reach := 5
var blades := 420

var haus: Haus
var _mesh: ArrayMesh
var _fields := {}
var _free: Array[MultiMeshInstance3D] = []
var _wait := 0.0
var _hut := Rect2(3.6, 26.0, 4.4, 8.0)
var _lawn := PackedVector2Array([Vector2(-5.0, 12.6), Vector2(-0.6, 13.6), Vector2(1.6, 16.6), Vector2(4.2, 17.2), Vector2(4.4, 19.2), Vector2(5.2, 20.6), Vector2(5.2, 26.0),
	Vector2(3.6, 27.0), Vector2(3.4, 35.0), Vector2(-5.0, 35.0)])


func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 5:       # ein Büschel aus fünf Halmen
		var a := rng.randf() * TAU
		var root := Vector3(rng.randf_range(-0.2, 0.2), -0.1, rng.randf_range(-0.2, 0.2))
		var side := Vector3(cos(a), 0, sin(a)) * 0.045
		var lean := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		var h := rng.randf_range(0.55, 1.0)
		var mid := root + Vector3.UP * h * 0.55 + lean * 0.35
		var tip := root + Vector3.UP * h + lean
		for q: Array in [[root - side, 0.0], [root + side, 0.0], [mid + side * 0.8, 0.55], [root - side, 0.0], [mid + side * 0.8, 0.55], [mid - side * 0.8, 0.55], [mid - side * 0.8, 0.55], [mid + side * 0.8, 0.55], [tip, 1.0]]:
			st.set_color(Color(q[1], q[1], q[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(q[0])
	_mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/gras.gdshader")
	_mesh.surface_set_material(0, m)


## Andere Grafikstufe: neu säen.
func refresh() -> void:
	for k: Vector2i in _fields:
		if _fields[k]:
			_fields[k].queue_free()
	_fields.clear()
	_wait = 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not visible or not is_instance_valid(haus.player) or not haus.player.is_inside_tree():
		return
	_wait = 0.25
	var at := haus.player.global_position
	RenderingServer.global_shader_parameter_set("wacht", at)
	var out := Haus.floor_at(at) == "" and Haus.to_house(at).y > 8.0
	var cx := floori(at.x / FIELD)
	var cz := floori(at.z / FIELD)
	for k: Vector2i in _fields.keys():
		if not out or absi(k.x - cx) > reach or absi(k.y - cz) > reach:
			if _fields[k]:
				_fields[k].hide()
				_free.append(_fields[k])
			_fields.erase(k)
	if not out or blades <= 0:
		return
	var built := 0
	for r in reach + 1:
		for x in range(cx - r, cx + r + 1):
			for z in range(cz - r, cz + r + 1):
				var k := Vector2i(x, z)
				if maxi(absi(x - cx), absi(z - cz)) == r and not _fields.has(k) and built < 8:
					_fields[k] = _grow(k)
					built += 1 if _fields[k] else 0


func _grow(k: Vector2i) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var list: Array[Transform3D] = []
	for i in blades:
		var at := Vector3((k.x + rng.randf()) * FIELD, 0, (k.y + rng.randf()) * FIELD)
		var h := Haus.to_house(at)
		var p2 := Vector2(h.x, h.y)
		if not Geometry2D.is_point_in_polygon(p2, _lawn) or _hut.has_point(p2):
			continue
		at.y = Haus.ground(h.x, h.y) * Haus.SCALE
		var s := rng.randf_range(0.6, 1.25)
		list.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), at))
	if list.is_empty():
		return null
	var mi: MultiMeshInstance3D
	if _free.is_empty():
		mi = MultiMeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	else:
		mi = _free.pop_back()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	mi.multimesh = mm
	mi.show()
	return mi
