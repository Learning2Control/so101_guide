# Sourced by every command. Loads ~/.so101.env, activates the conda env, sets defaults.
#   SO101_ENV   conda env name (default: lerobot)
#   SO101_DATA  where datasets and snapshots go (default: ~/so101)
usage() { awk 'NR>1 && /^#/ {sub(/^# ?/,""); print; next} NR>1 {exit}' "$(readlink -f "$0")"; }
[ -f "$HOME/.so101.env" ] && source "$HOME/.so101.env"
SO101_ENV="${SO101_ENV:-lerobot}"
SO101_DATA="${SO101_DATA:-$HOME/so101}"
SO101_WORKSPACE_CAM="${SO101_WORKSPACE_CAM:-0}"
SO101_WRIST_CAM="${SO101_WRIST_CAM:-1}"
SO101_FOLLOWER_ID="${SO101_FOLLOWER_ID:-follower}"
SO101_LEADER_ID="${SO101_LEADER_ID:-leader}"
mkdir -p "$SO101_DATA"
if ! command -v conda >/dev/null; then echo "conda not found: install Miniconda first (see README)"; exit 1; fi
source "$(conda info --base)/etc/profile.d/conda.sh"
conda activate "$SO101_ENV" || { echo "conda env '$SO101_ENV' missing: see README step 2"; exit 1; }
need_ports() {
  [ -n "$SO101_FOLLOWER_PORT" ] || { echo "No ports configured: run init_so101 first"; exit 1; }
}
# lerobot camera config string, shared by teleop and record
cams_json() {
  echo "{ workspace_camera: {type: opencv, index_or_path: $SO101_WORKSPACE_CAM, width: 640, height: 480, fps: 30},
  wrist_camera: {type: opencv, index_or_path: $SO101_WRIST_CAM, width: 640, height: 480, fps: 30} }"
}
hf_user() { hf auth whoami 2>/dev/null | head -1 | awk '{print $NF}' | sed 's/^user=//'; }
