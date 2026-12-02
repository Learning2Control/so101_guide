"""Read-only health check of the SO101 follower: per servo temperature, voltage, load, current, hardware-error flags, torque state.
Sends NO motion and NO torque command. Needs the arm port free (no session running)."""
import os, sys
from lerobot.motors import Motor, MotorNormMode
from lerobot.motors.feetech import FeetechMotorsBus

port = os.environ["SO101_FOLLOWER_PORT"]
names = ["shoulder_pan", "shoulder_lift", "elbow_flex", "wrist_flex", "wrist_roll", "gripper"]
bus = FeetechMotorsBus(port=port, motors={n: Motor(i + 1, "sts3215", MotorNormMode.DEGREES) for i, n in enumerate(names)})
bus.connect(handshake=False)
FLAGS = {0: "voltage", 1: "angle", 2: "overheat", 3: "overcurrent", 4: "overload"}   # STS3215 Status bits
bad = False
print(f"{'servo':14}{'id':>3}{'temp C':>8}{'volt V':>8}{'load':>7}{'curr':>7}{'torque':>8}  errors")
for i, n in enumerate(names, 1):
    r = lambda reg: bus.read(reg, n, normalize=False)
    t, v, ld, cur, tq, st = (r("Present_Temperature"), r("Present_Voltage") / 10, r("Present_Load"), r("Present_Current"),
                              r("Torque_Enable"), r("Status"))
    err = [FLAGS[b] for b in FLAGS if st >> b & 1]
    bad |= bool(err) or t >= 55 or v < 6.0
    print(f"{n:14}{i:>3}{t:>8}{v:>8.1f}{ld:>7}{cur:>7}{'ON' if tq else 'off':>8}  {', '.join(err) or '-'}")
print("\nposition (raw ticks):", {n: bus.read("Present_Position", n, normalize=False) for n in names})
print("\nVERDICT:", "ATTENTION: error flag, temp >= 55 C or low voltage. Power-cycle, let it cool, do not run." if bad else "no error flags, temperatures and voltage normal")
bus.disconnect(disable_torque=False)   # leave torque as it is
