class_name Platz
## Sucht freie Plätze im Haus: fester Boden, nichts darüber, nichts im Weg.
## Orte stehen in data/orte.gd in Haus-Metern. Einmal gefunden, gemerkt.

static var _known := {}


## Fester, freier Boden nahe einem Ort. top = oben auf Möbeln.
static func spot(at: Array, f: String, top := false) -> Vector3:
	var list := around(at, f, 1, 1.0, 0.0, top)
	return list[0] if not list.is_empty() else base(at, f)


static func base(at: Array, f: String) -> Vector3:
	return Haus.p(at[0], at[1], floor_z(at[0], at[1], f) + 0.02)


static func floor_z(x: float, y: float, f: String) -> float:
	return Haus.ground(x, y) if f == "A" else float(Haus.FLOOR_Z[f])


## Bis zu n Plätze im Umkreis r (Haus-Meter), jeder mindestens gap vom
## nächsten weg und vom ersten aus zu sehen.
static func around(at: Array, f: String, n: int, r: float, gap := 0.16, top := false) -> Array:
	var key := "%s%s%d%s%s" % [at, f, n, r, top]
	if _known.has(key):
		return _known[key]
	var out := _search(at, f, n, r, gap, top, 0.3 if f == "A" else 0.14)
	if out.is_empty() and f == "A":
		# Terrasse und Stufen liegen höher als das Gelände darunter
		out = _search(at, f, n, r, gap, top, 0.75)
	_known[key] = out
	return out


static func _search(at: Array, f: String, n: int, r: float, gap: float, top: bool, high: float) -> Array:
	var out := []
	var tries := 90 if n <= 1 else 150
	for i in tries:
		var off := Vector2.from_angle(i * 2.4) * r * sqrt(i / float(tries))
		var x: float = at[0] + off.x
		var y: float = at[1] + off.y
		var p := _at(x, y, f, top, high)
		if not p.is_finite():
			continue
		if out.any(func(q: Vector3) -> bool: return q.distance_to(p) < gap * Haus.SCALE):
			continue
		if not out.is_empty() and not top and not Flat.clear(out[0] + Vector3.UP * 1.6, p + Vector3.UP * 1.6):
			continue
		out.append(p)
		if out.size() >= n:
			break
	return out


static func _at(x: float, y: float, f: String, top: bool, high: float) -> Vector3:
	var z0 := floor_z(x, y, f)
	var from := z0 + 1.0
	if top:
		from = z0 + (0.86 if f != "K" else 0.8)
	var hit := Flat.space().intersect_ray(PhysicsRayQueryParameters3D.create(Haus.p(x, y, from), Haus.p(x, y, z0 - 0.5), 1))
	if not hit or hit.normal.y < 0.85:
		return Vector3.INF
	var z := Haus.to_house(hit.position).z
	if not top and absf(z - z0) > high:
		return Vector3.INF
	if top and z - z0 < 0.2:
		return Vector3.INF
	if not is_free(hit.position, 0.5) or (not top and covered(hit.position)):
		return Vector3.INF
	return hit.position


## Steckt der Punkt in einem Möbel? Innen sind die Netze hohl.
static func covered(at: Vector3) -> bool:
	return not Flat.clear(at + Vector3.UP * 0.5, at + Vector3.UP * 9.0)


static func is_free(at: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = r
	s.height = 1.9
	q.shape = s
	q.transform.origin = at + Vector3(0, 1.35, 0)
	q.collision_mask = 1
	return Flat.space().intersect_shape(q, 1).is_empty()
