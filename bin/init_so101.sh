#!/usr/bin/env bash
# init_so101: find the USB ports of the follower and leader arms and save them to ~/.so101.env
#
# Usage: init_so101
#
# Interactive: runs lerobot-find-port twice (follower, then leader) and asks you to paste each port.
# Rerun after re-plugging the arms. Camera indices are set by find_cameras_so101 (edit ~/.so101.env).
source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
case "$1" in -h|--help) usage; exit 0;; esac

echo "== FOLLOWER: connect the follower arm (power + USB), then follow the prompts"
lerobot-find-port
read -p "Paste the FOLLOWER port: " F
echo; read -p "Now plug the leader as well, then press ENTER..."
lerobot-find-port
read -p "Paste the LEADER port: " L

OLD=$(grep -vE "^export SO101_(FOLLOWER|LEADER)_PORT" "$HOME/.so101.env" 2>/dev/null)   # keep other settings
{ echo "export SO101_FOLLOWER_PORT=\"$F\""; echo "export SO101_LEADER_PORT=\"$L\""; [ -n "$OLD" ] && echo "$OLD"; } > "$HOME/.so101.env.new"
mv "$HOME/.so101.env.new" "$HOME/.so101.env"
echo "Saved to ~/.so101.env:"; cat "$HOME/.so101.env"
