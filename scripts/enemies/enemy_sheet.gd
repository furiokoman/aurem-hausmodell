extends Blatt
## Das Blatt über einem Gegner: Aura, Ansage, Lebensbalken. Gleichzeitig
## bekommt sein Körper (relief.gd) die Haltung dieses Augenblicks.

var who: Node3D


func _draw() -> void:
	if not is_instance_valid(who):
		return
	var old := Flat.eye
	Flat.eye = who.plane
	who.pen = self
	who._draw()
	Flat.eye = old
