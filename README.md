<div align="center">
  <br />
  <img src="assets/logo.svg" alt="VitTunnel Logo" width="80" height="80" />
  <h1>VitTunnel</h1>
  <p>A calm, native macOS SSH port-forwarding manager built for AI-assisted remote development.</p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-1E2221?style=flat-square&labelColor=2A5A43" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/SwiftUI-Zero%20Deps-1E2221?style=flat-square&labelColor=2A5A43" alt="Zero Dependencies" />
    <img src="https://img.shields.io/badge/10%20Languages-Built--in-1E2221?style=flat-square&labelColor=2A5A43" alt="10 Languages" />
    <img src="https://img.shields.io/badge/License-MIT-1E2221?style=flat-square&labelColor=2A5A43" alt="MIT License" />
  </p>
  <p><strong>English</strong> · <a href="README.zh-CN.md">简体中文</a></p>
  <br />
</div>

> This little tool came from my own daily workflow. I often have AI agents SSH into my remote dev machines, where spinning up a quick web dashboard to inspect or monitor their work takes seconds—which means constantly opening SSH tunnels back to my Mac. Once you're juggling several ports across machines, typing `ssh -N -L ...` over and over gets tedious fast.
>
> So I built **VitTunnel**: a small, focused utility to add and toggle SSH tunnels in a couple of keystrokes. It's a simple little toy—if you share a similar workflow, I'm glad it can save you some hassle. Have a great day!

<div align="center">
  <img src="assets/media/01-hero-showcase.png" alt="VitTunnel Desktop Window and Menu Bar Popover" width="100%" />
</div>

## Demo

<div align="center">
  <img src="assets/media/vittunnel-promo.gif" alt="VitTunnel Interactive Demo" width="100%" />
</div>

## Features & Workflow

- **Host Tabs** — Add a target machine (IP or `~/.ssh/config` alias) once; every tunnel under it inherits the host automatically.
- **One-Port Quick Add** — Type `8080` and press `Return` for `8080 → 8080`, or click **Split** / type `18080:3000` for different ports.
- **Menu Bar & Auto-Reconnect** — Keeps running quietly in the menu bar when closed, with port readiness checks and auto-reconnect.
- **Native CLI for AI Agents** — Bundles a zero-dependency `vittunnel` CLI inside the app (JSON output, auto-launches app, waits until connected).
- **10 Languages & Light/Dark Mode** — Adapts to macOS appearance and switches languages live from the gear menu.

<div align="center">
  <img src="assets/media/02-tutorial-workflow.png" alt="Open your first SSH tunnel in 3 steps" width="100%" />
</div>

## Install

**Option 1 — Download Release (Universal: Apple Silicon & Intel)**

Download `VitTunnel-v1.0.0-universal.dmg` from [GitHub Releases](https://github.com/CataLpa81/VitTunnel/releases) and drag `VitTunnel.app` into `/Applications`. Because the release uses ad-hoc signing (not notarized with a paid Apple Developer ID), if macOS Gatekeeper blocks the first launch, run:

```bash
xattr -cr /Applications/VitTunnel.app
```

Then open **Gear → Install CLI** to link `vittunnel` into `~/.local/bin/vittunnel`.

**Option 2 — Build from Source** (macOS 14+ with Xcode Command Line Tools)

```bash
git clone https://github.com/CataLpa81/VitTunnel.git
cd VitTunnel && ./build.sh
open /Applications/VitTunnel.app
```

`build.sh` compiles the app and bundled CLI, installs `/Applications/VitTunnel.app`, and symlinks `~/.local/bin/vittunnel`.

## CLI Usage

<div align="center">
  <img src="assets/media/03-tutorial-cli-ai.png" alt="Start a tunnel from the CLI or AI agent" width="100%" />
</div>

```bash
vittunnel up gpu-dev 8080 --name "AI Dashboard"   # Add, start & wait until ready
vittunnel up gpu-dev 18080:3000 --open            # Split port & open in browser
vittunnel status --host gpu-dev                   # JSON status with live URLs
vittunnel stop gpu-dev 8080                       # Stop tunnel (or --host / all)
```

Run `vittunnel --help` for full commands (`logs`, `open`, `host`, etc.).

## Shortcuts

`⌘K` / `⌘N` Focus port input · `Return` Add · `⌘Return` Add & start · `⌘T` New host · `⌘1`–`⌘9` Switch tabs · `⌘L` Logs

## License

[MIT](LICENSE) © CataLpa81
