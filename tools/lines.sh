#!/bin/bash
# Lines per frame as Stella counts them: tools/lines.sh ROM BS  (prints _scanEnd after a few frames)
set -e
cd "$(dirname "$0")/.."
rom=$1; bs=$2
base=$PWD/.stella_base; rm -rf "$base"; mkdir -p "$base"
{ echo "frame 15"; for i in 1 2 3 4 5; do echo "print _scanEnd"; echo "frame 1"; done; echo "saveSes $base/ses.txt"; } > "$base/autoexec.script"
setsid nohup env DISPLAY=:0 stella -video software -basedir "$base" -debug -bs "$bs" "$PWD/$rom" >/dev/null 2>&1 < /dev/null &
pid=$!
sleep 6
kill $pid 2>/dev/null || true
grep -aE "^[ 0-9a-fx$]+" "$base/ses.txt" | tail -12
