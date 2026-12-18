"""Deebot Vision tracker.

* Reads all cameras from go2rtc, finds the ArUco marker on the robot,
  converts it to a floor position + heading (cm / degrees).
* Publishes the pose to MQTT (auto-creates sensors in Home Assistant).
* Draws a coverage map of where the robot has been while cleaning.
* Listens on MQTT for "go to" requests and steers the robot there with
  short move pulses, checking the cameras after every pulse, then starts
  a Spot clean.

MQTT topics (base = deebot_vision):
  base/pose      JSON {x, y, heading, camera, age}        (published)
  base/status    text: idle / navigating / arrived / failed:...  (published)
  base/goto      JSON {"zone": "near_tv"} or {"x": 300, "y": 200}  (subscribe)
  base/cancel    anything                                  (subscribe)
"""
import json
import math
import threading
import time

import cv2
import numpy as np
import paho.mqtt.client as mqtt

from common import (HomeAssistant, detect_marker, heading_deg, load_config,
                    load_geometries, make_detector, now, wrap_deg)

cfg = load_config()
BASE = cfg["mqtt"]["base_topic"]
MARKER_ID = cfg["marker"]["id"]


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


# ----------------------------------------------------------------- cameras
class CameraWorker(threading.Thread):
    """Keeps reading one RTSP stream; stores the latest marker detection."""

    def __init__(self, name, geom):
        super().__init__(daemon=True)
        self.name, self.geom = name, geom
        self.url = f"{cfg['rtsp_base'].rstrip('/')}/{name}"
        _, self.detector = make_detector(cfg)
        self.latest = None          # (t, floor_xy, heading, area)
        self.lock = threading.Lock()

    def run(self):
        while True:
            cap = cv2.VideoCapture(self.url, cv2.CAP_FFMPEG)
            if not cap.isOpened():
                log(f"[{self.name}] cannot open stream, retrying in 10 s")
                time.sleep(10)
                continue
            log(f"[{self.name}] stream open")
            n = 0
            while True:
                ok, frame = cap.read()
                if not ok:
                    log(f"[{self.name}] stream lost")
                    break
                n += 1
                if n % 3:            # ~5 detections/s on a 15 fps stream; saves CPU
                    continue
                det = detect_marker(self.detector, frame, MARKER_ID)
                if det is None:
                    continue
                center, front, area = det
                c = self.geom.to_floor(center)
                f = self.geom.to_floor(front)
                with self.lock:
                    self.latest = (now(), c, heading_deg(c, f), area)
            cap.release()
            time.sleep(2)

    def get(self):
        with self.lock:
            return self.latest


def fused_pose(workers, max_age=1.0):
    """Weighted mix of all cameras that saw the robot recently."""
    t = now()
    dets = [(w.name, d) for w in workers if (d := w.get()) and t - d[0] <= max_age]
    if not dets:
        return None
    wsum = sum(d[3] for _, d in dets)
    x = sum(d[1][0] * d[3] for _, d in dets) / wsum
    y = sum(d[1][1] * d[3] for _, d in dets) / wsum
    sx = sum(math.sin(math.radians(d[2])) * d[3] for _, d in dets)
    cx = sum(math.cos(math.radians(d[2])) * d[3] for _, d in dets)
    best = max(dets, key=lambda nd: nd[1][3])[0]
    age = t - max(d[0] for _, d in dets)
    return {"x": round(float(x), 1), "y": round(float(y), 1),
            "heading": round(math.degrees(math.atan2(sx, cx)), 1),
            "camera": best, "age": round(age, 2)}


