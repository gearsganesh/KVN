"""Create a printable ArUco marker to stick on top of the Deebot.

    python make_marker.py            -> marker.png (print at 100% scale)

The marker is 15 cm wide plus a white border, which fits on the Deebot 500 lid.
Draws an arrow under it: point the arrow at the robot's FRONT bumper.
"""
import cv2
import numpy as np

from common import load_config

DPI = 300
MARKER_CM = 15
BORDER_CM = 1.5

cfg = load_config()
d = cv2.aruco.getPredefinedDictionary(getattr(cv2.aruco, cfg["marker"]["dictionary"]))
px = int(MARKER_CM / 2.54 * DPI)
border = int(BORDER_CM / 2.54 * DPI)
marker = cv2.aruco.generateImageMarker(d, cfg["marker"]["id"], px)

page = np.full((px + 2 * border + 250, px + 2 * border), 255, np.uint8)
page[border:border + px, border:border + px] = marker
y = border + px + 60
cx = page.shape[1] // 2
cv2.arrowedLine(page, (cx, y + 150), (cx, y), 0, 12, tipLength=0.4)
cv2.putText(page, "FRONT", (cx + 40, y + 110), cv2.FONT_HERSHEY_SIMPLEX, 2.5, 0, 6)
cv2.imwrite("marker.png", page)
print(f"Wrote marker.png - print at {DPI} DPI / 100% scale; black square should measure {MARKER_CM} cm.")
