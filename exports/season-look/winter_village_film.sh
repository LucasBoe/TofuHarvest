#!/bin/zsh
# Films the winter village again: winter_village_film.sh [out.mp4]
# Works in a throwaway copy of the game with its own user folder, so no game
# file, setting or save is touched. Takes about two minutes, silent.
# Quick look: STEP=60 saves only one picture a second (no video) to $KEEP.
HERE=${0:a:h}
OUT=${1:-$HERE/winter_village_10s.mp4}
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
TMP=$(mktemp -d /tmp/winter_village.XXXXXX)
KEEP=${KEEP:-$TMP/frames}
mkdir -p $TMP/home $KEEP
# GAME=<folder>: film that copy of the game instead of a fresh one.
if [[ -z $GAME ]]; then
	GAME=$TMP/game
	mkdir -p $GAME
	for f in $HERE/../../*(D); do
		[[ ${f:t} == .git || ${f:t} == exports ]] || cp -Rc $f $GAME/
	done
fi
# Sandbox, map 3, dusk (0.738). Places in the picture are pixels of 960 x 540.
HOME=$TMP/home $GODOT --path $GAME --audio-driver Dummy --disable-vsync --fixed-fps 60 \
	--script $HERE/winter_village_film.gd -- \
	--map=sandbox --seed=3 --nofow --goods=0 --people=5 --warm=0.15 \
	--skip=0 --sites=carpenter,hut,hut,woodcamp,gatherers \
	--rec --cam=0:3:20.5:30:0.738 --snow=0.35 --lead=3 \
	"--before=270,440>480,355>720,275>990,190" \
	"--route=430,560>400,470>520,375>665,325>692,285>610,270>545,278@0@1;215,120>215,190>300,262>365,255@2@0.7@wood;985,130>860,185>700,232>600,262@2@0.8" \
	--frames=600 --step=${STEP:-1} --out=$KEEP/f > $TMP/log.txt 2>&1 &
PID=$!
for i in {1..480}; do kill -0 $PID 2>/dev/null || break; sleep 0.5; done
kill $PID 2>/dev/null && echo "Stopped: took too long"
grep -E "RECORD|WALK" $TMP/log.txt
if ! grep -q RECORDED $TMP/log.txt; then
	echo "Filming failed; the log:"; grep -vE "IMK|leaked|at: ~Util" $TMP/log.txt | head -25
elif [[ ${STEP:-1} == 1 ]]; then
	# Each picture pixel becomes exactly 2 x 2: 1920 x 1080, still crisp.
	ffmpeg -v error -y -framerate 60 -i $KEEP/f_%04d.png -vf "scale=1920:1080:flags=neighbor:out_color_matrix=bt709:out_range=tv,format=yuv420p" \
		-c:v libx264 -preset slow -crf 15 -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart $OUT
fi
rm -rf $TMP
