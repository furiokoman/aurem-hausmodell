class_name Orte
## Wo im Haus was ist. Alle Punkte in Haus-Metern [x, y] mit Geschoss
## K, E, O, D oder "A" (draußen). Die Höhe sucht das Spiel selbst.

## Jede Region des 2D-Spiels liegt in einem Teil des Hauses (Reihenfolge wie
## StageData.THEMES). start = hier beginnt die Stage, way = die Plätze der
## Gruppen in der Reihenfolge des Wegs (eine Stage hat 4 bis 9), boss = sein
## Kampfplatz mit Halbmesser in Spielmetern, shards = Leerenkristalle (oben auf
## Möbeln, oder [.., .., .., false] am Boden), chests = geheime Funde.
const REGIONS := [
	{"place": "Erdgeschoss", "start": [6.4, -0.9, "E"],
		"way": [[6.0, 1.3, "E"], [7.0, 3.5, "E"], [6.6, 6.2, "E"], [1.7, 3.2, "E"], [3.1, 1.25, "E"], [2.4, 6.4, "E"], [6.6, 8.7, "E"], [6.9, 10.4, "E"], [2.6, 8.4, "E"]],
		"boss": [3.2, 9.45, "E", 12.0],
		"shards": [[6.9, 10.4, "E"], [2.0, 5.0, "E"], [8.5, 7.6, "E"]],
		"chests": [[3.3, 3.9, "E", true], [1.1, 11.0, "E", true]]},
	{"place": "Keller", "start": [5.9, 1.1, "K"],
		"way": [[5.9, 3.4, "K"], [7.6, 3.2, "K"], [2.6, 2.6, "K"], [6.2, 5.4, "K"], [6.7, 6.6, "K"], [3.3, 5.7, "K"], [5.2, 9.8, "K"], [6.9, 10.4, "K"], [2.2, 6.6, "K"]],
		"boss": [2.2, 10.0, "K", 12.0],
		"shards": [[8.4, 5.5, "K"], [1.5, 5.1, "K"], [6.8, 11.5, "K"]],
		"chests": [[8.3, 3.3, "K", false], [1.6, 11.3, "K", true]]},
	{"place": "Einfahrt und Terrasse", "start": [6.5, -3.6, "A"],
		"way": [[3.2, -3.4, "A"], [-0.6, -3.2, "A"], [-2.6, -1.2, "A"], [-2.6, 1.4, "A"], [-2.6, 4.0, "A"], [-2.4, 7.0, "A"], [-2.6, 10.0, "A"], [-0.6, 13.0, "A"], [2.8, 13.6, "A"]],
		"boss": [6.4, 14.4, "A", 13.0],
		"shards": [[-2.8, 8.0, "A"], [6.4, -3.2, "A", false], [8.2, 13.4, "A", false]],
		"chests": [[-4.0, 10.5, "A", false], [0.6, 14.6, "A", false]]},
	{"place": "Garten", "start": [5.6, 16.6, "A"],
		"way": [[2.6, 18.0, "A"], [-1.2, 18.8, "A"], [-3.2, 21.0, "A"], [1.8, 21.8, "A"], [6.4, 20.6, "A"], [6.8, 23.6, "A"], [2.2, 25.2, "A"], [-2.8, 25.4, "A"], [-3.0, 29.0, "A"]],
		"boss": [0.6, 31.4, "A", 14.0],
		"shards": [[8.0, 19.3, "A"], [-3.9, 19.4, "A"], [5.7, 30.2, "A"]],
		"chests": [[8.0, 20.6, "A", false], [6.4, 31.6, "A", false]]},
	{"place": "Obergeschoss und Dachboden", "start": [5.8, 1.6, "O"],
		"way": [[7.4, 3.3, "O"], [2.0, 2.5, "O"], [6.0, 6.6, "O"], [7.4, 5.2, "O"], [2.4, 6.3, "O"], [2.3, 8.8, "O"], [2.4, 10.4, "O"], [6.9, 3.6, "D"], [6.4, 5.4, "D"]],
		"boss": [2.6, 4.2, "D", 11.5],
		"shards": [[0.9, 9.8, "O"], [5.6, 5.6, "O"], [1.3, 4.3, "O"]],
		"chests": [[7.8, 5.9, "O", true], [8.2, 4.2, "D", false]]},
]

## Der Prolog: eine gerade Bahn durch den Garten, 1 px im 2D-Prolog = PROLOG_PX
## m im Haus.
const PROLOG := {"from": [2.4, 13.6], "to": [-2.25, 33.6]}

## Das Dorf am Kamin: eine Bahn wie im 2D-Dorf, dazu ein Versatz zur Seite.
const DORF := {"from": [2.75, 5.45], "to": [2.75, 11.2], "f": "E"}


static func region(stage: int) -> Dictionary:
	return REGIONS[(maxi(stage, 1) - 1) % REGIONS.size()]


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
