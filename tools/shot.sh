#!/bin/zsh
# Usage: tools/shot.sh <out.png> [extra user args...]
# Renders the main scene (or SCENE=res://..., e.g. a level), saves a
# screenshot, quits (killed after 40s).
OUT=$1; shift
/Applications/Godot.app/Contents/MacOS/Godot --path "${0:a:h}/.." $SCENE -- --shot=$OUT --stats "$@" 2>&1 &
PID=$!
for i in {1..80}; do kill -0 $PID 2>/dev/null || break; sleep 0.5; done
kill $PID 2>/dev/null
