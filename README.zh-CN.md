<div align="center">
  <br />
  <img src="assets/logo.svg" alt="VitTunnel Logo" width="88" height="88" />
  <h1>VitTunnel</h1>
  <p><strong>为 AI 远程开发工作流打造的极简原生 macOS SSH 端口转发工具。</strong></p>

  <p>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-1E2221?style=flat-square&labelColor=2A5A43" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/SwiftUI-%E9%9B%B6%E7%AC%AC%E4%B8%89%E6%96%B9%E4%BE%9D%E8%B5%96-1E2221?style=flat-square&labelColor=2A5A43" alt="SwiftUI 零依赖" />
    <img src="https://img.shields.io/badge/%E5%A4%9A%E8%AF%AD%E8%A8%80-10%20%E7%A7%8D%E8%AF%AD%E8%A8%80-1E2221?style=flat-square&labelColor=2A5A43" alt="10 种语言" />
    <img src="https://img.shields.io/badge/%E8%8F%9C%E5%8D%95%E6%A0%8F-%E5%90%8E%E5%8F%B0%E5%B8%B8%E9%A9%BB-1E2221?style=flat-square&labelColor=2A5A43" alt="菜单栏常驻" />
  </p>

  <p>
    <a href="README.md">English</a> · <strong>简体中文</strong>
  </p>
  <br />
</div>

## 为什么做这个小工具

> 这个小工具源自我自己的日常工作体验。平时我会让 AI 通过 SSH 操控远程开发机来完成大量任务；在 AI 时代，AI 很快就能把正在跑的工作做成一个 Web 页面，方便我随时监控和查看。但每多出一个页面，我就得重新拉一条 SSH 隧道把端口映射回本地——隧道打多了，反复敲命令、记端口这件事就变得很烦人。
>
> 于是我顺手做了 **VitTunnel**，帮自己更顺手、更快地管理通往每台开发机的 SSH 隧道。它是一个非常简单、垂直的小玩具；如果你也有类似的工作流和烦恼，很高兴它能帮到你。祝生活愉快。

<div align="center">
  <br />
  <img src="assets/workflow.svg" alt="VitTunnel Workflow" width="100%" />
  <br />
</div>

---

## 核心特性

- **按目标机器分 Tab 管理** — 添加一台开发机（IP 或 `~/.ssh/config` 别名）作为一个标签页，之后在该机器下新增隧道不再需要重复填写 IP 地址。
- **单端口极速添加（保留异端口映射）** — 默认本地与远端端口一致，只需输入一个端口号（如 `8080`）按回车即可创建；需要不同端口时，可点紧邻的 **不同端口（Split）** 按钮，或直接输入 `18080:8080` 快捷语法。
- **一键开关与浏览器直达** — 每条隧道配独立拨动开关，连接就绪后点击地址（`localhost:port ↗`）即可在浏览器打开；右键支持一键复制本地地址或 `ssh -L` 命令。
- **菜单栏安静常驻** — 关闭主窗口后仍在 macOS 菜单栏后台运行，配合专属双端桥接图标，随时一键启停或打开网页。
- **稳定可靠** — 内置本地端口就绪探测、本地端口冲突识别与指数退避断线自动重连（`ServerAliveInterval=15`）。
- **克制的原生质感** — 完整适配 macOS 浅色（暖骨白 `#F8F6F0`）与深色（深炭灰 `#1E2221`）外观，搭配活苔绿（`#2A5A43`）品牌主色，零第三方依赖。
- **内置 10 种主流语言** — 默认英语，右上角设置菜单内可无重启实时切换：English、简体中文、繁體中文、日本語、한국어、Español、Français、Deutsch、Português、Русский 及跟随系统。
- **内置原生 CLI，开箱即供 AI Agent 调用** — App 内部直接打包了零依赖的原生 Swift CLI（`vittunnel`），由 `build.sh` 或右上角 **齿轮 → 安装 CLI** 自动软链到 `PATH`。本地 AI Agent 只需执行 `vittunnel up <host> <port>` 即可建隧道、等连通并直接拿到可访问的 JSON `url`。

