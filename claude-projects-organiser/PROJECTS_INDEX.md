# Claude projects: full inventory

Built 18 Dec 2026 from:
- 6 Claude Code sessions: 3D printer/workshop, ESP32 OBD on Pi, Ecovacs vacuum, KVN site, Varadharaja site, and this one
- 14 GitHub repos (gearsganesh/*)
- 2 claude.ai artifacts

**Not covered:** ordinary claude.ai chat conversations. No tool here can read them. If some projects exist only there, list them and they can be added to the right folder.

**Total: 24 individual projects in 7 groups.**
- 9 active / in progress
- 13 built and deployed (dormant)
- 2 planned

Target layout on your PC: `E:\claude projects\<group>\<project>\`. Run `organise.ps1` to build it.

---

## 01 · Gearsmotortune: automotive workshop & hardware (all for Gearsmotortune)

The ESP32, ELM327, Pi 4, Pi Zero, K-TAG/KESS, ThinkDiag and 3D printer all serve this business. Several chats mix these devices together, so they are split out here.

| # | Project | Hardware / stack | Status | Where it lives |
|---|---|---|---|---|
| 1 | **Gearsmotortune website** | Static site on Vercel, Media Room subdomain | 🔵 ACTIVE | GitHub `Gearsmotortune` (main + development) |
| 2 | **Gearsmotortune head-unit app** | Android APK v0.10.0 (TS18 head unit), Race ECU dashboard, OBD mapping | 🟢 Built | `D:\Projects\Headunit ts18\1 - App (final APK)\` |
| 3 | **ESP32 OBD cluster** | ESP32 + 2.8" TFT + XPT2046 touch + BLE ELM327, LVGL 9 | 🟢 Working on bench | `D:\claude-work\esp32 obd\` and Pi `~/apps/esp32-obd` |
| 4 | **Nova-box: Pi 4 master hub** | Pi 4 (192.168.0.132), PlatformIO, Pi Connect, OctoPrint | 🟢 Running | Pi 4 + `~/catalog/repos` (17 repos) |
| 5 | **Wireless 3D printer control** | Ender 3 V2 + OctoPrint on the Pi, PrusaSlicer/OpenSCAD on the PC | 🟡 Working; print issues | Pi scripts + `D:\claude-work\printer-projects\*.ini` |
| 6 | **3D print: TFT/ESP32 enclosure** | Bezel + body | 🟡 Bezel done; body print failing | `D:\claude-work\printer-projects\tft-esp32-case\` |
| 7 | **3D print: compact Pi 4 case** | Holds Pi 4, 2.8" TFT on top, ESP32 + Pi Zero in the base; 92×66×51 mm | 🔵 Design rendered; STLs not exported | `D:\claude-work\printer-projects\pi4-case\` |
| 8 | **Pi Zero slave modules** | Pi Zero W / 2W payloads from the catalog | ⚪ Planned | Pi `~/catalog/repos` |
| 9 | **Software-based workshop: ECU tuning & diagnostics** | K-TAG/KESS on USB, ThinkDiag Bluetooth, laptop software | 🔵 STARTED 18 Dec | Laptop |

Notes for this group:
- **Project 3:** the GitHub repo `esp32-obd-cluster` exists but is **EMPTY**. The code lives only on the PC and on the Pi. Push it.
- **Project 4:** the module catalog has 17 repos: OBD (WiCAN, ELMduino), CAN tools, Wi-Fi/BLE tools and Pi Zero payloads.
- **Project 5:** the nozzle sags under load. A PID autotune is still pending your approval.
- **Project 7:** a 3-part stack (base, deck, lid). Its fit is untested.
- **Open request on project 1:** a futuristic redesign; services content (hybrid/EV battery restoration, DEF/EGR); a Race-ECU-style cluster on the site; a free app download.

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
