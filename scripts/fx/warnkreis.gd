class_name Warnkreis
extends Node3D
## Kreise am Boden: Warnung vor einem Einschlag, oder eine Welle, die läuft.

var radius := 3.0
var time := 1.0
var color := Color.RED
var on_done := Callable()
var moving := false        # Welle statt Warnung
var damage := 0.0          # Welle trifft den Spieler (von unten, man kann springen)
var from: Node3D
var _t := 0.0
var _hit := false
var _rim: MeshInstance3D
var _fill: MeshInstance3D

static var _ring: ArrayMesh


static func warn(at: Vector3, r: float, wait: float, c: Color, done: Callable) -> void:
	var w := Warnkreis.new()
	w.radius = r
	w.time = wait
	w.color = c
	w.on_done = done
	GameFeel.fx_root.add_child(w)
	w.global_position = at + Vector3.UP * 0.12


static func wave(at: Vector3, r: float, duration: float, c: Color, hurt := 0.0, who: Node3D = null) -> void:
	var w := Warnkreis.new()
	w.radius = r
	w.time = duration
	w.color = c
	w.moving = true
	w.damage = hurt
	w.from = who
	GameFeel.fx_root.add_child(w)
	w.global_position = at + Vector3.UP * 0.12


func _ready() -> void:
	if _ring == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 48:
			var a := TAU * i / 48.0
			var b := TAU * (i + 1) / 48.0
			var q := [Vector3(sin(a), 0, cos(a)), Vector3(sin(b), 0, cos(b))]
			# flacher Rand und ein niedriger Schein nach oben
			for s: Array in [[q[0] * 0.86, q[1] * 0.86, q[1], q[0], 0.0], [q[0], q[1], q[1] + Vector3.UP * 0.5, q[0] + Vector3.UP * 0.5, 1.0]]:
				for k: int in [0, 1, 2, 0, 2, 3]:
					var bright := (k < 2) if s[4] > 0.5 else (k >= 2)
					st.set_color(Color(1, 1, 1, 0.9 if bright else 0.0))
					st.add_vertex(s[k])
		_ring = st.commit()
	_rim = Kit.part(self, _ring, Kit.light(color))
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not moving:
		var disc := CylinderMesh.new()
		disc.height = 0.02
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		_fill = Kit.part(self, disc, Kit.light(Color(color, 0.22)))
		_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rim.scale = Vector3(radius, 0.6, radius)
	_process(0.0)


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / time, 0.0, 1.0)
	if moving:
		var r := maxf(0.05, radius * (k if damage > 0.0 else 1.0 - pow(1.0 - k, 2.5)))
		_rim.scale = Vector3(r, 1.4 if damage > 0.0 else 2.4, r)
		_rim.material_override.albedo_color.a = 1.0 - pow(k, 3.0)
		if damage > 0.0 and not _hit:
			var p: Player = GameFeel.player
			var d := p.global_position - global_position
			if absf(Vector2(d.x, d.z).length() - r) < 0.7 and d.y > -1.0 and d.y < 0.75:
				_hit = true
				p.take_hit(damage, from if is_instance_valid(from) else self, 7.0)
	else:
		_fill.scale = Vector3(radius * k, 1, radius * k)
	if _t >= time:
		if on_done.is_valid():
			on_done.call()
		queue_free()
