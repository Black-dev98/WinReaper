# Changelog — WinReaper

All notable changes to this project will be documented here.
Format based on [Keep a Changelog](https://keepachangelog.com/).

---

## [3.0] - 2025-07-19

### Added
- **System Restore Point** — Create a restore point before any modification
- **RAM Optimizer** — DNS flush, clipboard clear, process working set optimization
- **Disk Health Check** — Physical disk status (SSD/HDD/NVMe), SMART health, partition usage bars
- **Bloatware Remover** — Detect and uninstall 30+ preinstalled Windows apps
- **System Repair** — sfc /scannow + DISM ScanHealth + DISM RestoreHealth
- **Network Diagnostic** — IP config, gateway ping, internet connectivity, DNS resolution, suspect ports
- **Registry Cleaner** — Orphaned startup entries, MUI cache cleanup
- **Task Scheduler** — Auto-clean every week/month/day at 3:00 AM (silent mode)
- **Color Themes** — Blue, Green, Red, Purple (saved in config.txt)
- **Windows Toast Notifications** — Desktop notification after each operation
- **Auto-Update Check** — Detects newer versions on GitHub at startup
- **Silent Mode** — `-Silent` parameter for scheduled/background runs
- **Monthly Log History** — All operations logged to `logs/history_YYYY-MM.log`

### Improved
- Progress bars on all long operations
- Score displayed in header after audit
- Single-file architecture (no dot-sourcing)

---

## [2.0] - 2025-07-18

### Added
- AI Advisor — Personalized security recommendations
- Health Score /100 — Calculated from audit results
- HTML System Report — Dark-themed report saved to Desktop
- History viewer — Monthly log of all actions

### Improved
- Interactive menu with categories
- Auto-elevation to administrator

---

## [1.0] - 2025-07-17

### Added
- Deep Clean — Temp files, recycle bin, Windows Update cache, Prefetch, logs
- Startup Optimization — Disable unnecessary Windows services
- Security Audit — Defender, firewall, open ports, user accounts
- Interactive menu with color output
