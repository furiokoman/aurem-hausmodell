class_name Figur
extends CharacterBody3D
## Eine Figur aus dem 2D-Spiel im Haus (siehe flat.gd): Die Skripte rechnen mit
## gp, vel und facing in Pixeln auf der eigenen Ebene, hier wird daraus eine
## Bewegung im Raum.

const PX := Flat.PX

var plane := Flat.Ebene.new()
## Tempo quer zur eigenen Achse (nach einer Drehung oder einem Stoß von der
## Seite), klingt von selbst ab.
var side_vel := Vector3.ZERO
var side_brake := 3200.0
## Höchste Stufe, die einfach überstiegen wird (m).
var step_height := 0.8
## Was glide() zuletzt an einer Kante gehoben hat, damit das Aussehen nachzieht.
var stepped := 0.0

var _vel := Vector2.ZERO
var _facing := 1.0

# Reste der 2D-Welt, die hier nichts tun.
var z_index := 0
var modulate := Color.WHITE


var gp: Vector2:
	get:
		return Flat.see(global_position, self)
	set(v):
		if not is_inside_tree():
			position = Flat.along(v, Flat.eye.a)
		elif Flat.eye == plane:
			_go(plane.o + plane.a * (v.x / PX) + _off(), v.y)
		else:
			_go(Flat.along(v, Flat.axis_to(self)), v.y)

var vel: Vector2:
	get:
		if Flat.eye == plane or Flat.eye.who == self:
			return _vel
		var v := plane.a * _vel.x + side_vel
		return Vector2(v.dot(Flat.axis_to(self)), _vel.y)
	set(v):
		if Flat.eye == plane or Flat.eye.who == self:
			_vel = v
			return
		_vel.y = v.y
		var w := Flat.axis_to(self) * v.x
		_vel.x = w.dot(plane.a)
		side_vel = w - plane.a * _vel.x

## +1 = schaut die Achse entlang, -1 = dagegen.
var facing: float:
	get:
		if Flat.eye == plane or Flat.eye.who == self:
			return _facing
		return _facing if plane.a.dot(Flat.axis_to(self)) >= 0.0 else -_facing
	set(v):
		if Flat.eye == plane or Flat.eye.who == self:
			_facing = v
		else:
			_facing = v if plane.a.dot(Flat.axis_to(self)) >= 0.0 else -v


func _init() -> void:
	plane.who = self


func _enter_tree() -> void:
	plane.o = global_position
	plane.o.y = 0.0


## Seitlicher Abstand zur Ebene (entsteht nur durch Stöße).
func _off() -> Vector3:
	var d := global_position - plane.o
	d.y = 0.0
	return d - plane.a * d.dot(plane.a)


func _go(to: Vector3, y: float) -> void:
	to.y = -y / PX
	global_position = to


## Ab jetzt sieht diese Figur (am Anfang jedes eigenen Schritts).
func see() -> void:
	Flat.enter(plane)


## Dreht die Ebene um die Figur, bis eine der beiden Richtungen passt. `rate`
## in rad/s, INF = sofort. Tempo und Ort bleiben.
func turn(dir: Vector3, delta := 0.0, rate := INF) -> void:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	if dir.dot(plane.a) < 0.0:
		dir = -dir
	var ang := plane.a.signed_angle_to(dir, Vector3.UP)
	var lim := rate * delta if is_finite(rate) else INF
	var new := dir if absf(ang) <= lim else plane.a.rotated(Vector3.UP, clampf(ang, -lim, lim))
	_set_axis(new.normalized())


func _set_axis(new: Vector3) -> void:
	var p := global_position
	p.y = 0.0
	var x := (p - plane.o).dot(plane.a)
	var v := plane.a * _vel.x + side_vel
	plane.a = new
	plane.o = p - new * x
	_vel.x = v.dot(new)
	side_vel = v - new * _vel.x


## Wohin die Figur schaut, in der Welt.
func ahead() -> Vector3:
	return plane.a * _facing


func center3() -> Vector3:
	return global_position + Vector3.UP * 0.9


## move_and_slide des 2D-Spiels.
func glide(delta: float) -> void:
	stepped = 0.0
	if delta <= 0.0:
		return
	velocity = (plane.a * _vel.x + side_vel) / PX + Vector3.DOWN * (_vel.y / PX)
	if step_height > 0.0 and _vel.y >= 0.0:
		stepped = Schritt.up(self, delta, step_height)
	Schritt.slide(self)
	var flat := Vector3(velocity.x, 0, velocity.z) * PX
	_vel.x = flat.dot(plane.a)
	_vel.y = -velocity.y * PX
	side_vel = (flat - plane.a * _vel.x).move_toward(Vector3.ZERO, side_brake * delta)
	# Die Ebene geht mit zur Seite.
	plane.o += _off()


func queue_redraw() -> void:
	pass