# ----------------------------------------------------------------- coverage
class Coverage:
    def __init__(self):
        f = cfg["floor"]
        self.cell = f["cell_cm"]
        self.grid = np.zeros((int(f["height_cm"] / self.cell), int(f["width_cm"] / self.cell)), np.uint8)
        self.r = max(1, int(cfg["robot"]["radius_cm"] / self.cell))
        self.trail = []

    def reset(self):
        self.grid[:] = 0
        self.trail.clear()

    def mark(self, x, y):
        cx, cy = int(x / self.cell), int(y / self.cell)
        cv2.circle(self.grid, (cx, cy), self.r, 255, -1)
        self.trail.append((cx, cy))
        self.trail = self.trail[-2000:]

    def save(self, pose):
        scale = 4
        img = cv2.resize(self.grid, None, fx=scale, fy=scale, interpolation=cv2.INTER_NEAREST)
        img = cv2.cvtColor(img, cv2.COLOR_GRAY2BGR)
        img[np.all(img == 0, axis=2)] = (40, 40, 40)
        img[np.all(img == 255, axis=2)] = (90, 170, 90)
        for i in range(0, img.shape[1], int(60 / self.cell * scale)):   # 60 cm tile grid
            cv2.line(img, (i, 0), (i, img.shape[0]), (70, 70, 70), 1)
        for i in range(0, img.shape[0], int(60 / self.cell * scale)):
            cv2.line(img, (0, i), (img.shape[1], i), (70, 70, 70), 1)
        if len(self.trail) > 1:
            pts = np.int32(self.trail) * scale
            cv2.polylines(img, [pts], False, (255, 200, 0), 1)
        for name, z in cfg.get("zones", {}).items():
            p = (int(z["x"] / self.cell * scale), int(z["y"] / self.cell * scale))
            cv2.drawMarker(img, p, (0, 200, 255), cv2.MARKER_CROSS, 16, 2)
            cv2.putText(img, name, (p[0] + 8, p[1] - 8), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (0, 200, 255), 1)
        if pose:
            p = (int(pose["x"] / self.cell * scale), int(pose["y"] / self.cell * scale))
            cv2.circle(img, p, self.r * scale, (0, 0, 255), 2)
            a = math.radians(pose["heading"])
            q = (int(p[0] + math.cos(a) * self.r * scale * 1.6), int(p[1] + math.sin(a) * self.r * scale * 1.6))
            cv2.arrowedLine(img, p, q, (0, 0, 255), 2, tipLength=0.3)
        cv2.imwrite(cfg["coverage_image"], img)


# --------------------------------------------------------------- navigation
class Navigator:
    def __init__(self, ha, workers, publish_status):
        self.ha, self.workers, self.status = ha, workers, publish_status
        self.nav = cfg["navigation"]
        self.move = cfg["move"]
        self.cancel = threading.Event()
        self.thread = None
        self.left_sign = None   # +1 if "left" increases heading in floor coords, learned on first turn

    def start(self, x, y):
        self.stop()
        self.cancel.clear()
        self.thread = threading.Thread(target=self._run, args=(x, y), daemon=True)
        self.thread.start()

    def stop(self):
        if self.thread and self.thread.is_alive():
            self.cancel.set()
            self.thread.join(timeout=5)

    def _pose(self):
        """Wait (up to lost_timeout) for a fresh pose."""
        t0 = now()
        while now() - t0 < self.nav["lost_timeout_s"]:
            if self.cancel.is_set():
                return None
            p = fused_pose(self.workers, max_age=0.6)
            if p:
                return p
            time.sleep(0.2)
        return None

    def _pulse(self, which):
        self.ha.send(self.move[which])
        time.sleep(self.nav["pulse_seconds"])
        self.ha.send(self.move["stop"])
        time.sleep(0.6)    # let the camera frames catch up

    def _run(self, tx, ty):
        try:
            self.status(f"navigating to {tx:.0f},{ty:.0f}")
            st = self.ha.vacuum_state()["state"]
            if st == "cleaning":
                self.ha.service("vacuum", "stop")
                time.sleep(2)
            t_start, last_progress, last_dist = now(), now(), None
            while not self.cancel.is_set():
                if now() - t_start > self.nav["goal_timeout_s"]:
                    return self.status("failed: timeout")
                p = self._pose()
                if p is None:
                    self.ha.send(self.move["stop"])
                    return self.status("failed: robot not visible to any camera")
                dx, dy = tx - p["x"], ty - p["y"]
                dist = math.hypot(dx, dy)
                if dist <= self.nav["arrive_cm"]:
                    self.ha.send(self.move["stop"])
                    if self.nav["spot_clean_on_arrival"]:
                        self.ha.service("vacuum", "clean_spot")
                    return self.status("arrived")
                # stuck detection: no progress for 30 s -> give up
                if last_dist is None or dist < last_dist - 5:
                    last_dist, last_progress = dist, now()
                elif now() - last_progress > 30:
                    self.ha.send(self.move["stop"])
                    return self.status("failed: stuck")

                err = wrap_deg(math.degrees(math.atan2(dy, dx)) - p["heading"])
                if abs(err) > self.nav["heading_tolerance_deg"]:
                    if self.left_sign is None:
                        h0 = p["heading"]
                        self._pulse("left")
                        p2 = self._pose()
                        if p2:
                            d = wrap_deg(p2["heading"] - h0)
                            if abs(d) > 3:
                                self.left_sign = 1 if d > 0 else -1
                                log(f"learned: 'left' turn changes heading by {d:+.0f} deg")
                        continue
                    self._pulse("left" if err * self.left_sign > 0 else "right")
                else:
                    self._pulse("forward")
            self.ha.send(self.move["stop"])
            self.status("cancelled")
        except Exception as e:   # keep the tracker alive whatever HA says
            log("navigation error:", e)
            self.status(f"failed: {e}")


