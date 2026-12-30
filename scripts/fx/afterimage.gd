class_name Afterimage
extends Node3D
## Standbild einer Figur, das verblasst (Dash).


var _mat: StandardMaterial3D
var _t := 0.0
var life := 0.24


static func of(rig: Rig, root: Node3D, color: Color, seconds := 0.24, shift := Vector3.ZERO) -> void:
	if root == null:
		return
	var a := Afterimage.new()
	a._mat = Kit.light(color)
	a.life = seconds
	root.add_child(a)
	for v in rig.visuals():
		var m := MeshInstance3D.new()
		m.mesh = v.mesh
		m.material_override = a._mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(m)
		m.global_transform = v.global_transform.translated(shift)


func _process(delta: float) -> void:
	_t += delta
	_mat.albedo_color.a = 0.3 * (1.0 - _t / life)
	if _t >= life:
		queue_free()
