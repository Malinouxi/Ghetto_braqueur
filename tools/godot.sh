#!/usr/bin/env bash
# Lance Godot 4.7.2 avec les arguments donnés ; le télécharge la première fois
# (dans ~/.cache/godot), sauf s'il est déjà dans /opt/godot ou dans $GODOT.
#   tools/godot.sh --version
#   tools/godot.sh --headless --path . --import
set -euo pipefail
VERSION=4.7.2
BIN="${GODOT:-}"
if [ -z "$BIN" ]; then
	for candidate in /opt/godot/godot "$HOME/.cache/godot/$VERSION/godot"; do
		if [ -x "$candidate" ]; then
			BIN=$candidate
			break
		fi
	done
fi
if [ -z "$BIN" ]; then
	dir="$HOME/.cache/godot/$VERSION"
	mkdir -p "$dir"
	echo "Téléchargement de Godot $VERSION..." >&2
	curl -fsSL -o "$dir/godot.zip" \
		"https://github.com/godotengine/godot/releases/download/${VERSION}-stable/Godot_v${VERSION}-stable_linux.x86_64.zip"
	unzip -q -o "$dir/godot.zip" -d "$dir"
	rm -f "$dir/godot.zip"
	mv "$dir/Godot_v${VERSION}-stable_linux.x86_64" "$dir/godot"
	BIN="$dir/godot"
fi
exec "$BIN" "$@"
