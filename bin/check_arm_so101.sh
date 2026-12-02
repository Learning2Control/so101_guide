#!/usr/bin/env bash
# check_arm_so101: read-only health check of the follower arm: temperature, voltage, load, error flags (overload etc.), torque
# state per servo. Sends no motion and no torque command.
#
# Usage: check_arm_so101
#
# Run it after an overload / loud noise / crash, and before a session when the arm behaved oddly. Needs the port free (close teleop/record). Overload flags clear when the servo is power-cycled; temperature >= 55 C = let it cool first.

source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
case "$1" in -h|--help) usage; exit 0;; esac
need_ports
exec python "$(dirname "$(readlink -f "$0")")/check_arm_so101.py"
