<#
  Builds E:\claude projects into one folder per project, grouped as in PROJECTS_INDEX.md.

  What it does:
  - COPIES local folders. It never moves or deletes anything.
  - Clones each GitHub repo with all its branches. If a repo is already there, it fetches instead.
  - Copies the cloud backups from this folder.
  - With -IncludePi, copies the project files off the nova-box Pi too.

  Run from this folder in PowerShell:
      powershell -ExecutionPolicy Bypass -File .\organise.ps1
      powershell -ExecutionPolicy Bypass -File .\organise.ps1 -IncludePi
#>
param(
  [string]$Root = 'E:\claude projects',
  [switch]$IncludePi,
  [string]$PiHost = 'nova-box'   # ssh alias from ~/.ssh/config (gearspi@192.168.0.132)
)
$ErrorActionPreference = 'Continue'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$GH = 'https://github.com/gearsganesh'

# Group\Project = @{ repo = 'name' ; local = @('paths to copy') ; pi = @('remote paths') ; cloud = 'backup subfolder' ; note = '...' }
$P = [ordered]@{
 '01-Gearsmotortune\A-Business-Software\01-gearsmotortune-website'   = @{ repo='Gearsmotortune'; note='Business website. ACTIVE: futuristic redesign, services, Race-ECU cluster, free app download.' }
 '01-Gearsmotortune\A-Business-Software\02-headunit-app'             = @{ local=@('D:\Projects\Headunit ts18'); note='Gearsmotortune head-unit Android app (APK 0.10.0), Race ECU dashboard.' }
 '01-Gearsmotortune\B-Embedded-Electronics\03-esp32-obd-cluster'        = @{ repo='esp32-obd-cluster'; local=@('D:\claude-work\esp32 obd'); pi=@('~/apps/esp32-obd'); note='ESP32 + 2.8in TFT + BLE ELM327 cluster (LVGL). GitHub repo is EMPTY: push this code.' }
 '01-Gearsmotortune\B-Embedded-Electronics\04-nova-box-pi4-hub'         = @{ pi=@('~/catalog/CATALOG.md','~/*.sh'); note='Pi 4 master hub: PlatformIO, Pi Connect, OctoPrint, 17-repo module catalog in ~/catalog/repos (not copied, 2 GB).' }
 '01-Gearsmotortune\C-3D-Printing\06-3d-printer-octoprint'     = @{ local=@('D:\claude-work\printer-projects\ender3v2_pla.ini','D:\claude-work\printer-projects\ender3v2_pla_slow.ini'); note='Ender 3 V2 via OctoPrint on the Pi. Pi push/flush scripts are under B\04 when -IncludePi is used.' }
 '01-Gearsmotortune\C-3D-Printing\07-tft-esp32-enclosure'   = @{ local=@('D:\claude-work\printer-projects\tft-esp32-case'); note='Bezel printed OK; body print had feed problems.' }
 '01-Gearsmotortune\C-3D-Printing\08-pi4-compact-case'      = @{ local=@('D:\claude-work\printer-projects\pi4-case'); note='Stacked Pi4 + TFT + ESP32 + Pi Zero case, 92x66x51 mm. Next: approve design, export STLs.' }
 '01-Gearsmotortune\B-Embedded-Electronics\05-pi-zero-slave-modules'    = @{ note='Planned. Payload repos live on the Pi in ~/catalog/repos.' }
 '01-Gearsmotortune\D-Workshop-Diagnostics\09-ecu-tuning-ktag-thinkdiag'= @{ note='Started 18 Dec 2026: K-TAG/KESS on USB + ThinkDiag BT; software workshop.' }
 '02-KVN-Group\10-kvn-weddings-conventions'                 = @{ repo='KVN'; note='Public site + manager PWA. Branch claude/intelligent-bohr-kenpfy awaiting merge.' }
 '02-KVN-Group\11-kvnhub-corporate'                         = @{ repo='KVNhub'; note='KVN Group corporate site (Next.js).' }
 '02-KVN-Group\12-varadharaja-cinemas'                      = @{ repo='Varadarajacinemas'; cloud='varadharaja-cinemas'; note='Cinema site. Branch claude/optimistic-turing-a283n9 awaiting merge. Roadmap doc in _cloud-backup.' }
 '03-LIVYA-Healthcare\13-livya-hims'                        = @{ repo='Livya-Hims'; note='HIMS V8.2.6 + Metabolic Reset.' }
 '03-LIVYA-Healthcare\14-livya-assist'                      = @{ repo='livya-assist'; note='Patient coordination PWA (EN/AR).' }
 '03-LIVYA-Healthcare\15-livya-smartlearn'                  = @{ repo='livyasmartlearn'; note='Expo / React Native app.' }
 '03-LIVYA-Healthcare\16-livya-gcc'                         = @{ repo='Livyagcc'; note='GCC landing + assist page.' }
 '03-LIVYA-Healthcare\17-livya-curehub'                     = @{ repo='Livyacurehub'; note='Weight-loss clinic page.' }
 '04-Client-Websites\18-dmc-duraimohan-classics'            = @{ repo='DMC'; note='React + Supabase.' }
 '04-Client-Websites\19-betheone'                           = @{ repo='BeTheOne'; note='Static site (repo is 1.3 GB).' }
 '04-Client-Websites\20-fixtechbro'                         = @{ repo='fixtechbro'; note='Static + enquiry API.' }
 '04-Client-Websites\21-vintage-miles'                      = @{ repo='vintage-miles'; note='Automotive restorations site.' }
 '05-Home-Automation\22-ecovacs-deebot-vision'              = @{ cloud='ecovacs-deebot-vision'; note='Partly recovered. Put the full deebot-vision.zip from 10 Dec in this folder.' }
 '06-Design-Systems\23-nova-design-system'                  = @{ cloud='nova-design-system'; note='claude.ai design-system artifact backup.' }
}

