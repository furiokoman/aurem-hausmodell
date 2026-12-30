# Aurem im Hausmodell

Ein Open-World-RPG in 3D. Der Riss hat das Dorf Ascheheim in ein Haus für Riesen gespuckt. Die Hauptfigur, die Wacht, ist dort nur 17 Zentimeter groß: Eine Stufe ist eine Mauer, ein Küchenkasten ein Berg und der Rasen ein Wald.

**[Für Windows herunterladen](https://github.com/furiokoman/aurem-hausmodell/releases/download/pc-latest/AuremHaus-Windows.zip)**

Zip in einen eigenen Ordner entpacken und `AuremHaus.exe` starten. Beim ersten Start warnt Windows vor einem unbekannten Herausgeber: „Weitere Informationen“, dann „Trotzdem ausführen“. Danach hält sich das Spiel selbst aktuell. Es lädt neue Versionen im Hintergrund und wechselt beim Beenden.

## Was es gibt

- Ein ganzes Haus als Open World: Keller, Erdgeschoss, Obergeschoss, Dachboden, Dach, Garten, Carport und Gartenhütte, mit Tag und Nacht
- Fünf Kapitel mit fünf Bossen, 22 Lager der Masken, 17 Truhen, 18 Federn, 11 Wachfeuer mit Schnellreise
- Schwertkombo, Block, Parade, Dash, Klettern, Gleiten und fünf Skills
- Dorf mit Heilerin, Schmied und Nebenaufgabe, Stufen, bessere Klingen, Tränke
- Karte für jedes Stockwerk, Wegweiser, Speichern, Tastatur und Controller

## Steuerung

| Tastatur und Maus | Controller | |
|---|---|---|
| WASD, Maus | Sticks | Laufen, Kamera |
| Leertaste | A | Springen, zweimal in der Luft, halten zum Gleiten, an der Wand klettern |
| Shift | B | Dash, halten zum Rennen |
| Linksklick | X | Schwertkombo |
| Rechtsklick | LT | Blocken, im letzten Moment Parade |
| Q | R3 | Anvisieren |
| 1 bis 5 | RB, LB, RT, Kreuz | Skills |
| C | Kreuz unten | Heiltrank |
| F | Y | Reden, öffnen, ausruhen |
| M | View | Karte |

## Für die Entwicklung

Godot 4.8, GDScript. `scenes/main.tscn` starten.

- `data/`: Geschichte, Orte, Gegner und alle Werte der Figur
- `scripts/world/haus.gd`: das Haus. `Haus.SCALE` ist der Maßstab für alle Figuren: 10 heißt, die Wacht ist ein Zehntel so groß wie ein Mensch.
- `welt/`: das fertige Haus. Neu bauen aus dem Hausmodell (three.js):
  `node tools/haus/export.mjs <Hausmodell> <Ausgabe>`, dann `godot --headless --script res://tools/haus/bake.gd -- <Ausgabe>`
- `tests/smoke.tscn`: ein Bot spielt alle Kapitel. `tests/wege.tscn`: sind alle Orte zu Fuß erreichbar? `tests/bilder.tscn`: Bilder aus dem Spiel.
- Jeder Push auf `main` baut und testet die Windows-Version und veröffentlicht sie als Release `pc-latest`. Installierte Spiele holen sie von dort.
