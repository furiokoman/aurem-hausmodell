class_name Schritt
## Hilft Figuren über kleine Kanten: Kabel, Teppiche, Türschwellen.


## move_and_slide mit Netz: Stecken zwei Figuren genau ineinander (Boss springt
## auf die Wacht), liefert die Physik manchmal keine gültige Lage.
static func slide(body: CharacterBody3D) -> void:
	var was := body.global_position
	body.move_and_slide()
	if not body.global_position.is_finite() or not body.velocity.is_finite():
		body.global_position = was + Vector3(randf_range(-0.05, 0.05), 0.02, randf_range(-0.05, 0.05))
		body.velocity = Vector3.ZERO


static func up(body: CharacterBody3D, delta: float, height: float) -> float:
	var move := Vector3(body.velocity.x, 0, body.velocity.z) * delta
	if move.length() < 0.004 or not body.is_on_floor():
		return 0.0
	move = move.normalized() * maxf(move.length(), 0.09)
	var from := body.global_transform
	if not body.test_move(from, move):
		return 0.0
	var hit := KinematicCollision3D.new()
	var rise := height
	if body.test_move(from, Vector3.UP * height, hit):
		rise = hit.get_travel().y
	if rise < 0.04:
		return 0.0
	from.origin.y += rise
	if body.test_move(from, move):
		return 0.0
	from.origin += move
	if not body.test_move(from, Vector3.DOWN * rise, hit) or hit.get_normal().y < 0.6:
		return 0.0
	var step := rise + hit.get_travel().y + 0.01
	if step < 0.02:
		return 0.0
	body.global_position.y += step
	return step
