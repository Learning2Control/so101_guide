# SO-101 lab guide

Step-by-step setup of an SO-101 arm pair (leader + follower) with [LeRobot](https://github.com/huggingface/lerobot),
plus a handful of commands that wrap the daily tasks: find ports and cameras, teleoperate, record datasets,
replay them, and check the hardware after something went wrong.

Tested on macOS (Apple silicon), LeRobot commit `e595b790` (0.6.x), Python 3.12. Linux works with the same
steps; ports look like `/dev/ttyACM0` instead of `/dev/tty.usbmodem…` and `open`/`system_profiler` calls in the camera
helpers are macOS-only.

## What you need
- SO-101 **follower** and **leader** arms, each with the power supply and USB cable from your kit (the follower and
  leader servos can differ in voltage/gear ratio: use the supply that matches each arm).
- Two USB cameras: one **workspace** camera looking at the table, one **wrist** camera on the gripper.
- A Hugging Face account (to upload datasets): <https://huggingface.co/join>.

## Useful links
- LeRobot SO-101 guide (assembly, motor IDs, calibration): <https://huggingface.co/docs/lerobot/so101>
- LeRobot cameras: <https://huggingface.co/docs/lerobot/cameras>
- LeRobot imitation learning on real robots (record, train, evaluate): <https://huggingface.co/docs/lerobot/il_robots>
- SO-101 hardware, 3D prints and BOM: <https://github.com/TheRobotStudio/SO-ARM100>
- LeRobot Discord for questions: <https://discord.gg/s3KuuzsPFb>

## Setup, step by step

### 1. Clone this repo
```bash
git clone https://github.com/Learning2Control/so101_guide.git ~/so101-lab
cd ~/so101-lab
```

### 2. Create the Python environment
Install [Miniconda](https://docs.conda.io/en/latest/miniconda.html) first if you do not have `conda`. Then:
```bash
conda env create -f environment.yml     # python 3.12, ffmpeg, LeRobot [feetech] at a pinned commit, OpenCV
conda activate lerobot
lerobot-info                            # should print versions, no errors
hf auth login                           # paste a Hugging Face token with write access
```
Rerun is installed with LeRobot; it is the live viewer for cameras and joints.

### 3. Install the commands
```bash
./install.sh
```
This symlinks every script in `bin/` into `~/.local/bin` (so `teleop_so101` works from anywhere). If the script says so,
add `export PATH="$HOME/.local/bin:$PATH"` to `~/.zshrc` and open a new terminal.

### 4. Assemble the arms and set the motor IDs (once per arm)
Follow the [LeRobot SO-101 guide](https://huggingface.co/docs/lerobot/so101): print the parts, assemble, and give each of the six
servos its ID and baud rate. With only that arm plugged in:
```bash
lerobot-setup-motors --robot.type=so101_follower --robot.port=<FOLLOWER_PORT>
lerobot-setup-motors --teleop.type=so101_leader  --teleop.port=<LEADER_PORT>
```
You get `<…_PORT>` in the next step; do step 5 first if you do not know them yet.

### 5. Find the USB ports
```bash
init_so101
```
It runs `lerobot-find-port` twice (unplug/replug as it asks) and saves both ports in `~/.so101.env`.
Rerun it whenever you move the arms to other USB sockets: the port name follows the physical socket and the arm.

### 6. Calibrate (once per arm, again only if you rebuild or swap a servo)
```bash
source ~/.so101.env
lerobot-calibrate --robot.type=so101_follower --robot.port=$SO101_FOLLOWER_PORT --robot.id=follower
lerobot-calibrate --teleop.type=so101_leader  --teleop.port=$SO101_LEADER_PORT  --teleop.id=leader
```
Follow the on-screen instructions: move every joint through its full range. Calibration is stored under
`~/.cache/huggingface/lerobot/calibration/` with the ids `follower` and `leader`, which is what all commands use
(change them with `SO101_FOLLOWER_ID` / `SO101_LEADER_ID` in `~/.so101.env`). **Do not recalibrate to "fix" a
problem**: recorded data is only comparable across sessions with the same calibration.

### 7. Cameras
```bash
find_cameras_so101      # shows a labelled tile per camera index: which one is the wrist, which the workspace
```
On macOS allow camera access for your terminal (System Settings → Privacy & Security → Camera).
If wrist is not index 1 and workspace not index 0, add to `~/.so101.env`:
```bash
export SO101_WORKSPACE_CAM=2
export SO101_WRIST_CAM=0
```
Then frame the scene live (grid + centre cross help to place the camera the same way every day):
```bash
cam_so101 -b -g         # both cameras, with grid
```
Fix the workspace camera to something rigid and mark where it sits; moving it between sessions changes the data.

### 8. Teleoperate (first test)
```bash
teleop_so101
```
Move the leader; the follower copies it; Rerun shows both cameras and the joints. Stop with `Ctrl-C`.
Do this for a few minutes before recording: if a joint is jerky or inverted, recheck step 6.

### 9. Record a dataset
```bash
record_so101 My_task_SO101 -n 20 -t "put the cube in the bowl" -e 30 -r 10
```
- `NAME` is the dataset (`~/so101/lerobot_data/NAME`, and `<your HF user>/NAME` on the Hub). If it exists the command
  **appends** `-n` episodes; if it is only on the Hub it downloads first.
- `-e` / `-r` = seconds per episode / reset phase. `-p` makes a new dataset private. `-d` prints the command only.
- Keys in the recording window: **→** save and go to the next episode, **←** redo this episode, **Esc** stop and upload.
- Extra `lerobot-record` flags go after `--`.

Tips: one clear task, vary the object positions across episodes, keep lighting constant, record at least 50 episodes for a
simple pick-and-place before judging a policy.

### 10. Check what you recorded
```bash
viz_so101 My_task_SO101            # all episodes on one Rerun timeline
viz_so101 My_task_SO101 -e 0:4     # first five episodes
```
Remove bad episodes with `lerobot-edit-dataset` (see the LeRobot docs) before training.

### 11. Train and evaluate
Not wrapped by this repo. See [LeRobot imitation learning](https://huggingface.co/docs/lerobot/il_robots):
`lerobot-train` on your dataset (a GPU is needed; Colab or a lab server works), then `lerobot-record --policy.path=…` to run the
policy on the arm.

## Commands

| command | what it does |
|---|---|
| `init_so101` | Finds the follower and leader USB ports and saves them to `~/.so101.env`. |
| `find_cameras_so101` | Lists serial ports and cameras, saves a labelled snapshot per camera index. |
| `cam_so101` | Live camera window (`-b` both, `-g` grid) to set up the scene. |
| `teleop_so101` | Leader drives follower, cameras live in Rerun. |
| `record_so101` | Records episodes into a LeRobot dataset (creates or appends, uploads to the Hub). |
| `viz_so101` | Plays a whole recorded dataset in Rerun. |
| `check_cameras_so101` | 30 s read test of both cameras when they drop out; says which side fails. |
| `check_arm_so101` | Read-only health check of the follower: temperature, voltage, load, error flags. Sends no motion. |

Every command has `-h`.

## Configuration: `~/.so101.env`
Written by `init_so101`, edit by hand for the rest. All optional except the ports.
```bash
export SO101_FOLLOWER_PORT="/dev/tty.usbmodemXXXX"
export SO101_LEADER_PORT="/dev/tty.usbmodemYYYY"
export SO101_WORKSPACE_CAM=0       # camera indices from find_cameras_so101
export SO101_WRIST_CAM=1
export SO101_ENV=lerobot           # conda env name
export SO101_DATA=$HOME/so101      # datasets and snapshots
export SO101_FOLLOWER_ID=follower  # calibration ids
export SO101_LEADER_ID=leader
```

## Troubleshooting

| symptom | what to do |
|---|---|
| `Overload error` / loud grinding noise / arm stalls | **Ctrl-C immediately** (do not keep driving a stalled servo), power-cycle the arm, run `check_arm_so101`. Flags clear on power cycle; temperature ≥ 55 °C means let it cool. A servo that overloads again is blocked by the object or a cable: free it. |
| `no status packet` / motor not found | Power-cycle the arm, check the 3-pin servo cables and the USB cable, rerun `init_so101` in case the port changed. |
| `Permission denied` on the port (Linux) | `sudo usermod -aG dialout $USER`, log out and in. |
| Camera freezes or drops mid-run | `check_cameras_so101`. Both fail together = hub, cable or power; one fails = that camera. Plug cameras directly into the computer, not into one shared hub. |
| Black camera image / cannot open camera (macOS) | Grant camera permission to the terminal; close anything else using the camera (`cam_so101`, a previous run). |
| Follower jerky or a joint moves the wrong way | Recalibrate that arm (step 6) and check the servo cable of that joint. |
| `conda env 'lerobot' missing` | Step 2; or set `SO101_ENV` to the name you used. |

## Repo layout
```
bin/        the commands (one .sh per command, header comment = its -h text)
lib/        common.sh: config loading, conda activation, shared helpers
install.sh  symlinks bin/*.sh into ~/.local/bin
environment.yml
```
To add a command: drop `bin/name_so101.sh` that starts with the comment header, `source ../lib/common.sh`, run `./install.sh`.
