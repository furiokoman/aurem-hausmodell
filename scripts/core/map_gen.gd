class_name MapGen
## Die Karte ist hier das Haus. Die Regeln aus dem 2D-Spiel fragen nach Boden
## und Sicht, die Antwort kommt aus der Physik (flat.gd). Alles in px.

const REACH := 40.0

static var current := {}
static var trial := {}
## Besiegte Gruppen im laufenden Kapitel (data/seal_data.gd).
static var cleared := 0
static var eye_y := 0.0
## Eine Lebensleiste mit Finsternis läuft gerade (main.gd dunkelt ab).
static var dark := false
static var hidden := {}
static var won := {}


static func _from(x: float, y: float) -> Vector3:
	if is_nan(y):
		y = -Flat.eye.base().y * Flat.PX - 40.0
	return Flat.at(Vector2(x, y))


static func ground_at(x: float, y := NAN) -> float:
	var p := _from(x, y)
	var g := Flat.ground(p)
	return -g * Flat.PX if is_finite(g) else INF


static func floor_at(x: float, y := NAN) -> float:
	var g := ground_at(x, y)
	return g if is_finite(g) else -Flat.eye.base().y * Flat.PX


static func fallen(at: Vector2) -> bool:
	return -at.y / Flat.PX < -24.0      # der Kellerboden liegt bei -20


static func shaft_at(_x: float) -> bool:
	return false


static func rescue(at: Vector2) -> Vector2:
	return at


static func covered(a: Vector2, b: Vector2) -> bool:
	return not Flat.clear(Flat.at(a), Flat.at(b))


static func text_y() -> float:
	return 1.0


static func up_key(_inp: Object) -> String:
	return "fly_up"


static func down_key(_inp: Object) -> String:
	return "fly_down"