# --------------------------------------------------------------------- main
def main():
    geoms = load_geometries(cfg)
    missing = [c for c in cfg["cameras"] if c not in geoms]
    if missing:
        log(f"WARNING: no calibration for {missing} - run calibrate.py for them")
    workers = [CameraWorker(n, geoms[n]) for n in cfg["cameras"] if n in geoms]
    if not workers:
        raise SystemExit("No calibrated cameras. Run calibrate.py first.")
    for w in workers:
        w.start()

    ha = HomeAssistant(cfg)
    client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2, client_id="deebot_vision")
    client.will_set(f"{BASE}/available", "offline", retain=True)

    def publish_status(s):
        log("status:", s)
        client.publish(f"{BASE}/status", s, retain=True)

    nav = Navigator(ha, workers, publish_status)

    def on_connect(c, *_):
        c.publish(f"{BASE}/available", "online", retain=True)
        c.subscribe([(f"{BASE}/goto", 0), (f"{BASE}/cancel", 0)])
        dev = {"identifiers": ["deebot_vision"], "name": "Deebot Vision"}
        sensors = {
            "x": ("Robot X", "cm", "{{ value_json.x }}", f"{BASE}/pose"),
            "y": ("Robot Y", "cm", "{{ value_json.y }}", f"{BASE}/pose"),
            "heading": ("Robot heading", "°", "{{ value_json.heading }}", f"{BASE}/pose"),
            "camera": ("Robot seen by", None, "{{ value_json.camera }}", f"{BASE}/pose"),
            "status": ("Navigation status", None, "{{ value }}", f"{BASE}/status"),
        }
        for key, (name, unit, tpl, topic) in sensors.items():
            conf = {"name": name, "unique_id": f"deebot_vision_{key}", "state_topic": topic,
                    "value_template": tpl, "availability_topic": f"{BASE}/available", "device": dev}
            if unit:
                conf["unit_of_measurement"] = unit
            c.publish(f"homeassistant/sensor/deebot_vision/{key}/config", json.dumps(conf), retain=True)
        log("MQTT connected")

    def on_message(c, _u, msg):
        if msg.topic.endswith("/cancel"):
            nav.stop()
            return
        try:
            req = json.loads(msg.payload or b"{}")
            if "zone" in req:
                z = cfg["zones"][req["zone"]]
                x, y = z["x"], z["y"]
            else:
                x, y = float(req["x"]), float(req["y"])
        except Exception as e:
            publish_status(f"failed: bad goto request ({e})")
            return
        nav.start(x, y)

    client.on_connect, client.on_message = on_connect, on_message
    client.connect(cfg["mqtt"]["host"], cfg["mqtt"]["port"])
    client.loop_start()
    publish_status("idle")

    cov = Coverage()
    vac_state, last_state_poll, last_save, last_pub = None, 0, 0, 0
    while True:
        t = now()
        if t - last_state_poll > 5:
            try:
                s = ha.vacuum_state()["state"]
                if s == "cleaning" and vac_state in ("docked", "idle", "returning", None):
                    cov.reset()              # new cleaning run -> fresh coverage map
                vac_state = s
            except Exception as e:
                log("HA state poll failed:", e)
            last_state_poll = t
        pose = fused_pose(workers)
        if pose:
            if vac_state == "cleaning":
                cov.mark(pose["x"], pose["y"])
            if t - last_pub > 0.5:
                client.publish(f"{BASE}/pose", json.dumps(pose), retain=True)
                last_pub = t
        if t - last_save > 5:
            cov.save(pose)
            last_save = t
        time.sleep(0.2)


if __name__ == "__main__":
    main()
