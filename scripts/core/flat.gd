class_name Flat
## Die "Augenebene": So laufen die Regeln des 2D-Spiels im Haus.
##
## Alle Kampfregeln (scripts/player, scripts/enemies) stammen aus dem
## 2D-Spiel und rechnen in Pixeln auf einer Fläche: x nach vorne, y nach
## unten, 50 px = 1 m hier. Jede Figur hat ihre eigene senkrechte Ebene, die
## sich mit ihr dreht (Figur.turn). Wer gerade dran ist, setzt sie als `eye`.
## Alles, was er liest oder schreibt (gp, vel, facing, hurtbox), wird dann aus
## dieser Ebene gesehen: Er selbst steht darauf, alle anderen erscheinen in
## ihrer echten Entfernung vor oder hinter ihm.

const PX := 50.0

## Eine Ebene: Ursprung o, Achse a (waagrecht), Besitzer who.
class Ebene:
	extends RefCounted
	var o := Vector3.ZERO
	var a := Vector3.RIGHT
	var who: Node3D
	## Rundum (Explosion): Entfernung zählt in alle Richtungen.
	var round := false
	## > 0: Halbe Breite in px, die ein Treffer zur Seite reicht (Strahlen,
	## Geschosse). 0 = Schwung einer Figur, der zur Seite mit ausholt.
	var slim := 0.0
	## Mittelpunkt, wenn es keinen Besitzer gibt.
	var mid := Vector3.ZERO

	func copy() -> Ebene:
		var e := Ebene.new()
		e.o = o
		e.a = a
		e.who = who if is_instance_valid(who) else null
		e.round = round
		e.slim = slim
		e.mid = mid
		return e

	func base() -> Vector3:
		return who.global_position if who != null and is_instance_valid(who) and who.is_inside_tree() else mid


static var eye := Ebene.new()
## Wen dieser Blick schon gesehen hat: [x, y, Richtung]. So landen Funken und
## Zahlen neben der Figur, der sie gelten, auch wenn die schräg vorne steht.
static var _seen: Array = []


static func enter(e: Ebene) -> void:
	eye = e
	_seen.clear()


static func to_px(m: float) -> float:
	return m * PX


## Waagrechte Richtung zum Punkt, mit der Achse gemessen: [Einheit, Seite * Abstand].
static func _ray(p: Vector3) -> Array:
	var rel := p - eye.base()
	rel.y = 0.0
	var ax := rel.dot(eye.a)
	var r := rel.length()
	if r < 0.35:
		return [eye.a, ax]
	var s := 1.0 if ax >= 0.0 else -1.0
	return [rel / r * s, r * s]


static func base_x() -> float:
	return (eye.base() - eye.o).dot(eye.a) * PX


## Welt -> Fläche.
static func see(p: Vector3, who: Node3D = null) -> Vector2:
	if who != null and who == eye.who:
		return Vector2((p - eye.o).dot(eye.a) * PX, -p.y * PX)
	var r := _ray(p)
	var v := Vector2(base_x() + r[1] * PX, -p.y * PX)
	if who != null:
		_seen.append([v.x, v.y, r[0]])
		if _seen.size() > 24:
			_seen.pop_front()
	return v


## Fläche -> Welt. Nahe einer gesehenen Figur in deren Richtung.
static func at(v: Vector2) -> Vector3:
	var u := eye.a
	var best := 62.0
	for s: Array in _seen:
		var d: float = absf(s[0] - v.x) + absf(s[1] - v.y) * 0.15
		if d < best:
			best = d
			u = s[2]
	return along(v, u)


static func along(v: Vector2, u: Vector3) -> Vector3:
	var b := eye.base()
	var p := b + u * ((v.x - base_x()) / PX)
	p.y = -v.y / PX
	return p


## Richtung auf der Fläche -> Welt.
static func dir(v: Vector2) -> Vector3:
	return eye.a * v.x + Vector3.DOWN * v.y


## In welche Richtung im Raum zeigt "x" bei dieser Figur? Ein Stoß geht vom
## Blickenden weg, ein Geschoss schiebt in seiner Flugrichtung.
static func axis_to(who: Node3D) -> Vector3:
	return eye.a if eye.slim > 0.0 else _ray(who.global_position)[0]


## Kasten einer Figur im Blick. Steht sie zu weit seitlich, liegt er weit weg.
static func box(who: Node3D, size: Vector2, low := 0.0) -> Rect2:
	var p := who.global_position
	var top := -p.y * PX - low - size.y
	if who == eye.who:
		return Rect2((p - eye.o).dot(eye.a) * PX - size.x * 0.5, top, size.x, size.y)
	var rel := p - eye.base()
	rel.y = 0.0
	var ax := rel.dot(eye.a) * PX
	var r := rel.length() * PX
	var x := base_x()
	if eye.round:
		x += r * (1.0 if ax >= 0.0 else -1.0)
	else:
		var side := sqrt(maxf(0.0, r * r - ax * ax))
		var half := size.x * 0.5
		if eye.slim > 0.0:
			if side > half + eye.slim:
				return Rect2(1e7, 1e7, 1, 1)
			x += ax
		else:
			# Ein Schwung reicht vorne weiter zur Seite als nah am Körper.
			if side > half + 26.0 + 0.6 * minf(absf(ax), 200.0):
				return Rect2(1e7, 1e7, 1, 1)
			x += r * (1.0 if ax >= 0.0 else -1.0) if absf(ax) > half else ax
	return Rect2(x - size.x * 0.5, top, size.x, size.y)


## Für kurze Zeit rundum oder schmal rechnen. Gibt den alten Blick zurück.
static func narrow(px: float) -> Ebene:
	var old := eye
	eye = old.copy()
	eye.slim = maxf(px, 6.0)
	return old


## Ein Blick von einem Punkt aus in alle Richtungen (Explosion bei c).
static func burst(c: Vector2) -> Ebene:
	var old := eye
	var p := at(c)
	eye = Ebene.new()
	eye.a = old.a
	eye.mid = p
	eye.o = p - old.a * (c.x / PX)
	eye.round = true
	_seen.clear()
	return old


static func leave(old: Ebene) -> void:
	eye = old
	_seen.clear()


# --- Boden ------------------------------------------------------------------

static func space() -> PhysicsDirectSpaceState3D:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_world_3d().direct_space_state


## Boden unter einem Punkt, als Höhe in m, oder -INF.
static func ground(p: Vector3, down := 60.0) -> float:
	var ray := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * down, 1)
	var hit := space().intersect_ray(ray)
	return hit.position.y if hit else -INF


## Freie Sicht zwischen zwei Punkten?
static func clear(a: Vector3, b: Vector3) -> bool:
	return space().intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
