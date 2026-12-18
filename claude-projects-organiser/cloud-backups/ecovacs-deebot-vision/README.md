# Deebot Vision

The three Mi 360° 2K Pro cameras act as "eyes" for the Deebot 500, which has
no map and no sense of its own position.

```
3× Mi 2K Pro ──► go2rtc ──RTSP──► tracker.py ──MQTT──► Home Assistant ──► Google Home
                                     │  finds ArUco marker on robot          (voice)
                                     │  → floor position + heading
                                     │  → coverage map
                                     └─ go-to: turn/forward pulses ──► HA ──► Deebot 500
```

All of it runs on the old laptop (i5, 8 GB) with Debian Linux and Docker.

---

## Step 0: get the cameras online

All three cameras currently show **Offline** in both Mi Home and Google Home.
Power-cycle them. If that doesn't help, remove and re-add them in Mi Home on
the same Wi-Fi as the robot (`Gears5g`; the cameras need 2.4 GHz). Nothing
below works until live view works in Mi Home.

## Step 1: install Linux on the laptop (wipes Windows)

1. On another PC, download the **Debian 13 "netinst" amd64** ISO and write it
   to a USB stick with balenaEtcher or Rufus.
2. Boot the laptop from the USB (usually F12 / F9 / Esc at power-on). If it
   refuses, turn off Secure Boot in the BIOS.
3. In the installer, choose **Xfce** as the desktop (light, and lets you run
   the calibration tool on the laptop screen) plus **SSH server**.
4. Give the laptop a fixed IP in your router (e.g. 192.168.0.50). Ethernet
   is best; Wi-Fi works.
5. Keep it running with the lid closed:
   ```bash
   sudo sed -i 's/^#\?HandleLidSwitch=.*/HandleLidSwitch=ignore/' /etc/systemd/logind.conf
   sudo sed -i 's/^#\?HandleLidSwitchExternalPower=.*/HandleLidSwitchExternalPower=ignore/' /etc/systemd/logind.conf
   sudo systemctl restart systemd-logind
   ```
   The battery then acts as a free backup power supply.
6. Install Docker:
   ```bash
   sudo apt update && sudo apt install -y curl git python3-venv
   curl -fsSL https://get.docker.com | sudo sh
   sudo usermod -aG docker $USER   # log out and back in afterwards
   ```

## Step 2: start the stack

Copy this `deebot-vision` folder to the laptop (USB stick or `git`), then:

```bash
cd deebot-vision
mkdir -p data homeassistant/packages
cp .env.example .env
docker compose up -d homeassistant go2rtc mosquitto
```

(The tracker is started later, after calibration.)

## Step 3: Home Assistant

1. Open `http://<laptop-ip>:8123` and create your account.
2. **Settings → Devices & services → Add integration → Ecovacs**, then log in
   with your Ecovacs account. The Deebot 500 should appear. Note its entity
   id (e.g. `vacuum.deebot_500`) and put it in `tracker/config.yaml`
   → `vacuum_entity`.
3. **Add integration → MQTT**, broker `127.0.0.1`, port `1883`.
4. Profile (bottom left) → **Security → Long-lived access tokens → Create**.
   Paste the token into `.env` as `HA_TOKEN=...`.
5. Copy `homeassistant/deebot_vision_package.yaml` to
   `homeassistant/packages/deebot_vision.yaml`, add the `packages:` line shown
   at the top of that file to `homeassistant/configuration.yaml`, then restart HA.

## Step 4: camera video (go2rtc)

1. Open `http://<laptop-ip>:1984` → **Add → Xiaomi**, and log in with your
   Xiaomi account (it may send a code by SMS or email).
2. Add all three cameras. In `go2rtc/go2rtc.yaml`, rename the streams to
   `hall`, `living`, `balcony`, then `docker compose restart go2rtc`.
3. Check that each one plays in the go2rtc web page.

> ⚠️ This is the riskiest step. go2rtc's Xiaomi support covers most Mi Home
> cameras, but the 2K Pro isn't on a confirmed-working list. If it fails,
> tell me the error and we'll try the **Xiaomi Miot Auto** integration instead.

## Step 5: marker on the robot

Print `marker.png` at **100% scale** (the black square should measure 15 cm).
Glue it flat on top of the Deebot with the **arrow pointing at the front
bumper** (the curved front edge that moves when you press it). A matte
paper print or a laminated sheet avoids glare from ceiling lights.

## Step 6: calibrate each camera

The floor tiles (~60 cm) make this easy. Pick one tile corner as the origin
`0,0`. x runs along one wall and y along the other, both in cm.

```bash
cd deebot-vision/tracker
python3 -m venv ~/dv && ~/dv/bin/pip install opencv-contrib-python numpy requests pyyaml paho-mqtt
~/dv/bin/python calibrate.py hall --go2rtc http://127.0.0.1:1984 --out ../data/calibration.json
~/dv/bin/python calibrate.py living  --go2rtc http://127.0.0.1:1984 --out ../data/calibration.json
~/dv/bin/python calibrate.py balcony --go2rtc http://127.0.0.1:1984 --out ../data/calibration.json
```

Click 6–8 tile corners spread across each view and type their positions
(e.g. `120 240` = 2 tiles across, 4 tiles down). Points seen by two cameras
must use the **same** coordinates, so all cameras share one floor map.
Mean error under ~10 cm is good.

**Important:** don't pan or tilt the cameras after calibrating (in Mi Home,
turn off motion tracking / auto-patrol). If a camera moves, the calibration
for it is wrong and must be redone.

Then set `floor.width_cm`/`height_cm` and your named `zones` in `config.yaml`.

## Step 7: can the robot be steered?

Put the robot on open floor, off the dock:

```bash
export $(cat ../.env) && ~/dv/bin/python test_move.py
# if nothing moved:
export $(cat ../.env) && ~/dv/bin/python test_move.py --preset B
```

- **Moves work** → the go-to feature works fully.
- **Moves don't work** → tracking, the coverage map, "lost robot" alerts and
  start/stop automations still work. Send me the HA log lines from
  Settings → System → Logs and I'll look for the right command.

## Step 8: run the tracker

```bash
cd deebot-vision
docker compose up -d --build tracker
docker logs -f deebot-tracker
```

In Home Assistant you'll now have:
- **Robot X / Y / heading / seen by** sensors and a **Navigation status** sensor
- A **Deebot coverage map** camera showing a live map of where it has cleaned
- Scripts **"Deebot: go to hall and spot-clean"** etc.

## Step 9: Google Home

Your Deebot is already linked to Google Home directly, so "Hey Google, start
the vacuum" keeps working. To use the new go-to scripts by voice, link Home
Assistant to Google:
- **Easy:** Home Assistant Cloud (Nabu Casa, paid subscription). Expose the
  scripts, then say "Hey Google, activate Deebot go to hall".
- **Free:** the manual Google Assistant integration. It needs a Google Cloud
  project and HTTPS access to HA from the internet (fiddlier).

---

## Notes and limits

- Tested in simulation, not with your hardware yet: marker detection plus
  calibration gave <1 cm position and ~3° heading error, and the go-to
  controller reached its target. Real cameras will be noisier (lighting,
  motion blur, distance).
- A 15 cm marker becomes too small to detect at roughly 5–6 m from a
  1080p/2K camera. In far corners, the robot may go unseen.
- Under the bed or sofa, the robot is invisible. The tracker stops steering
  after `lost_timeout_s` and reports `failed: robot not visible`.
- The tracker learns which way "left" turns on its first turn, so you don't
  need to get the axis directions right.
- MQTT has no password and is meant for your home network only. Don't
  forward port 1883 on your router.
