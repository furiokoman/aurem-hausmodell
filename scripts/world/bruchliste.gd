class_name Bruchliste
extends Resource
## Alle Bruchstücke des Hauses (Nummer = Stelle in den Listen, 0 = unzerstörbar).

@export var mitte := PackedVector3Array()
@export var halb := PackedVector3Array()
## je vier Bytes: Stoffklasse, Zone, ist Boden/Decke/Stufe, steht auf festem Grund
@export var art := PackedByteArray()
@export var farbe := PackedByteArray()
## Nachbarn von i: nachbarn[nstart[i] .. nstart[i + 1]], kosten: wie schwer die
## Last dort hinüber geht (nach oben fast nichts, zur Seite 1, hängend 2)
@export var nstart := PackedInt32Array()
@export var kosten := PackedFloat32Array()
## Weg zum festen Grund im heilen Haus, -1 = hat keinen
@export var halt := PackedFloat32Array()
@export var nachbarn := PackedInt32Array()
@export var zonen := PackedStringArray()
@export var klassen := PackedStringArray()
