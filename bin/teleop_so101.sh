#!/usr/bin/env bash
# teleop_so101: drive the follower with the leader arm, cameras live in Rerun
#
# Usage: teleop_so101 [extra lerobot-teleoperate flags]
#
# Needs: ports (init_so101), calibrated arms (README step 6), cameras (find_cameras_so101).
# Example: teleop_so101 --display_compressed_images=true   # lighter viewer if it lags
# Stop with Ctrl+C.
source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
case "$1" in -h|--help) usage; exit 0;; esac
need_ports
exec lerobot-teleoperate \
  --robot.type=so101_follower --robot.port="$SO101_FOLLOWER_PORT" --robot.id="$SO101_FOLLOWER_ID" \
  --teleop.type=so101_leader --teleop.port="$SO101_LEADER_PORT" --teleop.id="$SO101_LEADER_ID" \
  --robot.cameras="$(cams_json)" --display_data=true "$@"
