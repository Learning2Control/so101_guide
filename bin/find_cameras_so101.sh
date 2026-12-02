#!/usr/bin/env bash
# find_cameras_so101: show which camera index is the wrist and which the workspace camera, and the serial ports now present
# Run it after re-plugging cameras; arms' ports are set by init_so101.
#
# Usage: find_cameras_so101
#
# Writes one labelled tile per index to $SO101_DATA/cameras.png and opens it. Wrist = view from the gripper, workspace = the table.
# If the indices differ from 0 = workspace / 1 = wrist, put export SO101_WORKSPACE_CAM=N and SO101_WRIST_CAM=M in ~/.so101.env.
# Needs the cameras free and camera permission for your terminal (System Settings > Privacy > Camera).

source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
case "$1" in -h|--help) usage; exit 0;; esac
echo "serial ports:"; ls /dev/tty.usbmodem* /dev/ttyACM* 2>/dev/null || echo "  none (power and plug in the arms)"
echo "cameras macOS sees:"; system_profiler SPCameraDataType 2>/dev/null | grep -E "^    [A-Za-z]" | sed 's/^   /  /; s/:$//'
cd /tmp
OUT="$SO101_DATA/cameras.png" python - <<'PY' 2>&1 | grep -v -i "objc\[\|obsensor"
import os, cv2, numpy as np
tiles = []
for i in range(6):
    c = cv2.VideoCapture(i); ok = c.isOpened(); f = None
    for _ in range(10):
        ok, f = c.read() if ok else (False, None)
    c.release()
    if not ok: print(f"index {i}: none"); continue
    print(f"index {i}: {f.shape[1]}x{f.shape[0]}")
    t = cv2.resize(f, (480, 360)); cv2.putText(t, f"index {i}", (8, 28), 0, 1, (0, 0, 255), 2); tiles.append(t)
if tiles:
    tiles += [np.zeros_like(tiles[0])] * (len(tiles) % 2)
    cv2.imwrite(os.environ["OUT"], np.vstack([np.hstack(tiles[i:i + 2]) for i in range(0, len(tiles), 2)])); print("wrote", os.environ["OUT"])
PY
open "$SO101_DATA/cameras.png" 2>/dev/null
