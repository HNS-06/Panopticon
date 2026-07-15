# Panopticon

> **Defensive Network Topography & Baseline Monitor**

Panopticon is a defensive security tool that continuously maps your local network,
fingerprints connected devices, detects drift from a trusted baseline, and surfaces
relevant vendor security advisories — all from a single, retro "ops console" Flutter app.

It is built to answer one question: **_What is actually on my network, and has anything changed?_**

---

## ✨ Features

- **Network Discovery** — Fast, non-destructive ARP-based sweep of the local `/24` subnet with a throttled, abortable ping sweep.
- **Device Fingerprinting** — OUI vendor resolution, reverse-DNS hostname lookups, and heuristic OS guessing (Apple, Android, Windows, Raspbian, network gear).
- **Baseline Drift Detection** — Compares live scans against history to flag **new**, **offline**, and **IP-drifting** devices.
- **Trust Model** — Mark devices as `trusted`, `unknown`, or `stale` with one tap. Trust is preserved across scans.
- **Security Advisories** — Read-only CVE correlation for device vendors (links to patches, never exploits).
- **Live Telemetry** — Real-time WebSocket event stream with a built-in **kill switch** to halt any scan instantly.
- **Nightly Audit** — Automatic discovery scan scheduled every day at **03:00 AM**.
- **CTF Notes** — Lightweight per-target note-taking layer for enumeration/engagement tracking.
- **Custom Themes** — Green / Amber / Blue monospace console aesthetics.

---

## 🏗️ Architecture

```
┌─────────────────────────────┐         WebSocket + REST          ┌──────────────────────────────┐
│   Panopticon Console        │  ◄──────────────────────────────► │   Panopticon Core Daemon     │
│   (Flutter / Dart)          │                                    │   (FastAPI + Uvicorn)        │
│                             │                                    │                              │
│  - Connect screen           │                                    │   Orchestrator               │
│  - Live device topography   │                                    │      ├─ DiscoveryAgent       │
│  - Trust / rename controls  │                                    │      ├─ FingerprintAgent     │
│  - Scan + Kill switch       │                                    │      ├─ BaselineAgent        │
│  - CVE advisories           │                                    │      └─ AdvisoryAgent        │
│  - CTF notes                │                                    │                              │
└─────────────────────────────┘                                    │   SQLite (panopticon.db)     │
                                                                    └──────────────────────────────┘
```

---

## 🧱 Tech Stack

| Layer    | Technology                                        |
| -------- | ------------------------------------------------- |
| Backend  | Python 3.11+, FastAPI, Uvicorn, WebSockets        |
| Scanning | `python-nmap`, `scapy`, native `ping`/`arp`       |
| Storage  | SQLite (local file, zero-config)                  |
| Frontend | Flutter 3.8+, Dart, Provider, `web_socket_channel`|
| Comms    | WebSocket (`/ws/panopticon`) + JSON REST API      |

---

## 📁 Project Structure

```
Panopticon/
├── backend/
│   ├── app/
│   │   ├── main.py          # FastAPI app, REST + WebSocket routes, scheduler
│   │   ├── agents.py        # Discovery / Fingerprint / Baseline / Advisory agents
│   │   ├── database.py      # SQLite persistence layer
│   │   ├── mac_lookup.py    # OUI → vendor resolution
│   │   └── cve_lookup.py    # Vendor → CVE advisory correlation
│   ├── panopticon.db        # Local database (generated)
│   └── requirements.txt
└── frontend/
    └── panopticon_ui/       # Flutter application
        ├── lib/
        │   ├── main.dart            # App entry + theme engine
        │   ├── panopticon_state.dart # State, WebSocket + REST client
        │   ├── screens/             # UI screens
        │   └── widgets/             # Reusable widgets
        └── pubspec.yaml
```

---

## ✅ Prerequisites

- **Python** ≥ 3.11
- **Flutter** SDK ≥ 3.8 (with a connected device, emulator, or desktop target)
- **Administrator / root privileges** on the host running the backend (required so the OS populates and exposes the ARP table for discovery)

---

## 🚀 Installation & Setup

### 1. Backend (Core Daemon)

```bash
cd backend

# (Recommended) create and activate a virtual environment
python -m venv .venv
.venv\Scripts\activate        # Windows
# source .venv/bin/activate   # Linux / macOS

# Install dependencies
pip install -r requirements.txt
```

### 2. Frontend (Console UI)

```bash
cd frontend/panopticon_ui

flutter pub get
flutter devices        # confirm a target is available
```

---

## ▶️ Running Panopticon

**Terminal 1 — start the daemon:**

```bash
cd backend
uvicorn backend.app.main:app --host 0.0.0.0 --port 8000 --reload
```

The API will be available at `http://localhost:8000` and the interactive
docs at `http://localhost:8000/docs`.

**Terminal 2 — launch the console:**

```bash
cd frontend/panopticon_ui
flutter run
```

In the Connect screen, enter the daemon host/port (e.g. `localhost` / `8000`),
then hit **Connect**. From there you can trigger scans, trust/untrust devices,
watch live telemetry, and review CVE advisories.

---

## 🔌 API Reference

### WebSocket

| Endpoint             | Description                                                        |
| -------------------- | ------------------------------------------------------------------ |
| `ws://host:8000/ws/panopticon` | Bi-directional telemetry + command channel (handshake on connect). |

**Client → Server commands** (JSON):

```json
{ "action": "scan_now" }                       // trigger a manual scan
{ "action": "stop_scan" }                      // kill switch
{ "action": "set_trust", "mac": "AA:BB:..", "status": "trusted" }
{ "action": "set_name",  "mac": "AA:BB:..", "name": "Living Room TV" }
```

**Server → Client events** (real-time, JSON): `handshake`, `scan_state`
(`running`/`idle`), `scan_progress` (`{phase, progress}` for live UI feedback),
`topography` (discovered devices), `baseline_report` (drift analysis),
`advisories` (per-device CVE references), `trust_update`, `name_update`, and `log`.

### REST

| Method | Endpoint             | Purpose                                  |
| ------ | -------------------- | ---------------------------------------- |
| GET    | `/api/devices`       | List all known devices (baseline)        |
| POST   | `/api/devices/trust` | Update a device's trust status           |
| POST   | `/api/devices/name`  | Rename a device                          |
| GET    | `/api/scans`         | Scan history / summaries                 |
| GET    | `/api/health`        | Liveness probe: status, device count, scan state |
| GET    | `/api/ctf/notes`     | List CTF notes                           |
| POST   | `/api/ctf/notes`     | Create a CTF note                        |

---

## 🛡️ Responsible Use

Panopticon is a **defensive, read-mostly** monitoring tool intended for networks
you own or are explicitly authorized to assess. The advisory engine only surfaces
public vulnerability references and patch links — it never suggests or performs
exploitation. Use it to understand and protect your own environment.

---

## 🗺️ Roadmap

- [ ] Historical drift timeline visualization
- [ ] Exportable reports (PDF / JSON)
- [ ] Plug-in architecture for custom fingerprint rules
- [ ] Multi-subnet / VLAN aware discovery
- [ ] Encrypted daemon ↔ console channel (WSS)

---

## 📄 License

This project is provided for educational and defensive security use.
Add a `LICENSE` file to your repository to specify terms.
