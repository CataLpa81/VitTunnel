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
- **本地 Unix Socket 控制接口** — 内置 `control.sock`，方便你的脚本或 AI Agent 直接通过 JSON 查询、添加或启停隧道。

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

无需打开 Xcode 或安装任何包管理器，一条脚本即可完成编译、图标生成、签名并安装到 `/Applications/VitTunnel.app`：

```bash
git clone https://github.com/CataLpa81/VitTunnel.git
cd VitTunnel
./build.sh
```

启动应用：

```bash
open /Applications/VitTunnel.app
```

---

## 本地控制接口（`control.sock`）

VitTunnel 启动后会监听本地 Unix Domain Socket（权限 `0600`）：

```text
~/Library/Application Support/TunnelManager/control.sock
```

可通过单行 JSON 让脚本或本地 AI Agent 自动管理隧道：

```bash
# 查看机器与隧道状态
echo '{"cmd":"status"}' | nc -U "$HOME/Library/Application Support/TunnelManager/control.sock"

# 添加并立即启动一条同端口隧道
echo '{"cmd":"add","sshHost":"gpu-dev","port":8080,"name":"AI Monitor","start":true}' \
  | nc -U "$HOME/Library/Application Support/TunnelManager/control.sock"

# 按名称（或 "all"）停止隧道
echo '{"cmd":"stop","target":"AI Monitor"}' \
  | nc -U "$HOME/Library/Application Support/TunnelManager/control.sock"
```

支持命令：`status`、`add`、`start`、`stop`、`remove`。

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
├── ControlServer.swift    # 本地 Unix Domain Socket JSON 控制服务
├── Localization.swift     # 10 语言实时本地化引擎
├── make_icon.swift        # CoreGraphics 矢量绘制双端桥接 AppIcon.icns
├── Info.plist             # 应用 Bundle 配置与多语言声明
└── build.sh               # 一键编译、生成图标、签名与安装脚本
```
