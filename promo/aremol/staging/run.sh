#!/bin/zsh
# run.sh script args...
s=$1; shift
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/lucasbodeker/TofuHarvest --audio-driver Dummy --resolution 1920x1080 --script /private/tmp/claude-501/s/702246625757/scratchpad/promo/$s.gd -- --out=/private/tmp/claude-501/s/702246625757/scratchpad/promo --nofow --sandbox "$@" > /private/tmp/claude-501/s/702246625757/scratchpad/promo/$s.log 2>&1 &
p=$!; ( sleep ${T:-110}; kill $p 2>/dev/null ) & w=$!
wait $p; kill $w 2>/dev/null; grep -vE "^\s*(at:|GDScript)" /private/tmp/claude-501/s/702246625757/scratchpad/promo/$s.log | sort | uniq -c | sort -k1,1n | cut -c1-260 | tail -80
