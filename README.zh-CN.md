<div align="center">
  <br />
  <img src="assets/logo.svg" alt="VitTunnel Logo" width="80" height="80" />
  <h1>VitTunnel</h1>
  <p>为 AI 远程开发工作流打造的极简原生 macOS SSH 端口转发工具。</p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-1E2221?style=flat-square&labelColor=2A5A43" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/SwiftUI-%E9%9B%B6%E4%BE%9D%E8%B5%96-1E2221?style=flat-square&labelColor=2A5A43" alt="零依赖" />
    <img src="https://img.shields.io/badge/10%20%E7%A7%8D%E8%AF%AD%E8%A8%80-%E5%86%85%E7%BD%AE-1E2221?style=flat-square&labelColor=2A5A43" alt="10 种语言" />
    <img src="https://img.shields.io/badge/License-MIT-1E2221?style=flat-square&labelColor=2A5A43" alt="MIT License" />
  </p>
  <p><a href="README.md">English</a> · <strong>简体中文</strong></p>
  <br />
</div>

> 这个小工具源自我自己的日常工作体验。平时我会让 AI 通过 SSH 操控远程开发机来完成大量任务；在 AI 时代，AI 很快就能把正在跑的工作做成一个 Web 页面方便我监控查看，但每多出一个页面就得再拉一条 SSH 隧道。隧道打多了，反复敲命令、记端口这件事就变得很烦人。
>
> 于是我顺手做了 **VitTunnel**，帮自己更顺手地管理通往每台开发机的 SSH 隧道。它是一个非常简单、垂直的小玩具；如果你也有类似的需求，很高兴能帮你解决这个问题。祝生活愉快。

<div align="center">
  <img src="assets/media/01-hero-showcase.png" alt="VitTunnel 桌面端与菜单栏界面展示" width="100%" />
</div>

## 操作演示

<div align="center">
  <img src="assets/media/vittunnel-promo.gif" alt="VitTunnel 操作演示动图" width="100%" />
</div>

## 特性与三步上手

- **按机器分 Tab** — 添加一台目标机器（IP 或 `~/.ssh/config` 别名）作为一个标签页，后续新增隧道无需重复填 IP。
- **单端口极速添加** — 输入 `8080` 回车即建 `8080 → 8080`；需要异端口时点 **不同端口（Split）** 或直接输入 `18080:3000`。
- **菜单栏常驻 & 自动重连** — 关闭窗口后在菜单栏安静运行，内置端口就绪探测、冲突提示与断线自动重连。
- **内置原生 CLI（AI 友好）** — App 自带零依赖 `vittunnel` 命令（JSON 输出、自动拉起应用、支持等待连通并返回 URL）。
- **10 种语言 & 深浅色自适应** — 适配 macOS 浅色/深色模式，右上角齿轮菜单可无重启实时切换语言。

<div align="center">
  <img src="assets/media/02-tutorial-workflow.png" alt="三步开启你的第一条 SSH 隧道" width="100%" />
</div>

## 安装

**方式一：下载安装包（Universal 通用版，支持 Apple Silicon 与 Intel）**

前往 [GitHub Releases](https://github.com/CataLpa81/VitTunnel/releases) 下载 `VitTunnel-v1.0.0-universal.dmg`，将 `VitTunnel.app` 拖入 `/Applications`。由于目前使用本地 ad-hoc 签名（未经付费 Apple Developer ID 公证），首次打开若遇到 macOS 安全性拦截，可执行：

```bash
xattr -cr /Applications/VitTunnel.app
```

打开应用后，在右上角 **齿轮 → 安装 CLI** 一键将 `vittunnel` 软链到 `~/.local/bin/vittunnel`。

**方式二：源码编译**（需要 macOS 14+ 与 Xcode Command Line Tools）

```bash
git clone https://github.com/CataLpa81/VitTunnel.git
cd VitTunnel && ./build.sh
open /Applications/VitTunnel.app
```

`build.sh` 会一并编译主应用与内置 CLI，安装 `/Applications/VitTunnel.app` 并自动软链 `~/.local/bin/vittunnel`。

## CLI 用法

<div align="center">
  <img src="assets/media/03-tutorial-cli-ai.png" alt="通过 CLI 或 AI Agent 一键启动隧道" width="100%" />
</div>

```bash
vittunnel up gpu-dev 8080 --name "AI Dashboard"   # 添加、启动并等待连通
vittunnel up gpu-dev 18080:3000 --open            # 异端口映射并自动打开浏览器
vittunnel status --host gpu-dev                   # 查看 JSON 状态与可访问 URL
vittunnel stop gpu-dev 8080                       # 停止单条（或 --host / all）
```

运行 `vittunnel --help` 查看完整命令（`logs`、`open`、`host` 等）。

## 快捷键

`⌘K` / `⌘N` 聚焦端口框 · `Return` 添加 · `⌘Return` 添加并启动 · `⌘T` 新建机器 · `⌘1`–`⌘9` 切 Tab · `⌘L` 日志

## 开源协议

[MIT](LICENSE) © CataLpa81
