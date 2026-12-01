<div align="center">
  <img src="branding/dayhelm-icon-1024.png" width="112" alt="DayHelm Logo" />

  # DayHelm

  **Real-Time Daily Time-Budget Steering, On-Device Activity Memory & Gentle Drift Calibration for macOS**

  *Steer your focus while today is still unfolding — instead of regretting yesterday's report tomorrow.*

  [![Release](https://img.shields.io/github/v/release/lban2049/day-helm?style=flat-square&color=3B82F6)](https://github.com/lban2049/day-helm/releases/latest)
  [![CI](https://github.com/lban2049/day-helm/actions/workflows/ci.yml/badge.svg)](https://github.com/lban2049/day-helm/actions/workflows/ci.yml)
  [![Platform](https://img.shields.io/badge/platform-macOS%2014.0%2B-1f2937?style=flat-square&logo=apple)](Package.swift)
  [![Swift](https://img.shields.io/badge/Swift-5.10%2B-F05138?style=flat-square&logo=swift&logoColor=white)](Package.swift)
  [![Privacy](https://img.shields.io/badge/privacy-100%25%20On--Device-10B981?style=flat-square)](#privacy--security-by-design)
  [![Footprint](https://img.shields.io/badge/memory-~24%20MB%20steady-3B82F6?style=flat-square)](#performance--footprint)
  [![License](https://img.shields.io/badge/license-MIT-amber?style=flat-square)](LICENSE)

  [**简体中文**](README.md) · [**Screenshots**](#screenshots) · [**Features**](#core-features) · [**Quick Start**](#quick-start) · [**CLI & HTTP API**](#cli--local-http-api) · [**Privacy**](#privacy--security-by-design) · [**Architecture**](#architecture--verification)
</div>

---

## Why DayHelm?

Most time and focus tools fall into one of two broken extremes:

1. **Retrospective Trackers**: Silently log your day and hand you a chart the next morning showing *"you switched windows 400 times and spent 25 minutes on deep work"* — long after today is over.
2. **Rigid App Blockers**: Lock down browsers, intercept `Cmd+Tab`, or show full-screen countdown walls. Real knowledge work — coding with docs, debugging across terminal & browser, running operations across spreadsheets & tools — **inherently requires rapid cross-app collaboration**. Hard blocks only break real flow.

**DayHelm takes a third path: real-time, non-blocking steering for today.**

Living unobtrusively in your macOS menu bar, DayHelm lets you set **minimum daily Targets** for deep priorities and **maximum daily Caps** for runaway chores. It understands cross-app collaboration within the same task and only nudges you with a lightweight **non-activating floating card** (zero keyboard focus stealing) when you drift off-course, start thrashing across unrelated contexts, or hit a daily cap. Meanwhile, it builds a local, queryable SQLite activity & offline Vision OCR memory that any local AI Agent can inspect via CLI or loopback HTTP.

---

## Screenshots

> All screenshots below are rendered in `--synthetic-demo` mode with zero permissions and zero real personal data.

<table>
  <tr>
    <td width="38%" align="center" valign="top">
      <img src="branding/screenshots/menubar-popover.png" alt="DayHelm Menu Bar Telemetry Popover" />
      <br />
      <sub><b>330pt Zero-Scroll Menu Bar Dashboard</b><br />Bidirectional quotas, interactive Day Spectrum Ribbon & one-line context notes</sub>
    </td>
    <td width="62%" align="center" valign="top">
      <img src="branding/screenshots/daily-stats.png" alt="DayHelm Deterministic Daily Stats Dashboard" />
      <br />
      <sub><b>Deterministic Daily Stats & 24h Rhythm</b><br />7-day baseline deltas, sustained focus share, Top Apps/Sites & local Agent prompts</sub>
      <br /><br />
      <img src="branding/screenshots/hud-toast.png" width="76%" alt="DayHelm Non-Activating HUD Toast" />
      <br />
      <sub><b>Non-Activating HUD Toast (.nonactivatingPanel)</b><br />Never steals typing focus; one-click switch, +15m snooze, or break</sub>
    </td>
  </tr>
</table>

<details>
<summary>Expand: Task & Bidirectional Quota Manager (Standalone Window)</summary>
<br />
<p align="center">
  <img src="branding/screenshots/settings-tasks.png" width="820" alt="DayHelm Tasks and Quotas Manager" />
</p>
</details>

---

## Core Features

### 1. Bidirectional Time Quotas (`Target` + `Cap`)
- **Daily Targets**: Protect deep engineering, research, or writing with minimum daily goals (e.g., `90m`) tracked live in the menu bar.
- **Daily Caps**: Bound support tickets, inbox triage, or routine operations (e.g., `30m`) with proactive wrap-up nudges before they consume the whole day.
- **One-Line Context Notes**: Jot down *"where I stopped"* when pausing or switching so resuming takes zero mental ramp-up.
- **3 Menu Bar Density Modes & Launch at Login**: Switch between `Standard`, `Compact`, and `Icon Only` modes, and toggle LaunchAgent-backed login startup cleanly.

### 2. Collaboration-Aware, Focus-Safe Supervision
- **Cross-App Same-Task Tolerance**: Combines frontmost app, Accessibility (`AXTitle` / `AXDocument`) window titles, browser URLs, and optional rules/semantic classification so switching between IDE, terminal, docs, and browser stays counted as continuous focus.
- **Thrashing & Drift Detection**: Sliding-window detection spots aimless context thrashing and prolonged off-task drift.
- **Zero Focus Stealing**: Notifications appear in a borderless `.nonactivatingPanel` HUD toast at the top-right corner — your active typing never drops a keystroke.
- **Optional Jev (System One) Semantic Auto-Tracking**: Strictly opt-in (off by default). Automatically classifies work across 6 built-in `ActivityMode` categories and matches optional focus tasks, with in-app `jev.key` (`0600`) management, connection testing, and decision logs.

### 3. Precision Telemetry UI
- **Adaptive Light & Dark Themes**: Crisp card surfaces, `.monospacedDigit()` alignment across timers and tables, and a 4-color semantic system (Primary Blue / Success Emerald / Warning Amber / Destructive Hatch).
- **Interactive Day Spectrum Ribbon**: Single-Canvas timeline with hover inspection to see exact task/mode segments across the day.
- **Unified Standalone Window (`Cmd+1`–`Cmd+6`)**: Manage tasks & quotas, inspect daily stats, configure Jev, tune recorder & OCR parameters, edit privacy redaction rules, and browse session history.

### 4. Deterministic Daily Stats & Local Agent Prompts
- **Background Precomputation**: Pre-aggregates completed historical days into `stats/YYYY-MM-DD.json` on a low-priority utility queue — instant tab switching with zero extra LLM calls and zero arbitrary "productivity scores".
- **Robust Continuity Metrics**: Uses **Sustained Focus Share** (`≥3m` uninterrupted blocks) and **Time-Weighted Median Block Duration (`P50`)** alongside 7-day baseline deltas.
- **One-Click Local Agent Prompts**: Copy structured review or daily-draft prompts pre-populated with read-only `dayhelm` CLI and `sqlite3 -readonly` commands for Claude Code, Codex, or Hermes.

### 5. On-Device Activity Memory & Offline Apple Vision OCR
- **Standalone Native Capture**: Event-driven window observation (`NSWorkspace` + single-PID `AXWindowChangeObserver`), count-only keyboard/mouse activity detection (never logs characters or coordinates), window titles, and browser tab URLs.
- **Dual-Stage Visual Deduplication + Offline OCR (Optional)**: When Screen Recording is enabled, filters static screens using a **32-bin luminance histogram + `160×90` pixel diff**, saves deduplicated JPEGs (`Hot → Warm → Cold` tiered retention), and runs Apple Vision OCR in a short-lived headless worker into SQLite **FTS5 (`trigram`)**.

### 6. Built for Local AI Agents (CLI & Loopback HTTP)
- Query current focus state, recent window titles, URLs, OCR snippets, sessions, and daily stats directly from your terminal or any local coding agent.

---

## Quick Start

### Requirements
- **macOS 14.0 (Sonoma)** or later (Universal binary supports both **Apple Silicon** and **Intel** Macs)
- Building from source requires **Swift 5.10+** (Xcode Command Line Tools are sufficient; full Xcode IDE not required)

### Option 1: Download Prebuilt Installer (Recommended)

Download **`DayHelm-v0.1.0-macOS-Universal.dmg`** (or `.zip`) from [GitHub Releases](https://github.com/lban2049/day-helm/releases/latest):

1. Open the `.dmg` and drag `DayHelm.app` into `Applications`.
2. Because this open-source build is ad-hoc signed (not yet Apple-notarized), clear the quarantine attribute on first launch if macOS Gatekeeper blocks it:
   ```bash
   xattr -cr /Applications/DayHelm.app
   open /Applications/DayHelm.app
   ```

### Option 2: 30-Second Zero-Permission Synthetic Demo

Preview the full dashboard, spectrum ribbon, daily stats, HUD toast, and session history without granting any permissions or writing personal data:

```bash
git clone https://github.com/lban2049/day-helm.git
cd day-helm

# Build DayHelm.app bundle into ./build/DayHelm.app
./scripts/build-app.sh

# Launch synthetic demo mode (zero permissions, zero disk writes)
./build/DayHelm.app/Contents/MacOS/DayHelm --synthetic-demo
```

### Option 3: Build from Source & Install to `/Applications`

```bash
./scripts/install-app.sh --launch
```

Permissions are **progressive and optional**:

| Tier | macOS Permission | Capabilities | Required? |
|---|---|---|---|
| **L0 Base** | None | Manual task steering, bidirectional quotas, app tracking, idle detection, daily stats | Out of the box |
| **L1 Titles & URLs** | Accessibility | Window titles (`AXTitle`), browser tab URLs (`AXDocument`), smart cross-app tolerance | Recommended |
| **L2 Visual Memory** | Screen Recording | Deduplicated snapshots, offline Apple Vision OCR, visual session history & FTS5 search | Optional, toggle anytime |

---

## CLI & Local HTTP API

DayHelm ships as a single dual-mode binary: launching with no arguments starts the menu bar app; passing subcommands runs the fast CLI.

```bash
alias dayhelm="/Applications/DayHelm.app/Contents/MacOS/DayHelm"

dayhelm status --format json                 # Current focus, task quotas & continuity metrics
dayhelm query --since 2h --format md         # Recent work context for AI Agents
dayhelm search "SpectrumBuilder" --limit 10  # Full-text search across titles, URLs & OCR
dayhelm sessions --date 2026-11-30           # List recorded sessions or inspect one by ID
dayhelm stats --date 2026-11-30 --format md  # Deterministic daily stats report
dayhelm purge --before 2026-11-01            # Permanently delete local data
```

While running, DayHelm also serves a loopback-only HTTP API on `http://127.0.0.1:24001` (auto-selecting `24001–24009` if busy):

- `GET /api/dayhelm/context?since=2h`
- `GET /api/dayhelm/search?q=<keyword>&limit=20`
- `GET /api/activity-recorder/status`
- `GET /api/activity-recorder/sessions?limit=20&offset=0`
- `GET /api/activity-recorder/sessions/<id>`
- `GET /api/activity-recorder/search/keyword?q=<kw>`
- `GET /api/activity-recorder/report/<YYYY-MM-DD>`
- `GET /api/activity-recorder/digest?hours=24`

---

## Privacy & Security by Design

- **100% Local Storage, Zero Telemetry**: No analytics, crash reporting, or cloud sync; HTTP server binds strictly to `127.0.0.1`.
- **Zero Keystroke Content Logging**: Input activity counts events and timestamps only — never reads `characters`, `keyCode`, mouse coordinates, clipboard, mic, or camera.
- **Automatic Privacy Circuit-Breaker**: Detects password managers (`1Password`, `Bitwarden`, `Keychain`, customizable bundle IDs), banking/payment/medical keywords, private chats, and screen lock. When `redacted == true` or locked, **zero titles, URLs, snapshots, or OCR frames are saved or sent**.
- **Automatic Credential Masking**: Strips sensitive URL query parameters (`token`, `key`, `secret`, `sig`, `session`) and masks `Bearer` tokens, API keys (`sk-...`, `ghp_...`, `AKIA...`, `AIza...`), JWTs, PEM private keys, and Luhn-valid card numbers before SQLite insertion.
- **Hard Purge**: `dayhelm purge` permanently removes SQLite databases, JSON state, stats, and snapshots.

See [docs/privacy.md](docs/privacy.md) for the complete specification.

---

## Performance & Footprint

Measured on Apple Silicon during continuous menu bar operation:

| Metric | Measured | Mechanism |
|---|---|---|
| **Steady Memory** | **`~24 MB`** (`< 50 MB` peak) | Zero resident Vision models in main process; on-demand `ImageIO` thumbnail downsampling; hidden SwiftUI view trees unloaded on close |
| **Steady Background CPU** | **`0.0% – 0.3%`** | Event-driven single-PID `AXWindowChangeObserver` + incremental spectrum prefix cache |
| **Isolated OCR Worker** | `0 MB` when idle | Vision OCR runs in a short-lived headless subprocess (`__ocr-worker`) that exits after 15s idle, returning 100% of neural runtime memory to macOS |

---

## Architecture & Verification

```text
Package.swift
├── Sources/DayHelmCore/      # Pure Swift logic, quotas, stats, SQLite3 (FTS5/WAL), CLI (no AppKit/SwiftUI)
├── Sources/DayHelmCapture/   # Native AX, ScreenCaptureKit, headless Vision OCR, loopback HTTP server
├── Sources/DayHelmApp/       # MenuBarExtra dashboard, shared Spectrum Canvas, HUD toast, standalone window
├── Sources/DayHelmChecks/    # Deterministic no-GUI/no-network verification suite (77+ checks)
└── Tests/DayHelmCoreTests/   # Unit, WAL concurrency, and E2E tests (74 tests)
```

Run the full 4-stage verification pipeline (boundary check + zero-warning build + deterministic checks + `swift test`):

```bash
./scripts/run-tests.sh
```

---

## License

Released under the [MIT License](LICENSE).
