<div align="center">

<img src="docs/icon.png" width="96" height="96" alt="Ports icon" />

# Ports

**监控本地服务的端口的菜单栏小工具**

[![Release](https://img.shields.io/github/v/release/Frandy777/ports?include_prereleases&style=flat-square)](https://github.com/Frandy777/ports/releases)
![macOS 27+](https://img.shields.io/badge/macOS-27%2B%20(Apple%20Silicon)-000000?style=flat-square&logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-Native-F05138?style=flat-square&logo=swift&logoColor=white)
![Zero Dependencies](https://img.shields.io/badge/Dependencies-Zero-2EA043?style=flat-square)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](LICENSE)

[English](README.md) · 简体中文

</div>

## 它做什么

- **检测** — 仅通过只读 `lsof` 与 `ps` 探测本机 TCP 监听端口（无需提权）。自动排除系统守护进程、浏览器与编辑器 language server 等噪音，折叠同进程内部端口（如 Vite HMR、Node `9229` 调试端口），并按 **Dev Server**、**Services**、**Agent** 分组展示。
- **打开** — 展示项目目录名、框架、端口与运行时长。点击即可在浏览器打开；右键支持复制 URL、在访达中显示项目目录或复制 PID。
- **停止** — 悬停行尾端口徽章切换为停止按钮，按 `SIGTERM` → `SIGKILL` 结束服务，并连带清理 `npm run dev` 等包装进程。

## 安装

需要 **macOS 27+**（Apple Silicon）。

### 直接下载

前往 [GitHub Releases](https://github.com/Frandy777/ports/releases) 下载最新的 `.dmg` 或 `.zip`，将 `Ports.app` 拖入 `/Applications`。

早期测试包为 ad-hoc 签名，首次打开若被 macOS Gatekeeper 拦截，运行一次即可：

```bash
xattr -cr /Applications/Ports.app
```

### 从源码构建

需要 **Xcode 命令行工具**：

```bash
./build.sh --install
```

脚本会编译 `build/Ports.app`，安装到 `/Applications` 并启动；仅构建省略 `--install`，打包 `.zip` / `.dmg` 使用 `./build.sh --dist`（或单独传 `--zip` / `--dmg`）。

首次运行后，可在面板左下角齿轮菜单（`⚙`）中开启 **Launch at Login**。

## 支持识别的技术栈

| 分组 | 框架与服务 |
|---|---|
| **Dev Server** | Next.js、Vite、TanStack、Astro、Nuxt、NestJS、Bun、Python、FastAPI、Go、Gin、Rust |
| **Services** | Docker、PostgreSQL、Redis、MongoDB、oMLX、Unsloth |
| **Agent** | Codex、Antigravity |

## 排查识别问题

如果某个服务未被识别或识别错误，可用 `--scan` 查看扫描器的原始输出：

```bash
./build/Ports.app/Contents/MacOS/Ports --scan
```

识别规则位于 [FrameworkDetector.swift](Sources/Ports/Core/FrameworkDetector.swift)。

## 许可与致谢

本项目代码基于 [MIT License](LICENSE) 开源。部分图标素材来自 [LobeHub Icons](https://github.com/lobehub/lobe-icons)（MIT），所有第三方品牌标志归各自权利人所有，详见 [Assets/NOTICE.md](Assets/NOTICE.md)。
