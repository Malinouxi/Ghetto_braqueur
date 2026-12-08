#!/usr/bin/env bash
# Tests unitaires et simulations (physique à 60 images/s fixes).
#   tools/test.sh                    tous les tests
#   tools/test.sh --only=test_shops  un seul fichier de tests
# Après l'ajout d'un class_name, relancer l'import : tools/godot.sh --headless --path . --import
#
# Chien de garde : si Godot n'a pas fini au bout de TEST_TIMEOUT secondes (300 par
# défaut ; tous les tests prennent moins d'une minute), un test est bloqué. On lui
# envoie alors SIGSEGV : son gestionnaire de plantage écrit la pile C++ et la pile
# GDScript (le test et la ligne où il tourne en rond), puis on échoue.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ ! -d .godot/imported ]; then
	tools/godot.sh --headless --path . --import > /dev/null 2>&1 || true
fi
args=()
if [ $# -gt 0 ]; then
	args=(-- "$@")
fi
limit=${TEST_TIMEOUT:-300}
tools/godot.sh --headless --path . --fixed-fps 60 res://tests/run_tests.tscn ${args[@]+"${args[@]}"} &
pid=$!
# Un processus lancé en arrière-plan ignore Ctrl+C : on le lui transmet.
trap 'kill "$pid" 2> /dev/null || true' INT TERM
waited=0
while kill -0 "$pid" 2> /dev/null; do
	if [ "$waited" -ge "$limit" ]; then
		echo "Tests bloqués depuis ${limit} s : on fait planter Godot pour avoir la pile." >&2
		kill -SEGV "$pid" 2> /dev/null || true
		sleep 10
		kill -KILL "$pid" 2> /dev/null || true
		wait "$pid" 2> /dev/null || true
		if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
			echo "::error title=Tests bloqués::plus de ${limit} s ; la pile GDScript est dans le journal de l'étape"
		fi
		exit 124
	fi
	sleep 1
	waited=$((waited + 1))
done
wait "$pid"
