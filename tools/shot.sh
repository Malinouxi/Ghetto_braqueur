#!/usr/bin/env bash
# Capture d'écran du jeu sans écran (Xvfb + rendu Vulkan logiciel lavapipe).
# Les FPS affichés sur la capture ne veulent rien dire : seul le téléphone compte.
#   tools/shot.sh /tmp/shots/nuit.png res://scenes/world/island.tscn --at=Centre-ville --hour=21.5
#   tools/shot.sh /tmp/shots/stand.png res://scenes/world/island.tscn --shop=1 --screenshot-delay=3
# Le journal de Godot est écrit à côté de l'image (.log) ; les lignes utiles sont affichées.
set -uo pipefail
out=$1
scene=$2
shift 2
mkdir -p "$(dirname "$out")"
cd "$(dirname "$0")/.."
if [ -f /opt/lavapipe/lvp_icd.json ]; then
	export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
	unset VK_DRIVER_FILES
fi
log="${out%.png}.log"
timeout 600 xvfb-run -a -s "-screen 0 1600x720x24" tools/godot.sh --path . --audio-driver Dummy \
	--resolution 1600x720 --fixed-fps 30 "$scene" -- --touch --screenshot="$out" "$@" > "$log" 2>&1
grep -E "ERROR|SCRIPT|Capture|construite|WARNING" "$log" | head -8
