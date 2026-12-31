# Aurem im Hausmodell

Ein Open-World-RPG in 3D. Der Riss hat das Dorf Ascheheim in ein Haus für Riesen gespuckt. Die Hauptfigur, die Wacht, ist dort nur 17 Zentimeter groß: Eine Stufe ist eine Mauer, ein Küchenkasten ein Berg und der Rasen ein Wald.

**[Für Windows herunterladen](https://github.com/furiokoman/aurem-hausmodell/releases/download/pc-latest/AuremHaus-Windows.zip)**

Zip in einen eigenen Ordner entpacken und `AuremHaus.exe` starten. Beim ersten Start warnt Windows vor einem unbekannten Herausgeber: „Weitere Informationen“, dann „Trotzdem ausführen“. Danach hält sich das Spiel selbst aktuell. Es lädt neue Versionen im Hintergrund und wechselt beim Beenden.

## Was es gibt

Es ist das Spiel aus [side-scroller-rpg](https://github.com/furiokoman/side-scroller-rpg), nur ist die Welt das Haus.

- Dieselben Skills, Evolutionen, Freischaltungen, Gegner, Bosse und Werte wie im 2D-Spiel
- Prolog, Dorf und die Stages, verteilt auf fünf Regionen: Erdgeschoss, Keller, Einfahrt und Terrasse, Garten, Obergeschoss und Dachboden
- Testmenü (F2 oder über die Pause): Level jeder Fähigkeit und der Figur einstellen, jede Stage starten, danach den alten Stand zurückholen
- Schadensmodell: Haus, Einrichtung und Garten bestehen aus rund 19 000 Bruchstücken mit echten Schnittflächen. Sie bekommen Risse, brechen heraus und stürzen nach, wenn ihnen der Halt fehlt. Auch die Decken zwischen den Geschossen brechen durch, was darauf stand, fällt ein Geschoss tiefer. Nur die Stiegen halten im normalen Spiel, damit man wieder nach oben kommt; im Testmenü lassen sich auch sie (oder das ganze Haus auf einmal) einreißen und wieder aufbauen. Jede Stage beginnt mit einem heilen Haus.
- Grafikstufen Sparsam bis Ultra. Am PC läuft Forward+ (Vulkan) mit Umgebungsverdeckung, Spiegelungen, Lampenschatten und Dunst, am Handy die einfache Darstellung (OpenGL)
- Hausplan, Weltkarte, Skilltree, Spielstände, Tastatur, Controller und Touch
- Online-Koop und Versus gibt es in dieser Fassung nicht

## Steuerung

| Tastatur und Maus | |
|---|---|
| WASD, Maus | Laufen, Kamera |
| Leertaste | Springen, an der Wand halten zum Klettern |
| Linksklick oder J | Angriff |
| Rechtsklick oder E | Blocken |
| 1 bis 5 | Skills |
| U | Ultimate |
| Q, X | Kampfstil, Klone |
| V, C | Fliegen: hoch, runter |
| F | Heiltrank |
| R oder mittlere Maustaste | Anvisieren |
| G | Reden |
| M, Tab | Hausplan, Skilltree |
| F2 | Testmenü |

Alle Tasten lassen sich unter Einstellungen ändern. Am Handy: links laufen, rechts wischen zum Umsehen.

## Für die Entwicklung

Godot 4.8, GDScript. `scenes/main.tscn` starten.

- `data/`: Werte aus dem 2D-Spiel, dazu `orte.gd` mit allen Orten im Haus
- `scripts/world/haus.gd`: das Haus. `Haus.SCALE` ist der Maßstab für alle Figuren: 10 heißt, die Wacht ist ein Zehntel so groß wie ein Mensch.
- `welt/`: das fertige Haus. Neu bauen aus dem Hausmodell (three.js):
  `node tools/haus/export.mjs <Hausmodell> <Ausgabe>`, `python3 tools/haus/bruch.py <Ausgabe> <bruch.so>`, dann `godot --headless --script res://tools/haus/bake.gd -- <Ausgabe>`
- `scripts/world/bruch.gd`: Schaden am Haus (`Bruch.hit`, `Bruch.line`, `Bruch.heal`, `Bruch.demolish`). Zerlegt wird es in `tools/haus/bruch.py` (mit `bruch.cpp`), Bewegung und Risse rechnet `assets/shaders/haus.gdshaderinc`.
- `scripts/fx/wucht.gd` und `kraft.gd`: Explosionen, Druckwellen, Blitze, Auren. Nur Schau, die Werte stehen in den Regeln.
- `assets/material/`: Oberflächen (CC0, siehe LIESMICH.md dort), gepackt mit `tools/haus/material.py`. `gross` ist für PC, `klein` fürs Handy.
- `tests/`: `schaden` (Haus einreißen und aufbauen), `prolog`, `lauf` (ein Bot spielt Stages), `gleich` (Vergleich mit dem 2D-Spiel), `wege` und `steigen` (ist alles erreichbar?), `touch`, `bilder`.
- Jeder Push auf `main` baut und testet die Windows-Version und veröffentlicht sie als Release `pc-latest`. Installierte Spiele holen sie von dort.
- Android: Export-Vorlage „Android“. Der Signaturschlüssel liegt nicht im Repo.
