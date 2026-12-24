#!/bin/bash
# Builds build/MegaStickMan-v<version>-windows.zip.
# The version comes from config/version in project.godot.
# Needs godot (4.7) with the Windows export templates, and python3.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
name="MegaStickMan-v$version-windows"
sed -i "s/^application\/\(file\|product\)_version=.*/application\/\1_version=\"$version.0\"/" export_presets.cfg
rm -rf "build/$name" "build/$name.zip"
mkdir -p "build/$name"
godot --headless --path . --import >/dev/null 2>&1 || true
godot --headless --path . --export-release Windows "build/$name/MegaStickMan.exe"
godot --headless --path . -s tools/licenses.gd -- "$PWD/build/$name/LICENSES.txt" >/dev/null
sed "s/@VERSION@/$version/" tools/player_readme.txt | sed 's/$/\r/' > "build/$name/README.txt"
(cd build && python3 -m zipfile -c "$name.zip" "$name")
ls -lh "build/$name.zip"
