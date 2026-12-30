class_name Zone
extends Resource
## Ein Bereich des Hauses, gebaut von tools/haus/bake.gd.

## "Zelle|Größe" -> ArrayMesh, die Flächen heißen wie ihr Material
@export var meshes := {}
## Zelle -> Dreiecke für die Physik
@export var solid := {}
