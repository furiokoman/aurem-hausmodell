#!/usr/bin/env bash
# Ein älterer Build aktualisiert sich von einem lokalen Server: Er muss den
# neuen laden, sich ersetzen, neu starten und aufräumen. Wie im 2D-Spiel.
#
#   tests/run_update.sh <altes Spiel> <Ordner mit den neuen Zips> <Commit> <Build-Nummer>
set -u
OLD="$1"; ZIPS="$2"; SHA="$3"; BUILD="$4"
cd "$(dirname "$0")/.."
PY="$(command -v python3 || command -v python)"
PORT=8765
URL="http://127.0.0.1:$PORT"

"$PY" tools/version.py "$ZIPS" "$URL" "$SHA" "$BUILD" || exit 1
"$PY" -m http.server "$PORT" --bind 127.0.0.1 --directory "$ZIPS" > /dev/null 2>&1 &
SERVER=$!
trap 'kill $SERVER; rm -f "$ZIPS/version.json"' EXIT
sleep 2

DIR="$(mktemp -d)"
GAME="$DIR/$(basename "$OLD")"
cp "$OLD" "$GAME"
[ "$(uname -s)" = Linux ] && export XDG_DATA_HOME="$DIR/data" && mkdir -p "$XDG_DATA_HOME"
WANT="$("$PY" -c 'import json,sys; d=json.load(open(sys.argv[1])); print([v["file_sha256"] for v in d.values() if isinstance(v, dict) and v["file"] == sys.argv[2]][0])' "$ZIPS/version.json" "$(basename "$OLD")")"

AUREM_UPDATE_URL="$URL/version.json" timeout 120 "$GAME" --headless
echo "Der alte Build endete mit Code $?."
# Der neue Build ist selbst gestartet und löscht die alte Datei.
for _ in $(seq 1 30); do
	[ ! -e "$GAME.old" ] && break
	sleep 1
done
ls -la "$DIR"
if [ "$(sha256sum "$GAME" | cut -d' ' -f1 | tr -d '\\')" != "$WANT" ]; then
	echo "Das Spiel hat sich nicht durch den neuen Build ersetzt."
	exit 1
fi
for ENDING in old new download; do
	if [ -e "$GAME.$ENDING" ]; then
		echo "Übrig geblieben: $GAME.$ENDING (ist der neue Build gestartet?)"
		exit 1
	fi
done
echo "Das Update funktioniert."
