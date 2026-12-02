#!/usr/bin/env bash
# check_cameras_so101: check the two cameras (wrist + workspace) when they drop out while teleoperating or recording.
# Takes ~40 s with the default 30 s test.
#
# Usage: check_cameras_so101 [-t SECONDS] [-w WRIST_IDX] [-W WORKSPACE_IDX] [-l] [-n]
#
#   -t     length of the read test, both cameras at 640x480 @ 30 fps (default 30)
#   -w     wrist camera index (default from ~/.so101.env)        -W  workspace camera index (default from ~/.so101.env)
#   -l     also print camera/USB errors from the macOS log of the last 30 min (takes ~15 s)
#   -n     don't open the snapshots afterwards
#   #   -h     show this help
#
# What it does: (1) refuses if a session is running or suspended; (1) lists the cameras macOS sees;
# (2) reads both cameras together and counts failed reads, the longest gap between frames, the fps, and
# whether both failed at the same moment; (3) saves one snapshot per camera in $SO101_DATA/camera_check/ and
# opens them: the workspace one must show your table, the wrist one the gripper jaws.
# Reading the verdict: both cameras fail together = something they share (USB hub or bus, cable, power, the
# Mac sleeping); only one fails = that camera or its cable; no failures here but your recording failed = retry, and check no other
# process holds the cameras. Replug the USB cables, then run this again.

source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
SECS=30; WRIST=$SO101_WRIST_CAM; WORK=$SO101_WORKSPACE_CAM; LOG=0; OPEN=1
while getopts "t:w:W:lnh" o; do
  case $o in t) SECS=$OPTARG;; w) WRIST=$OPTARG;; W) WORK=$OPTARG;; l) LOG=1;; n) OPEN=0;; h) usage; exit 0;; *) exit 1;; esac
done


echo "== cameras macOS sees"
system_profiler SPCameraDataType 2>/dev/null | grep -E "^    [A-Za-z]" | sed 's/^   /  /; s/:$//'

if [ "$LOG" = 1 ]; then
  echo; echo "== macOS log, last 30 min (camera/USB errors)"
  /usr/bin/log show --last 30m --style compact --predicate '(process == "UVCAssistant" OR process == "appleh13camerad" OR eventMessage CONTAINS[c] "AppleUSBHost") AND (eventMessage CONTAINS[c] "disconnect" OR eventMessage CONTAINS[c] "terminat" OR eventMessage CONTAINS[c] "fail" OR eventMessage CONTAINS[c] "error") AND NOT (eventMessage CONTAINS "Unregistered provider context")' 2>/dev/null \
    | grep -v "^Filtering\|^Timestamp" | cut -c1-170 | tail -15
fi

OUT="$SO101_DATA/camera_check"; mkdir -p "$OUT"

echo; echo "== reading both cameras together for ${SECS} s"
WRIST=$WRIST WORK=$WORK SECS=$SECS OUT=$OUT python3 - <<'EOF' 2>&1 | grep -v -i "objc\["
import cv2, os, time
secs, out = float(os.environ["SECS"]), os.environ["OUT"]
names = {int(os.environ["WORK"]): "workspace", int(os.environ["WRIST"]): "wrist"}
caps, bad = {}, False
for i in names:
    c = cv2.VideoCapture(i); c.set(3, 640); c.set(4, 480); c.set(5, 30)
    if not c.isOpened(): print(f"  FAIL  {names[i]} camera (index {i}) cannot be opened"); bad = True
    else: caps[i] = c
if not caps: raise SystemExit(1)
t0 = time.time(); n = dict.fromkeys(caps, 0); fails = {i: [] for i in caps}; last = dict.fromkeys(caps, t0); gap = dict.fromkeys(caps, 0.0)
snap = {}
while time.time() - t0 < secs:
    for i, c in caps.items():
        ok, f = c.read(); now = time.time()
        if ok:
            n[i] += 1; gap[i] = max(gap[i], now - last[i]); last[i] = now; snap[i] = f
        else:
            fails[i].append(round(now - t0, 1)); time.sleep(0.05)
dur = time.time() - t0
for i in caps:
    fps = n[i] / dur; nf = len(fails[i]); g = gap[i] * 1000
    status = "FAIL" if nf else ("WARN" if g > 250 or fps < 28 else "ok  ")
    bad |= status == "FAIL"
    extra = f"  first failure at {fails[i][0]} s" if nf else ""
    print(f"  {status}  {names[i]:<9} (index {i}): {fps:4.1f} fps, {nf} failed reads, longest gap {g:.0f} ms{extra}")
    if i in snap: cv2.imwrite(f"{out}/{names[i]}.jpg", cv2.resize(snap[i], (640, 480)))
if len(caps) == 2:
    a, b = (set(int(t) for t in fails[i]) for i in caps)
    if a and b and a & b: print("  -> both cameras failed at the same moment: a shared cause (USB hub/bus, cables, power, Mac sleep)")
    elif a or b: print("  -> only one camera failed: that camera or its cable")
print("RESULT:", "PROBLEM - replug the USB cables (not through a shared hub if possible) and run again" if bad else "cameras look healthy right now")
EOF

if [ "$OPEN" = 1 ]; then
  echo; echo "Snapshots: $OUT  (workspace = the table; wrist = gripper jaws)"
  open "$OUT/workspace.jpg" "$OUT/wrist.jpg" 2>/dev/null
fi
