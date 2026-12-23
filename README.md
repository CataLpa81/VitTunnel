<div align="center">
  <br />
  <img src="assets/logo.svg" alt="VitTunnel Logo" width="88" height="88" />
  <h1>VitTunnel</h1>
  <p><strong>A calm, native macOS SSH port-forwarding manager built for AI-assisted remote development.</strong></p>

  <p>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-1E2221?style=flat-square&labelColor=2A5A43" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/SwiftUI-Zero%20Dependencies-1E2221?style=flat-square&labelColor=2A5A43" alt="SwiftUI Zero Dependencies" />
    <img src="https://img.shields.io/badge/Languages-10%20Locales-1E2221?style=flat-square&labelColor=2A5A43" alt="10 Languages" />
    <img src="https://img.shields.io/badge/Menu%20Bar-Always%20Ready-1E2221?style=flat-square&labelColor=2A5A43" alt="Menu Bar App" />
  </p>

  <p>
    <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a>
  </p>
  <br />
</div>

## Why I Built This

> This little tool was born out of my own everyday workflow. I often have AI agents SSH into my remote dev machines to build, run, and experiment. In the AI era, spinning up a quick web dashboard to visualize or monitor whatever the AI is working on takes seconds—which means I constantly need SSH tunnels just to open those web pages from my Mac.
>
> Once you're juggling a handful of ports across machines, repeatedly typing `ssh -N -L ...` and keeping track of what's running quickly becomes tedious. So I built **VitTunnel** to make adding and toggling SSH tunnels to any machine fast and effortless.
>
> It's a simple, focused little toy. If you have a similar workflow, I'm glad it can solve that friction for you. Enjoy your day!

<div align="center">
  <br />
  <img src="assets/workflow.svg" alt="VitTunnel Workflow" width="100%" />
  <br />
</div>

---

## Highlights

- **Host-First Tabbed Workspace** — Add a target machine (IP or `~/.ssh/config` alias) once as a tab. Every tunnel under that tab inherits its SSH host and defaults automatically—no more re-typing the same IP for every port.
- **Single-Port Quick Add (with Split Support)** — Type a single port (`8080`) and press `Return` to forward `8080 → 8080`. Need different ports? Click **Split** next to the port field, or simply type `18080:8080` directly.
- **One-Click Switch & Browser Open** — Toggle any tunnel on or off with a tactile switch, click any live `localhost:port ↗` to open it in your browser, or right-click to copy the URL or `ssh -L` command.
- **Lives Quietly in the Menu Bar** — Closing the main window keeps your tunnels running in the background. Toggle tunnels or open web pages straight from the custom menu bar icon.
- **Resilient by Default** — Built-in local port readiness probing, local port conflict detection, and exponential-backoff auto-reconnect (`ServerAliveInterval=15`).
- **Restrained Native Craft** — Adapts seamlessly to macOS Light (`#F8F6F0` Warm Bone) and Dark (`#1E2221` Deep Charcoal) modes accented with Living Moss (`#2A5A43`), with zero third-party dependencies.
- **10 Languages Built In** — Defaults to English and switches live without restart across English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, plus Follow System.
- **Built-in Native CLI for AI Agents** — Ships a zero-dependency Swift CLI (`vittunnel`) bundled directly inside `VitTunnel.app`. Once linked to `PATH` (automatically by `build.sh` or via **Gear → Install CLI**), any local AI agent can discover and run `vittunnel up <host> <port>` to open tunnels and get back a ready-to-visit JSON `url`.

---

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘ K` / `⌘ N` | Focus the quick-add port input |
| `Return` | Add tunnel to current host |
| `⌘ Return` | Add tunnel and start immediately |
| `⌘ T` | Add a new target host tab |
| `⌘ 1` – `⌘ 9` | Switch between host tabs |
| `⌘ L` | Toggle live log drawer |

---

## Quick Start

### Prerequisites
- macOS 14.0 (Sonoma) or later
- Xcode Command Line Tools (`swiftc`, `iconutil`, `codesign`)
- Key-based SSH access to your target machine(s) (`BatchMode=yes` is used so tunnels stay non-interactive)

### Build & Install

No Xcode project or package manager required—just run the build script:

```bash
git clone https://github.com/CataLpa81/VitTunnel.git
cd VitTunnel
./build.sh
```

`build.sh` generates the vector `.icns` icon, compiles both the macOS app and the bundled `vittunnel` CLI binary with `swiftc -O`, ad-hoc signs the bundle, installs `/Applications/VitTunnel.app`, and symlinks `~/.local/bin/vittunnel`.

If you installed `VitTunnel.app` directly into `/Applications`, click the top-right **gear icon → Install CLI (vittunnel)** to link it into `~/.local/bin/vittunnel`.

Launch it from Spotlight or terminal:

```bash
open /Applications/VitTunnel.app
```

---

## Native CLI & AI Agent Control

VitTunnel bundles a native CLI at `/Applications/VitTunnel.app/Contents/Resources/bin/vittunnel` (linked to `~/.local/bin/vittunnel`). Every command outputs clean JSON with stable machine states (`stopped` / `connecting` / `connected` / `error`) and automatically launches VitTunnel in the background if it isn't running yet.

```bash
# Add/update, start, and wait until connected (returns live URL)
vittunnel up gpu-dev 8080 --name "AI Dashboard"

# Split port mapping + open in browser once ready
vittunnel up gpu-dev 18080:3000 --open

# Inspect all hosts and tunnels (or filter by host / alias)
vittunnel status
vittunnel status --host gpu-dev

# Stop a tunnel, all tunnels on a host, or everything
vittunnel stop gpu-dev 8080
vittunnel stop --host gpu-dev
vittunnel stop all

# Open in browser or inspect recent SSH logs
vittunnel open gpu-dev 8080
vittunnel logs --tail 20

# Manage target hosts
vittunnel host list
vittunnel host add 192.168.1.100 --alias gpu-dev
vittunnel host remove gpu-dev
```

Under the hood, the CLI talks to the local Unix domain socket (`chmod 0600`) at `~/Library/Application Support/TunnelManager/control.sock`.

---

## Configuration & Project Structure

Configs are stored as plain JSON in `~/Library/Application Support/TunnelManager/`:
- `hosts.json` — Target machines and per-host defaults
- `tunnels.json` — Tunnel definitions
- `control.sock` — Local control socket (active while running)

The entire app is intentionally compact and dependency-free:

```text
VitTunnel/
├── TunnelApp.swift        # SwiftUI window, unified titlebar tabs, quick-add bar, menu bar popover
├── TunnelManager.swift    # SSH process lifecycle, port probing, auto-reconnect, persistence
├── ControlServer.swift    # Local Unix domain socket async JSON server
├── Localization.swift     # 10-language i18n engine (instant live switching)
├── CLI/main.swift         # Native Swift CLI bundled inside VitTunnel.app/Contents/Resources/bin/vittunnel
├── make_icon.swift        # CoreGraphics generator for the Dual-Port Bridge AppIcon.icns
├── Info.plist             # App bundle metadata & declared localizations
└── build.sh               # One-command compile, icon build, sign, install & CLI link script
```
