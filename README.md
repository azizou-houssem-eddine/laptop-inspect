# LaptopInspect

Fast, zero-dependency, single-file Windows pre-purchase laptop diagnostic, **corporate lock audit**, and interactive hardware verification suite for laptop buyers and refurbishers.

Run it straight from PowerShell on any Windows 10/11 laptop you are inspecting before buying — no installer, no database, and no external binaries required.

## Instant One-Liner Usage

Run in **PowerShell** (right-click Start -> Terminal / PowerShell):

```powershell
# Short memorable one-liner (redirects to latest GitHub Release):
irm https://is.gd/lapcheck | iex
```

*(Shortest keystrokes in Windows PowerShell: `irm is.gd/lapcheck | iex`)*

Direct GitHub Release & raw URLs (zero third-party redirectors):

```powershell
irm https://github.com/azizou-houssem-eddine/laptop-inspect/releases/latest/download/inspect.ps1 | iex
irm https://raw.githubusercontent.com/azizou-houssem-eddine/laptop-inspect/main/inspect.ps1 | iex
```

> **Tip (Custom Domain):** If you own a personal domain (e.g., `check.yourdomain.com`), add a Cloudflare Single Redirect (`*check.yourdomain.com/*` -> `https://github.com/azizou-houssem-eddine/laptop-inspect/releases/latest/download/inspect.ps1`, HTTP 302) for a 100% self-hosted short command like `get.activated.win`.

> When started from a standard user prompt, LaptopInspect offers optional UAC elevation (`[Y/n]`) so it can read Vendor BIOS WMI, BitLocker, MDM CIM, and SSD SMART wear. If you decline UAC, it continues cleanly in Standard mode and clearly labels unavailable telemetry instead of guessing.

### Quick / Headless One-Liner Flags (via Environment Variables)

```powershell
# Fast 6-second hardware + corporate lock audit without opening browser or stress tests:
$env:LI_QUICK='1'; $env:LI_NO_BROWSER='1'; irm https://is.gd/lapcheck | iex

# Silent zero-prompt software installer only (Resale Essentials preset):
$env:LI_INSTALL='essentials'; $env:LI_INSTALL_ONLY='1'; irm https://is.gd/lapcheck | iex
```

Supported environment overrides: `LI_QUICK=1`, `LI_SKIP_STRESS=1`, `LI_STRESS_SECONDS=10`, `LI_NO_ELEVATE=1`, `LI_NO_BROWSER=1`, `LI_NO_SERVER=1`, `LI_JSON_ONLY=1`, `LI_OUTDIR="C:\Reports"`, `LI_INSTALL=<preset|comma-list>`, `LI_INSTALL_ONLY=1`, `LI_UPGRADE_ALL=1`, `LI_DRY_RUN=1`, `LI_MENU=1`, `LI_NO_MENU=1`, `LI_BAT_MINUTES=15`, `LI_BAT_MODE=everyday`, `LI_BAT_CUTOFF=10`, `LI_BAT_ONLY=1`, `LI_THERMAL_SECONDS=60`, `LI_THERMAL_ONLY=1`.

### Interactive Terminal UI (TUI)
Running `irm is.gd/lapcheck | iex` in an interactive PowerShell window launches a clean arrow-key menu (`Up`/`Down` + `Enter` or hotkeys `1-8`, `E`, `0`) with:
- **Live 9-Step Progress Table:** Replaces noisy logs with `[ PASS ]` / `[ WARN ]` / `[ FAIL ]` / `[ N/A  ]` status tags and per-step timing.
- **Boxed Executive Buyer Scorecard:** Displays an ASCII health gauge, 8-point Corporate Lock matrix, and hardware summary right inside the console.
- **Interactive App Picker (`[4]`):** Browse and toggle any of the 39 apps with `Spacebar` + `Enter` to install silently with zero prompts.
- **Timed Battery Endurance (`[7]`):** Run real unplugged discharge tests (`5m..60m` or full drain to `10%` cutoff) under **Everyday Use** load with a live countdown clock.
- **Heavy Thermal Stress Soak (`[8]`):** Run sustained `60s..300s` all-core CPU+RAM heat soaks past PL2 turbo with live CPU/GPU temperatures, clock % drop, and throttling telemetry.

### Offline USB Usage

