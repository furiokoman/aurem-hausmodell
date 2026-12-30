class_name Kapitel
## Die Geschichte: fünf Siegelsteine, fünf Pfade (nach docs/STORY.md des
## 2D-Spiels). Niemand sagt "du" zur Figur, sie heißt "die Wacht".

const LIST := [
	{"name": "Die Klinge am Fenster", "region": "Wohnzimmer", "camps": ["e1", "e2", "e3"], "f": "E", "at": [3.0, 9.9],
		"oda": ["Der Riss hat das halbe Dorf verschluckt und hier wieder ausgespuckt. In einem Haus für Riesen!",
			"Die fünf Siegelsteine sind mitgefallen. Die Masken haben sie, und solange sie die haben, bleibt der Riss offen.",
			"Der erste liegt im Wohnzimmer, gleich hinter dem Durchgang. Rundherum lagern Masken. Erst die Lager, dann der Stein."],
		"boss": {"name": "Vael", "title": "Die Klinge der Leere", "kind": "vael", "hp": 420.0, "damage": 12.0, "level": 2,
			"body": Color(0.16, 0.14, 0.24), "accent": Color(1.0, 0.25, 0.3), "size": 1.55, "speed": 5.2, "moves": ["sturm", "faecher", "hieb"]},
		"greet": "Die Haltung stimmt noch. Zeig, was vom Unterricht übrig ist.", "skill": "schnitt",
		"end": ["Vael nickt, setzt die Maske gerade und zerfällt zu Rauch.", "Der Siegelstein des Schwertes gehört wieder dem Orden. Darin schläft der LEERENSCHNITT."]},
	{"name": "Flut im Bad", "region": "Bad", "camps": ["k1", "k2", "k3"], "f": "E", "at": [3.1, 1.25],
		"oda": ["Es plätschert. Hört die Wacht das? Hinter der Küche liegt ein Bad, so groß wie ein Hafen.",
			"Korrag, der Admiral, hat dort den zweiten Stein. Er war einmal ein guter Mann. Und ein lauter.",
			"Seine Leute sitzen in der Küche, bei der Stiege und vorne im Vorzimmer."],
		"boss": {"name": "Korrag", "title": "Admiral der Flut", "kind": "korrag", "hp": 780.0, "damage": 18.0, "level": 4,
			"body": Color(0.14, 0.30, 0.42), "accent": Color(0.35, 0.8, 1.0), "size": 2.1, "speed": 3.6, "moves": ["sprung", "welle", "hieb", "rufen"]},
		"greet": "Alle Mann an Deck! Und die Wacht über Bord!", "skill": "wille",
		"end": ["Der Anker fällt. Korrag lacht noch einmal, dann ist nur noch Nebel da.", "Der Stein der Kraft ist warm. Darin schläft der WILLE DER WACHT."]},
	{"name": "Die gestohlene Sonne", "region": "Saunaraum im Keller", "camps": ["u1", "u2", "u3", "u4"], "f": "K", "at": [3.3, 5.7],
		"oda": ["Unter dem Haus ist es heiß. Zu heiß für einen Keller.",
			"Sarukh, der Sonnenbrecher, hat sich dort eine Kammer aus Holz genommen und heizt sie mit gestohlenem Licht.",
			"Die Stiege im Flur führt hinunter. Und Vorsicht: Manche Stufen sind höher als ein Mensch."],
		"boss": {"name": "Sarukh", "title": "Der Sonnenbrecher", "kind": "sarukh", "hp": 1250.0, "damage": 23.0, "level": 6,
			"body": Color(0.55, 0.30, 0.12), "accent": Color(1.0, 0.75, 0.2), "size": 1.9, "speed": 4.0, "moves": ["regen", "faecher", "welle", "hieb"]},
		"greet": "Das Licht gehört dem, der es trinkt.", "skill": "lanze",
		"end": ["Sarukhs Maske springt, und dahinter geht für einen Augenblick die Sonne auf.", "Der Stein der Energie leuchtet wieder. Darin schläft die SONNENLANZE."]},
	{"name": "Schatten im hohen Gras", "region": "vor der Gartenhütte", "camps": ["a1", "a2", "a3", "a4"], "f": "A", "at": [4.0, 24.4],
		"oda": ["Draußen bewegt sich das Gras gegen den Wind.",
			"Ren, der Meister der Technik, wartet hinten im Garten bei der Holzhütte. Er wartet immer.",
			"Durch die Haustür hinaus, die Einfahrt hinunter und am Haus vorbei. Oder über das Dach, falls die Wacht so etwas mag."],
		"boss": {"name": "Ren", "title": "Herr der roten Schatten", "kind": "ren", "hp": 1700.0, "damage": 27.0, "level": 8,
			"body": Color(0.18, 0.30, 0.18), "accent": Color(1.0, 0.35, 0.25), "size": 1.6, "speed": 6.2, "moves": ["sturm", "sturm", "faecher", "rufen", "hieb"]},
		"greet": "Zu laut. Zu langsam. Noch einmal.", "skill": "mahlstrom",
		"end": ["Ren verbeugt sich, bevor er verschwindet. Diesmal wirft er einen Schatten.", "Der Stein der Technik dreht sich von selbst. Darin schläft der MAHLSTROM."]},
	{"name": "Nihils Thron", "region": "Dachboden", "camps": ["d1", "d2"], "f": "D", "at": [2.0, 4.0],
		"oda": ["Vier Steine. Der fünfte ist oben, unter dem Dach, wo der Riss das Haus berührt.",
			"Kein Weg führt hinauf. Aber Mira kann fliegen, und sie mag die Wacht. An jedem Wachfeuer kommt sie.",
			"Was dort sitzt, nennt sich Nihil. Kaiser. Ein Kaiser auf einem Dachboden!"],
		"boss": {"name": "Nihil", "title": "Der Leere Kaiser", "kind": "nihil", "hp": 2700.0, "damage": 32.0, "level": 11,
			"body": Color(0.12, 0.08, 0.20), "accent": Color(0.78, 0.5, 1.0), "size": 2.3, "speed": 4.6, "moves": ["regen", "welle", "faecher", "sprung", "rufen", "sturm"]},
		"greet": "Endlich.", "skill": "",
		"end": ["Nihils Maske bekommt einen Sprung, von oben bis unten. Darunter ist ein Gesicht. Es sagt leise: Danke.",
			"Fünf Steine. Fünf Pfade. Der Riss über dem Haus wird schmal wie ein Faden.",
			"Das Dorf bleibt vorerst am Kamin. Es ist warm hier, und die Riesen haben noch nichts gemerkt."]},
]

