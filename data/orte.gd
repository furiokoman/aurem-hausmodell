class_name Orte
## Wo im Haus was ist. Alle Punkte in Haus-Metern [x, y] mit Geschoss
## K, E, O, D oder "A" (draußen). Die Höhe sucht das Spiel selbst.

## Wachfeuer: ausruhen, speichern, mit Mira reisen
const FIRES := [
	{"id": "kamin", "name": "Lager am Kamin", "at": [2.75, 6.55], "f": "E"},
	{"id": "flur", "name": "Flur", "at": [6.0, 3.75], "f": "E"},
	{"id": "esszimmer", "name": "Esszimmer", "at": [5.4, 8.9], "f": "E"},
	{"id": "keller", "name": "Kellerstiege", "at": [5.75, 2.0], "f": "K"},
	{"id": "fitness", "name": "Fitnessraum", "at": [5.6, 9.0], "f": "K"},
	{"id": "oben", "name": "Flur oben", "at": [5.7, 3.4], "f": "O"},
	{"id": "buero", "name": "Büro", "at": [2.2, 8.3], "f": "O"},
	{"id": "einfahrt", "name": "Einfahrt", "at": [-2.6, -0.8], "f": "A"},
	{"id": "terrasse", "name": "Terrasse", "at": [5.6, 14.9], "f": "A"},
	{"id": "garten", "name": "Unter dem Apfelbaum", "at": [1.8, 22.0], "f": "A"},
	{"id": "dachboden", "name": "Dachboden", "at": [6.9, 4.6], "f": "D", "chapter": 4},
]

## Lager der Masken. r = Streuung in Metern im Haus, level = Stärke
const CAMPS := [
	# Kapitel 1: Wohnzimmer und Umgebung
	{"id": "e1", "at": [2.6, 8.9], "f": "E", "r": 0.5, "level": 1, "types": ["grunt", "grunt"]},
	{"id": "e2", "at": [6.6, 6.2], "f": "E", "r": 0.7, "level": 1, "types": ["grunt", "grunt", "archer"]},
	{"id": "e3", "at": [6.6, 8.9], "f": "E", "r": 0.5, "level": 2, "types": ["grunt", "archer", "flyer"]},
	# Kapitel 2: Küche, Flur und Bad
	{"id": "k1", "at": [1.7, 3.2], "f": "E", "r": 0.5, "level": 3, "types": ["grunt", "grunt", "archer"]},
	{"id": "k2", "at": [6.0, 1.3], "f": "E", "r": 0.4, "level": 3, "types": ["runner", "runner", "grunt"]},
	{"id": "k3", "at": [6.3, -0.8], "f": "E", "r": 0.4, "level": 4, "types": ["brute", "flyer", "flyer"]},
	# Kapitel 3: Keller
	{"id": "u1", "at": [5.9, 1.1], "f": "K", "r": 0.35, "level": 5, "types": ["runner", "grunt", "archer"]},
	{"id": "u2", "at": [6.2, 6.0], "f": "K", "r": 0.7, "level": 5, "types": ["brute", "grunt", "grunt", "archer"]},
	{"id": "u3", "at": [2.6, 2.6], "f": "K", "r": 0.6, "level": 6, "types": ["flyer", "flyer", "runner", "brute"]},
	{"id": "u4", "at": [5.2, 9.8], "f": "K", "r": 0.6, "level": 6, "types": ["brute", "brute", "archer"]},
	# Kapitel 4: draußen
	{"id": "a1", "at": [-2.6, 2.4], "f": "A", "r": 0.9, "level": 7, "types": ["grunt", "grunt", "runner", "archer"]},
	{"id": "a2", "at": [6.4, 14.3], "f": "A", "r": 0.8, "level": 7, "types": ["brute", "archer", "archer", "flyer"]},
	{"id": "a3", "at": [0.8, 18.6], "f": "A", "r": 1.2, "level": 8, "types": ["runner", "runner", "runner", "brute"]},
	{"id": "a4", "at": [2.6, 25.6], "f": "A", "r": 1.2, "level": 8, "types": ["flyer", "flyer", "archer", "brute", "grunt"]},
	# Kapitel 5: Dachboden
	{"id": "d1", "at": [6.9, 3.4], "f": "D", "r": 0.6, "level": 10, "types": ["brute", "archer", "runner", "runner"]},
	{"id": "d2", "at": [3.3, 5.3], "f": "D", "r": 0.6, "level": 11, "types": ["brute", "brute", "flyer", "archer"]},
	# Obergeschoss: frei zu erkunden
	{"id": "o1", "at": [5.8, 1.6], "f": "O", "r": 0.35, "level": 4, "types": ["grunt", "archer"]},
	{"id": "o2", "at": [6.0, 6.6], "f": "O", "r": 0.5, "level": 6, "types": ["runner", "grunt", "grunt", "flyer"]},
	{"id": "o3", "at": [2.4, 6.3], "f": "O", "r": 0.6, "level": 5, "types": ["archer", "archer", "brute"]},
	{"id": "o4", "at": [2.3, 9.6], "f": "O", "r": 0.6, "level": 7, "types": ["brute", "runner", "runner", "archer"]},
	{"id": "o5", "at": [2.0, 2.5], "f": "O", "r": 0.6, "level": 5, "types": ["grunt", "grunt", "runner"]},
	{"id": "v1", "at": [6.5, -3.2], "f": "A", "r": 0.7, "level": 6, "types": ["grunt", "flyer", "brute"]},
]

