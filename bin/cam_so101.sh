#!/usr/bin/env bash
# cam_so101: show the SO101 workspace camera live in a window, to set up the scene.
#
# Usage: cam_so101 [-c INDEX] [-b] [-g]
#
#   -c     camera index (default: the workspace camera)
#   -b     show both cameras (workspace and wrist), two windows
#   -g     draw a grid (thirds) and the centre cross, to line things up
#   #   -h     show this help
#
# 640x480 @ 30 fps, the same as recording. Press q (in the video window) or Ctrl-C to close.
# Needs the cameras free (close teleop/record first) and camera permission for your terminal.

source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
IDX=$SO101_WORKSPACE_CAM; BOTH=0; GRID=0
while getopts "c:bgh" o; do
  case $o in c) IDX=$OPTARG;; b) BOTH=1;; g) GRID=1;; h) usage; exit 0;; *) exit 1;; esac
done


cd /tmp
WK=$SO101_WORKSPACE_CAM WR=$SO101_WRIST_CAM IDX=$IDX BOTH=$BOTH GRID=$GRID python3 - <<'PY' 2>&1 | grep -v -i "objc\["
import cv2, os
idx, both, grid = int(os.environ["IDX"]), os.environ["BOTH"] == "1", os.environ["GRID"] == "1"
wk, wr = int(os.environ["WK"]), int(os.environ["WR"])
ids = {wk: f"workspace ({wk})", wr: f"wrist ({wr})"} if both else {idx: f"camera {idx}"}
caps = {}
for i in ids:
    c = cv2.VideoCapture(i); c.set(3, 640); c.set(4, 480); c.set(5, 30)
    if not c.isOpened(): print(f"cannot open camera {i}"); raise SystemExit(1)
    caps[i] = c
print("showing", ", ".join(ids.values()), "- press q in the video window to quit")
try:
    while True:
        for i, c in caps.items():
            ok, f = c.read()
            if not ok: continue
            if grid:
                h, w = f.shape[:2]
                for k in (1, 2):
                    cv2.line(f, (w * k // 3, 0), (w * k // 3, h), (0, 255, 0), 1)
                    cv2.line(f, (0, h * k // 3), (w, h * k // 3), (0, 255, 0), 1)
                cv2.drawMarker(f, (w // 2, h // 2), (0, 0, 255), cv2.MARKER_CROSS, 20, 1)
            cv2.imshow(f"{ids[i]}  -  q to quit", f)
        if cv2.waitKey(1) & 0xFF == ord("q"): break
except KeyboardInterrupt:
    pass
for c in caps.values(): c.release()
cv2.destroyAllWindows()
PY
