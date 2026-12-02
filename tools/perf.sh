#!/bin/zsh
# Usage: tools/perf.sh [extra user args...]  - prints frame time + render stats.
/Applications/Godot.app/Contents/MacOS/Godot --path "${0:a:h}/.." --display-driver macos -- --perf "$@" 2>&1 | grep PERF
