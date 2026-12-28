<div align="center">

<img src="docs/icon.png" width="96" height="96" alt="Ports icon" />

# Ports

**Monitor the local servers port in menu bar**

[![Release](https://img.shields.io/github/v/release/Frandy777/ports?include_prereleases&style=flat-square)](https://github.com/Frandy777/ports/releases)
![macOS 27+](https://img.shields.io/badge/macOS-27%2B%20(Apple%20Silicon)-000000?style=flat-square&logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-Native-F05138?style=flat-square&logo=swift&logoColor=white)
![Zero Dependencies](https://img.shields.io/badge/Dependencies-Zero-2EA043?style=flat-square)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](LICENSE)

English · [简体中文](README_zh.md)

</div>

## What It Does

- **Detect** — Scans listening TCP sockets with read-only `lsof` and `ps` calls (no elevated privileges). Filters out system daemons, browsers, and editor language servers, folds internal ports (Vite HMR, Node `9229` inspector), and groups entries into **Dev Server**, **Services**, and **Agent**.
- **Open** — Displays project folder, framework, port, and uptime. Click a row to open it in your browser, or right-click to copy the URL, reveal the project in Finder, or copy the PID.
- **Stop** — Hover the port badge to swap it for a stop button. Sends `SIGTERM`, escalates to `SIGKILL` if needed, and cleans up wrapper processes such as `npm run dev`.

## Install

Requires **macOS 27+** (Apple Silicon).

### Download

Grab the latest `.dmg` or `.zip` from [GitHub Releases](https://github.com/Frandy777/ports/releases) and move `Ports.app` into `/Applications`.

Because early builds are ad-hoc signed, clear the Gatekeeper quarantine flag once if macOS blocks the first launch:

```bash
xattr -cr /Applications/Ports.app
```

### Build from Source

Requires **Xcode Command Line Tools**:

```bash
./build.sh --install
```

This compiles `build/Ports.app`, installs it to `/Applications`, and launches it. Use `./build.sh` to build only, or `./build.sh --dist` (`--zip` / `--dmg`) to package archives.

Once running, open the gear menu (`⚙`) at the bottom-left of the panel to enable **Launch at Login**.

## Recognized Stacks

| Category | Frameworks & Services |
|---|---|
| **Dev Server** | Next.js, Vite, TanStack, Astro, Nuxt, NestJS, Bun, Python, FastAPI, Go, Gin, Rust |
| **Services** | Docker, PostgreSQL, Redis, MongoDB, oMLX, Unsloth |
| **Agent** | Codex, Antigravity |

## Troubleshooting

If a running process is misidentified or missing, dump the raw scanner output with `--scan`:

```bash
./build/Ports.app/Contents/MacOS/Ports --scan
```

Detection rules live in [FrameworkDetector.swift](Sources/Ports/Core/FrameworkDetector.swift).

## License & Credits

Released under the [MIT License](LICENSE). Selected icon assets are sourced from [LobeHub Icons](https://github.com/lobehub/lobe-icons) (MIT); all third-party trademarks belong to their respective owners — see [Assets/NOTICE.md](Assets/NOTICE.md).