## Truhen: [Punkt, Geschoss, Glut, Glutstahl, Tränke]. top = oben auf dem, was dort steht
const CHESTS := [
	{"id": "t1", "at": [7.0, 10.1], "f": "E", "top": true, "ember": 40, "steel": 1},
	{"id": "t2", "at": [3.3, 3.9], "f": "E", "top": true, "ember": 45, "steel": 1},
	{"id": "t3", "at": [8.4, 6.5], "f": "E", "ember": 30, "steel": 0},
	{"id": "t4", "at": [1.1, 11.0], "f": "E", "top": true, "ember": 35, "steel": 1},
	{"id": "t5", "at": [8.3, 3.3], "f": "K", "ember": 60, "steel": 1},
	{"id": "t6", "at": [1.2, 6.4], "f": "K", "top": true, "ember": 70, "steel": 1},
	{"id": "t7", "at": [1.6, 11.3], "f": "K", "top": true, "ember": 70, "steel": 2},
	{"id": "t8", "at": [4.2, 1.6], "f": "K", "ember": 55, "steel": 1},
	{"id": "t9", "at": [7.8, 5.9], "f": "O", "top": true, "ember": 60, "steel": 1},
	{"id": "t10", "at": [2.4, 1.4], "f": "O", "top": true, "ember": 50, "steel": 1},
	{"id": "t11", "at": [2.9, 11.0], "f": "O", "top": true, "ember": 80, "steel": 2},
	{"id": "t12", "at": [7.4, 3.3], "f": "O", "ember": 60, "steel": 1},
	{"id": "t13", "at": [-4.0, 10.5], "f": "A", "ember": 80, "steel": 1},
	{"id": "t14", "at": [8.0, 20.6], "f": "A", "ember": 80, "steel": 2},
	{"id": "t15", "at": [6.4, 31.6], "f": "A", "ember": 100, "steel": 2},
	{"id": "t16", "at": [-4.3, 31.0], "f": "A", "ember": 100, "steel": 2},
	{"id": "t17", "at": [1.0, 3.0], "f": "D", "ember": 150, "steel": 3},
]

## Miras Federn liegen auf hohen Dingen. Je drei geben mehr Ausdauer.
const FEATHERS := [
	[2.0, 5.0, "E"], [6.9, 10.4, "E"], [8.5, 7.6, "E"], [7.6, 7.3, "E"], [0.6, 4.2, "E"], [4.15, 10.3, "E"],
	[8.4, 5.5, "K"], [6.8, 11.5, "K"], [1.5, 5.1, "K"], [2.1, 9.3, "K"],
	[0.9, 9.8, "O"], [2.5, 5.5, "O"], [5.6, 5.6, "O"], [1.3, 4.3, "O"],
	[-2.8, 8.0, "A"], [8.0, 19.3, "A"], [-3.9, 19.4, "A"], [5.7, 30.2, "A"],
]

const PEOPLE := [
	{"id": "oda", "name": "Oda", "role": "Die Dorfälteste", "at": [2.35, 6.9], "f": "E",
		"look": {"coat": Color(0.45, 0.32, 0.42), "hair": Color(0.88, 0.88, 0.92), "item": "stick", "size": 0.95}},
	{"id": "ilka", "name": "Ilka", "role": "Heilerin", "at": [3.2, 6.95], "f": "E",
		"look": {"coat": Color(0.42, 0.62, 0.45), "hair": Color(0.3, 0.18, 0.14), "item": "bottle"}},
	{"id": "brann", "name": "Brann", "role": "Schmied", "at": [3.35, 6.25], "f": "E",
		"look": {"coat": Color(0.36, 0.28, 0.26), "hair": Color(0.2, 0.15, 0.14), "item": "hammer", "size": 1.12}},
	{"id": "jorun", "name": "Jorun", "role": "Müllerin und Tüftlerin", "at": [2.2, 6.2], "f": "E",
		"look": {"coat": Color(0.62, 0.5, 0.34), "hair": Color(0.85, 0.66, 0.35), "item": "wrench"}},
	{"id": "tilo", "name": "Tilo", "role": "Will später Wächter werden", "at": [1.2, 2.9], "f": "O",
		"look": {"coat": Color(0.3, 0.5, 0.55), "hair": Color(0.72, 0.42, 0.2), "size": 0.66, "item": ""}},
]


static func outside(h: Vector3) -> String:
	if h.x > 3.7 and h.x < 7.7 and h.y > 26.2 and h.y < 33.5:
		return "Gartenhütte"
	if h.y > 26.0:
		return "Hinterer Garten"
	if h.y > 17.2:
		return "Garten"
	if h.y > 11.9:
		return "Terrasse" if h.x > 4.3 else "Rosenbeet"
	if h.x < 0.0:
		return "Carport" if h.y > 4.6 else "Einfahrt"
	return "Dach" if h.y > 0.0 else "Vorgarten"
