#!/bin/zsh
# runf.sh script name args... : films at a fixed 30 frames a second
s=$1; n=$2; shift 2; D=/private/tmp/claude-501/s/702246625757/scratchpad/promo
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/lucasbodeker/TofuHarvest --audio-driver Dummy --fixed-fps 30 --resolution 960x540 --script $D/$s.gd -- --out=$D --nofow --sandbox --clip=$n "$@" > $D/f_$n.log 2>&1 &
p=$!; ( sleep ${T:-110}; kill $p 2>/dev/null ) & w=$!
wait $p; kill $w 2>/dev/null
grep -E "FILM|SCRIPT ERROR|Parse|INFO" -A1 $D/f_$n.log | cut -c1-200 | head -20
[ -f $D/clip/$n/0000.png ] && ffmpeg -loglevel error -y -framerate 30 -i $D/clip/$n/%04d.png -vf scale=1920:1080:flags=neighbor -c:v libx264 -crf 14 -pix_fmt yuv420p $D/clip/$n.mp4 && ffmpeg -loglevel error -y -i $D/clip/$n.mp4 -vf "select='not(mod(n,${STEP:-45}))',scale=960:-1:flags=neighbor,tile=2x3" -frames:v 1 $D/clip/$n.sheet.png
