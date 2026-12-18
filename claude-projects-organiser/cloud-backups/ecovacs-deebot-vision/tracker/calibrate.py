"""Calibrate one camera: click floor points in its image, type their floor position.

    python calibrate.py hall
    python calibrate.py hall --image saved_frame.jpg   (use a saved picture instead)

Run it on any computer with a screen that can reach the laptop (or on the
laptop itself). It grabs a snapshot from go2rtc.

How to pick points: tile corners are perfect. Choose at least 4 (6-8 is
better) spread across the floor the camera sees, not all in a line.
For each one, click it in the window, then type its floor position in cm,
e.g. "120 240" (= 2 tiles right, 4 tiles down from your origin corner).
Press  u = undo last point,  s = save,  q = quit without saving.
"""
import argparse
import json
import os

import cv2
import numpy as np
import requests

from common import load_config

ap = argparse.ArgumentParser()
ap.add_argument("camera")
ap.add_argument("--image")
ap.add_argument("--go2rtc", help="override go2rtc URL, e.g. http://192.168.0.50:1984")
ap.add_argument("--out", help="override calibration file path")
args = ap.parse_args()

cfg = load_config()
out_path = args.out or cfg["calibration_file"]

if args.image:
    frame = cv2.imread(args.image)
else:
    base = (args.go2rtc or cfg["go2rtc_url"]).rstrip("/")
    r = requests.get(f"{base}/api/frame.jpeg", params={"src": args.camera}, timeout=20)
    r.raise_for_status()
    frame = cv2.imdecode(np.frombuffer(r.content, np.uint8), cv2.IMREAD_COLOR)
if frame is None:
    raise SystemExit("Could not get an image")

img_pts, floor_pts = [], []


def redraw():
    vis = frame.copy()
    for (x, y), (fx, fy) in zip(img_pts, floor_pts):
        cv2.circle(vis, (int(x), int(y)), 6, (0, 0, 255), -1)
        cv2.putText(vis, f"{fx:.0f},{fy:.0f}", (int(x) + 8, int(y) - 8),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 0, 255), 2)
    cv2.imshow(args.camera, vis)


def on_click(event, x, y, *_):
    if event != cv2.EVENT_LBUTTONDOWN:
        return
    txt = input(f"Pixel ({x},{y}) -> floor position in cm 'x y': ").replace(",", " ").split()
    try:
        fx, fy = float(txt[0]), float(txt[1])
    except (ValueError, IndexError):
        print("  skipped (need two numbers)")
        return
    img_pts.append((x, y))
    floor_pts.append((fx, fy))
    redraw()


cv2.namedWindow(args.camera, cv2.WINDOW_NORMAL)
cv2.setMouseCallback(args.camera, on_click)
redraw()
print(__doc__)
while True:
    k = cv2.waitKey(50) & 0xFF
    if k == ord("u") and img_pts:
        img_pts.pop(); floor_pts.pop(); redraw()
    elif k == ord("q"):
        raise SystemExit("Quit without saving")
    elif k == ord("s"):
        if len(img_pts) < 4:
            print("Need at least 4 points"); continue
        break
cv2.destroyAllWindows()

H, _ = cv2.findHomography(np.float32(img_pts), np.float32(floor_pts), 0)
proj = cv2.perspectiveTransform(np.float32([img_pts]), H)[0]
err = np.linalg.norm(proj - np.float32(floor_pts), axis=1)
print(f"Fit error per point (cm): {np.round(err, 1).tolist()}  -> mean {err.mean():.1f} cm")
if err.mean() > 15:
    print("WARNING: error is high - check for a mistyped point (press u to undo next time).")

entry = {"image_points": img_pts, "floor_points": floor_pts}
ans = input("Optional parallax fix - camera floor position and height in cm 'x y h' (Enter to skip): ").split()
if len(ans) == 3:
    entry["cam_pos_cm"] = [float(ans[0]), float(ans[1])]
    entry["cam_height_cm"] = float(ans[2])

data = {}
if os.path.exists(out_path):
    with open(out_path) as f:
        data = json.load(f)
data[args.camera] = entry
os.makedirs(os.path.dirname(out_path) or ".", exist_ok=True)
with open(out_path, "w") as f:
    json.dump(data, f, indent=2)
print(f"Saved calibration for '{args.camera}' to {out_path}")
