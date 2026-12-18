"""Find out whether the Deebot 500 accepts manual move commands.

    HA_TOKEN=... python test_move.py            # tries the 'move' section of config.yaml
    HA_TOKEN=... python test_move.py --preset B # tries the alternative preset

Put the robot in open floor, OFF the dock, and watch it. For each step,
answer whether it moved. Also watch Home Assistant -> Settings -> System -> Logs
for errors from the ecovacs integration - they often name the problem.
"""
import argparse
import time

from common import HomeAssistant, load_config

PRESETS = {
    "B": {
        "forward": {"command": "move", "params": {"act": "forward"}},
        "left": {"command": "move", "params": {"act": "SpinLeft"}},
        "right": {"command": "move", "params": {"act": "SpinRight"}},
        "stop": {"command": "move", "params": {"act": "stop"}},
    },
}

ap = argparse.ArgumentParser()
ap.add_argument("--preset")
args = ap.parse_args()

cfg = load_config()
ha = HomeAssistant(cfg)
move = PRESETS[args.preset] if args.preset else cfg["move"]

print("Vacuum state:", ha.vacuum_state()["state"])
results = {}
for step in ("forward", "left", "right"):
    input(f"\nPress Enter to send '{step}' ({move[step]}) ...")
    try:
        ha.send(move[step])
        time.sleep(1.5)
        ha.send(move["stop"])
    except Exception as e:
        print("  HA refused:", e)
        results[step] = "error"
        continue
    results[step] = input("  Did the robot move that way? [y/n]: ").strip().lower()

print("\nResults:", results)
if all(v == "y" for v in results.values()):
    print("Manual moves work - steering to a target is possible. Keep this preset in config.yaml.")
else:
    print("Not working with this preset. Try the other preset, then tell me the results and any HA log errors.")
