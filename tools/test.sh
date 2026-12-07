#!/usr/bin/env bash
# Tests unitaires et simulations (physique à 60 images/s fixes).
#   tools/test.sh                    tous les tests
#   tools/test.sh --only=test_shops  un seul fichier de tests
# Après l'ajout d'un class_name, relancer l'import : tools/godot.sh --headless --path . --import
set -euo pipefail
cd "$(dirname "$0")/.."
if [ ! -d .godot/imported ]; then
	tools/godot.sh --headless --path . --import > /dev/null 2>&1 || true
fi
args=()
if [ $# -gt 0 ]; then
	args=(-- "$@")
fi
exec tools/godot.sh --headless --path . --fixed-fps 60 res://tests/run_tests.tscn ${args[@]+"${args[@]}"}
