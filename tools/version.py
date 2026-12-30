#!/usr/bin/env python3
"""Schreibt die version.json, die das Spiel für Updates liest
(scripts/core/self_update.gd).

  tools/version.py <Ordner mit den Zips> <Basis-URL> <Commit> <Build-Nummer>
"""
import hashlib
import json
import pathlib
import sys
import zipfile

BUILDS = {
    "windows": ("AuremHaus-Windows.zip", "AuremHaus.exe"),
    "linux": ("AuremHaus-Linux.zip", "AuremHaus.x86_64"),   # nur im Test
}

folder, url, sha, build = sys.argv[1:]
folder = pathlib.Path(folder)
info = {"sha": sha, "build": int(build)}
for name, (zip_name, file) in BUILDS.items():
    if not (folder / zip_name).exists():
        continue
    data = (folder / zip_name).read_bytes()
    with zipfile.ZipFile(folder / zip_name) as z:
        inner = z.read(file)
    info[name] = {
        "url": f"{url}/{zip_name}",
        "size": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
        "file": file,
        "file_sha256": hashlib.sha256(inner).hexdigest(),
    }
(folder / "version.json").write_text(json.dumps(info, indent=1) + "\n")