New-Item -ItemType Directory -Force -Path $Root | Out-Null
Copy-Item -Force (Join-Path $Here 'PROJECTS_INDEX.md') $Root

foreach ($k in $P.Keys) {
  $d = Join-Path $Root $k; $p = $P[$k]
  New-Item -ItemType Directory -Force -Path $d | Out-Null
  Write-Host "== $k" -ForegroundColor Cyan

  if ($p.repo) {
    $dst = Join-Path $d 'repo'
    if (Test-Path (Join-Path $dst '.git')) { git -C $dst fetch --all --prune }
    else { git clone "$GH/$($p.repo).git" $dst }
  }
  foreach ($src in @($p.local)) {
    if (-not $src) { continue }
    if (Test-Path $src -PathType Container) { robocopy $src (Join-Path $d (Split-Path $src -Leaf)) /E /XD node_modules .pio /NFL /NDL /NJH /NJS | Out-Null }
    elseif (Test-Path $src) { Copy-Item -Force $src $d }
    else { Write-Warning "not found: $src" }
  }
  if ($p.cloud) {
    $src = Join-Path $Here "cloud-backups\$($p.cloud)"
    if (Test-Path $src) { robocopy $src (Join-Path $d '_cloud-backup') /E /NFL /NDL /NJH /NJS | Out-Null }
  }
  if ($IncludePi -and $p.pi) {
    $pd = Join-Path $d 'from-pi'; New-Item -ItemType Directory -Force -Path $pd | Out-Null
    foreach ($rp in $p.pi) { scp -r "${PiHost}:$rp" "$pd\" }
  }
  $md = Join-Path $d 'PROJECT.md'
  if (-not (Test-Path $md)) {
    "# $(Split-Path $k -Leaf)`n`n$($p.note)`n`nRepo: $(if($p.repo){"$GH/$($p.repo)"}else{'none'})`n`n## Log`n- $(Get-Date -Format yyyy-MM-dd): folder created by organise.ps1`n" | Set-Content -Encoding UTF8 $md
  }
}
Write-Host "`nDone. Open $Root\PROJECTS_INDEX.md" -ForegroundColor Green