---

## 快捷键

| 快捷键 | 功能 |
| :--- | :--- |
| `⌘ K` / `⌘ N` | 聚焦快速添加端口输入框 |
| `Return` | 添加隧道到当前机器 |
| `⌘ Return` | 添加隧道并立即启动 |
| `⌘ T` | 添加新的目标机器标签页 |
| `⌘ 1` – `⌘ 9` | 快速切换目标机器标签页 |
| `⌘ L` | 展开 / 收起底部运行日志 |

---

## 快速开始

### 环境要求
- macOS 14.0 (Sonoma) 及以上
- Xcode Command Line Tools（包含 `swiftc`、`iconutil`、`codesign`）
- 已配置免密 SSH 登录目标开发机（隧道使用 `BatchMode=yes` 非交互方式连接）

### 编译与安装

无需打开 Xcode 或安装任何包管理器，一条脚本即可编译主应用与内置 `vittunnel` CLI、生成图标、签名安装到 `/Applications/VitTunnel.app`，并自动软链 `~/.local/bin/vittunnel`：

```bash
git clone https://github.com/CataLpa81/VitTunnel.git
cd VitTunnel
./build.sh
```

如果是直接把 `VitTunnel.app` 拖进 `/Applications` 安装，可点击右上角 **齿轮菜单 → 安装 CLI (vittunnel)** 一键链接到 `~/.local/bin/vittunnel`。

启动应用：

```bash
open /Applications/VitTunnel.app
```

---

## 原生 CLI 与 AI Agent 集成

`VitTunnel.app` 自带原生 CLI（`/Applications/VitTunnel.app/Contents/Resources/bin/vittunnel`，软链至 `~/.local/bin/vittunnel`）。所有命令返回稳定的结构化 JSON（包含不受界面语言影响的 `state` 枚举与完整 `url`），如果应用尚未启动会自动在后台拉起。

```bash
# 添加/更新、启动并等待连通，直接返回可访问的 URL
vittunnel up gpu-dev 8080 --name "AI Dashboard"

# 异端口映射，连通后自动在浏览器打开
vittunnel up gpu-dev 18080:3000 --open

# 查看所有机器与隧道状态（支持按机器 IP 或备注名筛选）
vittunnel status
vittunnel status --host gpu-dev

# 停止单条隧道、停止某台机器全部隧道、或全部停止
vittunnel stop gpu-dev 8080
vittunnel stop --host gpu-dev
vittunnel stop all

# 在浏览器打开或查看最近 SSH 日志排障
vittunnel open gpu-dev 8080
vittunnel logs --tail 20

# 管理目标机器
vittunnel host list
vittunnel host add 192.168.1.100 --alias gpu-dev
vittunnel host remove gpu-dev
```

底层通过本地 Unix Domain Socket（权限 `0600`）通信：`~/Library/Application Support/TunnelManager/control.sock`。

---

## 配置与项目结构

配置文件以纯 JSON 保存在 `~/Library/Application Support/TunnelManager/`：
- `hosts.json` — 目标机器列表与默认配置
- `tunnels.json` — 隧道配置列表
- `control.sock` — 运行时本地控制 Socket

整个项目极度轻量，零外部依赖：

```text
VitTunnel/
├── TunnelApp.swift        # SwiftUI 主界面、融合标题栏 Tab、快速添加条与菜单栏弹窗
├── TunnelManager.swift    # SSH 进程管理、端口探测、断线重连与配置持久化
├── ControlServer.swift    # 本地 Unix Domain Socket 异步 JSON 控制服务
├── Localization.swift     # 10 语言实时本地化引擎
├── CLI/main.swift         # 内置原生 Swift CLI（打包至 VitTunnel.app/Contents/Resources/bin/vittunnel）
├── make_icon.swift        # CoreGraphics 矢量绘制双端桥接 AppIcon.icns
├── Info.plist             # 应用 Bundle 配置与多语言声明
└── build.sh               # 一键编译、生成图标、签名、安装与 CLI 软链脚本
```
