#!/bin/bash
# record_so101: record SO101 episodes into a LeRobot dataset.
# Creates the dataset if it doesn't exist, otherwise APPENDS to it (downloading it from the Hub if needed).
# Datasets live in $SO101_DATA/lerobot_data/NAME (default ~/so101) and on the Hub as <your HF user>/NAME.
# Needs: hf auth login (once), ports, cameras, calibrated arms.
#
# Usage: record_so101 NAME [-n EPISODES] [-t "task"] [-e EPISODE_S] [-r RESET_S] [-p] [-d] [-- extra lerobot-record flags]
#
#   NAME   dataset name (e.g. Two_cubes_SO101)
#   -n     episodes to record NOW (default 10); when appending they are ADDED to the existing ones
#   -t     task description (required for a new dataset; on append defaults to the dataset's task)
#   -e/-r  episode / reset duration in seconds (lerobot defaults: 60 / 60)
#   -p     make a NEW dataset private on the Hub
#   -d     dry run: only print the command
#   -h     show this help
#
# Examples:
#   record_so101 Two_cubes_SO101 -n 5                          # append 5 episodes
#   record_so101 Stack_cubes_SO101 -n 50 -t "stack the cubes"  # new dataset
#   record_so101 Toilet_paper_SO101 -n 11 -e 30 -r 20          # append with custom timings
#
# During recording: right arrow = next episode, left arrow = redo, Esc = stop and upload.

N=10; TASK=""; EP_S=""; RESET_S=""; PRIVATE=false; DRY=false

source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
NAME="$1"
case "$NAME" in -h|--help) usage; exit 0;; ""|-*) usage; exit 1;; esac
shift
while getopts "n:t:e:r:pdh" o; do
  case $o in
    n) N=$OPTARG;; t) TASK=$OPTARG;; e) EP_S=$OPTARG;; r) RESET_S=$OPTARG;;
    p) PRIVATE=true;; d) DRY=true;; h) usage; exit 0;; *) exit 1;;
  esac
done
shift $((OPTIND - 1))
[ "$1" = "--" ] && shift

need_ports
HF_USER=$(hf_user)
[ -n "$HF_USER" ] || { echo "Not logged in to Hugging Face: run  hf auth login"; exit 1; }
DATA_DIR="$SO101_DATA/lerobot_data"

REPO="$HF_USER/$NAME"
ROOT="$DATA_DIR/$NAME"

# Decide: local copy -> append; only on the Hub -> download then append; nowhere -> new
if [ -f "$ROOT/meta/info.json" ]; then
  MODE=append
elif python3 -c "from huggingface_hub import HfApi; import sys; sys.exit(0 if HfApi().repo_exists('$REPO', repo_type='dataset') else 1)" 2>/dev/null; then
  MODE=append
  echo ">> $REPO is on the Hub but not local: downloading to $ROOT"
  $DRY || hf download "$REPO" --repo-type dataset --local-dir "$ROOT" >/dev/null || exit 1
  rm -rf "$ROOT/.cache"
else
  MODE=new
fi

if [ "$MODE" = append ] && [ -z "$TASK" ]; then
  TASK=$(python3 -c "
import pandas as pd
t=pd.read_parquet('$ROOT/meta/tasks.parquet').index.tolist()
print(t[0] if len(t)==1 else '')" 2>/dev/null)
fi
[ -z "$TASK" ] && { echo "Need a task: add -t \"task description\""; exit 1; }

ARGS=(--dataset.repo_id="$REPO" --dataset.root="$ROOT" --dataset.single_task="$TASK"
      --dataset.num_episodes="$N" --display_data=true)
[ "$MODE" = append ] && ARGS+=(--resume=true)
[ "$MODE" = new ] && $PRIVATE && ARGS+=(--dataset.private=true)
[ -n "$EP_S" ] && ARGS+=(--dataset.episode_time_s="$EP_S")
[ -n "$RESET_S" ] && ARGS+=(--dataset.reset_time_s="$RESET_S")

echo ">> mode: $MODE | $REPO | task: \"$TASK\" | +$N episodes"
if $DRY; then echo "lerobot-record ${ARGS[*]} $*"; exit 0; fi
exec lerobot-record --robot.type=so101_follower --robot.port="$SO101_FOLLOWER_PORT" --robot.id="$SO101_FOLLOWER_ID" \
  --teleop.type=so101_leader --teleop.port="$SO101_LEADER_PORT" --teleop.id="$SO101_LEADER_ID" \
  --robot.cameras="$(cams_json)" "${ARGS[@]}" "$@"