1. Download `LaptopInspect-v1.4.2.zip` from [Releases](https://github.com/azizou-houssem-eddine/laptop-inspect/releases).
2. Extract to a USB flash drive.
3. Double-click `RUN.bat` (auto-requests Admin elevation) or run `.\inspect.ps1` in PowerShell.

---

## What It Checks

### 1. Corporate Lock & Ownership Audit (Critical for Used Buyers)
- **Windows Autopilot:** Checks local Autopilot registry policies (`AutopilotSettings`, `Diagnostics\AutoPilot`, `AutopilotPolicyCache`), offline `AutopilotConfigurationFile.json`, CloudStore cache, and MDM `MDM_DevDetail_Ext01` hardware hash availability.
- **Entra ID / Active Directory (`dsregcmd /status`):** Flags `AzureAdJoined`, `EnterpriseJoined`, `DomainJoined`, `WorkplaceJoined`, and tenant details.
- **Intune / MDM Enrollment:** Scans `HKLM:\SOFTWARE\Microsoft\Enrollments\*`, `MDM_EnterpriseModernManagement_Enrollment01`, and `.ppkg` provisioning packages.
- **Absolute Persistence / Computrace:** Checks OS services/files/registry (`rpcnet`, `rpcnetp`, `ctesdursvc`) plus **Vendor BIOS WMI** on HP (`root\HP\InstrumentedBIOS`), Lenovo (`root\wmi` `Lenovo_BiosSetting` / `Lenovo_BiosPasswordSettings`), and Dell (`root\dcim\sysman` `DCIM_BIOSEnumeration`).
- **BIOS Password, Secure Boot, TPM & Intel AMT/vPro:** Flags BIOS/Supervisor password status where exposed by vendor WMI (`UNAVAILABLE` never masquerades as `PASS`), checks Secure Boot, TPM readiness, and AMT/LMS services.
- **BitLocker Encryption:** Reports protected/encrypted volumes via `Get-BitLockerVolume` / `Win32_EncryptableVolume`.
- **Corporate RMM / EDR Agents:** Scans services & processes for 17 enterprise tools (SCCM, CrowdStrike, SentinelOne, NinjaRMM, ScreenConnect, ConnectWise Automate, Tanium, Carbon Black, Cortex XDR, Huntress, Datto, Atera, Pulseway, MeshAgent, ManageEngine, Sophos, Deep Freeze).
- **Windows OEM License Check:** Verifies BIOS embedded OA3 product key presence (masked last 5 chars only) and flags unlicensed or `VOLUME_KMSCLIENT` builds.

### 2. Automated Hardware & Thermal Telemetry
- **Battery & Power Load Stability:** Parses `powercfg /batteryreport` XML + WMI `BatteryStatus`/`BatteryCycleCount` (supports dual-battery ThinkPads). Detects AC adapter flicker or >12% voltage droop while the CPU is under load.
- **CPU Verified Workload + Thermal Load:** Runs parallel multi-core **verified SHA-256 integer AND floating-point checksum workloads** across all logical threads (detects calculation faults + thermal throttling).
- **GPU & True >4GB VRAM:** Reads 64-bit `HardwareInformation.qwMemorySize` from Display Class registry (avoids the 4 GB `Win32_VideoController.AdapterRAM` uint32 cap bug), checks for Code 43 errors, and reads `nvidia-smi` VBIOS/temps/power/PCIe link when present.
- **RAM & Upgradeability:** Reads total physical slots, used vs free slots, DDR/LPDDR type, SODIMM vs soldered detection, plus a verified 128 MB allocation pattern check.
- **Storage SMART & Speed Test:** Reads internal drive health, wear %, temperature, power-on hours, uncorrected errors (isolates USB flash drives so your inspection USB never triggers false alerts), optional `smartctl.exe` enrichment if installed, and a 64 MB `WriteThrough` sequential read/write test.
- **Display EDID, Wi-Fi & Device Errors:** Decodes panel manufacturer (`AUO`, `BOE`, `LGD`, `SDC`, etc.) & diagonal inches, Wi-Fi 4/5/6/7 capability, **local gateway ping**, cameras/Hello IR/fingerprint devices, and Device Manager error codes.

### 3. Guided 10-Step Interactive Verification (Served on Loopback Secure Context)
Because browsers restrict camera/microphone access on `file://`, LaptopInspect saves an offline `.html` report to your Desktop **and** serves the interactive wizard over `http://127.0.0.1:<freeport>/`:
1. **Keyboard & Backlight:** Full QWERTY + F-keys + Nav + Numpad live matrix with key chatter (`<15ms`) detector.
2. **Touchpad & Touchscreen:** Interactive canvas testing Move, Left/Right/Middle clicks, Scroll, Drag, and Touch/Pen.
3. **Screen Inspection:** Fullscreen 10-mode tester (Black, White, R, G, B, 50% Gray, Gradient, Checkerboard, Grid, Motion/Hz test).
4. **Speakers & Audio:** Web Audio left/right/stereo channel test + `120Hz -> 6000Hz` rattle sweep + 3.5mm jack status.
5. **Webcam:** Live preview & resolution readout (auto-stops stream when switching steps).
6. **Microphone:** Live waveform/dB meter + 3s recording playback + local `.wav` download (never stored in the report).
7. **Live Hot-Plug Port Watcher:** Polls `/api/ports` every 1.5s to log newly plugged/unplugged USB drives, chargers, monitors, and Ethernet cables in real time.
8. **GPU 3D WebGL2 Stress:** Selectable Normal/Heavy/Extreme 3D load with live FPS, frame time, and 30s artifact timer.
9. **BIOS / UEFI Manual Lock Checklist:** Prompts manual boot-menu check when vendor BIOS WMI is unavailable.
10. **Cosmetic Grade & Purchase Certificate:** Chassis/screen/hinge/charger grades, seller/price notes, Save to Desktop HTML, Copy Text/WhatsApp Summary, Export `.TXT`/`.JSON`, and Print/PDF certificate.

### 4. Silent Automatic Software Installer (Ninite / Chris Titus Tech Style — Zero Prompts)
Available both inside **Section 4** of the browser UI and standalone via CLI/`irm | iex`:
- **Zero Prompts:** Every package installs automatically with `--silent --accept-package-agreements --accept-source-agreements --disable-interactivity` (no "Next" or "Accept Agreement" popups) and automatically bootstraps or updates outdated Winget (`< v1.4`) before installing.
- **39 Verified Packages (7 Categories):** Browsers (Chrome, Firefox, Brave), Essentials/Office (7-Zip, WinRAR, Acrobat, SumatraPDF, LibreOffice, Notepad++), Media (VLC, K-Lite, Spotify), Runtimes (VC++ x64/x86, .NET 8, DirectX, Java), Hardware Bench (HWiNFO, CrystalDiskInfo/Mark, CPU-Z, GPU-Z, OCCT, BleachBit), Communication/Remote (WhatsApp, Zoom, Discord, Telegram, AnyDesk, TeamViewer), Utilities/Dev (Everything, ShareX, Greenshot, PowerToys, qBittorrent, VS Code, Git, Python 3.12, Steam).
- **1-Click Presets:** `essentials` (*Resale Essentials*), `office` (*Office & Student*), `tech` (*Technician Bench*), `dev` (*Developer Pack*), plus custom Winget IDs and `Upgrade All Existing Apps`.

### 5. Real Timed Battery Endurance & Everyday Use Test
Available via TUI `[7]`, Browser **Section 5**, or CLI (`-BatteryTestOnly -BatteryTestMinutes 15`):
- **Realistic Everyday Use Simulator (Default):** Combines bursty multi-threaded SHA-256/math/JSON bursts (~25–35% CPU), 32 MB working-set RAM churn, periodic 4 MB disk cache I/O, and live browser canvas compositing while keeping the display/system awake (`SetThreadExecutionState`). Also offers `light` and `heavy` modes.
- **Timers & Safety Cutoff:** Choose `5m`, `15m`, `30m`, `60m`, custom `1..240m`, or Full Drain down to a configurable `10%` cutoff. Auto-detects AC unplug, aborts cleanly if charger is reconnected, logs a crash-safe checkpoint every 15s, plots a live Charge % + Voltage mV chart, and flags sudden `>=5%` dead-cell drops.

---

## CLI Parameters

| Parameter | Description |
| :--- | :--- |
| `-Quick` | Skips CPU stress, RAM allocation test, and disk benchmark (~6-8s audit) |
| `-SkipStress` | Skips stress/disk benchmarks while running full telemetry |
| `-StressSeconds <0..60>` | CPU thermal + verified math load duration (default `10`) |
| `-NoBrowser` | Saves report and prints console summary without starting localhost UI |
| `-NoServer` | Opens static Desktop HTML directly without starting `127.0.0.1` server |
| `-NoElevate` | Runs immediately in current privilege level without UAC prompt |
| `-JsonOnly` | Writes raw JSON report only |
| `-OutDir <path>` | Custom output directory (defaults to Desktop) |
| `-InstallPreset <name>` | Installs a preset silently (`essentials`, `office`, `tech`, `dev`) |
| `-InstallApps <list>` | Comma-separated short keys (`chrome,vlc,7zip`) or Winget IDs |
| `-UpgradeAll` | Runs silent `winget upgrade --all` with auto-accepted agreements |
| `-InstallOnly` | Skips hardware diagnostics and runs the silent installer queue only |
| `-DryRun` | Logs exact silent Winget commands without modifying the system |
| `-Menu` / `-NoMenu` | Force-enable or skip the interactive TUI launcher menu |
| `-BatteryTestMinutes <n>` | Timed battery drain minutes (`-1` = Full Drain to cutoff, `1..240`) |
| `-BatteryTestMode <m>` | Load profile: `everyday` (default), `light`, or `heavy` |
| `-BatteryCutoffPct <5..50>` | Safety cutoff percentage to stop drain cleanly (default `10`) |
| `-BatteryTestOnly` | Runs the timed battery endurance test without full audit |
| `-ThermalSoakSeconds <10..600>` | Runs sustained heavy all-core CPU+RAM thermal soak with live telemetry |
| `-ThermalStressOnly` | Runs the heavy thermal soak test standalone without full audit |

---

## Honest Diagnostic Scope & Limitations
- **Clean local Autopilot != guaranteed cloud-free:** If a seller performed an offline Windows wipe and never connected to the internet, cloud-only Autopilot hardware-hash assignments only surface once the machine reaches network during Windows Setup (OOBE).
- **UNAVAILABLE != PASS:** When vendor BIOS WMI, ACPI temperature sensors, or SMART wear counters are restricted or absent, LaptopInspect explicitly reports `UNAVAILABLE` rather than `PASS`.
- **Short load scope:** Verified CPU, RAM, and WebGL workloads test allocation and short-duration stability; they do not guarantee multi-hour longevity.

## License
MIT License — see [LICENSE](LICENSE).
