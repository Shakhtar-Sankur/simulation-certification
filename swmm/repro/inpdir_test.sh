#!/bin/bash
# Input-folder test for issue 253: a model that reads a rain file by a relative name.
# The model folder holds rain.dat with 1.0 in/hr; the folder the program runs from holds
# a different rain.dat with 0.05 in/hr. A correct build reports 1.000 in of rain or stops
# with an error; it must never report 0.050 (the wrong file).
# usage: inpdir_test.sh /path/to/runswmm WORKDIR
R=$1; W=$2; HERE=$(cd "$(dirname "$0")" && pwd)
rm -rf "$W"; mkdir -p "$W"; W=$(cd "$W" && pwd)
mk(){ # folder, rain intensity
  mkdir -p "$1"
  sed 's#^G1 INTENSITY 0:05 1.0 TIMESERIES TS1#G1 INTENSITY 0:05 1.0 FILE "rain.dat" STA IN#' "$HERE/order_a.inp" > "$1/m.inp"
  : > "$1/rain.dat"; for m in 0 5 10 15 20 25 30 35 40 45 50 55; do echo "STA 2026 1 1 0 $m $2" >> "$1/rain.dat"; done
}
mk "$W" 0.05                                  # decoy in the run folder
mk "$W/s" 1.0                                 # short model folder
mid="$W/$(head -c $((235 - ${#W} - 1)) /dev/zero | tr '\0' m)"; mk "$mid" 1.0   # 235-character folder
long="$W/$(printf 'd%.0s' {1..60})/$(printf 'e%.0s' {1..60})/$(printf 'f%.0s' {1..60})/$(printf 'g%.0s' {1..60})"; mk "$long" 1.0
cd "$W"
run(){ # label, input file
  rm -f r.rpt o.out; "$R" "$2" r.rpt o.out > log.txt 2>&1; rc=$?
  p=$(grep -m1 "Total Precipitation" r.rpt 2>/dev/null | awk '{print $NF}')
  e=$(grep -m1 -o "ERROR [0-9]*: [a-z ]*" r.rpt 2>/dev/null)
  printf "%-22s folder=%-4s exit=%-4s rain_in=%-6s %s\n" "$1" "$(( ${#3} + 1 ))" "$rc" "${p:--}" "$e"
}
run "short relative"  s/m.inp "$W/s"
run "short absolute"  "$W/s/m.inp" "$W/s"
run "235-char relative" "${mid#$W/}/m.inp" "$mid"
run "235-char absolute" "$mid/m.inp" "$mid"
run "long relative"   "${long#$W/}/m.inp" "$long"
run "long absolute"   "$long/m.inp" "$long"
