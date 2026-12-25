#!/bin/bash
# Picture from real Stella on a HIDDEN virtual display (Xvfb): nothing shows up on the desktop.
#   tools/snap.sh ROM BS out.png [frames] ["ram $addr $val" ...]
# (same trick as temple_of_fate/tools/snap.sh: autoexec.script in a private basedir)
set -e
cd "$(dirname "$0")/.."
rom=$1; bs=$2; out=$3; frames=${4:-30}; shift 4 || true
base=$PWD/.stella_base; rm -rf "$base"; mkdir -p "$base/snaps"
{ echo "frame 12"; for p in "$@"; do echo "$p"; done; echo "frame $frames"; echo saveSnap; } > "$base/autoexec.script"
disp=:$((90 + $$ % 9))
Xvfb $disp -screen 0 1024x768x24 >/dev/null 2>&1 &
xpid=$!
sleep 1
setsid nohup env DISPLAY=$disp stella -video software -basedir "$base" -snapsavedir "$base/snaps" -debug ${bs:+-bs "$bs"} "$PWD/$rom" >/dev/null 2>&1 < /dev/null &
pid=$!
sleep 6
kill $pid 2>/dev/null || true
kill $xpid 2>/dev/null || true
cp "$base"/snaps/*.png "$out"
