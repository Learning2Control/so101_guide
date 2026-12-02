#!/bin/bash
# viz_so101: play a WHOLE LeRobot dataset in Rerun (all episodes back-to-back, both cameras + action/state).
# Use it to check a dataset after recording.
# Loads $SO101_DATA/lerobot_data/NAME if it exists, otherwise downloads <your HF user>/NAME from the Hub.
# (lerobot-dataset-viz only shows ONE episode; this one shows all of them on a single timeline.)
#
# Usage: viz_so101 NAME [-e FIRST:LAST] [-f] [-s FILE.rrd]
#
#   NAME   dataset name (e.g. Clean_Workspace_SO101)
#   -e     only episodes FIRST..LAST inclusive (e.g. -e 0:9); default all
#   -f     full-quality images (default: JPEG q50, much lighter for 50+ episodes)
#   -s     don't open a viewer, save a .rrd file instead (open later with: rerun FILE.rrd)
#   -h     show this help
#
# Examples:
#   viz_so101 Clean_Workspace_SO101          # whole dataset
#   viz_so101 Two_cubes_SO101 -e 0:4         # first 5 episodes
#
# In Rerun: the "episode_index" plot shows which episode you are in; scrub the "frame_index" timeline.

source "$(dirname "$(readlink -f "$0")")/../lib/common.sh"
NAME="$1"
case "$NAME" in -h|--help) usage; exit 0;; ""|-*) usage; exit 1;; esac
shift
EPS=""; FULL=0; SAVE=""
while getopts "e:fs:h" o; do
  case $o in e) EPS=$OPTARG;; f) FULL=1;; s) SAVE=$OPTARG;; h) usage; exit 0;; *) exit 1;; esac
done

HF_USER=$(hf_user)
REPO="$HF_USER/$NAME"; ROOT="$SO101_DATA/lerobot_data/$NAME"
[ -f "$ROOT/meta/info.json" ] || ROOT=""

REPO="$REPO" ROOT="$ROOT" EPS="$EPS" FULL="$FULL" SAVE="$SAVE" python3 - <<'EOF' 2>&1 | grep -v "objc\["
import os, gc, torch, tqdm, rerun as rr
from lerobot.datasets.lerobot_dataset import LeRobotDataset
from lerobot.scripts.lerobot_dataset_viz import build_blueprint_from_dataset, to_hwc_uint8_numpy

repo, root, eps, full, save = (os.environ[k] for k in ("REPO", "ROOT", "EPS", "FULL", "SAVE"))
episodes = None
if eps:
    a, b = (int(x) for x in eps.split(":"))
    episodes = list(range(a, b + 1))
ds = LeRobotDataset(repo, root=root or None, episodes=episodes)
print(f"{repo}: {ds.num_episodes} episodes, {len(ds)} frames, cameras {ds.meta.camera_keys}")

rr.init(repo, spawn=not save, default_blueprint=build_blueprint_from_dataset(ds))
if save:
    rr.save(save)
gc.collect()
dl = torch.utils.data.DataLoader(ds, batch_size=32, num_workers=0)
n = 0
for batch in tqdm.tqdm(dl):
    for i in range(len(batch["index"])):
        rr.set_time("frame_index", sequence=n)
        rr.set_time("timestamp", timestamp=n / ds.fps)
        for key in ds.meta.camera_keys:
            img = rr.Image(to_hwc_uint8_numpy(batch[key][i]))
            rr.log(key, img if full == "1" else img.compress(jpeg_quality=50))
        rr.log("action", rr.Scalars(batch["action"][i].numpy()))
        rr.log("state", rr.Scalars(batch["observation.state"][i].numpy()))
        rr.log("episode_index", rr.Scalars(batch["episode_index"][i].item()))
        n += 1
if save:
    print("saved", save)
EOF
