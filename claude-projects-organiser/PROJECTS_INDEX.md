# Claude projects: full inventory

Built 18 Dec 2026 from:
- 6 Claude Code sessions: 3D printer/workshop, ESP32 OBD on Pi, Ecovacs vacuum, KVN site, Varadharaja site, and this one
- 14 GitHub repos (gearsganesh/*)
- 2 claude.ai artifacts

**Not covered:** ordinary claude.ai chat conversations. No tool here can read them. If some projects exist only there, list them and they can be added to the right folder.

**Total: 24 individual projects in 7 groups. Group 01 (Gearsmotortune) is split into 4 parts: A business & software, B embedded electronics, C 3D printing, D workshop diagnostics.**
- 9 active / in progress
- 13 built and deployed (dormant)
- 2 planned

Target layout on your PC: `E:\claude projects\<group>\<project>\`. Run `organise.ps1` to build it.

---

## 01 · Gearsmotortune: automotive workshop & hardware

Everything in this group serves the Gearsmotortune business. The mixed chats (3D printer, ELM327, 2.8" TFT, ESP32, Pi) are split into 4 parts. Each project lists the hardware, software and printed pieces it is made of.

### Part A · Business & software (`01-Gearsmotortune\A-Business-Software`)

| # | Project | Status | Made of | Where |
|---|---|---|---|---|
| 1 | **Gearsmotortune website** | 🔵 ACTIVE | Static site on Vercel + Media Room subdomain; content (services: hybrid/EV battery restoration, DEF/EGR); Race-ECU-style cluster section; free app download page | GitHub `Gearsmotortune` (main + development) |
| 2 | **Gearsmotortune head-unit app** | 🟢 Built | Android APK v0.10.0 for TS18 head unit; Race ECU dark theme; OBD PID decode + channel table; Etios Liva drivetrain constants | `D:\Projects\Headunit ts18\1 - App (final APK)\` |

Open requests on project 1: the futuristic redesign, the new services content, a Race-ECU cluster built from project 2's design, and project 2's APK offered as a free download.

### Part B · Embedded electronics (`01-Gearsmotortune\B-Embedded-Electronics`)

| # | Project | Status | Made of | Where |
|---|---|---|---|---|
| 3 | **ESP32 OBD cluster** | 🟢 Working on bench | **Hardware:** ESP32 (CH340), 2.8" TPM408 TFT (320×240 landscape), XPT2046 touch, BLE ELM327 adapter. **Firmware:** PlatformIO, LVGL 9 + LovyanGFX + NimBLE. **UI:** Race ECU page, sporty colours, tap-left/right paging, read/clear codes. **Profile:** Etios Liva (redline 4500) | `D:\claude-work\esp32 obd\` + Pi `~/apps/esp32-obd` |
| 4 | **Nova-box: Pi 4 master hub** | 🟢 Running | Pi 4 (Debian 13, 192.168.0.132) as build/flash host; PlatformIO venv; Raspberry Pi Connect (remote desktop + shell); hosts OctoPrint for part C; module catalog of 17 repos (OBD, CAN, Wi-Fi/BLE, IT tools, Pi Zero payloads) | Pi `~/apps`, `~/catalog/repos` |
| 5 | **Pi Zero slave modules** | ⚪ Planned | Pi Zero W / 2W flashed from the hub's catalog | Pi `~/catalog/repos` |

The GitHub repo `esp32-obd-cluster` is **EMPTY**, so project 3's code is not backed up. Push it.

### Part C · 3D printing (`01-Gearsmotortune\C-3D-Printing`)

| # | Project | Status | Made of | Where |
|---|---|---|---|---|
| 6 | **Wireless 3D printer setup** | 🟡 Working; print issues | Creality Ender 3 V2 (metal extruder arm); OctoPrint 2.0.3 on the Pi (temperature polling, serial log); PrusaSlicer 2.9.8 + OpenSCAD on the PC; PLA profiles `ender3v2_pla(_slow).ini`; Pi push/flush/cycle scripts | Pi `~` + `D:\claude-work\printer-projects\` |
| 7 | **TFT/ESP32 enclosure** (for project 3) | 🟡 Bezel done; body failing | Bezel ✅; body (many G-code variants, under-extrusion/feed issues) | `D:\claude-work\printer-projects\tft-esp32-case\` |
| 8 | **Compact Pi 4 case** (for projects 3–5) | 🔵 Design rendered | 3 printed parts: base (ESP32 + Pi Zero), deck (Pi 4), lid (2.8" TFT); 92×66×51 mm; `pi4_case.scad` + renders; STLs not exported yet | `D:\claude-work\printer-projects\pi4-case\` |

Printer to-dos: a PID autotune (waiting for your approval), drying the filament, and fixing the extruder feed.

### Part D · Workshop diagnostics & ECU tuning (`01-Gearsmotortune\D-Workshop-Diagnostics`)

| # | Project | Status | Made of | Where |
|---|---|---|---|---|
| 9 | **ECU tuning & diagnostics: software-based workshop** | 🔵 STARTED 18 Dec | K-TAG/KESS ECU programmer (standalone + laptop software); ThinkDiag Bluetooth scan tool; ELM327 adapter (shared with project 3); service lines: hybrid/EV battery restoration, DEF/EGR work | Laptop |

### How the parts connect

```
A  Website ──shows──> app download + cluster demo <── A  Head-unit app (Race ECU design)
                                                          │ design reused
B  Pi 4 hub ──builds/flashes──> ESP32 OBD cluster <──────┘
      │  └──> Pi Zero modules         ▲ ELM327 (also used in D)
      └──hosts OctoPrint──> C  3D printer ──prints──> enclosure / Pi 4 case (for B)
D  K-TAG + ThinkDiag ──> workshop services listed on A website
```

## 02 · KVN Group

| # | Project | Stack | Status | Where |
|---|---|---|---|---|
| 10 | **KVN Weddings & Conventions** (public site + manager/admin PWA) | Static + Supabase, Muhurtham DB 2026–2040 | 🔵 ACTIVE | GitHub `KVN` (main + `claude/intelligent-bohr-kenpfy`) |
| 11 | **KVNhub** (KVN Group corporate site) | Next.js | 🟢 Deployed | GitHub `KVNhub` |
| 12 | **Varadharaja Cinemas** website | Static + `/api/showtimes`, WebGL | 🔵 ACTIVE | GitHub `Varadarajacinemas` (main, `logo-update`, `claude/optimistic-turing-a283n9`) + roadmap doc (backed up) |

Notes for this group:
- **Project 10:** the performance/UX session stopped at the usage limit. Its branch is pushed but not merged.
- **Project 12:** the functionality/UX session also stopped at the limit. Its branch is pushed.

## 03 · LIVYA healthcare

| # | Project | Stack | Status | Where |
|---|---|---|---|---|
| 13 | **LIVYA HIMS** (V8.2.6 + Metabolic Reset) | Supabase backend | 🟢 Deployed | GitHub `Livya-Hims` (main, `supabase-backend`) |
| 14 | **LIVYA Assist** (patient coordination PWA, EN/AR) | React + Vite + Supabase | 🟢 Deployed (5 Dec) | GitHub `livya-assist` (4 branches) |
| 15 | **LIVYA Smart Learn** | Expo / React Native | 🟢 Deployed (5 Dec) | GitHub `livyasmartlearn` |
| 16 | **LIVYA GCC** landing + assist page | Static | 🟢 Deployed | GitHub `Livyagcc` |
| 17 | **Livya Cure Hub** (weight-loss clinic page) | Static | 🟢 Deployed | GitHub `Livyacurehub` |

## 04 · Client & other websites

| # | Project | Stack | Status | Where |
|---|---|---|---|---|
| 18 | **DMC: Duraimohan Classics** | React + Supabase, admin | 🟢 Deployed | GitHub `DMC` |
| 19 | **Be The One** (RNA bioengineering) | Static `public_html` | 🟢 Uploaded | GitHub `BeTheOne` (1.3 GB) |
| 20 | **FixTechBro** | Static + Vercel API (enquiry email) | 🟢 Deployed | GitHub `fixtechbro` |
| 21 | **Vintage Miles** (automotive restorations) | Static | 🟢 Deployed | GitHub `vintage-miles` |

## 05 · Home automation

| # | Project | Stack | Status | Where |
|---|---|---|---|---|
| 22 | **Deebot vision**: Ecovacs Deebot 500 steered from Xiaomi Mi 2K Pro camera feeds | Old laptop running HA + go2rtc + MQTT + OpenCV ArUco tracker | ⚪ Code written, not deployed | Cloud only. Partly recovered to `cloud-backups/ecovacs-deebot-vision`. The full `deebot-vision.zip` was sent to your phone on 10 Dec |

## 06 · Design systems

| # | Project | Status | Where |
|---|---|---|---|
| 23 | **NOVA Design System** | 🟢 Done | claude.ai artifact (backed up to `cloud-backups/nova-design-system`) |

## 07 · Admin / organisation

| # | Project | Status |
|---|---|---|
| 24 | This inventory + `E:\claude projects` organisation | 🔵 This session |

---

## Things at risk (fix first)

1. **ESP32 OBD cluster code is not on GitHub.** The repo is empty. The only copies are on `D:\claude-work\esp32 obd` and the Pi.
2. **3D printer designs, slicer profiles and Pi scripts are local only.** They are in `D:\claude-work\printer-projects` and Pi `~`.
3. **Ecovacs deebot-vision:**
   - The cloud container is gone.
   - 5 files were recovered from the transcript: README and 4 tracker scripts.
   - `config.yaml`, `common.py`, docker-compose, go2rtc and HA config are only in the zip you received on 10 Dec. Keep that zip.
4. **Two website branches are waiting to be merged:**
   - KVN `claude/intelligent-bohr-kenpfy`
   - Varadharaja `claude/optimistic-turing-a283n9`