const AFTER := ["Ein ganzes Haus, und jeden Abend brennt das Feuer. Es gibt schlechtere Orte.",
	"Die Lager füllen sich wieder, sobald die Wacht ausruht. Langweilig wird es also nicht."]

const INTRO := ["In einer Neumondnacht riss der Himmel über Aurem auf. Was darunter stand, fiel hindurch.",
	"Das Dorf Ascheheim liegt jetzt neben einem Kamin, in einem Haus, das für Riesen gebaut ist. Die Wacht reicht dort kaum bis zur Fußleiste.",
	"Am Feuer wartet Oda."]

const SKILLS := {
	"schnitt": {"name": "Leerenschnitt", "path": "Schwert", "key": "skill_1", "cost": 18.0, "cd": 1.2, "color": Color(1.0, 0.35, 0.4), "text": "Fliegende Klinge, geht durch alle Gegner"},
	"wille": {"name": "Wille der Wacht", "path": "Kraft", "key": "skill_2", "cost": 35.0, "cd": 12.0, "color": Color(0.4, 0.65, 1.0), "text": "Druckwelle, betäubt und macht stärker"},
	"lanze": {"name": "Sonnenlanze", "path": "Energie", "key": "skill_3", "cost": 30.0, "cd": 4.0, "color": Color(1.0, 0.82, 0.25), "text": "Strahl über 30 Meter"},
	"mahlstrom": {"name": "Mahlstrom", "path": "Technik", "key": "skill_4", "cost": 40.0, "cd": 8.0, "color": Color(1.0, 0.55, 0.2), "text": "Wirbel, zieht Gegner an und platzt"},
	"schatten": {"name": "Schattenwacht", "path": "Schatten", "key": "skill_5", "cost": 45.0, "cd": 18.0, "color": Color(0.7, 0.5, 1.0), "text": "Zwei Schatten kämpfen mit"},
}
const SKILL_ORDER := ["schnitt", "wille", "lanze", "mahlstrom", "schatten"]
